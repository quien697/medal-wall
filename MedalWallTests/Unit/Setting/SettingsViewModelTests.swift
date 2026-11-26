//
//  SettingsViewModelTests.swift
//  MedalWall
//
//  Created by Quien on 2026-11-25.
//

import Foundation
import Testing

@testable import MedalWall

@MainActor
struct SettingsViewModelTests {

  private let uid = "uid-new"
  private let email = "runner@example.com"
  private let appleCode = "apple-authorization-code"
  /// A private defaults suite per test, so a simulated sign-in never clears the email a real
  /// sign-in link was sent to in the app's own defaults.
  private let defaults: UserDefaults

  init() throws {
    let suiteName = "SettingsViewModelTests.\(UUID().uuidString)"
    defaults = try #require(UserDefaults(suiteName: suiteName))
    defaults.removePersistentDomain(forName: suiteName)
  }

  // MARK: - Support
  /// A manager with a signed-in user, sharing the view model's auth service and connection.
  private func makeSignedInManager(
    authService: StubAuthService,
    deletionService: StubAccountDeletionService,
    networkMonitor: StubNetworkMonitor
  ) async -> UserManager {
    let manager = UserManager(
      repository: StubUserRepository(user: User(uid: uid, email: email, firstName: "Mei")),
      authService: authService, networkMonitor: networkMonitor,
      accountDeletionService: deletionService, defaults: defaults)
    await authService.report((uid: uid, email: email))
    return manager
  }

  // MARK: - Confirmation
  @Test("the confirmation names Apple's sheet for an account with Apple sign-in")
  func testPromptWithAppleSignIn() {
    let viewModel = SettingsViewModel(
      authService: StubAuthService(hasAppleSignIn: true), networkMonitor: StubNetworkMonitor(),
      requestAppleAuthorizationCode: { nil })

    #expect(viewModel.deletePrompt == .account(hasAppleSignIn: true))
  }

  @Test("the confirmation leaves Apple out for an account without Apple sign-in")
  func testPromptWithoutAppleSignIn() {
    let viewModel = SettingsViewModel(
      authService: StubAuthService(hasAppleSignIn: false), networkMonitor: StubNetworkMonitor(),
      requestAppleAuthorizationCode: { nil })

    #expect(viewModel.deletePrompt == .account(hasAppleSignIn: false))
  }

  // MARK: - Offline
  @Test("offline, deleting says there's no connection and opens no sheet")
  func testOfflineOpensNoSheet() async {
    let authService = StubAuthService(hasAppleSignIn: true)
    let deletionService = StubAccountDeletionService()
    let networkMonitor = StubNetworkMonitor()
    networkMonitor.isConnectedNow = false
    let manager = await makeSignedInManager(
      authService: authService, deletionService: deletionService, networkMonitor: networkMonitor)
    var sheetCount = 0
    let viewModel = SettingsViewModel(
      authService: authService, networkMonitor: networkMonitor,
      requestAppleAuthorizationCode: {
        sheetCount += 1
        return appleCode
      })

    await viewModel.deleteAccount(userManager: manager)

    #expect(viewModel.error == .noInternetConnection)
    #expect(sheetCount == 0)
    #expect(deletionService.deleteCount == 0)
  }

  // MARK: - Apple's sheet
  @Test("an account with Apple sign-in gets Apple's sheet, whose code revokes the Apple token")
  func testAppleSheetCodeRevokes() async {
    let authService = StubAuthService(hasAppleSignIn: true)
    let deletionService = StubAccountDeletionService()
    let networkMonitor = StubNetworkMonitor()
    let manager = await makeSignedInManager(
      authService: authService, deletionService: deletionService, networkMonitor: networkMonitor)
    let viewModel = SettingsViewModel(
      authService: authService, networkMonitor: networkMonitor,
      requestAppleAuthorizationCode: { appleCode })

    await viewModel.deleteAccount(userManager: manager)

    #expect(authService.revokedAuthorizationCodes == [appleCode])
    #expect(deletionService.deleteCount == 1)
    #expect(viewModel.error == nil)
  }

