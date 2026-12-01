//
//  UserManagerDeleteAccountTests.swift
//  MedalWall
//
//  Created by Quien on 2026-11-25.
//

import Foundation
import Testing
import UIKit

@testable import MedalWall

@MainActor
struct UserManagerDeleteAccountTests {

  private let uid = "uid-new"
  private let email = "runner@example.com"
  /// A private defaults suite per test, so a simulated sign-in never clears the email a real
  /// sign-in link was sent to in the app's own defaults.
  private let defaults: UserDefaults
  /// The window the stub's sheets would present over; it is never shown.
  private let window: UIWindow

  init() throws {
    let suiteName = "UserManagerDeleteAccountTests.\(UUID().uuidString)"
    defaults = try #require(UserDefaults(suiteName: suiteName))
    defaults.removePersistentDomain(forName: suiteName)
    window = try makeTestWindow()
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
  @Test("offline, deleting touches nothing, shows no sheet and says there's no connection")
  func testOfflineDeletesNothing() async {
    let authService = StubAuthService()
    let deletionService = StubAccountDeletionService()
    let networkMonitor = StubNetworkMonitor()
    networkMonitor.isConnectedNow = false
    let manager = await makeSignedInManager(
      authService: authService, deletionService: deletionService, networkMonitor: networkMonitor)

    await #expect(throws: AppError.noInternetConnection) {
      try await manager.deleteAccount(disconnecting: [.email, .apple, .google], presenting: window)
    }

    #expect(authService.disconnectCalls.isEmpty)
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

    try await manager.deleteAccount(disconnecting: [.email], presenting: window)

    #expect(isDeletingWhileDeleting)
  }

  @Test("the deleting screen is up before the first sheet")
  func testDeletingScreenBeforeSheets() async throws {
    let authService = StubAuthService()
    let manager = await makeSignedInManager(
      authService: authService, deletionService: StubAccountDeletionService())
    var isDeletingWhileDisconnecting = false
    authService.whileDisconnecting = { _ in
      isDeletingWhileDisconnecting = manager.isDeletingAccount
    }

    try await manager.deleteAccount(disconnecting: [.apple], presenting: window)

    #expect(isDeletingWhileDisconnecting)
  }

  // MARK: - Disconnecting
  @Test("Apple is disconnected before Google, and both before the account is deleted")
  func testDisconnectOrder() async throws {
    let authService = StubAuthService()
    let deletionService = StubAccountDeletionService()
    let manager = await makeSignedInManager(
      authService: authService, deletionService: deletionService)
    var disconnectedBeforeDeleting: [SignInMethod] = []
    deletionService.whileDeleting = { disconnectedBeforeDeleting = authService.disconnectCalls }

    try await manager.deleteAccount(disconnecting: [.email, .apple, .google], presenting: window)

    #expect(disconnectedBeforeDeleting == [.apple, .google])
    #expect(manager.stillConnected.isEmpty)
  }

  @Test("only the linked providers are disconnected, and none for an email-only account")
  func testOnlyLinkedProvidersDisconnect() async throws {
    let emailAuthService = StubAuthService()
    let emailDeletion = StubAccountDeletionService()
    let emailManager = await makeSignedInManager(
      authService: emailAuthService, deletionService: emailDeletion)
    let googleAuthService = StubAuthService()
    let googleManager = await makeSignedInManager(
      authService: googleAuthService, deletionService: StubAccountDeletionService())

    try await emailManager.deleteAccount(disconnecting: [.email], presenting: window)
    try await googleManager.deleteAccount(disconnecting: [.google], presenting: window)

    #expect(emailAuthService.disconnectCalls.isEmpty)
    #expect(emailDeletion.deleteCount == 1)
    #expect(googleAuthService.disconnectCalls == [.google])
  }

