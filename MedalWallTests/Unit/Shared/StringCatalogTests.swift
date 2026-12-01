//
//  StringCatalogTests.swift
//  MedalWall
//
//  Created by Quien on 2026-08-11.
//

import Foundation
import Testing

@testable import MedalWall

/// Guards the compiled `zh-TW` table shipped inside the app bundle.
struct StringCatalogTests {

  // MARK: - Support
  private var zhTWTable: [String: String] {
    let defaults = UserDefaults(suiteName: "StringCatalogTests")
    defaults?.set(AppLanguage.zhTW.rawValue, forKey: AppLanguage.storageKey)
    let bundle = AppLanguage.resolvedBundle(from: defaults ?? .standard)
    guard let path = bundle.path(forResource: "Localizable", ofType: "strings"),
      let table = NSDictionary(contentsOfFile: path) as? [String: String]
    else { return [:] }

    return table
  }

  // MARK: - Tests
  @Test("The compiled zh-TW table ships with the app")
  func testTableIsBundled() {
    #expect(zhTWTable.count > 200)
  }

  @Test("No zh-TW entry is empty")
  func testNoEmptyTranslations() {
    for (key, value) in zhTWTable {
      let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)

      #expect(!trimmed.isEmpty, "empty value for \(key)")
    }
  }

  @Test("The medal list's zh-TW strings ship translated")
  func testMedalListKeysAreTranslated() {
    let keys = [
      "Your Collection",
      "All",
      "No time recorded",
      "PR",
      "Personal best",
      "^[%lld medal](inflect: true)"
    ]

    for key in keys {
      #expect(zhTWTable[key] != nil, "missing zh-TW entry for \(key)")
    }
  }

  @Test("The medal photos' zh-TW strings ship translated")
  func testMedalPhotoKeysAreTranslated() {
    let keys = [
      "Photos",
      "Front",
      "Back",
      "Add front",
      "Add back",
      "Front photo",
      "Back photo",
      "Choose Photo",
      "Take Photo",
      "Remove Photo",
      "Lay it flat on a plain surface and shoot from straight above, or hang it on a plain wall. "
        + "Keep everything else out of the shot, and use even light with no flash.",
      "Shows the back",
      "Shows the front",
      "Checking event photos"
    ]

    for key in keys {
      #expect(zhTWTable[key] != nil, "missing zh-TW entry for \(key)")
    }
  }

  @Test("The camera access alerts' zh-TW strings ship translated")
  func testCameraAccessKeysAreTranslated() {
    let keys = [
      "Allow Camera Access",
      "Turn on camera access in Settings to take a photo.",
      "Open Settings",
      "No Camera",
      "This device has no camera. Choose a photo instead."
    ]

    for key in keys {
      #expect(zhTWTable[key] != nil, "missing zh-TW entry for \(key)")
    }
  }

  @Test("The photo slots' zh-TW strings ship translated")
  func testPhotoSlotKeysAreTranslated() {
    let keys = [
      "Profile photo",
      "Race logo",
      "Edition photo",
      "Leave it empty to use the race logo.",
      "Couldn't load"
    ]

    for key in keys {
      #expect(zhTWTable[key] != nil, "missing zh-TW entry for \(key)")
    }
  }

  @Test("The camera permission prompt ships translated")
  func testCameraUsageDescriptionIsTranslated() throws {
    let defaults = UserDefaults(suiteName: "StringCatalogTests")
    defaults?.set(AppLanguage.zhTW.rawValue, forKey: AppLanguage.storageKey)
    let bundle = AppLanguage.resolvedBundle(from: defaults ?? .standard)
    let path = try #require(bundle.path(forResource: "InfoPlist", ofType: "strings"))
    let table = NSDictionary(contentsOfFile: path) as? [String: String]

    #expect(table?["NSCameraUsageDescription"] != nil)
  }

  @Test("The race list's zh-TW strings ship translated")
  func testRaceListKeysAreTranslated() {
    let keys = [
      "No Race Events",
      "^[%lld edition](inflect: true)"
    ]

    for key in keys {
      #expect(zhTWTable[key] != nil, "missing zh-TW entry for \(key)")
    }
  }

  @Test("The Search tab's zh-TW strings ship translated")
  func testSearchKeysAreTranslated() {
    let keys = [
      "Search",
      "Search Races and Medals",
      "Find any race by name, city or country.",
      "Search races and medals",
      "Your Collection",
      "Races"
    ]

    for key in keys {
      #expect(zhTWTable[key] != nil, "missing zh-TW entry for \(key)")
    }
  }

  @Test("The medal detail's zh-TW strings ship translated")
  func testMedalDetailKeysAreTranslated() {
    let keys = [
      "The result",
      "The day",
      "Location",
      "Date",
      "Distance",
      "Bib",
      "Avg pace",
      "Overall",
      "Gender",
      "Division",
      "Division (%@)"
    ]

    for key in keys {
      #expect(zhTWTable[key] != nil, "missing zh-TW entry for \(key)")
    }
  }

  /// The division label is composed, so the translation must keep its placeholder or the
  /// group silently vanishes from the label.
  @Test("The launch screen's zh-TW strings ship translated")
  func testLaunchKeysAreTranslated() {
    #expect(zhTWTable["Loading your collection"] != nil)
  }

  @Test("The email sign-in link errors' zh-TW strings ship translated")
  func testEmailLinkErrorKeysAreTranslated() {
    let keys = [
      "We couldn't sign you in with this link.",
      "This sign-in link wasn't requested on this device.",
      "Please check your connection, or request a new link.",
      "Please request a new link on this device."
    ]

    for key in keys {
      #expect(zhTWTable[key] != nil, "missing zh-TW entry for \(key)")
    }
  }

  /// The footer names the units as zh-TW shows them, 公里 and 英里, not km and mi.
  @Test("The distance entry and Settings zh-TW strings ship translated")
  func testDistanceEntryAndSettingsKeysAreTranslated() {
    #expect(zhTWTable["Custom distance"] == "自訂距離")
    #expect(zhTWTable["Unit"] == "單位")
    #expect(
      zhTWTable[
        "Distance sets the pace unit (/km or /mi) and the starting unit for a custom distance. "
          + "Distances always show as they were entered."
      ] == "「距離」設定配速單位（/公里 或 /英里）及自訂距離的預設單位。距離一律依輸入時的單位顯示。")
  }

  @Test("The account deletion's zh-TW strings ship translated")
  func testAccountDeletionKeysAreTranslated() {
    #expect(zhTWTable["Account"] == "帳號")
    #expect(zhTWTable["Delete account"] == "刪除帳號")
    #expect(zhTWTable["Delete account?"] == "刪除帳號？")
    #expect(
      zhTWTable[
        "Your medals, photos and profile will be permanently deleted. Races you added stay for "
          + "other runners."
      ] == "你的獎牌、照片與個人資料將永久刪除。你新增的賽事會保留給其他跑者。")
    #expect(zhTWTable["Deleting your account…"] == "正在刪除你的帳號…")
    #expect(
      zhTWTable["Keep Medal Wall open until this finishes."] == "完成前請保持 Medal Wall 開啟。")
    #expect(zhTWTable["Account Delete Failed"] == "帳號刪除失敗")
    #expect(
      zhTWTable[
        "We couldn't finish deleting your account. Some of your data may already be deleted."
      ] == "我們無法完成刪除你的帳號。你的部分資料可能已被刪除。")
    #expect(zhTWTable["Please tap Delete account to finish."] == "請點選「刪除帳號」以完成。")
  }

  @Test("The sign-in disconnect's zh-TW strings ship translated")
  func testSignInDisconnectKeysAreTranslated() {
    let keys = [
      "email",
      "You sign in with %@.",
      "Next, Apple asks you to confirm it's you, to disconnect Medal Wall. You can close it; "
        + "your account is still deleted.",
      "Next, Google may ask you to confirm it's you, to disconnect Medal Wall. You can close "
        + "it; your account is still deleted.",
      "Next, Apple and Google may ask you to confirm it's you, to disconnect Medal Wall. You "
        + "can close them; your account is still deleted.",
      "Medal Wall is still connected",
      "Your account is deleted, but Medal Wall is still connected to your Apple Account. To "
        + "remove it: Settings › your name › Sign in with Apple.",
      "Your account is deleted, but Medal Wall is still connected to your Google Account. To "
        + "remove it: myaccount.google.com › Linked apps › Medal Wall.",
      "Your account is deleted, but Medal Wall is still connected to:",
      "Apple Account: Settings › your name › Sign in with Apple",
      "Google Account: myaccount.google.com › Linked apps › Medal Wall",
      "OK"
    ]

    for key in keys {
      #expect(zhTWTable[key] != nil, "missing zh-TW entry for \(key)")
    }
  }

  @Test("The label VoiceOver reads for a skeleton ships translated")
  func testSkeletonLabelIsTranslated() {
    #expect(zhTWTable["Loading"] == "載入中")
  }

  @Test("Edit Race's edition limit note ships translated")
  func testEditionLimitNoteIsTranslated() {
    #expect(zhTWTable["A race can have up to %lld editions."] == "一場賽事最多可有 %lld 個屆次。")
  }

  @Test("The You tab's empty state ships translated")
  func testProfileUnavailableIsTranslated() {
    #expect(zhTWTable["Profile Unavailable"] == "個人資料無法使用")
    #expect(
      zhTWTable["We couldn't load your profile. Please check your connection and try again."]
        == "我們無法載入你的個人資料。請檢查網路連線後再試一次。")
  }

  @Test("The composed division label keeps its placeholder in zh-TW")
  func testDivisionLabelKeepsPlaceholder() {
    #expect(zhTWTable["Division (%@)"]?.contains("%@") == true)
  }

  @Test("The retired medal list title is gone from the catalog")
  func testRetiredTitleRemoved() {
    #expect(zhTWTable["Your Rewards"] == nil)
  }

  @Test("The retired distance strings are gone from the catalog")
  func testRetiredDistanceStringsRemoved() {
    #expect(zhTWTable["Custom distance (%@)"] == nil)
    #expect(zhTWTable["Distance must be greater than zero."] == nil)
    #expect(zhTWTable["Please enter a distance greater than 0."] == nil)
    #expect(zhTWTable["Distance must be greater than zero, with at most 4 decimal places."] == nil)
    #expect(
      zhTWTable["Please enter a distance greater than 0, with up to 4 decimal places."] == nil)
  }

  @Test("The account deletion's retired Apple line is gone from the catalog")
  func testRetiredAccountDeletionStringRemoved() {
    #expect(zhTWTable["To finish, confirm with Apple."] == nil)
  }

  @Test("The Races list's retired search strings are gone from the catalog")
  func testRetiredRaceSearchStringsRemoved() {
    #expect(zhTWTable["Search race events..."] == nil)
    #expect(zhTWTable["No race events match '%@'"] == nil)
    #expect(zhTWTable["No Results"] == nil)
  }

  @Test("Every zh-TW entry keeps the format specifiers of its key")
  func testFormatSpecifiersArePreserved() {
    for (key, value) in zhTWTable {
      let keySpecifiers = key.formatSpecifierCount
      #expect(
        value.formatSpecifierCount == keySpecifiers,
        "specifier mismatch for \(key) -> \(value)"
      )
    }
  }
}

extension String {
  /// Number of `%@` / `%lld` style placeholders, used to compare a key with its translation.
  fileprivate var formatSpecifierCount: Int {
    ranges(of: /%(?:@|lld|d|lf|f)/).count
  }
}
