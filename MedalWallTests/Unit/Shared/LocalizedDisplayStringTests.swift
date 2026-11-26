//
//  LocalizedDisplayStringTests.swift
//  MedalWall
//
//  Created by Quien on 2026-08-11.
//

import Foundation
import Testing

@testable import MedalWall

/// Display strings built outside a SwiftUI `body` cannot read `\.locale` from the
/// environment, so they resolve through `String.appLocalized`.
///
/// Each property is checked in two halves, neither of which touches
/// `UserDefaults.standard` — mutating it here would race with the suites that read
/// these same properties in parallel:
///  1. the property returns its English source string, and
///  2. the catalog key it is built from carries the expected `zh-TW` translation.
///
/// `LocalizationTests` closes the chain by proving `appLocalized` selects the `zh-TW`
/// table, and `StringCatalogTests` guards the integrity of the compiled table itself.
struct LocalizedDisplayStringTests {

  // MARK: - Support
  private static let zhTW: UserDefaults = {
    let suiteName = "LocalizedDisplayStringTests.zh-TW"
    guard let defaults = UserDefaults(suiteName: suiteName) else {
      fatalError("Unable to create UserDefaults suite")
    }
    defaults.set(AppLanguage.zhTW.rawValue, forKey: AppLanguage.storageKey)

    return defaults
  }()

  /// The `zh-TW` rendering of a catalog key, resolved without touching global state.
  private func translated(_ key: String.LocalizationValue) -> String {
    String.appLocalized(key, defaults: Self.zhTW)
  }

  // MARK: - Gender
  @Test("Gender display name is catalog-backed and translated")
  func testGenderDisplayName() {
    #expect(Gender.male.displayName == "Male")
    #expect(Gender.female.displayName == "Female")
    #expect(translated("Male") == "男")
    #expect(translated("Female") == "女")
  }

  @Test("Gender short name is catalog-backed and translated")
  func testGenderShortName() {
    #expect(Gender.male.shortName == "M")
    #expect(Gender.female.shortName == "F")
    #expect(translated("M") == "男")
    #expect(translated("F") == "女")
  }

  // MARK: - AgeGroup
  @Test("Open-ended age group brackets are catalog-backed and translated")
  func testOpenEndedAgeGroupDisplayName() {
    #expect(AgeGroup.under20.displayName == "Under 20")
    #expect(AgeGroup.over80.displayName == "80+")
    #expect(translated("Under 20") == "20以下")
    #expect(translated("80+") == "80以上")
  }

  @Test("Numeric age group brackets are locale-invariant")
  func testNumericAgeGroupDisplayName() {
    #expect(AgeGroup.from30to34.displayName == "30–34")
    #expect(AgeGroup.from60to69.displayName == "60–69")
  }

  @Test(
    "Every age group bracket separates its range with an en dash, never a hyphen",
    arguments: AgeGroup.allCases
  )
  func testAgeGroupDisplayNameUsesEnDash(ageGroup: AgeGroup) {
    #expect(!ageGroup.displayName.contains("-"))
  }

  // MARK: - Division
  @Test("Division display name composes gender and age group")
  func testDivisionDisplayName() {
    let division = Division(gender: .male, ageGroup: .from30to34)

    #expect(division.displayName == "M 30–34")
  }

  // MARK: - RaceDistanceType
  /// Race distance types are deliberately not translated — they stay in the source
  /// form under every language.
  @Test("Race distance type display names are not translated")
  func testRaceDistanceTypeDisplayName() {
    #expect(RaceDistanceType.inPerson.displayName == "In-person")
    #expect(RaceDistanceType.virtual.displayName == "Virtual")
    #expect(RaceDistanceType.wheelChair.displayName == "Wheel Chair")
    #expect(translated("In-person") == "In-person")
    #expect(translated("Virtual") == "Virtual")
    #expect(translated("Wheel Chair") == "Wheel Chair")
  }

  @Test("Race distance label composes a type with a numeric distance")
  func testRaceDistanceDisplayLabel() {
    #expect(RaceEvent(category: .half, type: .virtual).displayLabel == "Virtual Half")
    #expect(RaceEvent(category: .full, type: .inPerson).displayLabel == "Full")
  }

