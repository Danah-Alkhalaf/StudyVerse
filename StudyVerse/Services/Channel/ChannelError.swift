//
//  ChannelError.swift
//  StudyVerse
//
//  Owner: Dana Alkhalaf
//
//  Friendly messages for everything that can go wrong in the channel feature.
//

import Foundation

enum ChannelError: LocalizedError, Equatable {
    case notLoggedIn
    case notTutor
    case missingField(String)
    case invalidCode
    case alreadyMember
    case ownChannel
    case couldNotGenerateCode
    case fileTooLarge
    case cloudinaryNotConfigured
    case uploadFailed(String)

    var errorDescription: String? {
        switch self {
        case .notLoggedIn:              return "Please log in again."
        case .notTutor:                 return "Only approved tutors can do this."
        case .missingField(let name):   return "Please enter \(name)."
        case .invalidCode:              return "That join code isn't valid. Check it and try again."
        case .alreadyMember:            return "You're already in this channel."
        case .ownChannel:               return "This is your own channel."
        case .couldNotGenerateCode:     return "Couldn't create a join code. Please try again."
        case .fileTooLarge:             return "That file is too big. The limit is 25 MB."
        case .cloudinaryNotConfigured:  return "File uploads aren't set up yet. Add your Cloudinary details in CloudinaryConfig.swift."
        case .uploadFailed(let reason): return "Upload failed: \(reason)"
        }
    }
}
