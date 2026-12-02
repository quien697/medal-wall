//
//  StillConnectedNotice.swift
//  MedalWall
//
//  Created by Quien on 2026-12-01.
//

import Foundation

/// What the login screen says after a deletion that left Apple or Google connected, and where
/// the user removes Medal Wall from each.
nonisolated struct StillConnectedNotice: Equatable, Identifiable {
  let title: String
  let message: String

  /// An alert shown from an optional notice is identified by what it says.
  var id: String { message }

  /// Nil when neither Apple nor Google is among `providers`. Both left connected share one
  /// message, Apple first, each with its own line.
  init?(providers: [SignInMethod]) {
    switch (providers.contains(.apple), providers.contains(.google)) {
    case (true, true):
      message = [
        .appLocalized("Your account is deleted, but Medal Wall is still connected to:"),
        .appLocalized("Apple Account: Settings › your name › Sign in with Apple"),
        .appLocalized("Google Account: myaccount.google.com › Linked apps › Medal Wall")
      ]
      .joined(separator: "\n\n")
    case (true, false):
      message = .appLocalized(
        """
        Your account is deleted, but Medal Wall is still connected to your Apple Account. To \
        remove it: Settings › your name › Sign in with Apple.
        """
      )
    case (false, true):
      message = .appLocalized(
        """
        Your account is deleted, but Medal Wall is still connected to your Google Account. To \
        remove it: myaccount.google.com › Linked apps › Medal Wall.
        """
      )
    case (false, false):
      return nil
    }
    title = .appLocalized("Medal Wall is still connected")
  }
}
