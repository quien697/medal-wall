## 0. Design

- [x] 0.1 Draft the screens on the canvas's Mockup - iOS page (v4.9.0): the confirmation for
      every method, Apple only, Google only and email only; Apple's sheet and Google's sign-in
      prompt over the deleting screen; and the login screen's still-connected notice for
      Apple, Google and both, in light and dark
- [x] 0.2 The user approves the mockups; nothing below starts before this
- [x] 0.3 Fold the mockups' wording and states into the specs and design

## 1. Sign-in methods

- [x] 1.1 Test, then add `SignInMethod` (`email`, `apple`, `google`, in that order) with its
      display names, and its mapping in `FirebaseAuthService` from FirebaseAuth's
      `AuthProviderID` `.email`, `.apple` and `.google` (other providers ignored, result in enum
      order)
- [x] 1.2 Add `signInMethods()` to `AuthService`: in `FirebaseAuthService`, reload the current
      user and map `providerData`, falling back to the cached `providerData` when the reload
      fails; in `StubAuthService`, a scripted result

## 2. The confirmation

- [x] 2.1 Test `DeletePrompt.account(methods:)`'s message for email only, Apple only, Google
      only, Apple and Google, and every method: the "You sign in with" line joined in the app's
      language, the right Apple/Google paragraph or none, and "This can't be undone." last.
      Then implement it
- [x] 2.2 Test `SettingsViewModel`: `loadDeletePrompt(userManager:)` sets `deletePrompt` with
      the methods `UserManager` returns, and `deleteAccount(confirmed:userManager:)` passes
      the confirmed prompt's methods on. Then implement it, with `UserManager.signInMethods()`
      passing through to the auth service
- [x] 2.3 In `SettingsView`, load the prompt when Delete account is tapped (ignoring taps while
      it loads) and present the alert from `deletePrompt` with `.alert(item:)`; previews

## 3. Disconnecting

- [x] 3.1 Add `disconnectApple(presenting:)` and `disconnectGoogle(presenting:)` to
      `AuthService`, returning whether the provider was disconnected and never throwing; in
      `StubAuthService`, scripted results and a record of the calls in order
- [x] 3.2 Implement `FirebaseAuthService.disconnectApple(presenting:)`: Apple's sheet with no
      scopes, the linked-Apple-ID check, and `Auth.auth().revokeToken(withAuthorizationCode:)`
- [x] 3.3 Implement `FirebaseAuthService.disconnectGoogle(presenting:)`: the saved sign-in, or
      the sheet with the linked email as the hint; the linked-account check; `disconnect()`;
      signing a different account out of GoogleSignIn again

## 4. UserManager

- [x] 4.1 Test `deleteAccount(disconnecting:presenting:)`: offline throws
      `noInternetConnection` with no disconnect call; `isDeletingAccount` is set before the
      first disconnect; Apple goes before Google, both before the function; only the methods
      passed are disconnected, and none for email only; a provider returning false, or a nil
      window, ends up in `stillConnected` and the deletion still completes; `stillConnected`
      is set only once the sign-out has happened, is empty when everything was disconnected,
      stays empty when the function fails (which still throws `accountDeleteFailed`), and is
      set on a lost reply; a sign-in clears it. Then implement it

## 5. The still-connected notice

- [x] 5.1 Test, then add `StillConnectedNotice` with its title and its Apple, Google and
      both-providers messages, and nil for no providers
- [x] 5.2 Test `LoginViewModel` holding the notice handed over from `UserManager`, then show it
      in `LoginView` with `.onChange(of:initial:)`, resetting `userManager.stillConnected`, and
      `.alert(item:)` with OK; previews

## 6. Project and strings

- [x] 6.1 Add every new app file the tests compile to the test target's `membershipExceptions`
      list in `project.pbxproj`
- [x] 6.2 Add zh-TW for every new string (design.md's table) to `Localizable.xcstrings`, with a
      "…zh-TW strings ship translated" test in `StringCatalogTests`

## 7. Verify

- [x] 7.1 Build, then run the full app test suite
- [ ] 7.2 The user confirms the Firebase console's Apple provider has its Services ID, Apple
      Team ID, Key ID and private key
- [ ] 7.3 On a device, delete test accounts and check the acceptance criteria: Apple confirmed
      (Medal Wall gone from the Apple ID; signing in again makes an empty account and Apple asks
      to share the name and email); Google with a saved sign-in (no sheet) and without one
      (sheet with the hint); Apple and Google both linked on an account signed in with an email
      link; Apple's sheet closed, a different Google account picked, each still deleting with
      the right notice; email only (no sheet, no notice); offline (no sheet); revoking on a
      session signed in long ago
- [ ] 7.4 On a device, check the notice's Settings path to Sign in with Apple in English and
      Traditional Chinese, and fix the strings if they differ

## 8. Archive

- [ ] 8.1 Ask the user before archiving. Merge "Delete Account From Settings" into
      `openspec/specs/account-deletion/spec.md` by hand (it drops a scenario), apply the other
      deltas, add disconnecting Apple and Google to the spec's Purpose, then
      `openspec validate --specs --strict` and `openspec archive
      mw-44-disconnect-sign-in-on-delete --yes --skip-specs`
- [ ] 8.2 With the user's go-ahead, update MW-44's Jira description to the final wording
