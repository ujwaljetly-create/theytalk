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

You must select the same project used by `flutterfire configure`. The rules support private agent libraries, friend codes, mutual friend requests, and accepted read-only group invitations. Discussion data remains denied until the AI engine is introduced.

## Run

```bash
flutter pub get
flutter run
```

Release 2 uses Firestore listeners for its in-app request and invitation inbox. No Cloud Functions or additional Flutter packages are required. Push notifications and actual AI discussions are planned for later.

## Existing local project and first pull

**Important:** Your GitHub repository initially contained no files while your local Flutter project already existed. Before pulling, save your local untracked or modified files in a local commit so they are not overwritten. If your local repo has independent commits, you'll need a one-time history merge:

```bash
git add .
git commit -m "chore: save local Flutter setup"
git pull origin main --allow-unrelated-histories
```

Resolve any conflicts, particularly `lib/main.dart`, then run `flutterfire configure` again. For subsequent releases `git pull --ff-only origin main` works once histories are aligned.

Do not commit API keys, Firebase Admin credentials or environment secrets.

## Release 2 — Test the social flow

Use two separate accounts (two devices, or normal and incognito browser sessions).

1. Each opens Friends and selects Enable friend code. Copy one account's code.
2. In the other account, Add friend, paste the code, Find, then Send request.
3. The recipient opens the bell or Friends, accepts; both see a friend.
4. The group owner creates a group from two agents, opens its details, then invites the friend.
5. The friend's notification bell shows the invitation. Accept it and open Groups > Invited groups.
6. Verify the viewer cannot edit the group or access the creator's private agents.
7. Revoke access as the owner, or leave as the viewer, and confirm the shared group disappears.

Friend codes are exact-match and expose only the chosen display name. The inbox shows live Firestore friend and group invitation records rather than device-level push notifications. Existing groups are compatible; newly created groups include snapshot agent names. Removing a friendship does not revoke already accepted group invitations; revoke them explicitly from group details.

### Optional Firestore emulator authorization tests

With Java, Node and Firebase CLI installed, run from project root:

    npm install --prefix tests
    firebase emulators:exec --only firestore --project demo-theytalk "npm --prefix tests test"

The tests use a demo project and do not touch your live Firebase database.

## Neon studio UI release

After pulling main, deploy the updated Firestore rules and run the app.

    firebase deploy --only firestore:rules --project theytalk-d492a
    flutter pub get
    flutter run

Hero art and four fictional agent portrait presets are embedded as compressed images in Dart, so no new pubspec assets or dependency changes are needed. Friends and user profiles use initials, not fictional photos.

Home, My Agents, Create Scene, Groups, Library, Friends, Notifications and Profile share the new dark cyan/purple theme. Use the profile icon or Invite Friends shortcut to reach Friends. Open an owned group to manage invitations or create a scene with that cast.

Scene drafts are private Firestore documents in sceneDrafts. Select 2–8 agents, a title/topic, 1–60 minutes and a discussion mode. Save, edit, reopen and delete drafts from Library. Choosing an existing group shows its real invitation status; invitations still require acceptance. Drafts are not shared discussions and do not generate messages, start timers, send push notifications or produce summaries. The room tabs show the actual saved scene, draft timeline and honest empty transcript/summary states while the engine is pending.