  // MARK: - AchievementTier
  @Test("Achievement tier names are catalog-backed and translated")
  func testAchievementTierName() {
    #expect(AchievementTier.firstFinish.name == "First Finish")
    #expect(AchievementTier.centurion.name == "Centurion")
    #expect(translated("First Finish") == "初次完賽")
    #expect(translated("Centurion") == "百馬達成")
  }

  // MARK: - ItemEditMode
  @Test("Item edit mode display name is catalog-backed and translated")
  func testItemEditModeDisplayName() {
    #expect(ItemEditMode.add.displayName == "New")
    #expect(ItemEditMode.edit.displayName == "Edit")
    #expect(translated("New") == "新增")
    #expect(translated("Edit") == "編輯")
  }

  // MARK: - AppTheme
  @Test("App theme labels are catalog-backed and translated")
  func testAppThemeLabel() {
    #expect(AppTheme.system.label == "System")
    #expect(AppTheme.light.label == "Light")
    #expect(AppTheme.dark.label == "Dark")
    #expect(translated("Light") == "淺色")
    #expect(translated("Dark") == "深色")
  }

  // MARK: - AppLanguage
  @Test("Language names stay in their own script and are never translated")
  func testAppLanguageLabel() {
    #expect(AppLanguage.english.label == "English")
    #expect(AppLanguage.zhTW.label == "繁體中文")
    #expect(translated("System") == "系統")
  }

  // MARK: - UserName
  @Test("The anonymous user fallback name is catalog-backed and translated")
  func testUserNameFallback() {
    #expect(UserName(firstName: "", lastName: "").fullName == "Runner")
    #expect(translated("Runner") == "跑者")
  }

  @Test("An entered user name is never translated")
  func testEnteredUserNameIsNotTranslated() {
    #expect(UserName(firstName: "Runner", lastName: "").fullName == "Runner")
    #expect(UserName(firstName: "王", lastName: "小明").fullName == "王 小明")
  }

  // MARK: - AppError
  @Test("Error title, message, and guidance are catalog-backed and translated")
  func testAppErrorStrings() {
    let error = AppError.raceSaveFailed

    #expect(error.title == "Race Save Failed")
    #expect(error.message == "We couldn't save your race event.")
    #expect(error.guidance == "Please try it again.")
    #expect(translated("Race Save Failed") == "賽事儲存失敗")
    #expect(translated("We couldn't save your race event.") == "我們無法儲存你的賽事。")
    #expect(translated("Please try it again.") == "請再試一次。")
  }

