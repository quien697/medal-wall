## MODIFIED Requirements

### Requirement: Delete Account From Settings
A signed-in user SHALL be able to delete their account from Settings. Tapping Delete account
SHALL read the account's sign-in methods again from the server, using the methods the device
already knows when that fails or takes more than two seconds, and SHALL then ask for
confirmation with the title "Delete account?". When no method is known, as when the session has
just ended, no confirmation SHALL show. The message's first paragraph SHALL name the methods on
its own line, "You sign in with …", listing those linked among email, Apple and Google in that
order, joined as iOS joins a list in the language the confirmation is shown in, with the
device's region ("email, Apple, and Google", without the comma before "and" in British
English), followed by "Your medals, photos and profile will be permanently
deleted. Races you added stay for other runners." When Apple or Google is linked, the next
paragraph SHALL say what follows, naming only the linked providers:

- Apple only: "Next, Apple asks you to confirm it's you, to disconnect Medal Wall. You can
  close it; your account is still deleted."
- Google only: "Next, Google may ask you to confirm it's you, to disconnect Medal Wall. You can
  close it; your account is still deleted."
- Both: "Next, Apple and Google may ask you to confirm it's you, to disconnect Medal Wall. You
  can close them; your account is still deleted."

The last paragraph SHALL be "This can't be undone." The alert SHALL offer Cancel and Delete.
Cancel SHALL change nothing. Delete SHALL start the deletion (see Disconnect Apple and Google).

#### Scenario: User confirms
- **WHEN** a signed-in user taps Delete account and then Delete
- **THEN** the deletion runs (see Disconnect Apple and Google, then Server Deletion)

#### Scenario: User cancels the confirmation
- **WHEN** a signed-in user taps Delete account and then Cancel
- **THEN** nothing is deleted, no sheet is shown, and Settings shows as before

#### Scenario: Email-only account
- **WHEN** a user whose account signs in only with an email link taps Delete account
- **THEN** the message reads "You sign in with email.", then what is deleted and what stays,
  then "This can't be undone.", with no paragraph about Apple or Google

#### Scenario: Apple-only account
- **WHEN** a user whose account signs in only with Apple taps Delete account
- **THEN** the message names Apple, then says "Next, Apple asks you to confirm it's you, to
  disconnect Medal Wall. You can close it; your account is still deleted."

#### Scenario: Google-only account
- **WHEN** a user whose account signs in only with Google taps Delete account
- **THEN** the message names Google, then says "Next, Google may ask you to confirm it's you,
  to disconnect Medal Wall. You can close it; your account is still deleted."

#### Scenario: Account with every method
- **WHEN** a user whose account signs in with an email link, Apple and Google taps Delete
  account
- **THEN** the message starts "You sign in with" and the three joined as one list, and says
  "Next, Apple and Google may ask you to confirm it's you, to disconnect Medal Wall. You can
  close them; your account is still deleted."

#### Scenario: Method linked on another device
- **WHEN** a user signed in on this phone with an email link, has since linked Google on
  another device, and taps Delete account
- **THEN** the confirmation names email and Google

#### Scenario: Methods can't be read again
- **WHEN** reading the sign-in methods from the server fails, or takes more than two seconds,
  as the user taps Delete account
- **THEN** the confirmation names the methods the device already knows

#### Scenario: No sign-in method known
- **WHEN** the session has just ended, so no sign-in method can be read, as the user taps
  Delete account
- **THEN** no confirmation shows

#### Scenario: Device in a language the app doesn't have
- **WHEN** the app's language follows the device, the device is in French, and a user whose
  account signs in with every method taps Delete account
- **THEN** the confirmation, the method names and the list joining them are all in English

#### Scenario: Confirmation in Traditional Chinese
- **WHEN** the app's language is Traditional Chinese and a user whose account signs in with
  every method taps Delete account
- **THEN** the confirmation, the method names and the list joining them are in Traditional
  Chinese

### Requirement: Server Deletion
Once the user has confirmed and the linked providers have been handled (see Disconnect Apple
and Google), the app SHALL call the `deleteAccount` Cloud Function. The
function SHALL accept only a signed-in caller, SHALL take no input, and SHALL delete only the
caller's own account: the user document `users/{uid}` with every document under it, every file
under Storage `users/{uid}/`, and then, last, the Firebase account. Each of these SHALL succeed
when there is nothing left for it to delete. Races, editions and their photos SHALL stay, with
`createdBy` keeping the deleted account's uid. Before deleting anything, the function SHALL mark
the account deleted, and from then on the security rules SHALL refuse creating any document or
file under `users/{uid}`. From the moment the deletion starts, after the
confirmation, the app SHALL show a full-screen "Deleting your account…" screen that blocks the
app, until the login screen appears or the deletion fails. When the function succeeds, the app
SHALL sign out and the login screen SHALL appear. While the deletion runs, the app SHALL NOT
load the profile, and it SHALL create a missing profile only for an account that still exists.

