# StudyVerse

StudyVerse is an iOS study companion that connects tutors and students through course channels, AI-generated study material, quizzes, and a gamified progress system.

Tutors create channels and share materials. Students join with a code, study, take quizzes, and earn XP and coins. Gemini turns uploaded PDFs into notes, summaries, flashcards, and quizzes.

## Features

### Authentication and Profiles
- Student and tutor registration with validation
- Tutor verification and admin approval
- Login, password reset, profile, settings, and account management
- Role-based access (student, tutor, admin)

### Channels
- Tutors create channels and generate join codes
- Students join with a code
- Channel dashboards for tutors and students
- Member list with remove-member support
- Material upload and assignment to channels

### AI Study Tools (Gemini)
- PDF upload and text extraction
- Generated notes, summaries, flashcards, and quizzes
- Publish AI resources directly to channels

### Quizzes
- Quiz creation, scheduling, and assignment
- Timed quizzes with scoring and results
- Quiz history and analytics
- Multiplayer group quizzes with lobby and invite codes
- Ranking calculations

### Chat
- Real-time direct and group messaging
- Unread counts, attachments, and contact info
- User reporting

### Progress and Gamification
- XP and coins system with reward logic
- Leaderboard
- Progress tracking and study plans
- Local notifications
- Avatar and pet customization, plus an in-app shop

### Admin
- User management, search, and filtering
- Tutor approval workflow
- Support tickets
- Reported content and moderation actions
- Activity tracking and performance analytics with data export
- Permissions management

## Tech Stack

| Layer | Technology |
|---|---|
| UI | SwiftUI |
| Architecture | MVVM |
| Authentication | Firebase Authentication |
| Database | Cloud Firestore |
| AI | Gemini API |

## Project Structure

```
StudyVerse/
├── App/             # StudyVerseApp, RootView, main tab views, AppSession
│   └── Config/      # GeminiConfig, CloudinaryConfig
├── Models/          # Data models by feature: Admin, Channel, Chat, Courses,
│                    # Notifications, Profile, Progress, Quiz, StudyPlan, User
├── ViewModels/      # One folder per feature (Auth, Channel, Chat, Home, Quiz, ...)
├── Views/           # SwiftUI screens by feature; shared pieces in Views/Components
├── Services/        # Firebase, Gemini and other services by feature
│                    # (Account, Admin, AI, Channel, Chat, Quiz, Progress, ...)
├── Theme/           # AppTheme, AppAppearance (accent colours) and the quiz theme
├── Resources/       # Images and data files (logo, mascot, avatar parts)
├── Assets.xcassets  # App icon, mascot, pet art
├── GoogleService-Info.plist   # Firebase config
└── Secrets.plist    # Gemini API key (not in Git; see README.txt)
```
## Team

| Member | Area |
|---|---|
| Maira Zaman | Authentication, profile, avatar, shop |
| Dana Alkhalaf | Channels, materials, AI features |
| Fatima Hajeeh | Progress, study plan, leaderboard, notifications |
| Noor Adnan | Quizzes, multiplayer, rewards |
| Malak Ali | Chat and group messaging |
| Amnah Zuhair | Admin dashboard, moderation, analytics |

## Development Timeline

Four sprints, each submitted on a Saturday: **5, 12, 19, and 26 December 2026**. Sprint 1 covers the work already under way since 19 November. After Sprint 4, 27-29 December is kept for final fixes, with the final submission on **29 December** (two days before the 31 December deadline). Tick items off as they are completed.

### Sprint 1: Foundation and Core Features (19 Nov - Sat 5 Dec)
**Goal:** Data models, Firebase setup, authentication, and the main user flows for accounts, channels, quizzes, chat, and admin.

**Sprint 1 scope (must be done by 5 Dec):** authentication (login, registration, roles), the data models, channel creation with join codes, and the first screens for each member.