  @Test("A server description is interpolated into the message, not translated")
  func testAppErrorInterpolatedMessage() {
    let message = AppError.raceFetchFailed("network down").message

    #expect(message == "We couldn't load your races. network down")
    #expect(
      translated("We couldn't load your races. \("network down")")
        == "我們無法載入你的賽事。network down"
    )
  }

  @Test("A missing session reads as signed out, not as a failed load")
  func testNotSignedInStrings() {
    let error = AppError.notSignedIn

    #expect(error.title == "Not Signed In")
    #expect(error.message == "You're not signed in.")
    #expect(error.guidance == "Please sign in and try again.")
    #expect(translated("Not Signed In") == "尚未登入")
    #expect(translated("You're not signed in.") == "你目前尚未登入。")
    #expect(translated("Please sign in and try again.") == "請登入後再試一次。")
  }

  @Test("A failed account deletion warns that some data may be gone and says how to finish")
  func testAccountDeleteFailedStrings() {
    let error = AppError.accountDeleteFailed

    #expect(error.title == "Account Delete Failed")
    #expect(
      error.message
        == "We couldn't finish deleting your account. Some of your data may already be deleted.")
    #expect(error.guidance == "Please tap Delete account to finish.")
  }

  @Test("An invalid distance names its range and the four-decimal limit")
  func testInvalidDistanceStrings() {
    let error = AppError.invalidDistance

    #expect(error.title == "Invalid Distance")
    #expect(
      error.message
        == "Distance must be greater than zero and less than 10,000, with at most 4 decimal places."
    )
    #expect(
      error.guidance == """
        Please enter a distance greater than 0 and less than 10,000, with up to 4 decimal \
        places.
        """)
    #expect(translated("Invalid Distance") == "距離無效")
    #expect(
      translated(
        "Distance must be greater than zero and less than 10,000, with at most 4 decimal places.")
        == "距離必須大於零且小於 10,000，最多 4 位小數。")
    #expect(
      translated(
        "Please enter a distance greater than 0 and less than 10,000, with up to 4 decimal places.")
        == "請輸入大於 0 且小於 10,000、最多 4 位小數的距離。")
  }

  @Test("A photo over the upload limit names the limit and asks for a smaller photo")
  func testPhotoTooLargeStrings() {
    let error = AppError.photoTooLarge

    #expect(error.title == "Photo Too Large")
    #expect(error.message == "Photos must be under 10 MB.")
    #expect(error.guidance == "Please choose a smaller photo.")
    #expect(translated("Photo Too Large") == "照片過大")
    #expect(translated("Photos must be under 10 MB.") == "照片必須小於 10 MB。")
    #expect(translated("Please choose a smaller photo.") == "請選擇較小的照片。")
  }

  @Test("A crop over the upload limit names the limit and asks for a closer crop")
  func testCroppedPhotoTooLargeStrings() {
    let error = AppError.croppedPhotoTooLarge

    #expect(error.title == "Photo Too Large")
    #expect(error.message == "Photos must be under 10 MB.")
    #expect(error.guidance == "Crop closer or choose a smaller photo.")
    #expect(translated("Crop closer or choose a smaller photo.") == "請縮小裁切範圍，或選擇較小的照片。")
  }

  @Test("An error bridged through `any Error` still reads its own message and guidance")
  func testAppErrorLocalizedDescription() {
    let error: any Error = AppError.raceFetchFailed("network down")

    #expect(error.localizedDescription == "We couldn't load your races. network down")
    #expect(
      (error as? LocalizedError)?.recoverySuggestion
        == "Please check your connection and try again."
    )
  }

  // MARK: - DeletePrompt
  @Test("A delete prompt names its subject in the title")
  func testDeletePromptTitles() {
    #expect(DeletePrompt.race(name: "Taipei Marathon").title == "Delete Taipei Marathon?")
    #expect(
      DeletePrompt.medal(name: "Taipei Marathon 2019").title == "Delete Taipei Marathon 2019?"
    )
    #expect(DeletePrompt.edition(year: 2026).title == "Delete 2026 edition?")
    #expect(translated("Delete \("Taipei Marathon")?") == "刪除Taipei Marathon？")
    #expect(translated("Delete \("2026") edition?") == "刪除2026年屆次？")
  }

  @Test("A delete prompt says what the delete takes with it, or when it happens")
  func testDeletePromptMessages() {
    #expect(
      DeletePrompt.race(name: "Taipei Marathon").message
        == "Deleting it also deletes all editions. Medals you've added are kept."
    )
    #expect(DeletePrompt.medal(name: "Taipei Marathon 2019").message == "This can't be undone.")
    #expect(DeletePrompt.edition(year: 2026).message == "It's deleted when you save the race.")
    #expect(
      translated("Deleting it also deletes all editions. Medals you've added are kept.")
        == "刪除後，所有屆次也會一併刪除。你已新增的獎牌會保留。"
    )
    #expect(translated("This can't be undone.") == "此操作無法復原。")
    #expect(translated("It's deleted when you save the race.") == "儲存賽事後才會刪除。")
  }

  @Test("The account delete prompt says what goes and what stays, and names Apple only for Apple")
  func testAccountDeletePrompt() {
    let whatGoes =
      "Your medals, photos and profile will be permanently deleted. Races you added stay for "
      + "other runners."

    #expect(DeletePrompt.account(hasAppleSignIn: false).title == "Delete account?")
    #expect(
      DeletePrompt.account(hasAppleSignIn: false).message
        == "\(whatGoes)\n\nThis can't be undone.")
    #expect(
      DeletePrompt.account(hasAppleSignIn: true).message
        == "\(whatGoes)\n\nTo finish, confirm with Apple.\n\nThis can't be undone.")
  }
}
