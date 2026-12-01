//
//  FirebaseAuthService.swift
//  MedalWall
//
//  Created by Quien on 2026-04-28.
//

import AuthenticationServices
import CryptoKit
import FirebaseAuth
import FirebaseCore
import Foundation
import GoogleSignIn
import UIKit

/// The session `UserManager` follows, behind a protocol so it can be tested against a stub.
///
/// `UserManager` takes this as `(any AuthService)? = nil` and resolves it with
/// `?? FirebaseAuthService()` inside `init`, for the same reason the repositories do.
protocol AuthService {
  /// Calls `onChange` with the signed-in account now and on every sign-in or sign-out;
  /// nil means signed out.
  func observeAuthState(
    _ onChange: @escaping @MainActor ((uid: String, email: String?)?) async -> Void)

  /// Signs out if the server no longer accepts the signed-in account, and returns whether
  /// anyone is still signed in.
  @discardableResult
  func validateSession() async -> Bool

  /// Ends the session on this device.
  func signOut() throws

  /// Hands a URL the app was opened with to Google Sign-In.
  func handleGoogleSignInURL(_ url: URL)

  /// Whether the URL is a Firebase email sign-in link.
  func isSignInLink(_ url: URL) -> Bool

  /// Signs in with an email sign-in link sent to `email`.
  func signInWithEmailLink(email: String, link: String) async throws

  /// Emails a sign-in link to `email` that opens back into the app.
  func sendSignInLink(to email: String) async throws

  /// The signed-in account's sign-in methods, read again from the server so one linked on
  /// another device shows; when that fails, the ones this device already knows.
  func signInMethods() async -> [SignInMethod]

  /// Shows Apple's sheet over `window` and, when the Apple ID picked is the one linked to the
  /// account, revokes Medal Wall's Apple tokens. Returns whether they were revoked; a closed
  /// sheet, another Apple ID or a failure returns false.
  func disconnectApple(presenting window: UIWindow) async -> Bool

  /// Disconnects Medal Wall from the Google account linked to the account, through the phone's
  /// saved Google sign-in or Google's sheet over `window`. Returns whether it was disconnected;
  /// a closed sheet, another Google account or a failure returns false.
  func disconnectGoogle(presenting window: UIWindow) async -> Bool
}

final class FirebaseAuthService: AuthService {
  static let pendingEmailSignInKey = "pendingEmailSignIn"

  // MARK: - Functions
  /// Registers a Firebase Auth state listener that reports the account to `onChange`.
  func observeAuthState(
    _ onChange: @escaping @MainActor ((uid: String, email: String?)?) async -> Void
  ) {
    _ = Auth.auth().addStateDidChangeListener { _, user in
      let account = user.map { (uid: $0.uid, email: $0.email) }
      Task {
        await onChange(account)
      }
    }
  }

  /// Ends the Firebase Auth session on this device. Needs no connection.
  func signOut() throws {
    try Auth.auth().signOut()
  }

  /// Reloads the current user from Firebase to verify the account can still be used.
  /// Signs out locally if the account was deleted or disabled — e.g. in the Firebase console.
  /// Returns whether anyone is still signed in; being offline keeps the session.
  @discardableResult
  func validateSession() async -> Bool {
    guard let user = Auth.auth().currentUser else { return false }

    do {
      try await user.reload()
    } catch let error as NSError {
      if Self.endsSession(error) {
        try? signOut()
      }
    }
    return Auth.auth().currentUser != nil
  }

  /// Whether a failed reload means the account can no longer be used on this device.
  static func endsSession(_ error: NSError) -> Bool {
    let code = AuthErrorCode(rawValue: error.code)
    return code == .userNotFound || code == .userDisabled
  }

  // MARK: - Functions -> Sign in with Email Link
  /// Emails a sign-in link to `email` that opens back into the app.
  func sendSignInLink(to email: String) async throws {
    guard let bundleID = Bundle.main.bundleIdentifier else { throw AppError.unknown }

    let authorizedDomain: String = "https://medal-wall-4697.firebaseapp.com"
    let actionCodeSettings = ActionCodeSettings()
    actionCodeSettings.url = URL(string: authorizedDomain)
    actionCodeSettings.handleCodeInApp = true
    actionCodeSettings.setIOSBundleID(bundleID)
    try await Auth.auth().sendSignInLink(
      toEmail: email,
      actionCodeSettings: actionCodeSettings
    )
  }

  /// Whether the URL is a Firebase email sign-in link.
  func isSignInLink(_ url: URL) -> Bool {
    Auth.auth().isSignIn(withEmailLink: url.absoluteString)
  }

  /// Signs in with an email sign-in link sent to `email`.
  func signInWithEmailLink(email: String, link: String) async throws {
    _ = try await Auth.auth().signIn(withEmail: email, link: link)
  }

  // MARK: - Functions -> Sign in Apple
  /// What Apple's sheet returns: the identity token and nonce Firebase signs in with, and the
  /// name Apple shares on the first sign-in only.
  struct AppleCredential {
    let idToken: String
    let rawNonce: String
    let fullName: PersonNameComponents?
  }