**Maira Zaman**
- [ ] Set up Firebase Authentication
- [ ] Create UserModel
- [ ] Create AuthenticationService
- [ ] Build WelcomeView UI
- [ ] Build LoginView
- [ ] Connect LoginView to Firebase Authentication
- [ ] Build Student Registration screen
- [ ] Add registration validation
- [ ] Build Tutor Registration screen
- [ ] Store user role in Firestore
- [ ] Build ForgotPasswordView
- [ ] Configure password reset emails
- [ ] Build Tutor Verification screen
- [ ] Configure document upload
- [ ] Build ProfileView
- [ ] Build SettingsView

**Dana Alkhalaf**
- [ ] Create CourseModel
- [ ] Create ChannelModel
- [ ] Set up Firestore collections for courses and channels
- [ ] Build CreateChannelView UI
- [ ] Create ChannelViewModel
- [ ] Implement channel creation functionality
- [ ] Generate channel join codes
- [ ] Build ChannelDashboardView
- [ ] Build MembersListView
- [ ] Remove member functionality
- [ ] Build JoinChannelView
- [ ] Build StudentChannelDashboardView
- [ ] Build MaterialUploadView
- [ ] Connect Firebase Storage

**Fatima Hajeeh**
- [ ] Create ProgressModel
- [ ] Create XP and Coins data structure
- [ ] Build StudentHomeView UI
- [ ] Build TutorHomeView
- [ ] Build LeaderboardView
- [ ] Build ProgressTrackingView
- [ ] Build StudyPlanView
- [ ] Study plan creation functionality
- [ ] Build NotificationsView

**Noor Adnan**
- [ ] Create QuizModel
- [ ] Create QuestionModel
- [ ] Build QuizDetailsView UI
- [ ] Build QuizQuestionView
- [ ] Implement quiz timer functionality
- [ ] Implement scoring logic
- [ ] Build QuizResultsView
- [ ] Build AssignQuizView
- [ ] Quiz scheduling functionality

**Malak Ali**
- [ ] Create ChatModel
- [ ] Set up Messages collection in Firestore
- [ ] Build ChatsListView UI
- [ ] Build DirectMessageView
- [ ] Implement real-time chat messaging
- [ ] Message unread count functionality
- [ ] Build ContactInfoView
- [ ] Build NewMessageView
- [ ] GroupChatModel

**Amnah Zuhair**
- [ ] Create AdminModel
- [ ] Design Admin Dashboard structure
- [ ] Build AdminHomeView UI
- [ ] Create UserManagementView
- [ ] Add user search functionality
- [ ] Build TutorApprovalView
- [ ] Tutor approval workflow
- [ ] Build SupportTicketsView
- [ ] Ticket status management

**Submission checklist**
- [ ] All sprint tasks ticked off, with unfinished ones moved to the next sprint
- [ ] Working build from the main branch with no crashes in the main flows
- [ ] Everyone's work merged, with no half-finished branches
- [ ] Short sprint report (done, not done, carried over)
- [ ] Screenshots or a short screen recording of the finished screens
- [ ] Firebase checked: Authentication works and Firestore collections match the models
- [ ] README updated and the sprint tagged in Git (for example `sprint-1`)

### Sprint 2: Advanced Features and AI Start (Sun 6 - Sat 12 Dec)
**Goal:** Gamification, group features, analytics, and the start of the AI pipeline.

**Maira Zaman**
- [ ] Build AccountManagementView
- [ ] Build AvatarCustomizationView
- [ ] Save avatar selections to Firestore
- [ ] Build PetCustomizationView
- [ ] Build ShopView

**Dana Alkhalaf**
- [ ] PDF upload functionality
- [ ] PDF text extraction
- [ ] Configure Gemini API
- [ ] Create AIService skeleton
- [ ] Generate notes from uploaded PDFs
- [ ] Generate summaries from PDFs
- [ ] Generate flashcards from PDFs

**Fatima Hajeeh**
- [ ] Local notification service
- [ ] XP calculation logic
- [ ] Connect leaderboard to Firestore

**Noor Adnan**
- [ ] Student quiz history page
- [ ] Quiz analytics calculations
- [ ] Create GroupQuizView
- [ ] Build QuizLobbyView
- [ ] Multiplayer lobby synchronization

