//
//  SignInMethod.swift
//  MedalWall
//
//  Created by Quien on 2026-12-01.
//

import Foundation

/// A way to sign in to an account, in the order a deletion handles them.
nonisolated enum SignInMethod: CaseIterable {
  case email, apple, google
}
