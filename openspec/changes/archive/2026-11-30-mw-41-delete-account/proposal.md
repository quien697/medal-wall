## Why

2.0.0 is the first version with accounts: people sign in with Apple, Google or an email link,
and their medals and photos live in Firestore and Storage. App Store Review Guideline 5.1.1(v)
requires an app that creates accounts to let people delete them from inside the app, and
Settings only offers Sign out (Jira MW-41). The 2.0.0 release waits for this.

## What Changes

- Settings gains an **Account** section with one row, **Delete account**, in red. Tapping it
  asks "Delete account?", saying what is deleted, that races the user added stay, and that it
  can't be undone.
- Delete then calls a new callable Cloud Function, `deleteAccount`, which deletes the user
  document with its medals, every file in the user's Storage folder, and then the Firebase
  account. While it runs, "Deleting your account…" covers the app; when it finishes, the app
  signs out and the login screen appears.
- The function accepts only a signed-in caller and deletes only that caller's account.
- A failure leaves the user signed in with an error; deleting again finishes what is left.
  With no connection, nothing is deleted and the usual no-internet error shows.
- Races, editions and their photos stay; their `createdBy` keeps the deleted account's uid.
- New strings ship with zh-TW.

## Capabilities

### New Capabilities

- `account-deletion`: deleting a signed-in user's account from Settings: the confirmation,
  what the server deletes and what stays, and failure and retry.

### Modified Capabilities

- `settings`: Settings holds an Account section as well as Preferences.

## Impact

- **Cloud Functions:** a new `functions/` folder (TypeScript, Node 24, `firebase-functions`
  v2) holds the callable `deleteAccount`, in `asia-east1` beside the Firestore database, with
  tests against the Auth, Firestore and Storage emulators. `firebase.json` gains the functions
  source and the Auth emulator. The function must be deployed before 2.0.0 ships.
- **Security rules:** the function first marks the account in `deletedAccounts/{uid}`, and
  `firestore.rules` and `storage.rules` refuse creating anything under `users/{uid}` once the
  mark exists, so a device still signed in can't add to a deleted account.
- **Auth:** `validateSession()` returns whether anyone is still signed in. The Apple sign-in
  sheet moves from `LoginViewModel` into `FirebaseAuthService`, beside Google's.
- **Calling the function:** a new `AccountDeletionService` protocol, implemented by
  `FirebaseAccountDeletionService` through the FirebaseFunctions SDK, which the app already
  links but has not used.
- **State:** `UserManager` runs the deletion and holds whether it is running.
- **UI:** `SettingsView` gains the Account section and a new `SettingsViewModel`; the app's
  root shows a full-screen "Deleting your account…" screen while the function runs.
- No change to existing documents, and no design-token or package dependency changes.