**Malak Ali**
- [ ] Build GroupChatView
- [ ] Group chat creation workflow
- [ ] User report functionality
- [ ] Attachments in chat

**Amnah Zuhair**
- [ ] Build UserFilteringView
- [ ] Build ActivityTrackingView
- [ ] Build PerformanceAnalyticsView
- [ ] Export analytics data
- [ ] Build ReportedContentView

**Submission checklist**
- [ ] All sprint tasks ticked off, with unfinished ones moved to the next sprint
- [ ] Working build from the main branch with no crashes in the main flows
- [ ] Everyone's work merged, with no half-finished branches
- [ ] Short sprint report (done, not done, carried over)
- [ ] Screenshots or a short screen recording of the finished screens
- [ ] Firebase checked: Authentication works and Firestore collections match the models
- [ ] README updated and the sprint tagged in Git (for example `sprint-2`)

### Sprint 3: Feature Completion (Sun 13 - Sat 19 Dec)
**Goal:** Finish every remaining feature so Sprint 4 is integration only.

**Maira Zaman**
- [ ] Implement purchasing system
- [ ] Coin deduction logic
- [ ] Build ReportIssueView

**Dana Alkhalaf**
- [ ] Generate quizzes from PDFs
- [ ] Build GeneratedNotesView
- [ ] Build GeneratedSummaryView
- [ ] Build FlashcardsView
- [ ] Build GeneratedQuizView
- [ ] Build AssignMaterialView

**Fatima Hajeeh**
- [ ] Finalize Study Plan functionality
- [ ] Dashboard data integration

**Noor Adnan**
- [ ] Invite code functionality
- [ ] Quiz ranking calculations
- [ ] XP reward system
- [ ] Coin reward system
- [ ] Connect quizzes to channels

**Malak Ali**
- [ ] Finalize group messaging

**Amnah Zuhair**
- [ ] Moderation actions
- [ ] Build AdminSettingsView
- [ ] Permissions management
- [ ] Admin functionality review

**Submission checklist**
- [ ] All sprint tasks ticked off, with unfinished ones moved to the next sprint
- [ ] Working build from the main branch with no crashes in the main flows
- [ ] Everyone's work merged, with no half-finished branches
- [ ] Short sprint report (done, not done, carried over)
- [ ] Screenshots or a short screen recording of the finished screens
- [ ] Firebase checked: Authentication works and Firestore collections match the models
- [ ] README updated and the sprint tagged in Git (for example `sprint-3`)

### Sprint 4: Integration (Sun 20 - Sat 26 Dec)
**Goal:** Everything works together.

**Dana Alkhalaf**
- [ ] Publish AI resources to channels

**Team**
- [ ] Integrate Authentication + Profile modules
- [ ] Integrate Quiz + Channel modules
- [ ] Integrate AI + Quiz generation flow
- [ ] Integrate Notifications + Study Plan
- [ ] Integrate XP + Leaderboard systems
- [ ] Complete unfinished functionality
- [ ] Fix major integration issues
- [ ] Verify Firebase collections
- [ ] Verify role permissions

**Submission checklist**
- [ ] All sprint tasks ticked off, with unfinished ones moved to the next sprint
- [ ] Working build from the main branch with no crashes in the main flows
- [ ] Everyone's work merged, with no half-finished branches
- [ ] Short sprint report (done, not done, carried over)
- [ ] Screenshots or a short screen recording of the finished screens
- [ ] Firebase checked: Authentication works and Firestore collections match the models
- [ ] README updated and the sprint tagged in Git (for example `sprint-4`)

### Final Fixes and Submission (Sun 27 - Tue 29 Dec)
**Goal:** Polish, document, and submit on 29 December.

**Team**
- [ ] Final documentation
- [ ] Final demo preparation
- [ ] Final build generation
- [ ] Submission preparation
- [ ] Tag the final build in Git (`final`) and submit on 29 Dec

## License

Add your license here.