  /// Presents Apple's sign-in sheet over `anchor`, asking for the name and email, and returns
  /// what it gives back.
  ///
  /// Throws `CancellationError` when the user closes the sheet, as `requestGoogleTokens` does.
  /// `@MainActor` spelled out: the app target already defaults to it, but this file is also
  /// compiled into the test module, which doesn't, and Apple's sheet is UIKit.
  @MainActor
  func requestAppleCredential(
    presenting anchor: ASPresentationAnchor
  ) async throws -> AppleCredential {
    let nonce = try Self.randomNonceString()
    let request = ASAuthorizationAppleIDProvider().createRequest()
    request.requestedScopes = [.fullName, .email]
    request.nonce = Self.sha256(nonce)

    let delegate = AppleSignInDelegate(anchor: anchor)
    let controller = ASAuthorizationController(authorizationRequests: [request])
    controller.delegate = delegate
    controller.presentationContextProvider = delegate
    controller.performRequests()

    let authorization: ASAuthorization
    do {
      authorization = try await delegate.waitForAuthorization()
    } catch  where Self.isAppleCancellation(error) {
      throw CancellationError()
    }

    guard let appleIDCredential = authorization.credential as? ASAuthorizationAppleIDCredential
    else {
      throw AppError.invalidCredential
    }
    guard let identityToken = appleIDCredential.identityToken else {
      throw AppError.missingIdentityToken
    }
    guard let idToken = String(data: identityToken, encoding: .utf8) else {
      throw AppError.tokenSerializationFailed(identityToken.debugDescription)
    }

    return AppleCredential(
      idToken: idToken,
      rawNonce: nonce,
      fullName: appleIDCredential.fullName
    )
  }

  /// Whether an error is Apple's sheet reporting that the user closed it. Apple reports some
  /// closings as `.unknown` rather than `.canceled`, so both count.
  static func isAppleCancellation(_ error: Error) -> Bool {
    guard let code = (error as? ASAuthorizationError)?.code else { return false }
    return code == .canceled || code == .unknown
  }

  /// Generates a cryptographically secure random nonce string using `SecRandomCopyBytes`.
  /// The nonce is sent with the sign-in request so Apple can tie the ID token back to
  /// this specific request, preventing replay attacks.
  private static func randomNonceString(length: Int = 32) throws(AppError) -> String {
    precondition(length > 0)
    var randomBytes = [UInt8](repeating: 0, count: length)
    let errorCode = SecRandomCopyBytes(kSecRandomDefault, randomBytes.count, &randomBytes)
    guard errorCode == errSecSuccess else {
      throw AppError.nonceFailed("\(errorCode)")
    }

    let charset: [Character] = Array(
      "0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._")
    let nonce = randomBytes.map { byte in
      // Pick a random character from the set, wrapping around if needed.
      charset[Int(byte) % charset.count]
    }

    return String(nonce)
  }

  /// Returns the SHA256 hash of the given string as a hex-encoded string.
  /// The hashed nonce is sent to Apple; Firebase then re-hashes the original
  /// and compares both values to verify the response is untampered.
  private static func sha256(_ input: String) -> String {
    let inputData = Data(input.utf8)
    let hashedData = SHA256.hash(data: inputData)
    let hashString = hashedData.compactMap {
      String(format: "%02x", $0)
    }.joined()
    return hashString
  }

  /// Signs in to Firebase with the identity token and nonce from Sign in with Apple.
  @discardableResult
  func signInWithApple(
    idTokenString: String,
    rawNonce: String,
    fullName: PersonNameComponents?
  ) async throws -> AuthDataResult {
    let credential = OAuthProvider.appleCredential(
      withIDToken: idTokenString,
      rawNonce: rawNonce,
      fullName: fullName
    )

    return try await Auth.auth().signIn(with: credential)
  }

  // MARK: - Functions -> Sign in with google
  /// Hands a URL the app was opened with to Google Sign-In, which finishes its flow from it.
  func handleGoogleSignInURL(_ url: URL) {
    GIDSignIn.sharedInstance.handle(url)
  }

  /// Presents Google's sign-in sheet and returns the tokens Firebase signs in with.
  ///
  /// Throws `CancellationError` when the user closes the sheet, so callers can tell a
  /// cancel from a failure without importing GoogleSignIn.
  func requestGoogleTokens(
    presenting viewController: UIViewController
  ) async throws -> (idToken: String, accessToken: String) {
    guard let clientID = FirebaseApp.app()?.options.clientID else {
      throw AppError.signInFailed
    }

    GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: clientID)

    let result: GIDSignInResult
    do {
      result = try await GIDSignIn.sharedInstance.signIn(withPresenting: viewController)
    } catch  where Self.isGoogleCancellation(error) {
      throw CancellationError()
    }

    guard let idToken = result.user.idToken?.tokenString else {
      throw AppError.missingIdentityToken
    }

