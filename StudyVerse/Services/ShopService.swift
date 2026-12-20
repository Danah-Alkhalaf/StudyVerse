//
//  ShopService.swift
//  StudyVerse
//
//  Branch: Pet-Shop
//  Owner: Maira Zaman
//
//  Buying items and saving the pet.
//
//  purchase(itemID:price:) runs ONE Firestore transaction that:
//    1. checks the item is not already in users/{uid}.ownedItems
//    2. takes the coins off users/{uid}/progress/summary (Fatima's
//       ProgressModel, using CoinsData.spend so the balance can't go negative)
//    3. adds the item id to users/{uid}.ownedItems
//  Either everything is saved or nothing is, so coins are never taken
//  without the item being given (or the other way round).
//

import Foundation
import FirebaseAuth
import FirebaseFirestore

enum ShopError: LocalizedError, Equatable {
    case notEnoughCoins(needed: Int, available: Int)
    case alreadyOwned
    case notLoggedIn
    case network
    case unknown

    var errorDescription: String? {
        switch self {
        case .notEnoughCoins(let needed, let available):
            return "You need \(needed) coins but only have \(available)."
        case .alreadyOwned:
            return "You already own this item."
        case .notLoggedIn:
            return "Please log in again."
        case .network:
            return "No internet connection. Please try again."
        case .unknown:
            return "Something went wrong. Please try again."
        }
    }
}

@MainActor
final class ShopService {
    static let shared = ShopService()

    // Computed so previews never touch Firestore.
    private var db: Firestore { Firestore.firestore() }

    /// Buys one item and returns the new coin balance.
    func purchase(itemID: String, price: Int) async throws -> Int {
        guard let uid = Auth.auth().currentUser?.uid else { throw ShopError.notLoggedIn }
        let userRef = db.collection("users").document(uid)
        let progressRef = userRef.collection("progress").document("summary")

        // Result codes from the transaction (plain numbers are the simplest
        // thing to send back out of it):
        //   >= 0  new balance       -1  already owned       -2  not enough coins
        let result: Any?
        do {
            result = try await db.runTransaction { transaction, errorPointer -> Any? in
                do {
                    let userSnap = try transaction.getDocument(userRef)
                    let owned = (userSnap.get("ownedItems") as? [String]) ?? []
                    if owned.contains(itemID) { return NSNumber(value: -1) }

                    let progressSnap = try transaction.getDocument(progressRef)
                    guard progressSnap.exists else { return NSNumber(value: -2) }
                    var progress = try progressSnap.data(as: ProgressModel.self)
                    guard progress.coins.canAfford(price) else { return NSNumber(value: -2) }
                    if price > 0 { try progress.coins.spend(price) }

                    transaction.setData(try Firestore.Encoder().encode(progress), forDocument: progressRef)
                    transaction.updateData(["ownedItems": FieldValue.arrayUnion([itemID])], forDocument: userRef)
                    return NSNumber(value: progress.coins.balance)
                } catch {
                    errorPointer?.pointee = error as NSError
                    return nil
                }
            }
        } catch {
            throw Self.friendly(error)
        }

        guard let code = (result as? NSNumber)?.intValue else { throw ShopError.unknown }
        switch code {
        case -1:
            throw ShopError.alreadyOwned
        case -2:
            let balance = (try? await AvatarService.shared.fetchCoinBalance()) ?? 0
            throw ShopError.notEnoughCoins(needed: price, available: balance)
        default:
            return code
        }
    }

    /// Saves the pet map inside users/{uid} (only that field).
    func savePet(_ pet: PetConfig) async throws {
        guard let uid = Auth.auth().currentUser?.uid else { throw ShopError.notLoggedIn }
        do {
            let fields = try Firestore.Encoder().encode(pet)
            try await db.collection("users").document(uid).updateData(["pet": fields])
        } catch {
            throw Self.friendly(error)
        }
    }

    private static func friendly(_ error: Error) -> ShopError {
        if let shopError = error as? ShopError { return shopError }
        let nsError = error as NSError
        if nsError.domain == FirestoreErrorDomain,
           nsError.code == FirestoreErrorCode.unavailable.rawValue {
            return .network
        }
        return .unknown
    }
}
