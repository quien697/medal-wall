## ADDED Requirements

### Requirement: Account Section
Settings SHALL show an Account section after the Preferences section, headed "Account", with
one row: Delete account, in the error colour, which starts the deletion described by the
`account-deletion` capability.

#### Scenario: User opens Settings
- **WHEN** a signed-in user opens Settings
- **THEN** an Account section follows Preferences, holding a red Delete account row

#### Scenario: Strings in Traditional Chinese
- **WHEN** the app language is 繁體中文
- **THEN** the Account section, the deletion's confirmation, the "Deleting your account…"
  screen and the deletion's error all show in Traditional Chinese, with Delete account reading
  刪除帳號
