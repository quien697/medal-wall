//
//  StubAccountDeletionService.swift
//  MedalWall
//
//  Created by Quien on 2026-11-25.
//

import Foundation

@testable import MedalWall

/// Scriptable `AccountDeletionService` so account deletion can be tested without Cloud Functions.
///
/// A `@MainActor` class for the same reason as `StubAuthService`.
@MainActor
final class StubAccountDeletionService: AccountDeletionService {

  // MARK: - Script
  /// What deleting the account does: succeed, or throw the error.
  private let outcome: Result<Void, AppError>
  /// Runs while the deletion is in flight, as if the test looked at the app meanwhile.
  var whileDeleting: (@MainActor () async -> Void)?

  // MARK: - Recorded calls
  private(set) var deleteCount = 0

  // MARK: - Init
  init(outcome: Result<Void, AppError> = .success(())) {
    self.outcome = outcome
  }

  // MARK: - AccountDeletionService
  func deleteAccount() async throws {
    await recordDelete()
    try outcome.get()
  }

  // MARK: - Recording
  /// Records a deletion and runs `whileDeleting` on the main actor, for the same reason as
  /// `StubAuthService.recordEmailLinkSignIn`.
  private func recordDelete() async {
    deleteCount += 1
    await whileDeleting?()
  }
}
