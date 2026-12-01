//
//  DeletePrompt.swift
//  MedalWall
//
//  Created by Quien on 2026-09-17.
//

import Foundation

/// What a delete confirmation says, so the wording lives in one testable place rather
/// than at each call site.
///
/// A case carries the subject it names — user data such as a race or medal name, which is
/// interpolated and never translated, or a year the alert formats itself. Nothing else is
/// passed in: the copy belongs to the case, not to the screen raising it.
nonisolated enum DeletePrompt: Hashable, Identifiable {
  case medal(name: String)
  case race(name: String)
  case edition(year: Int)
  /// The signed-in account, with the methods it signs in with.
  case account(methods: [SignInMethod])

  /// An alert shown from an optional prompt is identified by the prompt itself.
  var id: Self { self }

  /// Names what is about to be deleted.
  var title: String {
    switch self {
    case .medal(let name), .race(let name):
      .appLocalized("Delete \(name)?")
    case .edition(let year):
      .appLocalized("Delete \(String(year)) edition?")
    case .account:
      .appLocalized("Delete account?")
    }
  }

  /// What the delete takes with it, or when it happens.
  ///
  /// A race says more than that it cannot be undone, because a race deletion reaches further
  /// than itself: `deleteRace` removes every edition first, while medals survive on purpose —
  /// they hold no reference back to the race. An edition is only staged for deletion in the
  /// race editor, so it says the delete waits for the race save, which Cancel still undoes.
  /// An account names its sign-in methods on their own line above what goes and what stays;
  /// then, when Apple or Google is linked, says they ask next and that closing them still
  /// deletes the account; then that it cannot be undone, each as its own paragraph.
  var message: String {
    switch self {
    case .race:
      .appLocalized("Deleting it also deletes all editions. Medals you've added are kept.")
    case .medal:
      .appLocalized("This can't be undone.")
    case .edition:
      .appLocalized("It's deleted when you save the race.")
    case .account(let methods):
      Self.accountMessage(methods: methods)
    }
  }

  /// The account confirmation's paragraphs. The names are joined in the app's language, not the
  /// device's, as `.appLocalized` picks the strings. The Apple and Google paragraphs are whole
  /// sentences, since "asks" and "may ask", "it" and "them" differ, and zh-TW words them
  /// differently again.
  private static func accountMessage(methods: [SignInMethod]) -> String {
    let names = methods.map(\.name)
      .formatted(.list(type: .and).locale(AppLanguage.resolvedLocale()))
    var paragraphs = [
      [
        String.appLocalized("You sign in with \(names)."),
        .appLocalized(
          """
          Your medals, photos and profile will be permanently deleted. Races you added stay for \
          other runners.
          """
        )
      ]
      .joined(separator: "\n")
    ]
    switch (methods.contains(.apple), methods.contains(.google)) {
    case (true, true):
      paragraphs.append(
        .appLocalized(
          """
          Next, Apple and Google may ask you to confirm it's you, to disconnect Medal Wall. You \
          can close them; your account is still deleted.
          """
        )
      )
    case (true, false):
      paragraphs.append(
        .appLocalized(
          """
          Next, Apple asks you to confirm it's you, to disconnect Medal Wall. You can close it; \
          your account is still deleted.
          """
        )
      )
    case (false, true):
      paragraphs.append(
        .appLocalized(
          """
          Next, Google may ask you to confirm it's you, to disconnect Medal Wall. You can close \
          it; your account is still deleted.
          """
        )
      )
    case (false, false):
      break
    }
    paragraphs.append(.appLocalized("This can't be undone."))
    return paragraphs.joined(separator: "\n\n")
  }
}
