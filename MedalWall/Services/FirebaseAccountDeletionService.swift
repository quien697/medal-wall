//
//  FirebaseAccountDeletionService.swift
//  MedalWall
//
//  Created by Quien on 2026-11-25.
//

import FirebaseFunctions

/// Deletes the signed-in account on the server, behind a protocol so `UserManager` can be tested
/// against a stub.
///
/// `UserManager` takes this as `(any AccountDeletionService)? = nil` and resolves it with
/// `?? FirebaseAccountDeletionService()` inside `init`, for the same reason the repositories do.
protocol AccountDeletionService {
  /// Deletes the signed-in account's data, its files and then the account itself.
  func deleteAccount() async throws
}

final class FirebaseAccountDeletionService: AccountDeletionService {
  /// Calls the `deleteAccount` Cloud Function, which deletes the calling user's account.
  func deleteAccount() async throws {
    _ = try await Functions.functions(region: "asia-east1").httpsCallable("deleteAccount").call()
  }
}
