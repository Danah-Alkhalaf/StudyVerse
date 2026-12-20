//  Admin user management extras:
//   - createUser: makes a real account without signing the admin out
//   - listenToEnrollmentCounts: courses joined (students) / taught (tutors) per uid
//
//  Enrollment is stored on channels: channels/{id}.memberIds (students) and
//  channels/{id}.tutorId (tutor). The admin counts them from one live listener
//  on the "channels" collection.
//
//  Creating an account:
//   1. The Firebase Auth REST API (accounts:signUp) creates the Auth user, using the
//      API key of the default app. It is a plain web request, so the admin's own
//      session (Auth.auth()) is never signed out or replaced. No second FirebaseApp.
//   2. users/{uid}, usernames/{username} and users/{uid}/progress/summary are written
//      in one Firestore REST commit with the NEW user's ID token (as the new user)
//      exactly like AuthenticationService.signUp does, so the normal sign up rules
//      apply (student/active or tutor/pending).
//   3. If the admin chose another role or status, the admin then updates role / status
//      with their own session (rules: admin may update users).
//   4. A password reset email is sent so the person sets their own password.
//  Needs Manage Users; creating an admin also needs Manage Settings.

import Foundation
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore

extension AdminService {

    // MARK: - Enrollment counts

    /// uid -> number of channels the person joined (students) or runs (tutors).
    func listenToEnrollmentCounts(onChange: @escaping ([String: Int]) -> Void,
                                  onError: @escaping (Error) -> Void) -> ListenerRegistration {
        Firestore.firestore().collection("channels").addSnapshotListener { snapshot, error in
            // read the documents here, then hand plain values to the main actor
            let documents = snapshot?.documents.map { $0.data() } ?? []
            Task { @MainActor in
                if let error {
                    print("Admin enrollment listener error:", error.localizedDescription)
                    onError(error)
                    return
                }
                var counts: [String: Int] = [:]
                for data in documents {
                    for uid in data["memberIds"] as? [String] ?? [] {
                        counts[uid, default: 0] += 1
                    }
                    if let tutorId = data["tutorId"] as? String, !tutorId.isEmpty {
                        counts[tutorId, default: 0] += 1
                    }
                }
                onChange(counts)
            }
        }
    }

    /// Puts the counts into the user list (used by AdminStore.rebuild).
    static func applyingEnrollment(_ users: [ManagedUser], counts: [String: Int]) -> [ManagedUser] {
        users.map { user in
            var copy = user
            copy.enrolledCourses = counts[user.id] ?? user.enrolledCourses
            return copy
        }
    }

    // MARK: - Add user

    /// Creates the account. Throws AuthError / AdminServiceError (both have friendly messages).
    func createUser(fullName: String, email: String, role: UserRole, status: AccountStatus) async throws {
        guard Auth.auth().currentUser != nil else { throw AdminServiceError.notLoggedIn }
        try requirePermission(.manageUsers)
        if role == .admin { try requirePermission(.manageSettings) }   // a new admin gets all permissions

        let email = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let fullName = fullName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard AuthenticationService.isValidEmail(email) else { throw AuthError.invalidEmail }

        let adminDB = Firestore.firestore()
        let username = try await Self.availableUsername(forEmail: email, db: adminDB)

        // API key + project id of the DEFAULT app (FirebaseApp.configure() in StudyVerseApp)
        let config = try AdminRESTConfig.current()

        // 1. Auth account (random password, the person sets their own through the reset email).
        //    A REST call: the admin stays signed in on Auth.auth().
        let account = try await AdminREST.signUp(email: email, password: Self.randomPassword(), config: config)
        let uid = account.uid

        // 2. Documents, same shape as signUp. Sign up rules only allow student/active or tutor/pending.
        let initialRole: UserRole = role == .tutor ? .tutor : .student
        let newUser = UserModel.new(fullName: fullName, username: username, email: email, role: initialRole)
        let record = UsernameRecord(uid: uid, email: email)
        var progress = ProgressModel.new(for: uid)
        progress.coins.balance = AuthenticationService.startingCoins

        do {
            let encoder = Firestore.Encoder()
            try await AdminREST.commitNewUser(uid: uid,
                                              username: username,
                                              user: try encoder.encode(newUser),
                                              usernameRecord: try encoder.encode(record),
                                              progress: try encoder.encode(progress),
                                              idToken: account.idToken,
                                              config: config)
        } catch {
            await AdminREST.deleteAccount(idToken: account.idToken, config: config)   // don't leave a half-made account
            if error is AuthError || error is AdminServiceError { throw error }
            throw AdminServiceError.unknown
        }

        await AdminREST.setDisplayName(username, idToken: account.idToken, config: config)   // not fatal

        // 3. Role / status the admin picked (needs the admin session, so default app)
        var fields: [String: Any] = [:]
        if role != initialRole { fields["role"] = role.rawValue }
        if status != AccountStatus.initial(for: initialRole) { fields["status"] = status.rawValue }
        if !fields.isEmpty {
            do {
                try await adminDB.collection("users").document(uid).updateData(fields)
            } catch {
                throw Self.friendlyUserError(error)
            }
        }

        // 4. Let them choose their own password (failure here is not fatal).
        //    Sending a reset email does not change who is signed in.
        try? await Auth.auth().sendPasswordReset(withEmail: email)
    }

