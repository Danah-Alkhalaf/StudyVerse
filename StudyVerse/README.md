#  StudyVerse - README
===================

APP NAME
--------
StudyVerse


GITHUB REPOSITORY (public)
--------------------------
https://github.com/Danah-Alkhalaf/StudyVerse


GROUP MEMBERS (S6_G1)
---------------------
Dana Alkhalaf      202401712
Maira Zaman        202401810
Fatima Hajeeh      202303935
Noor Adnan         202402187
Malak Ali          202402030
Amnah Zuhair       202301071


LIBRARIES, PACKAGES AND EXTERNAL CODE
-------------------------------------
Swift packages (Swift Package Manager)
  - Firebase iOS SDK 13.x (https://github.com/firebase/firebase-ios-sdk)
      FirebaseAuth       - sign up, log in, password reset
      FirebaseFirestore  - database for all app data

External services (called over HTTPS, no SDK)
  - Google Gemini API (Generative Language API) - notes, summaries, flashcards,
    quizzes and the pet companion chat
  - Cloudinary (unsigned upload preset) - photos and files sent in chats

Apple frameworks
  - SwiftUI, Observation, Combine, PDFKit (PDF text), Charts, PhotosUI,
    QuickLook, SafariServices, UserNotifications, CryptoKit

External code and art
  - Avatar parts converted from the DiceBear "avataaars" 9.4.2 templates
    (MIT License, Copyright (c) 2024 Florian Koerner, https://www.dicebear.com),
    based on "Avataaars" by Pablo Stanley (https://avataaars.com)
  - Avatar art: Vecteezy.com, "Set of diverse people avatars, colorful cartoon
    portraits" (free license with attribution; credited in Edit Avatar)
  - Pet art: Freepik.com (credited under the pet preview)


SETUP STEPS
-----------
Requirements: a Mac with Xcode 27 and an iOS 26 (or newer) simulator,
and an internet connection.

1. Unzip "S6-G1 - StudyVerse.zip" (or clone the GitHub repository).
2. Open StudyVerse.xcodeproj in Xcode.
3. Wait for Xcode to download the Firebase package (File > Packages >
   Resolve Package Versions if it doesn't start by itself).
4. Gemini API key: the submitted zip already contains StudyVerse/Secrets.plist.
   If you cloned from GitHub instead, create StudyVerse/Secrets.plist with one
   String entry:  GEMINI_API_KEY = <your key from https://aistudio.google.com>
   (Secrets.plist is not in GitHub on purpose.)
5. Backend: no setup is needed. The app uses our existing Firebase project
   (StudyVerse/GoogleService-Info.plist is included) with Email/Password sign-in
   and Cloud Firestore already enabled, and its security rules set in the Firebase
   console. Cloudinary is already configured in App/Config/CloudinaryConfig.swift.
6. Choose the iPhone 18 Pro simulator at the top of Xcode and press Run (Cmd+R).
   If Xcode asks about signing, open the StudyVerse target > Signing &
   Capabilities and pick your own team.


SIMULATORS USED FOR TESTING
---------------------------
iPhone 18 Pro (iOS 27.3)


TEST ACCOUNTS
-------------
Log in with the email (or the username) and the password.

Admin
  Ahmed Mohammed      username: sv_admin
                      email:    ahmed.mohammed@NIT.com
                      password: Admin@Study26

Tutors
  Dr. Khalid Mansoor  username: dr_khalid      (verified and approved)
                      email:    khalid.mansoor@NIT.com
                      password: Khalid@Study26

  Noura Saleh         username: noura_saleh    (verification pending, to show
                      email:    noura.saleh@NIT.com    the approval flow)
                      password: Noura@Study26

Students
  Sara Ahmed          username: sara_ahmed
                      email:    sara.ahmed@NIT.com
                      password: Sara@Study26

  Yusuf Ali           username: yusuf_ali
                      email:    yusuf.ali@NIT.com
                      password: Yusuf@Study26

  Layla Hassan        username: layla_h
                      email:    layla.hassan@NIT.com
                      password: Layla@Study26

  Omar Khalil         username: omar_khalil
                      email:    omar.khalil@NIT.com
                      password: Omar@Study26

  Mariam Yousif       username: mariam_y
                      email:    mariam.yousif@NIT.com
                      password: Mariam@Study26

  Hamad Jaber         username: hamad_jaber
                      email:    hamad.jaber@NIT.com
                      password: Hamad@Study26
