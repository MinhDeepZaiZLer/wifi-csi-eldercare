# eldercare_csi

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Firebase Cloud Messaging (Android)

Push delivery requires a Firebase project and backend FCM credentials:

1. Register an Android app in Firebase with application ID
   `com.example.eldercare_csi`.
2. Download its `google-services.json` into `android/app/`. Do not commit this
   project-specific configuration.
3. Enable Firebase Cloud Messaging and configure the Notification Service's
   FCM endpoint and bearer token as described in
   `../../backend/HANDOVER.md`.
4. Run `flutter pub get` and start the app. Accept the notification permission
   prompt and sign in; the app registers and refreshes its FCM token with the
   backend automatically.

Push notifications received while the app is in the foreground appear as an
in-app banner. Notifications received in the background are displayed by
Android, and tapping either opens the notification inbox. Signing out marks
the current FCM token inactive on the backend.

Fall and SOS alerts use `assets/fall_notification.mp3` while the app is in the
foreground and an Android notification channel with the same sound while in
the background. Android keeps notification channel settings after creation;
to hear a changed channel sound during development, uninstall and reinstall
the app or create a new channel ID. Medication notifications keep the default
sound.
