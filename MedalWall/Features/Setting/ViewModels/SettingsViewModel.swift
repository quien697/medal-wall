//
//  SettingsViewModel.swift
//  MedalWall
//
//  Created by Quien on 2026-11-25.
//

import Foundation

/// `@MainActor` spelled out: the app target already defaults to it, but this file is also compiled
/// into the test module, which doesn't, and `UserManager` is main-actor.
@MainActor
@Observable
final class SettingsViewModel {
  // MARK: - Properties
  var error: AppError?

  // MARK: - Functions
  /// Deletes the account once the user has confirmed, and holds what went wrong in `error`.
  func deleteAccount(userManager: UserManager) async {
    do {
      try await userManager.deleteAccount()
    } catch {
      self.error = error as? AppError ?? .accountDeleteFailed
    }
  }
}