    // MARK: - Helpers

    private static func friendlyUserError(_ error: Error) -> AdminServiceError {
        let nsError = error as NSError
        guard nsError.domain == FirestoreErrorDomain else { return .unknown }
        if nsError.code == FirestoreErrorCode.unavailable.rawValue { return .network }
        if nsError.code == FirestoreErrorCode.permissionDenied.rawValue { return .permissionDenied }
        return .unknown
    }

    /// Username from the email's first part (letters, numbers, underscores, 3 to 20), made unique.
    private static func availableUsername(forEmail email: String, db: Firestore) async throws -> String {
        let local = String(email.split(separator: "@").first ?? "user")
        var base = String(local.lowercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_") })
        if base.count < 3 { base += "user" }
        base = String(base.prefix(14))

        var candidate = base
        for attempt in 0..<8 {
            if attempt > 0 { candidate = base + String(Int.random(in: 100...99_999)) }
            do {
                let snapshot = try await db.collection("usernames").document(candidate).getDocument()
                if !snapshot.exists { return candidate }
            } catch {
                throw friendlyUserError(error)
            }
        }
        throw AuthError.usernameTaken
    }

    private static func randomPassword() -> String {
        let characters = Array("ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789")
        return String((0..<24).map { _ in characters.randomElement() ?? "x" })
    }
}

// MARK: - Firebase REST (default app settings only, no second FirebaseApp)

/// API key and project id read from the default app (GoogleService-Info.plist).
private struct AdminRESTConfig {
    let apiKey: String
    let projectID: String

    static func current() throws -> AdminRESTConfig {
        guard let options = FirebaseApp.app()?.options,
              let apiKey = options.apiKey, !apiKey.isEmpty,
              let projectID = options.projectID, !projectID.isEmpty else {
            throw AdminServiceError.unknown
        }
        return AdminRESTConfig(apiKey: apiKey, projectID: projectID)
    }
}

/// Plain web requests to Firebase Auth and Firestore. They never touch Auth.auth(),
/// so the admin's session stays exactly as it is.
private enum AdminREST {

    struct NewAccount {
        let uid: String
        let idToken: String
    }

    // MARK: Auth (Identity Toolkit)

    static func signUp(email: String, password: String, config: AdminRESTConfig) async throws -> NewAccount {
        let url = "https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=\(config.apiKey)"
        let result: (Int, [String: Any])
        do {
            result = try await post(url, body: ["email": email,
                                                "password": password,
                                                "returnSecureToken": true])
        } catch is URLError {
            throw AuthError.network
        } catch {
            throw AuthError.unknown
        }
        let (status, json) = result
        guard status == 200,
              let uid = json["localId"] as? String,
              let idToken = json["idToken"] as? String else {
            throw authError(from: json)
        }
        return NewAccount(uid: uid, idToken: idToken)
    }

    /// Removes the new account again (used when the documents could not be written).
    static func deleteAccount(idToken: String, config: AdminRESTConfig) async {
        let url = "https://identitytoolkit.googleapis.com/v1/accounts:delete?key=\(config.apiKey)"
        _ = try? await post(url, body: ["idToken": idToken])
    }

    static func setDisplayName(_ name: String, idToken: String, config: AdminRESTConfig) async {
        let url = "https://identitytoolkit.googleapis.com/v1/accounts:update?key=\(config.apiKey)"
        _ = try? await post(url, body: ["idToken": idToken,
                                        "displayName": name,
                                        "returnSecureToken": false])
    }

    private static func authError(from json: [String: Any]) -> AuthError {
        let message = ((json["error"] as? [String: Any])?["message"] as? String) ?? ""
        if message.hasPrefix("EMAIL_EXISTS") { return .emailAlreadyRegistered }
        if message.hasPrefix("INVALID_EMAIL") { return .invalidEmail }
        if message.hasPrefix("WEAK_PASSWORD") { return .passwordTooShort }
        return .unknown
    }

    // MARK: Firestore

