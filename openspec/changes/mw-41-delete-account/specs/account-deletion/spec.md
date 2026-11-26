## ADDED Requirements

### Requirement: Delete Account From Settings
A signed-in user SHALL be able to delete their account from Settings. Tapping Delete account
SHALL first ask for confirmation with the title "Delete account?" and the message "Your
medals, photos and profile will be permanently deleted. Races you added stay for other
runners.", followed, only when the account has Apple sign-in, by "To finish, confirm with
Apple.", and then by "This can't be undone.", each as its own paragraph. The alert SHALL offer
Cancel and Delete. Cancel SHALL change nothing.

#### Scenario: User confirms
- **WHEN** a signed-in user whose account has no Apple sign-in taps Delete account and then
  Delete
- **THEN** the deletion runs (see Server Deletion)

#### Scenario: User cancels the confirmation
- **WHEN** a signed-in user taps Delete account and then Cancel
- **THEN** nothing is deleted and Settings shows as before

#### Scenario: Message for an account with Apple sign-in
- **WHEN** a user whose account has Apple sign-in taps Delete account
- **THEN** the confirmation's middle paragraph reads "To finish, confirm with Apple."

#### Scenario: Message for an account without Apple sign-in
- **WHEN** a user whose account has only Google or email-link sign-in taps Delete account
- **THEN** the confirmation has two paragraphs, without the Apple line

### Requirement: Apple Sign-In Revocation
When the account has Apple sign-in, whichever method the current session signed in with,
confirming the deletion SHALL present Apple's sign-in sheet and revoke the app's Apple token
with the sheet's authorization code before anything is deleted. Closing the sheet SHALL change
nothing and report nothing. A sheet that fails in any other way, or a failed revocation, SHALL
delete nothing and show `AppError.accountDeleteFailed`. An account without Apple sign-in SHALL
see no sheet.

#### Scenario: Account with Apple sign-in
- **WHEN** a user whose account has Apple sign-in confirms the deletion and completes Apple's
  sheet
- **THEN** the app's Apple token is revoked and the deletion runs

#### Scenario: Apple linked but the session used another method
- **WHEN** a user whose account has Apple and Google sign-in, and whose session signed in with
  Google, confirms the deletion
- **THEN** Apple's sheet appears, and completing it revokes the Apple token before the
  deletion runs

#### Scenario: User closes Apple's sheet
- **WHEN** the user closes Apple's sheet
- **THEN** nothing is deleted, no error is shown, and the user stays in Settings

#### Scenario: Revocation fails
- **WHEN** the user completes Apple's sheet but revoking the token fails
- **THEN** nothing is deleted and `AppError.accountDeleteFailed` is shown

#### Scenario: Signing in with Apple after deletion
- **WHEN** a user whose account had Apple sign-in completes the deletion and later signs in
  with Apple again
- **THEN** the sign-in creates a new, empty account

### Requirement: Server Deletion
Once the user has confirmed, and any Apple token is revoked, the app SHALL call the
`deleteAccount` Cloud Function. The function SHALL accept only a signed-in caller, SHALL take
no input, and SHALL delete only the caller's own account: the user document `users/{uid}`
with every document under it, every file under Storage `users/{uid}/`, and then, last, the
Firebase account. Each of these SHALL succeed when there is nothing left for it to delete.
Races, editions and their photos SHALL stay, with `createdBy` keeping the deleted account's
uid. From the moment the deletion starts, after the confirmation and any Apple sheet, the app
SHALL show a full-screen "Deleting your account…" screen that blocks the app, until the login
screen appears or the deletion fails. When the function succeeds, the app SHALL sign out and the
login screen SHALL appear.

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

#### Scenario: Deletion is running
- **WHEN** the Apple token is being revoked or the function is running
- **THEN** the "Deleting your account…" screen covers the app until the login screen appears
  or the deletion fails

### Requirement: Deletion Failure and Retry
Every deletion attempt SHALL check the connection before Apple's sheet opens or the function
is called, and when offline SHALL show `AppError.noInternetConnection` and delete nothing.
When the function fails, the user SHALL stay signed in and the system SHALL show
`AppError.accountDeleteFailed`, titled "Account Delete Failed": "We couldn't finish deleting
your account. Some of your data may already be deleted." with the guidance "Please tap Delete
account to finish." When the function's reply is lost but the account no longer exists, the
system SHALL sign out without an error. Deleting again SHALL finish the deletion.

#### Scenario: Offline
- **WHEN** the user confirms the deletion while the device has no connection
- **THEN** `AppError.noInternetConnection` is shown, no sheet opens, the function is not
  called, and nothing is deleted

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