    return (idToken, result.user.accessToken.tokenString)
  }

  /// Whether an error is Google Sign-In reporting that the user closed its sheet. Casting to
  /// `GIDSignInError` checks Google's error domain, so another error that happens to share
  /// the code is not mistaken for a cancel.
  static func isGoogleCancellation(_ error: Error) -> Bool {
    (error as? GIDSignInError)?.code == .canceled
  }

  /// Signs in to Firebase with the tokens from Google Sign-In.
  @discardableResult
  func signInWithGoogle(idToken: String, accessToken: String) async throws -> AuthDataResult {
    let credential = GoogleAuthProvider.credential(withIDToken: idToken, accessToken: accessToken)

    return try await Auth.auth().signIn(with: credential)
  }

  // MARK: - Functions -> Account deletion
  /// How long reading the sign-in methods waits for the server, so a slow connection can't hold
  /// the delete confirmation back for a request's whole timeout.
  private static let reloadTimeLimit: Duration = .seconds(2)

  /// Reloads the signed-in user, so a method linked on another device or the web shows, and
  /// returns its methods. Offline, or when the reload takes longer than `reloadTimeLimit`, the
  /// methods already known are used.
  func signInMethods() async -> [SignInMethod] {
    await Self.wait(atMost: Self.reloadTimeLimit) {
      try? await Auth.auth().currentUser?.reload()
    }
    let providerIDs = Auth.auth().currentUser?.providerData.map(\.providerID) ?? []
    return Self.signInMethods(providerIDs: providerIDs)
  }

  /// Waits for `work`, but no longer than `timeout`; work still running then carries on in the
  /// background.
  static func wait(atMost timeout: Duration, for work: @escaping @Sendable () async -> Void) async {
    let finished = AsyncStream<Void> { continuation in
      let timer = Task {
        try? await Task.sleep(for: timeout)
        continuation.finish()
      }
      Task {
        await work()
        timer.cancel()
        continuation.finish()
      }
    }
    for await _ in finished {}
  }

  /// The methods behind an account's Firebase provider IDs, in `SignInMethod` order; providers
  /// the app doesn't offer are left out.
  static func signInMethods(providerIDs: [String]) -> [SignInMethod] {
    SignInMethod.allCases.filter { providerIDs.contains(providerID(of: $0)) }
  }

  /// Firebase's provider ID for `method`. An email-link account is filed under Firebase's email
  /// provider, the same one password accounts use, so its ID is `AuthProviderID.email`.
  static func providerID(of method: SignInMethod) -> String {
    switch method {
    case .email: AuthProviderID.email.rawValue
    case .apple: AuthProviderID.apple.rawValue
    case .google: AuthProviderID.google.rawValue
    }
  }

  /// Shows Apple's sheet, asking for nothing, and revokes with its authorization code. Finishing
  /// the sheet connects the phone's Apple ID to Medal Wall even when it isn't the account's own,
  /// so its code is revoked either way, but only the account's own counts as disconnected.
  /// Revoking needs the account to still exist, so it runs before the server deletion.
  @MainActor
  func disconnectApple(presenting window: UIWindow) async -> Bool {
    guard let linkedAppleID = Self.linkedAccount(.apple)?.uid else { return false }

    let request = ASAuthorizationAppleIDProvider().createRequest()
    let delegate = AppleSignInDelegate(anchor: window)
    let controller = ASAuthorizationController(authorizationRequests: [request])
    controller.delegate = delegate
    controller.presentationContextProvider = delegate
    controller.performRequests()

    guard let authorization = try? await delegate.waitForAuthorization(),
      let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
      let codeData = credential.authorizationCode,
      let authorizationCode = String(data: codeData, encoding: .utf8)
    else { return false }

    do {
      try await Auth.auth().revokeToken(withAuthorizationCode: authorizationCode)
    } catch {
      return false
    }
    return credential.user == linkedAppleID
  }

  /// Uses the phone's saved Google sign-in when it is the linked account, since Firebase's
  /// sign-out leaves it in place; otherwise Google's sheet, suggesting the linked email.
  /// Whichever account is then signed in is disconnected: a different one picked in the sheet
  /// loses the access it just granted, though only the linked one counts as disconnected. A
  /// failed disconnect signs out of GoogleSignIn, so no account is left on the phone.
  @MainActor
  func disconnectGoogle(presenting window: UIWindow) async -> Bool {
    guard let linkedAccount = Self.linkedAccount(.google),
      let clientID = FirebaseApp.app()?.options.clientID
    else { return false }

    let googleSignIn = GIDSignIn.sharedInstance
    googleSignIn.configuration = GIDConfiguration(clientID: clientID)

    var googleUser = try? await googleSignIn.restorePreviousSignIn()
    if googleUser?.userID != linkedAccount.uid {
      guard let viewController = window.rootViewController,
        let result = try? await googleSignIn.signIn(
          withPresenting: viewController, hint: linkedAccount.email)
      else { return false }
      googleUser = result.user
    }

    do {
      try await googleSignIn.disconnect()
    } catch {
      googleSignIn.signOut()
      return false
    }
    return googleUser?.userID == linkedAccount.uid
  }

  /// The signed-in account's entry for `method`'s provider: the provider's own user ID and
  /// email.
  private static func linkedAccount(_ method: SignInMethod) -> (any UserInfo)? {
    Auth.auth().currentUser?.providerData.first { $0.providerID == providerID(of: method) }
  }
}
