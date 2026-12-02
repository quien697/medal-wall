//
//  AccountDisconnectStringTests.swift
//  MedalWall
//
//  Created by Quien on 2026-12-01.
//

import Foundation
import Testing

@testable import MedalWall

/// The account deletion's wording about Apple and Google: the confirmation that says they may
/// ask the user to confirm it's them, and the still-connected notice. Checked in the two halves `LocalizedDisplayStringTests` uses: the
/// English source string, and the zh-TW translation of its catalog key, without touching
/// `UserDefaults.standard`.
struct AccountDisconnectStringTests {

  // MARK: - Support
  private static let zhTW: UserDefaults = {
    let suiteName = "AccountDisconnectStringTests.zh-TW"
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

  // MARK: - Account DeletePrompt
  @Test("The account delete prompt says what goes, that Apple or Google may ask, then no undo")
  func testAccountDeletePrompt() {
    let whatGoes =
      "Your medals, photos and profile will be permanently deleted. Races you added stay for "
      + "other runners."
    let sheets =
      "If you sign in with Apple or Google, it may ask you to confirm it's you, to disconnect "
      + "Medal Wall. You can close it; your account is still deleted."

    #expect(DeletePrompt.account.title == "Delete account?")
    #expect(DeletePrompt.account.message == "\(whatGoes)\n\n\(sheets)\n\nThis can't be undone.")
    #expect(
      translated(
        """
        If you sign in with Apple or Google, it may ask you to confirm it's you, to disconnect \
        Medal Wall. You can close it; your account is still deleted.
        """
      ) == "若你使用 Apple 或 Google 登入，接下來可能會請你確認身分，以中斷與 Medal Wall 的連結。你可以關閉它，帳號仍會刪除。"
    )
  }

  // MARK: - StillConnectedNotice
  private let appleRemoval = "Settings › your name › Sign in with Apple"
  private let googleRemoval = "myaccount.google.com › Linked apps › Medal Wall"

  @Test("There's no still-connected notice when neither Apple nor Google is left")
  func testNoStillConnectedNotice() {
    #expect(StillConnectedNotice(providers: []) == nil)
    #expect(StillConnectedNotice(providers: [.email]) == nil)
  }

  @Test("The still-connected notice for Apple says where to remove Medal Wall")
  func testStillConnectedNoticeForApple() {
    let notice = StillConnectedNotice(providers: [.apple])

    #expect(notice?.title == "Medal Wall is still connected")
    #expect(
      notice?.message
        == "Your account is deleted, but Medal Wall is still connected to your Apple Account. "
        + "To remove it: \(appleRemoval)."
    )
    #expect(translated("Medal Wall is still connected") == "Medal Wall 仍保持連結")
    #expect(
      translated(
        """
        Your account is deleted, but Medal Wall is still connected to your Apple Account. To \
        remove it: Settings › your name › Sign in with Apple.
        """
      ) == "你的帳號已刪除，但 Medal Wall 仍連結著你的 Apple 帳號。若要移除：設定 › 你的名稱 › 使用 Apple 登入。"
    )
  }

  @Test("The still-connected notice for Google says where to remove Medal Wall")
  func testStillConnectedNoticeForGoogle() {
    #expect(
      StillConnectedNotice(providers: [.google])?.message
        == "Your account is deleted, but Medal Wall is still connected to your Google Account. "
        + "To remove it: \(googleRemoval)."
    )
    #expect(
      translated(
        """
        Your account is deleted, but Medal Wall is still connected to your Google Account. To \
        remove it: myaccount.google.com › Linked apps › Medal Wall.
        """
      )
        == "你的帳號已刪除，但 Medal Wall 仍連結著你的 Google 帳戶。若要移除："
        + "myaccount.google.com › 連結的應用程式 › Medal Wall。"
    )
  }

  @Test("The still-connected notice for both gives each its own line, Apple first")
  func testStillConnectedNoticeForBoth() {
    let both =
      "Your account is deleted, but Medal Wall is still connected to:\n\n"
      + "Apple Account: \(appleRemoval)\n\nGoogle Account: \(googleRemoval)"

    #expect(StillConnectedNotice(providers: [.apple, .google])?.message == both)
    #expect(StillConnectedNotice(providers: [.google, .apple])?.message == both)
    #expect(
      translated("Your account is deleted, but Medal Wall is still connected to:")
        == "你的帳號已刪除，但 Medal Wall 仍連結著："
    )
    #expect(
      translated("Apple Account: Settings › your name › Sign in with Apple")
        == "Apple 帳號：設定 › 你的名稱 › 使用 Apple 登入"
    )
    #expect(
      translated("Google Account: myaccount.google.com › Linked apps › Medal Wall")
        == "Google 帳戶：myaccount.google.com › 連結的應用程式 › Medal Wall"
    )
  }
}