    /// Writes users/{uid}, usernames/{username} and users/{uid}/progress/summary in ONE
    /// commit, signed in as the new user. Like the old transaction, nothing is written
    /// if the username was taken in the meantime.
    static func commitNewUser(uid: String,
                              username: String,
                              user: [String: Any],
                              usernameRecord: [String: Any],
                              progress: [String: Any],
                              idToken: String,
                              config: AdminRESTConfig) async throws {
        let root = "projects/\(config.projectID)/databases/(default)/documents"
        let writes: [[String: Any]] = [
            write(name: "\(root)/users/\(uid)", data: user, mustNotExist: false),
            write(name: "\(root)/usernames/\(username)", data: usernameRecord, mustNotExist: true),
            write(name: "\(root)/users/\(uid)/progress/summary", data: progress, mustNotExist: false)
        ]

        let result: (Int, [String: Any])
        do {
            result = try await post("https://firestore.googleapis.com/v1/\(root):commit",
                                    body: ["writes": writes],
                                    idToken: idToken)
        } catch is URLError {
            throw AdminServiceError.network
        } catch {
            throw AdminServiceError.unknown
        }
        let (status, json) = result
        guard status != 200 else { return }

        switch ((json["error"] as? [String: Any])?["status"] as? String) ?? "" {
        case "ALREADY_EXISTS", "FAILED_PRECONDITION": throw AuthError.usernameTaken
        case "PERMISSION_DENIED":                     throw AdminServiceError.permissionDenied
        case "UNAVAILABLE":                           throw AdminServiceError.network
        default:                                      throw AdminServiceError.unknown
        }
    }

    /// One "set" of a whole document. FieldValue.serverTimestamp() (createdAt) becomes
    /// a REQUEST_TIME transform, which is what the SDK does too.
    private static func write(name: String, data: [String: Any], mustNotExist: Bool) -> [String: Any] {
        var transforms: [[String: Any]] = []
        let fields = firestoreFields(data, path: [], transforms: &transforms)
        var result: [String: Any] = ["update": ["name": name, "fields": fields]]
        if !transforms.isEmpty { result["updateTransforms"] = transforms }
        if mustNotExist { result["currentDocument"] = ["exists": false] }
        return result
    }

    private static func firestoreFields(_ data: [String: Any],
                                        path: [String],
                                        transforms: inout [[String: Any]]) -> [String: Any] {
        var fields: [String: Any] = [:]
        for (key, value) in data {
            if value is FieldValue {
                // the only FieldValue Firestore.Encoder makes here is serverTimestamp()
                transforms.append(["fieldPath": fieldPath(path + [key]), "setToServerValue": "REQUEST_TIME"])
                continue
            }
            fields[key] = firestoreValue(value, path: path + [key], transforms: &transforms)
        }
        return fields
    }

    private static func firestoreValue(_ value: Any,
                                       path: [String],
                                       transforms: inout [[String: Any]]) -> [String: Any] {
        switch value {
        case let text as String:
            return ["stringValue": text]
        case let timestamp as Timestamp:
            return ["timestampValue": isoString(timestamp.dateValue())]
        case let date as Date:
            return ["timestampValue": isoString(date)]
        case let bytes as Data:
            return ["bytesValue": bytes.base64EncodedString()]
        case let number as NSNumber:
            if CFGetTypeID(number) == CFBooleanGetTypeID() { return ["booleanValue": number.boolValue] }
            if CFNumberIsFloatType(number as CFNumber) { return ["doubleValue": number.doubleValue] }
            return ["integerValue": String(number.int64Value)]
        case let map as [String: Any]:
            return ["mapValue": ["fields": firestoreFields(map, path: path, transforms: &transforms)]]
        case let array as [Any]:
            return ["arrayValue": ["values": array.map { firestoreValue($0, path: path, transforms: &transforms) }]]
        default:
            return ["nullValue": NSNull()]
        }
    }

    /// Field path for a transform, with `backticks` around names that are not simple.
    private static func fieldPath(_ segments: [String]) -> String {
        segments.map { segment in
            let isSimple = segment.first.map { $0.isLetter || $0 == "_" } ?? false
                && segment.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_") }
            if isSimple { return segment }
            let escaped = segment.replacingOccurrences(of: "\\", with: "\\\\")
                                 .replacingOccurrences(of: "`", with: "\\`")
            return "`\(escaped)`"
        }
        .joined(separator: ".")
    }

    private static func isoString(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.string(from: date)
    }

    // MARK: Request

    private static func post(_ urlString: String,
                             body: [String: Any],
                             idToken: String? = nil) async throws -> (Int, [String: Any]) {
        guard let url = URL(string: urlString) else { throw AdminServiceError.unknown }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        // lets an API key that is restricted to this iOS app accept the request
        if let bundleID = Bundle.main.bundleIdentifier {
            request.setValue(bundleID, forHTTPHeaderField: "X-Ios-Bundle-Identifier")
        }
        if let idToken {
            request.setValue("Bearer \(idToken)", forHTTPHeaderField: "Authorization")
        }
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        return (status, json)
    }
}
