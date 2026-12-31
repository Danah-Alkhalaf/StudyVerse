# StudyVerse

StudyVerse is an iOS study companion that brings tutors and students together in course channels. Tutors upload a PDF and Gemini turns it into notes, a summary, flashcards and a quiz; students join with a code, study, take timed quizzes, play live group quizzes with friends and earn XP, coins and badges along the way. An admin dashboard handles tutor approvals, support and moderation.

Built with SwiftUI and Firebase for iPhone and iPad.

## Features

### Accounts and profiles
- Student and tutor sign-up, log in with a username or email, password reset
- Tutor employment verification, reviewed and approved by an admin
- Profile with a customisable avatar and a pet companion, plus an in-app shop for coins
- Light and dark mode, six accent colours, and text that follows the phone's text size

### Channels and courses
- Tutors create courses and channels; students join with a six-character code
- Search across courses, channels and join codes; touch and hold a channel to copy or share its code
- Members list with avatars, and remove-member for tutors
- Archive, restore, edit or delete a channel

### AI study tools (Gemini)
- Upload a PDF: its text is read on the device, then Gemini writes notes, a summary, flashcards and a quiz
- Edit anything Gemini made before sharing it
- Reuse a material from another channel of the same course without uploading it again
- Students can also add their own courses and lessons
- A pet companion that answers questions about the app and the student's own material

### Quizzes
- Assign a quiz to a channel to start now or on a schedule, with timer and hint settings
- One attempt per student, with results, ranking and the hardest questions for the tutor
- Live group quizzes with a lobby, invite codes, notifications for invites and a podium bonus for the top three
- Quiz history and analytics

### Chat
- Real-time direct and group messages with photos and files
- Study sessions, shared quizzes, message search, muting, blocking and reporting

### Progress and planning
- XP, levels, coins, daily streak and badges
- Weekly and monthly leaderboards; tutors can filter by class
- Study plans that turn a goal and a date into daily quests
- Local reminders and in-app notifications

### Admin
- User management with search and filters; deactivating an account logs that user out straight away
- Tutor approval with reasons for rejection
- Support tickets with replies that reach the user's notifications
- Reported content, warnings and moderation actions
- Activity tracking and performance analytics with data export

## Tech stack

| Layer | Technology |
|---|---|
| UI | SwiftUI (iOS 26+, iPhone and iPad) |
| Architecture | MVVM with `@Observable` view models |
| Authentication | Firebase Authentication (email and password) |
| Database | Cloud Firestore (real-time listeners) |
| AI | Google Gemini API |
| File uploads in chat | Cloudinary |

## Getting started

**Requirements:** a Mac with Xcode 27 and an iOS 26 (or newer) simulator or device.

1. Clone the repository and open `StudyVerse.xcodeproj` in Xcode.
2. Wait for Xcode to download the Firebase package (**File > Packages > Resolve Package Versions** if it doesn't start on its own).
3. Create `StudyVerse/Secrets.plist` with one **String** entry: `GEMINI_API_KEY` = your key from [Google AI Studio](https://aistudio.google.com). This file is listed in `.gitignore` and must never be committed.
4. Pick an iPhone or iPad simulator and press **Run** (⌘R). If Xcode asks about signing, choose your own team under **Signing & Capabilities**.

Firebase and Cloudinary are already configured (`GoogleService-Info.plist` and `App/Config/CloudinaryConfig.swift`), so no backend setup is needed. Test accounts are shared privately with the course staff and are not stored in this repository.

## Project structure

```
StudyVerse/
├── App/                 # StudyVerseApp, RootView, AppSession, main tab views
│   └── Config/          # GeminiConfig, CloudinaryConfig
├── Models/              # Admin, Channel, Chat, Courses, Notifications, Profile,
│                        # Progress, Quiz, StudyPlan, User
├── ViewModels/          # One folder per feature
├── Views/               # SwiftUI screens by feature; shared pieces in Views/Components
├── Services/            # Account, Admin, AI, Channel, Chat, Courses, Notifications,
│                        # Profile, Progress, Quiz, Storage
├── Theme/               # AppTheme, AppAppearance (accent colours), quiz theme
├── Resources/           # Data files (avatar parts)
├── Assets.xcassets      # App icon, logo, mascots, pet art
└── GoogleService-Info.plist
```

## Libraries and credits

- [Firebase iOS SDK](https://github.com/firebase/firebase-ios-sdk) 13.x: Authentication and Cloud Firestore (Swift Package Manager)
- [Google Gemini API](https://ai.google.dev): notes, summaries, flashcards, quizzes and the pet companion
- [Cloudinary](https://cloudinary.com): photos and files sent in chats
- Avatar parts converted from the [DiceBear](https://www.dicebear.com) "avataaars" templates (MIT License, © 2024 Florian Körner), based on [Avataaars](https://avataaars.com) by Pablo Stanley
- Avatar art: [Vecteezy.com](https://www.vecteezy.com) ("Set of diverse people avatars, colorful cartoon portraits"), credited in Edit Avatar
- Pet art: [Freepik.com](https://www.freepik.com), credited under the pet preview
- Apple frameworks: SwiftUI, Charts, PDFKit, PhotosUI, QuickLook, UserNotifications

## Team

| Member | Area |
|---|---|
| Maira Zaman | Authentication, profile, avatar, shop |
| Dana Alkhalaf | Channels, materials, AI features, integration |
| Fatima Hajeeh | Progress, study plan, leaderboard, notifications |
| Noor Adnan | Quizzes, multiplayer, rewards |
| Malak Ali | Chat and group messaging |
| Amnah Zuhair | Admin dashboard, moderation, analytics |

Built for the iOS development course at Bahrain Polytechnic, December 2026.
