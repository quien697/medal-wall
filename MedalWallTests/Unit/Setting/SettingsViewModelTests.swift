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
  /// A private defaults suite per test, so a simulated sign-in never clears the email a real
  /// sign-in link was sent to in the app's own defaults.
  private let defaults: UserDefaults

  init() throws {
    let suiteName = "SettingsViewModelTests.\(UUID().uuidString)"
    defaults = try #require(UserDefaults(suiteName: suiteName))
    defaults.removePersistentDomain(forName: suiteName)
  }

  // MARK: - Support
  /// A manager with a signed-in user.
  private func makeSignedInManager(
    deletionService: StubAccountDeletionService,
    networkMonitor: StubNetworkMonitor? = nil
  ) async -> UserManager {
    let authService = StubAuthService()
    let manager = UserManager(
      repository: StubUserRepository(user: User(uid: uid, email: email, firstName: "Mei")),
      authService: authService, networkMonitor: networkMonitor ?? StubNetworkMonitor(),
      accountDeletionService: deletionService, defaults: defaults)
    await authService.report((uid: uid, email: email))
    return manager
  }

  // MARK: - Deleting
  @Test("deleting runs the account deletion and shows nothing")
  func testDeletingRunsDeletion() async {
    let deletionService = StubAccountDeletionService()
    let manager = await makeSignedInManager(deletionService: deletionService)
    let viewModel = SettingsViewModel()

    await viewModel.deleteAccount(userManager: manager)

    #expect(deletionService.deleteCount == 1)
    #expect(viewModel.error == nil)
  }

  // MARK: - Failure
  @Test("offline, deleting says there's no connection and deletes nothing")
  func testOfflineShowsNoConnection() async {
    let deletionService = StubAccountDeletionService()
    let networkMonitor = StubNetworkMonitor()
    networkMonitor.isConnectedNow = false
    let manager = await makeSignedInManager(
      deletionService: deletionService, networkMonitor: networkMonitor)
    let viewModel = SettingsViewModel()

    await viewModel.deleteAccount(userManager: manager)

    #expect(viewModel.error == .noInternetConnection)
    #expect(deletionService.deleteCount == 0)
  }

  @Test("a deletion that fails says so")
  func testFailedDeletionShowsError() async {
    let deletionService = StubAccountDeletionService(outcome: .failure(.unknown))
    let manager = await makeSignedInManager(deletionService: deletionService)
    let viewModel = SettingsViewModel()

    await viewModel.deleteAccount(userManager: manager)

    #expect(viewModel.error == .accountDeleteFailed)
  }
}
