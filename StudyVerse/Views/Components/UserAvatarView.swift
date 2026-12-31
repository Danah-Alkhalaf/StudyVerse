//
//  UserAvatarView.swift
//  StudyVerse
//
//  Branch: Avatar-Customization
//  Owner: Maira Zaman
//
//  Reusable round avatar. Draws the user's AvatarConfig in the Avataaars
//  style (offline, see Views/Components/Avatar/AvataaarsRenderer.swift), or their initials
//  in a circle when they have not saved an avatar yet.
//
//  Usage:
//      UserAvatarView(user: user, size: 104)                      // UserModel
//      UserAvatarView(name: "Fatima Ali", avatar: nil, size: 40)  // e.g. chat
//
//  It is hidden from VoiceOver (the name next to it is read instead); add an
//  accessibilityLabel yourself if it stands alone.
//
//  Art: "Avataaars" by Pablo Stanley (https://avataaars.com/), free for
//  personal and commercial use.
//

import SwiftUI

struct UserAvatarView: View {
    let name: String
    let avatar: AvatarConfig?
    var size: CGFloat = 104

    init(user: UserModel, size: CGFloat = 104) {
        self.name = user.fullName
        self.avatar = user.avatar
        self.size = size
    }

    init(name: String, avatar: AvatarConfig?, size: CGFloat = 104) {
        self.name = name
        self.avatar = avatar
        self.size = size
    }

    var body: some View {
        Group {
            if let avatar, !avatar.isUnset, AvataaarsLibrary.shared != nil {
                AvataaarsCanvas(spec: avatar.avataaarsSpec)
                    .background(avatar.backgroundColor)
            } else {
                initialsCircle
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }

    private var initials: String {
        let words = PersonName.withoutTitle(name).replacingOccurrences(of: "@", with: "")
            .split(whereSeparator: { " ._-".contains($0) })
            .filter { $0.first?.isLetter == true }
        return words.prefix(2).compactMap(\.first).map(String.init).joined().uppercased()
    }

    private var initialsCircle: some View {
        Text(initials.isEmpty ? "?" : initials)
            .font(.largeTitle.bold())
            .lineLimit(1)
            .minimumScaleFactor(0.2)
            .foregroundStyle(AppTheme.primary)
            .padding(size * 0.2)
            .frame(width: size, height: size)
            .background(AppTheme.avatarFill, in: Circle())
    }
}

// MARK: - Previews

#Preview("Avatars") {
    ScrollView {
        VStack(spacing: 20) {
            HStack(spacing: 12) {
                UserAvatarView(name: "A", avatar: .previewFemale, size: 110)
                UserAvatarView(name: "B", avatar: .previewHijab, size: 110)
                UserAvatarView(name: "C", avatar: .previewMale, size: 110)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 64))], spacing: 12) {
                ForEach(AvatarCatalog.options(for: .hair)) { hair in
                    UserAvatarView(name: "x", avatar: AvatarConfig.previewFemale.applying(hair), size: 64)
                }
            }
            HStack(spacing: 12) {
                UserAvatarView(user: .preview, size: 104)                     // no avatar -> initials
                UserAvatarView(name: "@fatima.ali", avatar: nil, size: 40)    // chat size
            }
        }
        .padding()
    }
    .studyverseBackground()
}
