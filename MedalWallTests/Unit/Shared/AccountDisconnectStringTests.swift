//
//  AccountDisconnectStringTests.swift
//  MedalWall
//
//  Created by Quien on 2026-12-01.
//

import Foundation
import Testing

@testable import MedalWall

/// The account deletion's wording about sign-in methods: the confirmation that names them and
/// the still-connected notice. Checked in the two halves `LocalizedDisplayStringTests` uses: the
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
  private let whatGoes =
    "Your medals, photos and profile will be permanently deleted. Races you added stay for "
    + "other runners."

  @Test("An email-only account's delete prompt names email, then what goes and what stays")
  func testAccountDeletePromptForEmailOnly() {
    let prompt = DeletePrompt.account(methods: [.email])

    #expect(prompt.title == "Delete account?")
    #expect(prompt.message == "You sign in with email.\n\(whatGoes)\n\nThis can't be undone.")
    #expect(translated("You sign in with \("電子郵件").") == "你使用電子郵件登入。")
  }

  @Test("An Apple-only account's delete prompt says Apple asks next")
  func testAccountDeletePromptForAppleOnly() {
    let appleNext =
      "Next, Apple asks you to confirm it's you, to disconnect Medal Wall. You can close it; "
      + "your account is still deleted."

    #expect(
      DeletePrompt.account(methods: [.apple]).message
        == "You sign in with Apple.\n\(whatGoes)\n\n\(appleNext)\n\nThis can't be undone."
    )
    #expect(
      translated(
        """
        Next, Apple asks you to confirm it's you, to disconnect Medal Wall. You can close it; \
        your account is still deleted.
        """
      ) == "接下來 Apple 會請你確認身分，以中斷與 Medal Wall 的連結。你可以關閉它，帳號仍會刪除。"
    )
  }

  @Test("A Google-only account's delete prompt says Google may ask next")
  func testAccountDeletePromptForGoogleOnly() {
    let googleNext =
      "Next, Google may ask you to confirm it's you, to disconnect Medal Wall. You can close "
      + "it; your account is still deleted."

    #expect(
      DeletePrompt.account(methods: [.google]).message
        == "You sign in with Google.\n\(whatGoes)\n\n\(googleNext)\n\nThis can't be undone."
    )
    #expect(
      translated(
        """
        Next, Google may ask you to confirm it's you, to disconnect Medal Wall. You can close \
        it; your account is still deleted.
        """
      ) == "接下來 Google 可能會請你確認身分，以中斷與 Medal Wall 的連結。你可以關閉它，帳號仍會刪除。"
    )
  }

  @Test("An account with every method lists them as one list, then says both may ask")
  func testAccountDeletePromptForEveryMethod() {
    let bothNext =
      "Next, Apple and Google may ask you to confirm it's you, to disconnect Medal Wall. You "
      + "can close them; your account is still deleted."

    // iOS joins the list in the strings' language with the device's region: "email, Apple, and
    // Google", or without the comma before "and" in British English.
    let everyMethod = ["email", "Apple", "Google"]
      .formatted(.list(type: .and).locale(AppLanguage.formattingLocale()))

    #expect(
      DeletePrompt.account(methods: [.email, .apple, .google]).message
        == "You sign in with \(everyMethod).\n\(whatGoes)\n\n\(bothNext)\n\nThis can't be undone."
    )
    #expect(
      DeletePrompt.account(methods: [.apple, .google]).message
        == "You sign in with Apple and Google.\n\(whatGoes)\n\n\(bothNext)\n\nThis can't be undone."
    )
    #expect(
      translated(
        """
        Next, Apple and Google may ask you to confirm it's you, to disconnect Medal Wall. You \
        can close them; your account is still deleted.
        """
      ) == "接下來 Apple 和 Google 可能會請你確認身分，以中斷與 Medal Wall 的連結。你可以關閉它們，帳號仍會刪除。"
    )
  }

  // MARK: - SignInMethod
  @Test("Sign-in method names: email is translated, Apple and Google never are")
  func testSignInMethodNames() {
    #expect(SignInMethod.email.name == "email")
    #expect(SignInMethod.apple.name == "Apple")
    #expect(SignInMethod.google.name == "Google")
    #expect(translated("email") == "電子郵件")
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
