//
//  SignInMethod.swift
//  MedalWall
//
//  Created by Quien on 2026-12-01.
//

import Foundation

/// A way to sign in to an account, in the order the delete confirmation names them.
nonisolated enum SignInMethod: CaseIterable {
  case email, apple, google

  /// The method's name in the delete confirmation. Apple and Google are names, never
  /// translated.
  var name: String {
    switch self {
    case .email: .appLocalized("email")
    case .apple: "Apple"
    case .google: "Google"
    }
  }
}
