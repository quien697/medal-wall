//
//  StubAuthService.swift
//  MedalWall
//
//  Created by Quien on 2026-10-03.
//

import Foundation

@testable import MedalWall

/// Scriptable `AuthService` so session flows can be tested without Firebase Auth.
///
/// A `@MainActor` class rather than an actor: `observeAuthState` and the URL checks are
/// synchronous, and an actor cannot witness a synchronous requirement.
@MainActor
final class StubAuthService: AuthService {

  // MARK: - Script
  private var onAuthStateChange: (@MainActor ((uid: String, email: String?)?) async -> Void)?
  /// Whether every URL counts as an email sign-in link.
  private let treatsURLsAsSignInLinks: Bool
  /// What signing in with an email link does: succeed, or throw the error.
  private let emailLinkOutcome: Result<Void, AppError>
  /// What sending a sign-in link does: succeed, or throw the error.
  private let sendLinkOutcome: Result<Void, AppError>
  /// Whether the account has Apple sign-in.
  private let hasAppleSignInResult: Bool
  /// What revoking the Apple token does: succeed, or throw the error.
  private let revokeOutcome: Result<Void, AppError>
  /// Whether checking the session finds the account gone, as after a server-side deletion.
  private let validationEndsSession: Bool
  /// Runs while the Apple token is being revoked, as if the test looked at the app meanwhile.
  var whileRevoking: (@MainActor () async -> Void)?
  /// Runs while a sign-in link is being sent, as if the user acted mid-send.
  var whileSendingLink: (@MainActor () async -> Void)?
  /// Runs while an email-link sign-in is in flight, as if something else happened meanwhile.
  var whileSigningInWithEmailLink: (@MainActor () async -> Void)?

  // MARK: - Recorded calls
  private(set) var emailLinkSignInEmails: [String] = []
  private(set) var sentLinkEmails: [String] = []
  private(set) var signOutCount = 0
  private(set) var revokedAuthorizationCodes: [String] = []

  // MARK: - Init
  init(
    treatsURLsAsSignInLinks: Bool = false,
    emailLinkOutcome: Result<Void, AppError> = .success(()),
    sendLinkOutcome: Result<Void, AppError> = .success(()),
    hasAppleSignIn: Bool = false,
    revokeOutcome: Result<Void, AppError> = .success(()),
    validationEndsSession: Bool = false
  ) {
    self.treatsURLsAsSignInLinks = treatsURLsAsSignInLinks
    self.emailLinkOutcome = emailLinkOutcome
    self.sendLinkOutcome = sendLinkOutcome
    self.hasAppleSignInResult = hasAppleSignIn
    self.revokeOutcome = revokeOutcome
    self.validationEndsSession = validationEndsSession
  }

  // MARK: - Script control
  /// Reports a sign-in, or a sign-out when `account` is nil, as Firebase Auth does, and
  /// waits until the observer has handled it.
  func report(_ account: (uid: String, email: String?)?) async {
    await onAuthStateChange?(account)
  }

  // MARK: - AuthService
  func observeAuthState(
    _ onChange: @escaping @MainActor ((uid: String, email: String?)?) async -> Void
  ) {
    onAuthStateChange = onChange
  }

  func validateSession() async -> Bool { !validationEndsSession }

  func signOut() throws {
    signOutCount += 1
  }

  func handleGoogleSignInURL(_ url: URL) {}

  func isSignInLink(_ url: URL) -> Bool { treatsURLsAsSignInLinks }

  func signInWithEmailLink(email: String, link: String) async throws {
    await recordEmailLinkSignIn(email)
    await runWhileSigningInWithEmailLink()
    try emailLinkOutcome.get()
  }

  func sendSignInLink(to email: String) async throws {
    await recordSentLink(email)
    await runWhileSendingLink()
    try sendLinkOutcome.get()
  }

  func hasAppleSignIn() -> Bool { hasAppleSignInResult }

  func revokeAppleToken(authorizationCode: String) async throws {
    await recordRevoke(authorizationCode)
    try revokeOutcome.get()
  }

  // MARK: - Recording
  /// Records an email-link sign-in on the main actor: the async requirement's witness runs
  /// nonisolated, so it cannot append to the stub's state directly.
  private func recordEmailLinkSignIn(_ email: String) {
    emailLinkSignInEmails.append(email)
  }

  /// Records a sent link on the main actor, for the same reason as `recordEmailLinkSignIn`.
  private func recordSentLink(_ email: String) {
    sentLinkEmails.append(email)
  }

  /// Records a revoke and runs `whileRevoking` on the main actor, for the same reason as
  /// `recordEmailLinkSignIn`.
  private func recordRevoke(_ authorizationCode: String) async {
    revokedAuthorizationCodes.append(authorizationCode)
    await whileRevoking?()
  }

  /// Runs `whileSendingLink` on the main actor, for the same reason as `recordEmailLinkSignIn`.
  private func runWhileSendingLink() async {
    await whileSendingLink?()
  }

  /// Runs `whileSigningInWithEmailLink` on the main actor, for the same reason as
  /// `recordEmailLinkSignIn`.
  private func runWhileSigningInWithEmailLink() async {
    await whileSigningInWithEmailLink?()
  }
}
