## Context

Accounts are Firebase Auth users signed in with Apple, Google or an email link. The project
keeps Firebase's "Link accounts that use the same email" setting, so one email address is one
account, which may carry several sign-in methods. What a user owns:

- `users/{uid}` — the profile document.
- `users/{uid}/medals/{medalId}` — medal documents; each medal's event photos are an embedded
  array, not a subcollection.
- Storage `users/{uid}/avatar/…` and `users/{uid}/medals/{medalId}/…` (faces and event photos).

Races and editions are shared: each records its creator's uid in `createdBy`, and only that
user may change them. A medal holds no reference to a race.

Settings has no view model. The Apple sign-in sheet lives in `LoginViewModel`; the Google sheet
lives in `FirebaseAuthService.requestGoogleTokens`. Security rules give clients no delete on
`users/{uid}`, though a signed-in user may already delete each of their own medals and photos.
The project has no Cloud Functions yet, though the app already links the FirebaseFunctions SDK.
The Firestore database is in `asia-east1` and the project is on the Blaze plan.

When an account is deleted, Apple recommends that the app revoke its Sign in with Apple tokens,
and Google highly recommends disconnecting Google sign-in. Neither App Store Guideline 5.1.1(v)
nor Google requires it; Google requires deleting the data the app obtained from it.

## Goals / Non-Goals

**Goals:**
- A signed-in user can delete their account from Settings with any sign-in method, which
  satisfies App Store Guideline 5.1.1(v).
- Nothing is deleted until the user confirms in the alert.
- One deletion, on the server, that the planned web and Android clients call too.
- A deletion that stops partway can be finished by deleting again.

**Non-Goals:**
- A grace period or restore; deletion is immediate.
- Asking the user to sign in again before deleting.
- Revoking the app's Apple sign-in or disconnecting Google sign-in. A later change (MW-44) does
  both together, so an account with several sign-in methods is treated the same for each; the
  deletion already removes the data each provider gave the app.
- Deleting or reassigning the user's races and editions; the admin web handles those.
- Linking or unlinking sign-in methods in Settings, or a "Signed in as" row.
- Clearing the device's image cache or Firestore cache beyond what deleting the documents does.

## Decisions

### A callable Cloud Function deletes the data and the account
`functions/` (TypeScript, Node 24, `firebase-functions` v2, `firebase-admin`) exports
`deleteAccount`, an `onCall` function in `asia-east1`, the Firestore database's region. It
takes no input: the uid comes from `request.auth`, so a caller can only delete their own
account. It:

1. refuses a call without `request.auth` (`unauthenticated`);
2. marks the account deleted, writing `deletedAccounts/{uid}` with a server `deletedAt`;
3. deletes `users/{uid}` and everything under it with `Firestore.recursiveDelete`, which
   covers `medals` and any later subcollection;
4. deletes every file under Storage `users/{uid}/` with `bucket.deleteFiles({ prefix })`; the
   prefix ends in `/`, so another uid that starts with this one is untouched;
5. deletes the Firebase account with `Auth.deleteUser(uid)`, counting `auth/user-not-found`
   as done.

The data goes before the account, so a failure leaves the account and the user can try again,
and every step succeeds when there is nothing left to delete. Any other failure throws
`internal`. The function uses the Admin SDK, which security rules do not govern, so clients
still cannot delete a user document.

The mark comes first because another device still signed in to the account keeps a valid
sign-in token for up to an hour, and the rules would accept what it adds meanwhile, after the
function had deleted that part or while it was listing it. `firestore.rules` and
`storage.rules` refuse creating a profile, medal or file under `users/{uid}` once the mark
exists. Only creating checks it: whatever exists by then is deleted after the mark, and a
deleted document or file can only come back by being created, so edits pay no extra read.
Clients cannot read, write or remove a mark. A mark holds no personal data and stays, as the
uid in a race's `createdBy` does; Firebase never reuses a uid, so it cannot block a new
account.

`functions/` has its own `npm test`, which runs the handler directly, with a fake `auth`,
against the Auth, Firestore and Storage emulators (`firebase emulators:exec`, project
`demo-medal-wall`, as in `rules-tests/`), and `npm run deploy`.

### The Apple sheet moves into `FirebaseAuthService`
`FirebaseAuthService.requestAppleCredential(presenting:)` presents Apple's sheet with a fresh
nonce and the name and email scopes, and returns the identity token, raw nonce and full name,
throwing `CancellationError` when the sheet is closed, exactly as
`requestGoogleTokens(presenting:)` does. `LoginViewModel` calls it, so each provider's sheet,
with its nonce and SHA-256 code, lives in the auth service.

### `UserManager` runs the deletion
`deleteAccount() async throws`:

1. checks the connection (`NetworkMonitor.isConnected()`) and throws
   `AppError.noInternetConnection` when offline;
2. sets `isDeletingAccount`, so the deleting screen covers the app from here on;
3. calls `AccountDeletionService.deleteAccount()`;
4. signs out on this device, so the auth state reports nil and the login screen appears.
   `isDeletingAccount` stays true until that sign-out reaches `UserManager`, so the login
   screen takes over from the deleting screen with no glimpse of Settings between them.

A failure at 3 clears `isDeletingAccount`, leaves the user signed in and throws
`AppError.accountDeleteFailed`. After a failed call it first checks the session
(`AuthService.validateSession()`, which returns whether anyone is still signed in): if the
function deleted the account but its reply was lost, the check signs out and nothing is
thrown.

The app doesn't try to bring the deleted profile back either, though the rules would refuse
it: `loadProfile()` creates `users/{uid}` when it finds none. While `isDeletingAccount` is set, `UserManager` does not reload the profile, so
a connection change or a return to the app mid-deletion can't find the document gone and
create it again. On any device, a missing profile is created only once the session check finds
the account still exists, so a device still signed in to a deleted account signs out instead.

`SettingsViewModel.deleteAccount(userManager:)` calls it and holds what it throws in `error`,
so every error shows over Settings, since the deletion always starts there and the user is
back there when it fails.

`AccountDeletionService` is a protocol with one method, `deleteAccount() async throws`.
`FirebaseAccountDeletionService`, a stateless `final class`, calls
`Functions.functions(region: "asia-east1").httpsCallable("deleteAccount")`.
`StubAccountDeletionService` scripts its result for the `UserManager` tests. `UserManager`
takes it in `init`, resolved with `??` like its other dependencies.

### What the user sees
The canvas's Mockup - iOS page (v4.9.0) draws these screens in light and dark. They follow
the tokens, so nothing new goes in `deviations.md`.

- **Settings:** an **Account** section after Preferences, headed like Preferences
  (`.sectionTitleStyle()`), with one row: **Delete account**, a button whose label uses
  `Font.TypeScale.Field.label` in `Color.Status.error`.
- **Confirmation:** the shared `Alert.deleteConfirmation`, built from a new
  `DeletePrompt.account` case, so the wording lives with the other delete prompts: titled
  "Delete account?", with Cancel and a destructive Delete. Its message is "Your medals, photos
  and profile will be permanently deleted. Races you added stay for other runners." then "This
  can't be undone.", as separate paragraphs, the same for every sign-in method.
- **Deleting:** while `isDeletingAccount` is true, `ContentView` draws
  `DeletingAccountOverlay` over everything, tabs included, blocking touches and VoiceOver
  beneath it: the launch screen's progress bar, "Deleting your account…" and "Keep Medal Wall
  open until this finishes."
- **Errors:** over Settings, through the usual `ErrorWrapper` + `ErrorView` bridge.
- **Done:** signing out after the function returns brings up the login screen.

`AccountSection` and `DeletingAccountOverlay` are their own files, one view per file.

### New error
`accountDeleteFailed`, titled "Account Delete Failed": "We couldn't finish deleting your
account. Some of your data may already be deleted." Guidance: "Please tap Delete account to
finish." It covers a failed function call.

## Risks / Trade-offs

- [The function deletes the account but its reply is lost] → the session check after the
  failed call finds the account gone and signs out; no error shows.
- [Someone with the unlocked phone confirms the alert] → the account is deleted. They could
  already delete every medal one by one; the alert guards against accidents.
- [Apple and Google sign-in are not revoked] → Medal Wall stays listed under the person's Apple
  ID and Google account until they remove it there, and signing up again with Apple gets no
  name from Apple, which shares it only on the first sign-in. MW-44 revokes both.
- [Every new profile, medal and file costs one more document read, for the mark check] → a
  few reads per user on a busy day; edits and reads don't check it.
- [The first call after a quiet spell starts the function cold] → it takes a few seconds; the
  Deleting overlay covers the wait.
- [Races keep a deleted uid as `createdBy`] → nobody can edit or delete them until the admin web
  exists; they still show to everyone.
- [The app ships before the function is deployed] → every call fails with
  `accountDeleteFailed`; the Migration Plan deploys the function first.

## Migration Plan

- Deploy the function before 2.0.0 is released (`cd functions && npm run deploy`). The first
  deploy turns on the Google Cloud services Cloud Functions needs and asks for a cleanup policy
  for its build images. The current app never calls the function, so deploying early is safe.
- Deploy the rules (`cd rules-tests && npm run deploy`) before the function. Until the function
  writes a mark, the rules' check finds none and changes nothing, so this order is safe.
- No data migration: 1.1.0 had no accounts.
