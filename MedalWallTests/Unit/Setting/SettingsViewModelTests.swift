//
//  SettingsViewModelTests.swift
//  MedalWall
//
//  Created by Quien on 2026-11-25.
//

import Foundation
import Testing
import UIKit

@testable import MedalWall

@MainActor
struct SettingsViewModelTests {

  private let uid = "uid-new"
  private let email = "runner@example.com"
  /// A private defaults suite per test, so a simulated sign-in never clears the email a real
  /// sign-in link was sent to in the app's own defaults.
  private let defaults: UserDefaults
  /// The window the stub's sheets would present over; it is never shown.
  private let window: UIWindow

  init() throws {
    let suiteName = "SettingsViewModelTests.\(UUID().uuidString)"
    defaults = try #require(UserDefaults(suiteName: suiteName))
    defaults.removePersistentDomain(forName: suiteName)
    window = try makeTestWindow()
  }

  // MARK: - Support
  /// A manager with a signed-in user.
  private func makeSignedInManager(
    authService: StubAuthService? = nil,
    deletionService: StubAccountDeletionService,
    networkMonitor: StubNetworkMonitor? = nil
  ) async -> UserManager {
    let authService = authService ?? StubAuthService()
    let manager = UserManager(
      repository: StubUserRepository(user: User(uid: uid, email: email, firstName: "Mei")),
      authService: authService, networkMonitor: networkMonitor ?? StubNetworkMonitor(),
      accountDeletionService: deletionService, defaults: defaults)
    await authService.report((uid: uid, email: email))
    return manager
  }

  /// A view model whose sheets would present over the test's window.
  private func makeViewModel() -> SettingsViewModel {
    let window = window
    return SettingsViewModel(presentingWindow: { window })
  }

  // MARK: - Confirmation
  @Test("the delete confirmation names the account's sign-in methods")
  func testConfirmationNamesSignInMethods() async {
    let authService = StubAuthService(signInMethods: [.email, .apple])
    let manager = await makeSignedInManager(
      authService: authService, deletionService: StubAccountDeletionService())
    let viewModel = makeViewModel()

    await viewModel.loadDeletePrompt(userManager: manager)

    #expect(viewModel.deletePrompt == .account(methods: [.email, .apple]))
  }

  @Test("no confirmation shows when no sign-in method is known, as when the session just ended")
  func testNoMethodsShowsNoConfirmation() async {
    let authService = StubAuthService(signInMethods: [])
    let manager = await makeSignedInManager(
      authService: authService, deletionService: StubAccountDeletionService())
    let viewModel = makeViewModel()

    await viewModel.loadDeletePrompt(userManager: manager)

    #expect(viewModel.deletePrompt == nil)
  }

  // MARK: - Deleting
  @Test("deleting disconnects the methods the confirmation named, deletes, and shows nothing")
  func testDeletingDisconnectsAndDeletes() async {
    let authService = StubAuthService()
    let deletionService = StubAccountDeletionService()
    let manager = await makeSignedInManager(
      authService: authService, deletionService: deletionService)
    let viewModel = makeViewModel()

    await viewModel.deleteAccount(
      confirmed: .account(methods: [.email, .apple]), userManager: manager)

    #expect(authService.disconnectCalls == [.apple])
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
    let viewModel = makeViewModel()

    await viewModel.deleteAccount(confirmed: .account(methods: [.email]), userManager: manager)

    #expect(viewModel.error == .noInternetConnection)
    #expect(deletionService.deleteCount == 0)
  }

  @Test("a deletion that fails says so")
  func testFailedDeletionShowsError() async {
    let deletionService = StubAccountDeletionService(outcome: .failure(.unknown))
    let manager = await makeSignedInManager(deletionService: deletionService)
    let viewModel = makeViewModel()

    await viewModel.deleteAccount(confirmed: .account(methods: [.email]), userManager: manager)

    #expect(viewModel.error == .accountDeleteFailed)
  }
}
