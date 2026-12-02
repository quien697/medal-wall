## Why

Deleting an account removes the user's data and their Firebase account, but Medal Wall stays
listed under their Apple Account's Sign in with Apple apps and their Google Account's linked
apps. Apple recommends revoking the app's tokens when an account is deleted, and Google
recommends disconnecting (Jira MW-44). Doing it here saves the user finding those settings
themselves.

## What Changes

- The "Delete account?" confirmation gains one paragraph, the same for every account: "If you
  sign in with Apple or Google, it may ask you to confirm it's you, to disconnect Medal Wall.
  You can close it; your account is still deleted." It still shows at once.
- After Delete, the deleting screen covers the app and the account's sign-in methods are read
  again from the server, so one linked on another phone is handled too. Then, for each linked
  provider: Apple's sheet and a revoke of the app's Apple tokens; Google's saved sign-in on the
  phone, or its sheet, and a disconnect. Each checks it is the account's own Apple ID or
  Google account. Then the server deletion runs as before.
- Disconnecting is best effort: a closed sheet, a different account or a failed revoke never
  stops the deletion.
- When the login screen appears, an alert names each provider still connected and where the
  user removes Medal Wall: Settings › your name › Sign in with Apple, or myaccount.google.com
  › Linked apps › Medal Wall.
- The connection is checked before any sheet, and again before the server deletion. A failed
  server deletion behaves as before; the disconnects that succeeded stay done, and deleting
  again shows the sheets again.
- New strings ship with zh-TW.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `account-deletion`: the confirmation says Apple or Google may ask the user to confirm it's
  them; Delete reads the sign-in methods and disconnects Apple and Google before the server
  deletion; the login screen tells the user what is still connected; the connection is checked
  before any sheet and again before the server deletion.

## Impact

- **Firebase console (prerequisite):** under Authentication › Sign-in method › Apple, the
  Services ID, Apple Team ID, Key ID and private key must be filled in, or every Apple revoke
  fails and the notice always names Apple. The private key never enters the repo.
- **Auth:** `AuthService` gains the account's sign-in methods (after a reload), an Apple
  disconnect and a Google disconnect, implemented in `FirebaseAuthService` with
  `Auth.revokeToken(withAuthorizationCode:)` and GoogleSignIn's `restorePreviousSignIn`,
  `signIn(withPresenting:hint:)` and `disconnect`.
- **State:** `UserManager.deleteAccount` runs the disconnects and holds what is still
  connected for the login screen.
- **UI:** `DeletePrompt.account`'s message gains the Apple and Google paragraph;
  `SettingsViewModel` hands `UserManager` the window the sheets present over; `LoginView` shows
  the still-connected alert.
- No change to the Cloud Function, security rules, stored data, design tokens or package
  dependencies (GoogleSignIn and FirebaseAuth are already linked).