#### Scenario: Deletion completes
- **WHEN** the function succeeds
- **THEN** the user's document, medals and Storage files are gone, the Firebase account no
  longer exists, and the login screen appears

#### Scenario: Caller is not signed in
- **WHEN** the function is called without a signed-in user
- **THEN** it refuses the call and deletes nothing

#### Scenario: Other accounts are untouched
- **WHEN** the function deletes the account with uid `abc`
- **THEN** the documents and Storage files of every other user, including one whose uid is
  `abcd`, stay

#### Scenario: User created races
- **WHEN** a user who created races deletes their account
- **THEN** those races and their editions and photos still show to other users

#### Scenario: Nothing left to delete
- **WHEN** the function is called for an account whose data was already deleted
- **THEN** it deletes the Firebase account and succeeds

#### Scenario: Signing in again after deletion
- **WHEN** a user completes the deletion and later signs in again with any method
- **THEN** the sign-in creates a new, empty account

#### Scenario: A profile reload during deletion
- **WHEN** the connection comes back or the user returns to the app while the function runs
- **THEN** the app doesn't load the profile, and the deleted profile isn't created again

#### Scenario: Another device is still signed in
- **WHEN** a device still signed in to the deleted account opens the app
- **THEN** it signs out without creating a profile for the account

#### Scenario: Another device adds to the account during or after deletion
- **WHEN** a device still signed in to the account, with its sign-in token still valid, adds a
  profile, medal or photo once the deletion has started
- **THEN** the rules refuse it, and nothing is left under the account

#### Scenario: Deletion is running
- **WHEN** the function is running
- **THEN** the "Deleting your account…" screen covers the app until the login screen appears
  or the deletion fails

### Requirement: Deletion Failure and Retry
Every deletion attempt SHALL check the connection before any sheet is shown and before the
function is called, and when offline SHALL show `AppError.noInternetConnection`, show no sheet
and delete nothing.
When the function fails, the user SHALL stay signed in and the system SHALL show
`AppError.accountDeleteFailed`, titled "Account Delete Failed": "We couldn't finish deleting
your account. Some of your data may already be deleted." with the guidance "Please tap Delete
account to finish." A provider disconnected before the failure SHALL stay disconnected, and no
still-connected alert SHALL show. When the function's reply is lost but the account no longer
exists, the system SHALL sign out without an error, as a completed deletion does. Deleting
again SHALL handle the linked providers again and finish the deletion.

#### Scenario: Offline
- **WHEN** the user confirms the deletion while the device has no connection
- **THEN** `AppError.noInternetConnection` is shown, no sheet is shown, the function is not
  called, and nothing is deleted

#### Scenario: The function fails partway
- **WHEN** the function deletes the user's documents but fails to delete their Storage files
- **THEN** the user stays signed in and `AppError.accountDeleteFailed` is shown

#### Scenario: The function fails after a provider was disconnected
- **WHEN** Apple was revoked and then the function fails
- **THEN** the user stays signed in, `AppError.accountDeleteFailed` is shown, Apple stays
  revoked, and no still-connected alert shows

#### Scenario: The reply is lost after the account was deleted
- **WHEN** the function deletes the account but the app does not receive its reply
- **THEN** the app finds the account gone, signs out, and shows the login screen without an
  error, with the still-connected alert when a provider is still connected

#### Scenario: Deleting again after a failure
- **WHEN** the user deletes their account again after the function failed
- **THEN** each linked provider is handled again, the function deletes what is left, and the
  login screen appears

## ADDED Requirements

### Requirement: Disconnect Apple and Google
After Delete and the connection check, the app SHALL show the "Deleting your account…" screen
and then handle each provider linked to the account, whichever method this session signed in
with: Apple first, then Google. Only then SHALL it call the `deleteAccount` function. The
providers' sheets SHALL appear over the deleting screen.

- **Apple:** the app SHALL show Apple's sign-in sheet and revoke the Apple tokens it returns.
  Apple SHALL count as disconnected only when that Apple ID is the one linked to the account.