  @Test("a provider left connected doesn't stop the deletion, and is named once signed out")
  func testProviderLeftConnected() async throws {
    let authService = StubAuthService(disconnectsApple: false)
    let deletionService = StubAccountDeletionService()
    let manager = await makeSignedInManager(
      authService: authService, deletionService: deletionService)
    var stillConnectedWhileDeleting: [SignInMethod] = [.email]
    deletionService.whileDeleting = { stillConnectedWhileDeleting = manager.stillConnected }

    try await manager.deleteAccount(disconnecting: [.apple, .google], presenting: window)

    #expect(authService.disconnectCalls == [.apple, .google])
    #expect(deletionService.deleteCount == 1)
    #expect(authService.signOutCount == 1)
    #expect(stillConnectedWhileDeleting.isEmpty)
    #expect(manager.stillConnected == [.apple])
  }

  @Test("with no window to show the sheets over, the providers stay connected")
  func testNoWindowLeavesProvidersConnected() async throws {
    let authService = StubAuthService()
    let deletionService = StubAccountDeletionService()
    let manager = await makeSignedInManager(
      authService: authService, deletionService: deletionService)

    try await manager.deleteAccount(disconnecting: [.apple, .google], presenting: nil)

    #expect(authService.disconnectCalls.isEmpty)
    #expect(deletionService.deleteCount == 1)
    #expect(manager.stillConnected == [.apple, .google])
  }

  @Test("signing in again clears what a deletion left connected")
  func testSignInClearsStillConnected() async throws {
    let authService = StubAuthService(disconnectsGoogle: false)
    let manager = await makeSignedInManager(
      authService: authService, deletionService: StubAccountDeletionService())
    try await manager.deleteAccount(disconnecting: [.google], presenting: window)
    await authService.report(nil)

    await authService.report((uid: "uid-other", email: email))

    #expect(manager.stillConnected.isEmpty)
  }

  @Test("the account's sign-in methods come from the auth service")
  func testSignInMethods() async {
    let authService = StubAuthService(signInMethods: [.email, .google])
    let manager = await makeSignedInManager(
      authService: authService, deletionService: StubAccountDeletionService())

    #expect(await manager.signInMethods() == [.email, .google])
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

    try await manager.deleteAccount(disconnecting: [.email], presenting: window)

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

    try await manager.deleteAccount(disconnecting: [.email], presenting: window)

    #expect(await repository.createdUsers.isEmpty)
  }

  // MARK: - Done
  @Test("a deleted account signs out, and the deleting screen stays until the sign-out arrives")
  func testDeletedAccountSignsOut() async throws {
    let authService = StubAuthService()
    let deletionService = StubAccountDeletionService()
    let manager = await makeSignedInManager(
      authService: authService, deletionService: deletionService)

    try await manager.deleteAccount(disconnecting: [.email], presenting: window)

    #expect(authService.signOutCount == 1)
    #expect(manager.isDeletingAccount)
    await authService.report(nil)
    #expect(!manager.isDeletingAccount)
    #expect(manager.sessionState == .signedOut)
  }

  // MARK: - Failure
  @Test("a failed deletion keeps the user signed in, says so, and names nothing as connected")
  func testFailedDeletionKeepsUserSignedIn() async {
    let authService = StubAuthService(disconnectsApple: false)
    let deletionService = StubAccountDeletionService(outcome: .failure(.unknown))
    let manager = await makeSignedInManager(
      authService: authService, deletionService: deletionService)

    await #expect(throws: AppError.accountDeleteFailed) {
      try await manager.deleteAccount(disconnecting: [.apple], presenting: window)
    }

    #expect(authService.signOutCount == 0)
    #expect(!manager.isDeletingAccount)
    #expect(manager.sessionState == .ready)
    #expect(manager.stillConnected.isEmpty)
  }

  @Test("a deletion whose reply was lost, with the account gone, still names what's connected")
  func testLostReplyWithAccountGoneReportsNothing() async throws {
    let authService = StubAuthService(validationEndsSession: true, disconnectsApple: false)
    let deletionService = StubAccountDeletionService(outcome: .failure(.unknown))
    let manager = await makeSignedInManager(
      authService: authService, deletionService: deletionService)

    try await manager.deleteAccount(disconnecting: [.apple], presenting: window)

    #expect(manager.isDeletingAccount)
    #expect(manager.stillConnected == [.apple])
  }
}
