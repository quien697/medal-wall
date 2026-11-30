## 0. Design

- [x] 0.1 Draft the screens on the canvas's Mockup - iOS page (v4.9.0): Settings with the
      Account section, the confirmation, the deleting screen and the failure sheet, in light
      and dark
- [x] 0.2 The user approves the mockups; nothing below starts before this
- [x] 0.3 Fold the mockups' wording and states into the specs and design

## 1. Cloud Function

- [x] 1.1 Scaffold `functions/`: TypeScript on Node 24 with `firebase-functions` (v2) and
      `firebase-admin`; `npm test` builds, then runs `node --test` inside `firebase
      emulators:exec --only auth,firestore,storage --project demo-medal-wall`; `npm run
      deploy` runs `firebase deploy --only functions`. In `firebase.json`, add the `functions`
      source with a build predeploy and the Auth emulator; keep `functions/lib/` and
      `functions/node_modules/` out of git
- [x] 1.2 Write the tests, calling the `deleteAccount` handler directly with a fake `auth`
      against the emulators: no `auth` → `unauthenticated` and nothing deleted; a valid call
      deletes `users/{uid}`, its medals, every file under `users/{uid}/` (avatar and nested
      medal photos) and the Auth user; another user's document and files stay, including a
      uid that starts with the caller's; a race whose `createdBy` is the uid stays; a call
      after the data is gone succeeds, and so does one after the Auth user is gone. Watch them
      fail
- [x] 1.3 Implement `deleteAccount` (`onCall`, region `asia-east1`): recursive delete of
      `users/{uid}`, `deleteFiles` with prefix `users/{uid}/`, then `deleteUser`, with
      `auth/user-not-found` counted as done; make the tests pass
- [x] 1.4 Run the functions suite and the rules suite (`cd rules-tests && npm test`)
- [x] 1.5 Test that a call writes `deletedAccounts/{uid}` and none for another user; in
      `rules-tests/`, that once the mark exists its owner can't create their profile, a medal or
      a file, that another account's mark changes nothing, and that clients can't read, write
      or remove a mark. Watch them fail, then write the mark first in `deleteAccount` and check
      it on create in `firestore.rules` and `storage.rules`

## 2. Auth service

- [x] 2.1 Move the Apple sheet, nonce and SHA-256 out of `LoginViewModel` into
      `FirebaseAuthService.requestAppleCredential(presenting:)`, which requests the name and
      email scopes, returns the identity token, raw nonce and full name, and throws
      `CancellationError` when the sheet is closed; `LoginViewModel` calls it. No behaviour
      change: the existing `LoginViewModelTests` stay green, and Apple sign-in is checked by hand
- [x] 2.2 Make `validateSession()` return whether anyone is still signed in, in
      `FirebaseAuthService` and `StubAuthService`

## 3. Calling the function

- [x] 3.1 Add the `AccountDeletionService` protocol (`deleteAccount() async throws`),
      `FirebaseAccountDeletionService` calling the `deleteAccount` callable in `asia-east1`
      through `FirebaseFunctions`, and a scriptable, recorded `StubAccountDeletionService`

## 4. Errors

- [x] 4.1 Test, then add `AppError.accountDeleteFailed` with the title, message and guidance
      in design.md

## 5. UserManager

- [x] 5.1 Test `deleteAccount()`: offline throws `noInternetConnection` and calls nothing; it
      sets `isDeletingAccount` while the function runs, then signs out, keeping
      `isDeletingAccount` until the sign-out arrives; a failed call throws
      `accountDeleteFailed`, clears `isDeletingAccount` and leaves the user signed in; a failed
      call after which the session check finds the account gone signs out and throws nothing.
      Then implement it
- [x] 5.2 Test that a connection change or a return to the app while the account is being
      deleted creates no profile, and that a first sign-in to an account that no longer exists
      creates none. Then skip profile reloads while `isDeletingAccount`, and check the session
      before creating a missing profile

## 6. Settings and deleting UI

- [x] 6.1 Test `DeletePrompt.account`'s title and two-paragraph message, and
      `SettingsViewModel`: it runs `UserManager`'s deletion, and an error thrown by it shows
      (offline `noInternetConnection`, a failed deletion `accountDeleteFailed`). Then implement
      them
- [x] 6.2 Add `AccountSection` (header "Account", Delete account in `Color.Status.error`) to
      `SettingsView` after Preferences, with the confirmation alert and the error bridge;
      previews
- [x] 6.3 Add `DeletingAccountOverlay` and draw it over `ContentView`'s content, tabs
      included, while `isDeletingAccount`, blocking touches and VoiceOver beneath; previews
- [x] 6.4 Add every new app file the tests compile to the test target's
      `membershipExceptions` list in `project.pbxproj`

## 7. Localization

- [x] 7.1 Add zh-TW for every new string (帳號, 刪除帳號, the confirmation, the deleting screen
      and the error) to `Localizable.xcstrings`, and a "…zh-TW strings ship translated" test
      in `StringCatalogTests`

## 8. Verify and release prep

- [x] 8.1 Build, then run the full app test suite, the functions suite and the rules suite
- [ ] 8.2 With the user's go-ahead, deploy the rules (`cd rules-tests && npm run deploy`), then
      the function (`cd functions && npm run deploy`)
- [x] 8.3 By hand, delete a test account signed in each way (Apple, Google, email link) and one
      with several methods linked, and check that Firestore, Storage and Firebase Auth are empty
      for it, that races it created still show, and that signing in again creates an empty
      account. Also check cancelling the alert, and offline
- [x] 8.4 Run `design-system-sync` (the change adds UI built from existing tokens)
- [ ] 8.5 Ask the user before archiving; update the `settings` spec's Purpose to include the
      Account section when archiving
