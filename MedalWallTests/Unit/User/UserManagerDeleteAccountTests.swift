//
//  UserManagerDeleteAccountTests.swift
//  MedalWall
//
//  Created by Quien on 2026-11-25.
//

import Foundation
import Testing

@testable import MedalWall

@MainActor
struct UserManagerDeleteAccountTests {

  private let uid = "uid-new"
  private let email = "runner@example.com"
  /// A private defaults suite per test, so a simulated sign-in never clears the email a real
  /// sign-in link was sent to in the app's own defaults.
  private let defaults: UserDefaults

  init() throws {
    let suiteName = "UserManagerDeleteAccountTests.\(UUID().uuidString)"
    defaults = try #require(UserDefaults(suiteName: suiteName))
    defaults.removePersistentDomain(forName: suiteName)
  }

  // MARK: - Support
  /// A manager with a signed-in user whose profile has loaded.
  private func makeSignedInManager(
    authService: StubAuthService,
    deletionService: StubAccountDeletionService,
    networkMonitor: StubNetworkMonitor? = nil,
    repository: StubUserRepository? = nil
  ) async -> UserManager {
    let manager = UserManager(
      repository: repository ?? StubUserRepository(user: makeProfile()),
      authService: authService, networkMonitor: networkMonitor ?? StubNetworkMonitor(),
      accountDeletionService: deletionService, defaults: defaults)
    await authService.report((uid: uid, email: email))
    return manager
  }

  private func makeProfile() -> User {
    User(uid: uid, email: email, firstName: "Mei")
  }

  // MARK: - Offline
  @Test("offline, deleting touches nothing and says there's no connection")
  func testOfflineDeletesNothing() async {
    let authService = StubAuthService()
    let deletionService = StubAccountDeletionService()
    let networkMonitor = StubNetworkMonitor()
    networkMonitor.isConnectedNow = false
    let manager = await makeSignedInManager(
      authService: authService, deletionService: deletionService, networkMonitor: networkMonitor)

    await #expect(throws: AppError.noInternetConnection) {
      try await manager.deleteAccount()
    }

    #expect(deletionService.deleteCount == 0)
    #expect(authService.signOutCount == 0)
    #expect(!manager.isDeletingAccount)
  }

  // MARK: - Deleting screen
  @Test("the deleting screen covers the app while the account is deleted")
  func testDeletingScreenDuringDeletion() async throws {
    let authService = StubAuthService()
    let deletionService = StubAccountDeletionService()
    let manager = await makeSignedInManager(
      authService: authService, deletionService: deletionService)
    var isDeletingWhileDeleting = false
    deletionService.whileDeleting = { isDeletingWhileDeleting = manager.isDeletingAccount }

    try await manager.deleteAccount()

    #expect(isDeletingWhileDeleting)
  }

  // MARK: - Profile during deletion
  @Test("a connection change while the account is deleted doesn't bring the profile back")
  func testReconnectDuringDeletionCreatesNoProfile() async throws {
    let authService = StubAuthService()
    let deletionService = StubAccountDeletionService()
    let networkMonitor = StubNetworkMonitor()
    let repository = StubUserRepository(user: makeProfile(), fetchesFromCache: true)
    let manager = await makeSignedInManager(
      authService: authService, deletionService: deletionService, networkMonitor: networkMonitor,
      repository: repository)
    deletionService.whileDeleting = {
      await repository.removeUser()
      await repository.setFetchesFromCache(false)
      await networkMonitor.report(isConnected: true)
    }

    try await manager.deleteAccount()

    #expect(await repository.createdUsers.isEmpty)
  }

  @Test("coming back to the app while the account is deleted doesn't bring the profile back")
  func testForegroundDuringDeletionCreatesNoProfile() async throws {
    let authService = StubAuthService()
    let deletionService = StubAccountDeletionService()
    let repository = StubUserRepository(user: makeProfile(), fetchesFromCache: true)
    let manager = await makeSignedInManager(
      authService: authService, deletionService: deletionService, repository: repository)
    deletionService.whileDeleting = {
      await repository.removeUser()
      await repository.setFetchesFromCache(false)
      await manager.validateSession()
    }

    try await manager.deleteAccount()

    #expect(await repository.createdUsers.isEmpty)
  }

  // MARK: - Done
  @Test("a deleted account signs out, and the deleting screen stays until the sign-out arrives")
  func testDeletedAccountSignsOut() async throws {
    let authService = StubAuthService()
    let deletionService = StubAccountDeletionService()
    let manager = await makeSignedInManager(
      authService: authService, deletionService: deletionService)

    try await manager.deleteAccount()

    #expect(authService.signOutCount == 1)
    #expect(manager.isDeletingAccount)
    await authService.report(nil)
    #expect(!manager.isDeletingAccount)
    #expect(manager.sessionState == .signedOut)
  }

  // MARK: - Failure
  @Test("a failed deletion keeps the user signed in and says the deletion failed")
  func testFailedDeletionKeepsUserSignedIn() async {
    let authService = StubAuthService()
    let deletionService = StubAccountDeletionService(outcome: .failure(.unknown))
    let manager = await makeSignedInManager(
      authService: authService, deletionService: deletionService)

    await #expect(throws: AppError.accountDeleteFailed) {
      try await manager.deleteAccount()
    }

    #expect(authService.signOutCount == 0)
    #expect(!manager.isDeletingAccount)
    #expect(manager.sessionState == .ready)
  }

  @Test("a deletion whose reply was lost, with the account gone, reports nothing")
  func testLostReplyWithAccountGoneReportsNothing() async throws {
    let authService = StubAuthService(validationEndsSession: true)
    let deletionService = StubAccountDeletionService(outcome: .failure(.unknown))
    let manager = await makeSignedInManager(
      authService: authService, deletionService: deletionService)

    try await manager.deleteAccount()

    #expect(manager.isDeletingAccount)
  }
}
