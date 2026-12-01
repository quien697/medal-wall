## Context

Deleting an account (MW-41) runs in `UserManager.deleteAccount()`: a connection check, then
`isDeletingAccount` (which draws `DeletingAccountOverlay` over `ContentView`), the
`deleteAccount` Cloud Function, and a sign-out that brings the login screen. Settings reaches it
through `SettingsViewModel.deleteAccount(userManager:)` after the `DeletePrompt.account` alert,
which reads the same for every account.

An account is one Firebase user that may carry several sign-in methods, because the project
keeps "Link accounts that use the same email": `currentUser.providerData` lists Firebase's
email provider (`AuthProviderID.email`, which an email-link account uses as a password account
does), Apple and Google, each with the provider's own user id in `uid`. A
method linked on another device or the web reaches this device's `providerData` only after
`User.reload()`.

`FirebaseAuthService` already presents both sheets for sign-in:
`requestAppleCredential(presenting:)` (an `ASAuthorizationController` with
`AppleSignInDelegate`) and `requestGoogleTokens(presenting:)` (GoogleSignIn 9.2). `signOut()`
signs out of Firebase only, so the phone keeps its Google sign-in after Medal Wall signs out.
Settings is pushed from Profile in a `NavigationStack`, and the deleting screen is a SwiftUI
overlay, so the key window's root view controller presents nothing while the deletion runs.

The login screen already takes one message handed over from `UserManager`: `signInError`, which
`LoginView` reads with `.onChange(of:initial:)` and resets, so it survives the switch from the
signed-in app to the login screen.

## Goals / Non-Goals

**Goals:**
- Deleting an account disconnects Medal Wall from every Apple ID and Google account linked to
  it, whichever method the session signed in with.
- Disconnecting never stops the deletion and never adds a way to back out after Delete.
- The user knows beforehand which sheets come, and afterwards which providers still list
  Medal Wall and where to remove it.

**Non-Goals:**
- Disconnecting Apple or Google from Settings without deleting the account.
- Revoking on the server: Firebase's `revokeToken` already uses the Apple key held in the
  console, and Google's disconnect needs the token only the phone holds.
- Anything for the email method, which leaves nothing connected.

## Decisions

### Sign-in methods
A new `SignInMethod` enum, `email`, `apple`, `google` in that order (`CaseIterable`), with a
display name each through `.appLocalized` ("email", "Apple", "Google"). It knows nothing of
Firebase: `FirebaseAuthService` maps `providerData`'s provider IDs to it through FirebaseAuth's
`AuthProviderID` (`.email`, `.apple`, `.google`), and ignores other providers.

`AuthService.signInMethods() async -> [SignInMethod]` reloads the current user and returns its
methods in enum order. When the reload fails, or takes more than two seconds, it returns what
`providerData` already holds, so being offline or on a slow connection still shows a
confirmation promptly, and the connection check after Delete reports being offline. A reload
still running then finishes in the background. The limit is `FirebaseAuthService.wait(atMost:for:)`,
unit-tested with a stand-in for the reload, since the reload itself needs Firebase.

### The confirmation
`DeletePrompt.account` becomes `.account(methods: [SignInMethod])`. Its message is three or four
paragraphs, worded in the spec:

1. "You sign in with %@." on its own line, then what is deleted and what stays. The names are
   joined with `ListFormatStyle` (`.list(type: .and)`) in `AppLanguage.formattingLocale()`:
   the language of the localization the strings came from, with the device's region. A device
   in a language the app doesn't have gets English sentences, so its list is English too.
2. Only when Apple or Google is in `methods`: one of three strings (Apple only, Google only,
   both). They are whole sentences rather than a sentence with the names inserted, because
   "asks" and "may ask" and "it" and "them" differ, and zh-TW words them differently again.
3. "This can't be undone."

Tapping Delete account in Settings calls `SettingsViewModel.loadDeletePrompt(userManager:)`,
which asks `UserManager` for the methods and sets `deletePrompt`. `SettingsView` presents the
alert from that optional (`.alert(item:)`, so `DeletePrompt` is `Identifiable`), so it always
shows the methods just read. Taps while the methods load are ignored. No method known means
the session has just ended and the login screen is about to replace Settings, so nothing
shows.

