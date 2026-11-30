# account-deletion Specification

## Purpose
Let a signed-in user permanently delete their account from Settings, as App Store guideline
5.1.1(v) requires: the server deletes their profile, medals and photos, then their sign-in
account, while races they created stay for other runners.
## Requirements
### Requirement: Delete Account From Settings
A signed-in user SHALL be able to delete their account from Settings. Tapping Delete account
SHALL first ask for confirmation with the title "Delete account?" and the message "Your
medals, photos and profile will be permanently deleted. Races you added stay for other
runners." and then "This can't be undone.", each as its own paragraph, whichever sign-in
methods the account has. The alert SHALL offer Cancel and Delete. Cancel SHALL change nothing.
Delete SHALL start the deletion with no sign-in sheet.

#### Scenario: User confirms
- **WHEN** a signed-in user taps Delete account and then Delete
- **THEN** the deletion runs (see Server Deletion) with no sign-in sheet

#### Scenario: User cancels the confirmation
- **WHEN** a signed-in user taps Delete account and then Cancel
- **THEN** nothing is deleted and Settings shows as before

#### Scenario: Same confirmation for every sign-in method
- **WHEN** users whose accounts sign in with Apple, with Google, with an email link, or with
  several of these tap Delete account
- **THEN** each sees the same two-paragraph confirmation

### Requirement: Server Deletion
Once the user has confirmed, the app SHALL call the `deleteAccount` Cloud Function. The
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
Every deletion attempt SHALL check the connection before the function is called, and when offline SHALL show `AppError.noInternetConnection` and delete nothing.
When the function fails, the user SHALL stay signed in and the system SHALL show
`AppError.accountDeleteFailed`, titled "Account Delete Failed": "We couldn't finish deleting
your account. Some of your data may already be deleted." with the guidance "Please tap Delete
account to finish." When the function's reply is lost but the account no longer exists, the
system SHALL sign out without an error. Deleting again SHALL finish the deletion.

#### Scenario: Offline
- **WHEN** the user confirms the deletion while the device has no connection
- **THEN** `AppError.noInternetConnection` is shown, the function is not called, and nothing is
  deleted

#### Scenario: The function fails partway
- **WHEN** the function deletes the user's documents but fails to delete their Storage files
- **THEN** the user stays signed in and `AppError.accountDeleteFailed` is shown

#### Scenario: The reply is lost after the account was deleted
- **WHEN** the function deletes the account but the app does not receive its reply
- **THEN** the app finds the account gone, signs out, and shows the login screen without an
  error

#### Scenario: Deleting again after a failure
- **WHEN** the user deletes their account again after the function failed
- **THEN** the function deletes what is left and the login screen appears

