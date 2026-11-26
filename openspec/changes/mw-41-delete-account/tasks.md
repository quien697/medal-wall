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

## 2. Auth service

- [x] 2.1 Move the Apple sheet, nonce and SHA-256 out of `LoginViewModel` into
      `FirebaseAuthService.requestAppleCredential(presenting:)`, returning the identity token,
      raw nonce, full name and authorization code, and throwing `CancellationError` when the
      sheet is closed; `LoginViewModel` calls it with the name and email scopes. No behaviour
      change: the existing `LoginViewModelTests` stay green, and Apple sign-in is checked by hand
- [x] 2.2 Add `AuthService.hasAppleSignIn()` (the account's sign-in methods include
      `apple.com`) and `revokeAppleToken(authorizationCode:)`, and make `validateSession()`
      return whether anyone is still signed in; implement them in `FirebaseAuthService` and
      make them scriptable and recorded in `StubAuthService`

## 3. Calling the function

- [x] 3.1 Add the `AccountDeletionService` protocol (`deleteAccount() async throws`),
      `FirebaseAccountDeletionService` calling the `deleteAccount` callable in `asia-east1`
      through `FirebaseFunctions`, and a scriptable, recorded `StubAccountDeletionService`

## 4. Errors

- [x] 4.1 Test, then add `AppError.accountDeleteFailed` with the title, message and guidance
      in design.md

## 5. UserManager

- [x] 5.1 Test `deleteAccount(appleAuthorizationCode:)`: offline throws `noInternetConnection`
      and calls nothing; with a code it revokes the Apple token first, without one it skips
      revoking; it sets `isDeletingAccount` before revoking and while the function runs, then
      signs out, keeping `isDeletingAccount` until the sign-out arrives; a failed
      revoke throws `accountDeleteFailed` and the function is not called; a failed call throws
      `accountDeleteFailed`, clears `isDeletingAccount` and leaves the user signed in; a failed
      call after which the session check finds the account gone signs out and throws nothing.
      Then implement it

## 6. Settings and deleting UI

- [x] 6.1 Test `SettingsViewModel`: the confirmation message with and without the Apple line;
      offline shows `noInternetConnection` and opens no sheet; an account with Apple sign-in
      gets Apple's sheet and its code is passed to `UserManager`, closing the sheet does
      nothing, and a failing sheet shows `accountDeleteFailed`; an account without Apple
      sign-in gets no sheet; an error thrown by `UserManager` shows. Then implement it, with
      Apple's sheet presented through `FirebaseAuthService` and no scopes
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
- [ ] 8.2 Ask the user to check the Firebase console's Apple provider settings (Services ID,
      Team ID, Key ID, private key)
- [ ] 8.3 With the user's go-ahead, deploy the function (`cd functions && npm run deploy`)
- [ ] 8.4 By hand, delete a test account signed in each way (Apple, Google, email link) and
      check that Firestore, Storage and Firebase Auth are empty for it, that races it created
      still show, and that signing in again creates an empty account. For Apple, also check
      that the Apple ID no longer lists MedalWall, including on a session signed in long ago
      (see design.md's Open Questions). Also check an account with Apple and Google signed in
      with Google, cancelling the alert, closing Apple's sheet, and offline
- [x] 8.5 Run `design-system-sync` (the change adds UI built from existing tokens)
- [ ] 8.6 Ask the user before archiving; update the `settings` spec's Purpose to include the
      Account section when archiving
