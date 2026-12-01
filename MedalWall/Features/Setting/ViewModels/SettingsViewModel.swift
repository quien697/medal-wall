//
//  SettingsViewModel.swift
//  MedalWall
//
//  Created by Quien on 2026-11-25.
//

import UIKit

/// `@MainActor` spelled out: the app target already defaults to it, but this file is also compiled
/// into the test module, which doesn't, and `UserManager` is main-actor.
@MainActor
@Observable
final class SettingsViewModel {
  // MARK: - Properties
  var error: AppError?
  /// The delete confirmation, naming the sign-in methods just read; nil while it isn't shown.
  var deletePrompt: DeletePrompt?
  private var isLoadingDeletePrompt = false
  /// The window Apple's and Google's sheets present over.
  private let presentingWindow: @MainActor () -> UIWindow?

  // MARK: - Init
  init(presentingWindow: @escaping @MainActor () -> UIWindow? = SettingsViewModel.keyWindow) {
    self.presentingWindow = presentingWindow
  }

  // MARK: - Functions
  /// Reads the account's sign-in methods and holds the confirmation that names them.
  /// Taps while the methods load are ignored. No method known means the session has just
  /// ended and the login screen is about to replace Settings, so nothing shows.
  func loadDeletePrompt(userManager: UserManager) async {
    guard !isLoadingDeletePrompt else { return }

    isLoadingDeletePrompt = true
    defer { isLoadingDeletePrompt = false }
    let methods = await userManager.signInMethods()
    deletePrompt = methods.isEmpty ? nil : .account(methods: methods)
  }

  /// Deletes the account once the user has confirmed `prompt`, disconnecting the methods it
  /// named, and holds what went wrong in `error`.
  func deleteAccount(confirmed prompt: DeletePrompt, userManager: UserManager) async {
    guard case .account(let methods) = prompt else { return }

    do {
      try await userManager.deleteAccount(
        disconnecting: methods, presenting: presentingWindow())
    } catch {
      self.error = error as? AppError ?? .accountDeleteFailed
    }
  }

  /// The foreground scene's key window.
  static func keyWindow() -> UIWindow? {
    let windowScene =
      UIApplication.shared.connectedScenes.first(where: {
        $0.activationState == .foregroundActive
      }) as? UIWindowScene
    return windowScene?.windows.first(where: { $0.isKeyWindow })
  }
}
