//
//  SettingsViewModel.swift
//  MedalWall
//
//  Created by Quien on 2026-11-25.
//

import AuthenticationServices
import Foundation

/// `@MainActor` spelled out: the app target already defaults to it, but this file is also compiled
/// into the test module, which doesn't, and Apple's sheet is UIKit.
@MainActor
@Observable
final class SettingsViewModel {
  // MARK: - State
  var error: AppError?

  // MARK: - Dependencies
  private let authService: any AuthService
  private let networkMonitor: any NetworkMonitor
  /// Presents Apple's sheet and returns its authorization code, throwing `CancellationError`
  /// when the user closes it.
  private let requestAppleAuthorizationCode: @MainActor () async throws -> String?

  // MARK: - Init
  init(
    authService: (any AuthService)? = nil,
    networkMonitor: (any NetworkMonitor)? = nil,
    requestAppleAuthorizationCode: (@MainActor () async throws -> String?)? = nil
  ) {
    self.authService = authService ?? FirebaseAuthService()
    self.networkMonitor = networkMonitor ?? NWPathNetworkMonitor()
    self.requestAppleAuthorizationCode =
      requestAppleAuthorizationCode ?? Self.presentAppleSheet
  }

  // MARK: - Computed
  /// The confirmation shown before deleting the account.
  var deletePrompt: DeletePrompt {
    .account(hasAppleSignIn: authService.hasAppleSignIn())
  }

  // MARK: - Functions
  /// Deletes the account once the user has confirmed. An account with Apple sign-in first goes
  /// through Apple's sheet, whose authorization code lets the app revoke its Apple token; closing
  /// the sheet stops here with nothing to report. Offline, no sheet opens and nothing is deleted.
  func deleteAccount(userManager: UserManager) async {
    guard await networkMonitor.isConnected() else {
      error = .noInternetConnection
      return
    }

    var appleAuthorizationCode: String?
    if authService.hasAppleSignIn() {
      do {
        guard let code = try await requestAppleAuthorizationCode() else {
          error = .accountDeleteFailed
          return
        }
        appleAuthorizationCode = code
      } catch is CancellationError {
        return
      } catch {
        self.error = .accountDeleteFailed
        return
      }
    }

    do {
      try await userManager.deleteAccount(appleAuthorizationCode: appleAuthorizationCode)
    } catch {
      self.error = error as? AppError ?? .accountDeleteFailed
    }
  }

  /// Presents Apple's sheet, asking for nothing, over the foreground scene's key window, and
  /// returns its authorization code.
  private static func presentAppleSheet() async throws -> String? {
    let windowScene =
      UIApplication.shared.connectedScenes.first(where: {
        $0.activationState == .foregroundActive
      }) as? UIWindowScene
    guard let keyWindow = windowScene?.windows.first(where: { $0.isKeyWindow }) else {
      throw AppError.accountDeleteFailed
    }

    let credential = try await FirebaseAuthService().requestAppleCredential(
      presenting: keyWindow,
      scopes: []
    )
    return credential.authorizationCode
  }
}
