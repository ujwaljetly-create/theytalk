# TheyTalk

Social AI conversation platform built with Flutter and Firebase.

## Setup

1. Generate Flutter platform scaffolding if not already present: `flutter create --org com.theytalk --project-name theytalk .`
2. Install dependencies using the commands in `SETUP.md`.
3. Run `flutterfire configure` in your local project to generate `lib/firebase_options.dart`.
4. Deploy Firestore rules via `firebase deploy --only firestore:rules`.
5. Start the app with `flutter run`.

Never commit server secrets or Firebase service account keys.