  @Test("closing Apple's sheet deletes nothing and shows nothing")
  func testClosingAppleSheetDoesNothing() async {
    let authService = StubAuthService(hasAppleSignIn: true)
    let deletionService = StubAccountDeletionService()
    let networkMonitor = StubNetworkMonitor()
    let manager = await makeSignedInManager(
      authService: authService, deletionService: deletionService, networkMonitor: networkMonitor)
    let viewModel = SettingsViewModel(
      authService: authService, networkMonitor: networkMonitor,
      requestAppleAuthorizationCode: { throw CancellationError() })

    await viewModel.deleteAccount(userManager: manager)

    #expect(viewModel.error == nil)
    #expect(authService.revokedAuthorizationCodes.isEmpty)
    #expect(deletionService.deleteCount == 0)
  }

  @Test("Apple's sheet failing deletes nothing and says the deletion failed")
  func testFailingAppleSheet() async {
    let authService = StubAuthService(hasAppleSignIn: true)
    let deletionService = StubAccountDeletionService()
    let networkMonitor = StubNetworkMonitor()
    let manager = await makeSignedInManager(
      authService: authService, deletionService: deletionService, networkMonitor: networkMonitor)
    let viewModel = SettingsViewModel(
      authService: authService, networkMonitor: networkMonitor,
      requestAppleAuthorizationCode: { throw AppError.invalidCredential })

    await viewModel.deleteAccount(userManager: manager)

    #expect(viewModel.error == .accountDeleteFailed)
    #expect(deletionService.deleteCount == 0)
  }

  @Test("Apple's sheet giving no authorization code deletes nothing and says the deletion failed")
  func testAppleSheetWithoutCode() async {
    let authService = StubAuthService(hasAppleSignIn: true)
    let deletionService = StubAccountDeletionService()
    let networkMonitor = StubNetworkMonitor()
    let manager = await makeSignedInManager(
      authService: authService, deletionService: deletionService, networkMonitor: networkMonitor)
    let viewModel = SettingsViewModel(
      authService: authService, networkMonitor: networkMonitor,
      requestAppleAuthorizationCode: { nil })

    await viewModel.deleteAccount(userManager: manager)

    #expect(viewModel.error == .accountDeleteFailed)
    #expect(deletionService.deleteCount == 0)
  }

  @Test("an account without Apple sign-in is deleted with no sheet")
  func testNoAppleSignInOpensNoSheet() async {
    let authService = StubAuthService(hasAppleSignIn: false)
    let deletionService = StubAccountDeletionService()
    let networkMonitor = StubNetworkMonitor()
    let manager = await makeSignedInManager(
      authService: authService, deletionService: deletionService, networkMonitor: networkMonitor)
    var sheetCount = 0
    let viewModel = SettingsViewModel(
      authService: authService, networkMonitor: networkMonitor,
      requestAppleAuthorizationCode: {
        sheetCount += 1
        return appleCode
      })

    await viewModel.deleteAccount(userManager: manager)

    #expect(sheetCount == 0)
    #expect(authService.revokedAuthorizationCodes.isEmpty)
    #expect(deletionService.deleteCount == 1)
  }

  // MARK: - Failure
  @Test("a deletion that fails says so")
  func testFailedDeletionShowsError() async {
    let authService = StubAuthService(hasAppleSignIn: false)
    let deletionService = StubAccountDeletionService(outcome: .failure(.unknown))
    let networkMonitor = StubNetworkMonitor()
    let manager = await makeSignedInManager(
      authService: authService, deletionService: deletionService, networkMonitor: networkMonitor)
    let viewModel = SettingsViewModel(
      authService: authService, networkMonitor: networkMonitor,
      requestAppleAuthorizationCode: { nil })

    await viewModel.deleteAccount(userManager: manager)

    #expect(viewModel.error == .accountDeleteFailed)
  }
}
