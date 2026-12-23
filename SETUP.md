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


## Release 3 — Live AI discussions (Firebase Functions)

The server is implemented in Node.js 22 Firebase Functions gen 2 rather than requiring a separate Python hosting service. It uses OpenAI Responses API via Secret Manager. The default model is gpt-6-luna and can be changed via the Firebase parameter THEYTALK_OPENAI_MODEL (use a Responses model that supports reasoning effort none). Never paste an API key into Flutter code or Git.

### First-time deployment (from project root)

1. Ensure the Firebase project is on Blaze (pay-as-you-go), Firebase CLI is current, and Node.js 22 is installed.
2. Pull the release, then install the Flutter Functions SDK and backend dependencies:

    flutter pub add cloud_functions
    npm install --prefix functions

3. Set the OpenAI API key in Firebase Secret Manager. Paste the actual key only into the CLI's private prompt:

    firebase functions:secrets:set OPENAI_API_KEY --project theytalk-d492a

4. Deploy the functions and updated rules:

    firebase deploy --only functions,firestore:rules --project theytalk-d492a

If the CLI prompts for THEYTALK_OPENAI_MODEL, accept gpt-6-luna unless your API account requires a compatible alternate model. The callable functions and Flutter use us-central1; the Firestore worker uses the CLI's event-source location selection. Do not change the callable region without also changing the Flutter callable region. The first deployment may require enabling Google Cloud APIs, accepting IAM setup prompts, and waiting for initial Eventarc propagation.

5. Run Flutter on an updated app build:

    flutter pub get
    flutter run

If the existing locally generated firebase.json contains FlutterFire metadata, preserve that metadata as well as the functions and firestore sections from this repository. Do not run firebase init and overwrite custom files.

### Test the discussion

- Verify your email (Profile > Refresh status; reopen the app if needed).
- Create two agents with distinct roles. Create a scene, select the agents, enter a topic and set duration to 1 minute using Custom.
- Optionally select an owned group and invite a friend who accepts before starting.
- Save the draft and choose Start discussion. The room should show STARTING, then LIVE, and actual independently generated AI responses in order.
- Return to Home or Library, even close your app; the Firestore worker continues on the server. Open the session again to watch.
- Choose End discussion to stop; a model request already in flight may finish processing but its result cannot be committed after the stop.
- An accepted friend can use the in-app bell or Groups > Invited groups > Group discussions to watch or read later. They cannot start or stop your sessions.
- After the session ends, tap Summary > Summarise conversation. Both host and accepted viewers can view the shared result and copy it.

The first beta has one active session per creator, 5 starts per account/UTC day, 20 starts and 600 reserved turns per project/UTC day, 2–8 characters, a 1–60 minute duration, up to 60 turns per discussion, and short messages. Pacing adapts to duration; the service stops at the deadline or cap, and provider failures end the session with a safe error. A failed or stopped session remains in history. The global cap is a development safeguard, not a hard monetary spending limit. Review Firebase billing and OpenAI usage/budgets. An OpenAI API account and available API credits/model access are required separately from ChatGPT. The engine is text-only with round-robin speaker selection; discussion styles guide prompts. It supplies the last 16 turns each time. No device push, pause/resume or token-by-token stream yet; completed messages stream individually via Firestore. The notification inbox stores a notice when a group session is queued (up to 100 accepted viewers).

### Local tests

    npm --prefix functions test
    npm install --prefix tests
    firebase emulators:exec --only firestore --project demo-theytalk "npm --prefix tests test"

The engine tests mock the provider (no billable requests), and security tests use the demo Firestore emulator. To inspect deployed function errors:

    firebase functions:log --only runDiscussionTurn --project theytalk-d492a

