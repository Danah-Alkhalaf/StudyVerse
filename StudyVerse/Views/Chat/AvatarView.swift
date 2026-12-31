import SwiftUI

/// Round avatar with initials ("@fatima.ali" → "FA"), or a group icon.
/// Later: show the user's custom avatar here when one exists.
struct AvatarView: View {
    let name: String
    var isGroup = false
    var size: CGFloat = AvatarSize.medium
    var photo: String? = nil            // group photo (base64), shown when set
    var avatar: AvatarConfig? = nil     // a person's saved avatar (Maira's UserAvatarView)

    private var initials: String {
        let clean = PersonName.withoutTitle(name).replacingOccurrences(of: "@", with: "")
        let words = clean
            .split(whereSeparator: { " ._-".contains($0) })
            .filter { $0.first?.isLetter == true }
        if words.count >= 2 {
            return words.prefix(2).compactMap { $0.first }.map(String.init).joined().uppercased()
        }
        return String((words.first ?? Substring(clean)).prefix(2)).uppercased()
    }

    var body: some View {
        if !isGroup, let avatar, !avatar.isUnset {
            UserAvatarView(name: name, avatar: avatar, size: size)
        } else {
            initialsOrGroup
        }
    }

    private var initialsOrGroup: some View {
        ZStack {
            Circle()
                .fill(Color.svTeal)
            if let image = GroupPhoto.image(from: photo) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else if isGroup {
                Image(systemName: "person.2")
                    .font(.system(size: size * 0.4))
            } else {
                Text(initials)
                    .font(.system(size: size * 0.36, weight: .bold))
            }
        }
        .foregroundStyle(Color.svPurple)
        .frame(width: size, height: size)
        .clipShape(Circle())
        .accessibilityHidden(true)   // the name next to it is already read out
    }
}

#Preview {
    HStack {
        AvatarView(name: "@fatima.ali")
        AvatarView(name: "@noori")
        AvatarView(name: "@amanix_20")
        AvatarView(name: "Database Revision", isGroup: true)
    }
}