### Disconnecting each provider
`AuthService` gains two calls that never throw and report whether the provider was
disconnected. Each reads the linked account from `providerData` itself, so callers pass no ids.
In `FirebaseAuthService` they are `@MainActor`, like `requestAppleCredential`, since both
sheets are UIKit.

- `disconnectApple(presenting:) async -> Bool`: an `ASAuthorizationAppleIDProvider` request
  with no scopes and no nonce, through `AppleSignInDelegate`. Its `authorizationCode` (UTF-8)
  goes to `Auth.auth().revokeToken(withAuthorizationCode:)` whichever Apple ID the phone used,
  since finishing the sheet connects that Apple ID to Medal Wall. It returns true only when the
  revoke succeeded and the credential's `user` equals the `apple.com` entry's `uid`. A closed
  sheet or a missing code returns false.
- `disconnectGoogle(presenting:) async -> Bool`: `GIDSignIn.sharedInstance.restorePreviousSignIn()`;
  when it gives no user, or one whose `userID` isn't the `google.com` entry's `uid`,
  `signIn(withPresenting:hint:)` from the window's root view controller, with the linked email
  as the hint. Then `disconnect()` for whichever account is signed in: a different account
  picked in the sheet loses the access it just granted. It returns true only when that account
  is the linked one and the disconnect succeeded. A failed disconnect signs out of
  GoogleSignIn, so no account is left on the phone; a closed sheet returns false.

### `UserManager` runs the whole deletion
`deleteAccount(disconnecting methods: [SignInMethod], presenting window: UIWindow?) async throws`:

1. checks the connection and throws `AppError.noInternetConnection` when offline, before any
   sheet;
2. sets `isDeletingAccount`, so the deleting screen covers the app and the sheets appear over
   it;
3. when `methods` has Apple, `disconnectApple`; then when it has Google, `disconnectGoogle`.
   Each provider that returns false, or that can't be tried because `window` is nil, joins a
   local still-connected list;
4. calls `AccountDeletionService.deleteAccount()`, then signs out, and only then sets
   `stillConnected` to the list.

The methods come from the confirmation the user saw, so what happens is what it said: Delete
hands the prompt it showed to `SettingsViewModel.deleteAccount(confirmed:userManager:)`, which
passes its methods and the key window, found as `LoginViewModel.keyWindow` finds it. The window
comes through an init parameter, so tests can supply one.

A failed function call keeps MW-41's handling: when the session check finds the account gone
(a lost reply), it sets `stillConnected` before returning, as a completed deletion does;
otherwise it clears `isDeletingAccount`, leaves `stillConnected` empty and throws
`accountDeleteFailed`. Retrying runs the whole sequence again.

`stillConnected: [SignInMethod]` sits beside `signInError` and is handed over the same way: the
login screen reads it and resets it to empty, and a sign-in clears it, so it never reaches a
later login screen.

### The still-connected notice
A `StillConnectedNotice` UI model in `Shared/UIModels/`, built from the still-connected
providers (nil when empty), gives the title and message in the spec's three forms, so the
wording is tested outside a view, as `DeletePrompt`'s is. `LoginView` reads
`userManager.stillConnected` with `.onChange(of:initial:)`, hands it to `LoginViewModel`, which
holds the notice, and resets it; `LoginView` shows it with `.alert(item:)` and a single OK.

### Strings
Every new string ships with zh-TW:

| English | zh-TW |
|---|---|
| email / Apple / Google | 電子郵件 / Apple / Google |
| You sign in with %@. | 你使用%@登入。 |
| Next, Apple asks you to confirm it's you, to disconnect Medal Wall. You can close it; your account is still deleted. | 接下來 Apple 會請你確認身分，以中斷與 Medal Wall 的連結。你可以關閉它，帳號仍會刪除。 |
| Next, Google may ask you … close it; … | 接下來 Google 可能會請你確認身分，以中斷與 Medal Wall 的連結。你可以關閉它，帳號仍會刪除。 |
| Next, Apple and Google may ask you … close them; … | 接下來 Apple 和 Google 可能會請你確認身分，以中斷與 Medal Wall 的連結。你可以關閉它們，帳號仍會刪除。 |
| Medal Wall is still connected | Medal Wall 仍保持連結 |
| Apple only | 你的帳號已刪除，但 Medal Wall 仍連結著你的 Apple 帳號。若要移除：設定 › 你的名稱 › 使用 Apple 登入。 |
| Google only | 你的帳號已刪除，但 Medal Wall 仍連結著你的 Google 帳戶。若要移除：myaccount.google.com › 連結的應用程式 › Medal Wall。 |
| Both, first line | 你的帳號已刪除，但 Medal Wall 仍連結著： |
| Both, Apple line | Apple 帳號：設定 › 你的名稱 › 使用 Apple 登入 |
| Both, Google line | Google 帳戶：myaccount.google.com › 連結的應用程式 › Medal Wall |

### Testing
`StubAuthService` gains scripted `signInMethods`, `disconnectApple` and `disconnectGoogle`
results and records the order of calls, so `UserManagerDeleteAccountTests` cover the sequence,
the best-effort rule and the list; the tests pass a window made on the test host's scene,
since iOS 26 deprecates a window without one. `DeletePrompt`,
`StillConnectedNotice`, `SettingsViewModel` and `LoginViewModel` are unit-tested, the wording and
its zh-TW in `AccountDisconnectStringTests`, and the catalog keys in `StringCatalogTests`. The two sheets, the reload, the revoke and the disconnect run
only on a device, and are checked there.

## Risks / Trade-offs

- [The console's Apple settings are missing or wrong, so every revoke fails] → a prerequisite
  task before the device checks; the notice names Apple meanwhile, so the user is never misled.
- [Revoking needs a recent sign-in on a session signed in long ago] → counted as a failure, so
  the notice shows; checked on a device, as the ticket asks.
- [The phone's Apple ID isn't the one linked, as for an account first made on another phone]
  → the check refuses it and the notice tells the user where to remove Medal Wall.
- [Apple's sheet reads like signing in, which may surprise someone deleting] → the confirmation
  says just before it that Apple asks to confirm it's them, and that closing it is fine.
- [The account picked in a sheet is another of the user's own Medal Wall accounts] → it is
  disconnected too; that account keeps working, and its next Apple or Google sign-in asks for
  permission again.
- [Firebase refuses to revoke a code for an Apple ID that isn't the linked one] → that Apple ID
  stays connected, no worse than not trying; the notice still names Apple.
- [Without a saved Google sign-in, iOS first asks "“Medal Wall” Wants to Use “google.com” to
  Sign In", wording the app can't change] → the confirmation says Google may ask the user to
  confirm it's them; Cancel there skips Google like any closed sheet.
- [The Settings path or Google's "Linked apps" label changes, or reads differently in zh-TW]
  → plain strings, checked on a device in both languages and easy to update.
- [`UserManager` now takes a `UIWindow`, the first UI type in it] → it only passes it on to the
  auth service; the alternative, running the sheets in `SettingsViewModel`, would split the
  order and the best-effort rule across two types.
- [The modified "Delete Account From Settings" requirement drops the "Same confirmation for
  every sign-in method" scenario, which `openspec archive` refuses] → merge that requirement
  into `openspec/specs/account-deletion/spec.md` by hand, then archive with `--skip-specs`.

## Migration Plan

No data, rules or Cloud Function changes, so nothing to deploy. Before the device checks, the
Firebase console's Apple provider needs its Services ID, Apple Team ID, Key ID and private key;
the key stays out of the repo. Rolling back is shipping the previous app: accounts deleted
meanwhile are simply disconnected as well.

## Open Questions

- iOS 26's Settings row for Sign in with Apple in Traditional Chinese, checked on a device.
