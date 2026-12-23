# TheyTalk local development

The repository contains the app's hand-written Flutter source. Keep Flutter's generated platform folders from your local Step 10 setup, or create them with:

```bash
flutter create --org com.theytalk --project-name theytalk .
```

## Required packages

```bash
flutter pub add firebase_core firebase_auth cloud_firestore
```

## Firebase configuration

```bash
flutterfire configure
firebase login
firebase use --add
firebase deploy --only firestore:rules
```

You must select the same project used by `flutterfire configure`. The rules allow signed-in users to manage only their own agents and groups. They intentionally deny access to unfinished invitations, discussions and notifications.

## Run

```bash
flutter pub get
flutter run
```

No Cloud Functions have been added in this milestone, so there is no functions deployment command yet.

## Existing local project and first pull

**Important:** Your GitHub repository initially contained no files while your local Flutter project already existed. Before pulling, save your local untracked or modified files in a local commit so they are not overwritten. If your local repo has independent commits, you'll need a one-time history merge:

```bash
git add .
git commit -m "chore: save local Flutter setup"
git pull origin main --allow-unrelated-histories
```

Resolve any conflicts, particularly `lib/main.dart`, then run `flutterfire configure` again. For subsequent releases `git pull --ff-only origin main` works once histories are aligned.

Do not commit API keys, Firebase Admin credentials or environment secrets.