- **Google:** the app SHALL use the Google sign-in saved on the device when it is the Google
  account linked to the account; otherwise it SHALL show Google's sign-in sheet, suggesting the
  linked account's email. The app SHALL disconnect Medal Wall from the Google account signed in
  that way. Google SHALL count as disconnected only when that account is the linked one.

Finishing a sheet with an account other than the linked one connects that account to Medal
Wall, so it is disconnected again, and nothing is left connected to it.

Disconnecting SHALL be best effort: a closed sheet, a different Apple ID or Google account, or
a failed revoke or disconnect SHALL leave that provider connected, SHALL NOT stop the other
provider from being handled, and SHALL NOT stop the deletion. An account that signs in only
with an email link SHALL see no sheet.

#### Scenario: Apple confirmed
- **WHEN** a user whose account has Apple sign-in deletes it and confirms Apple's sheet with
  the linked Apple ID
- **THEN** Medal Wall's Apple tokens are revoked before the function is called, and the Apple
  ID no longer lists Medal Wall

#### Scenario: Signing in with Apple after a revoke
- **WHEN** a user whose Apple sign-in was revoked by a completed deletion signs in with Apple
  again
- **THEN** a new, empty account is created, and Apple's sheet asks to share the name and email
  again

#### Scenario: Google sign-in saved on the device
- **WHEN** a user whose account has Google sign-in deletes it on a device that still has that
  Google account's sign-in saved
- **THEN** no Google sheet is shown, Medal Wall is disconnected from the Google account before
  the function is called, and the Google account no longer lists Medal Wall

#### Scenario: No matching Google sign-in on the device
- **WHEN** a user whose account has Google sign-in deletes it on a device with no saved Google
  sign-in, or with another Google account's
- **THEN** Google's sheet is shown, suggesting the linked account's email, and choosing that
  account disconnects Medal Wall from it

#### Scenario: Both providers, whichever was used to sign in
- **WHEN** a user signed in with an email link deletes an account that also has Apple and
  Google sign-in, and confirms each
- **THEN** Apple is revoked, then Google is disconnected, then the function is called

#### Scenario: Apple's sheet closed
- **WHEN** a user whose account has Apple and Google sign-in closes Apple's sheet
- **THEN** Apple is not revoked, Google is still handled, and the account is deleted

#### Scenario: A different account chosen
- **WHEN** the user finishes Apple's or Google's sheet with an Apple ID or Google account other
  than the one linked
- **THEN** Medal Wall is disconnected from the account picked as well, the linked provider
  counts as still connected, and the account is deleted

#### Scenario: Revoke or disconnect fails
- **WHEN** revoking Apple or disconnecting Google fails, including when it would need a more
  recent sign-in
- **THEN** that provider is left connected, and the account is deleted

#### Scenario: Email-only account
- **WHEN** a user whose account signs in only with an email link deletes it
- **THEN** no sheet is shown and the function is called

### Requirement: Still-Connected Notice
When a deletion completes and a linked provider was left connected, the login screen SHALL show
one alert titled "Medal Wall is still connected" with an OK button, naming only the providers
left connected:

- Apple only: "Your account is deleted, but Medal Wall is still connected to your Apple
  Account. To remove it: Settings › your name › Sign in with Apple."
- Google only: "Your account is deleted, but Medal Wall is still connected to your Google
  Account. To remove it: myaccount.google.com › Linked apps › Medal Wall."
- Both: "Your account is deleted, but Medal Wall is still connected to:", then "Apple Account:
  Settings › your name › Sign in with Apple" and "Google Account: myaccount.google.com › Linked
  apps › Medal Wall", each as its own paragraph.

When every linked provider was disconnected, or the account had neither, no alert SHALL show.
OK SHALL close the alert, and it SHALL NOT show again.

#### Scenario: Apple left connected
- **WHEN** a deletion completes after Apple's sheet was closed
- **THEN** the login screen shows the alert with the Apple text

#### Scenario: Google left connected
- **WHEN** a deletion completes after Google's disconnect failed
- **THEN** the login screen shows the alert with the Google text

#### Scenario: Both left connected
- **WHEN** a deletion completes with neither Apple nor Google disconnected
- **THEN** the login screen shows one alert naming both, each with where to remove Medal Wall

#### Scenario: Everything disconnected
- **WHEN** a deletion completes with every linked provider disconnected
- **THEN** the login screen shows no alert

#### Scenario: Email-only account
- **WHEN** an account that signs in only with an email link is deleted
- **THEN** the login screen shows no alert

#### Scenario: Alert closed
- **WHEN** the user taps OK on the alert
- **THEN** it closes and doesn't show again, even after leaving and reopening the app
