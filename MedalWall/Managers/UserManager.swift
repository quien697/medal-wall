//
//  UserManager.swift
//  MedalWall
//
//  Created by Quien on 2026-03-07.
//

import SwiftUI

@Observable
final class UserManager {
  // MARK: - Properties
  private let repository: any UserRepository
  private let authService: any AuthService
  private let networkMonitor: any NetworkMonitor
  private let storageService: any PhotoStorage
  private let accountDeletionService: any AccountDeletionService
  private let defaults: UserDefaults
  private var currentUserEmail: String?
  /// Why the profile could not load; nil while it is loading or once it has.
  private(set) var profileLoadError: AppError?
  /// Whether `currentUser` was read from the phone's copy rather than the server. Such a
  /// profile may be older than the server's, so it is shown but never written.
  private var isProfileFromCache = false
  /// An email sign-in link that opened the app before the session was known, kept until it is.
  private var pendingSignInLink: String?
  private(set) var currentUserID: String?
  private(set) var currentUser: User?
  private(set) var isLoadingAuth = true
  /// Whether the account is being deleted, so the deleting screen covers the app. It stays
  /// true until the sign-out that follows reaches the manager, so the login screen takes over
  /// from it directly.
  private(set) var isDeletingAccount = false
  /// A sign-in that failed outside the login screen's own buttons — an email sign-in link
  /// opened from Mail. The login screen shows it and resets it to nil.
  var signInError: AppError?
  /// The providers a completed deletion left connected. The login screen tells the user where
  /// to remove Medal Wall from each and resets it to empty.
  var stillConnected: [SignInMethod] = []

  // MARK: - Computed
  /// Whether the profile may be edited: only once it has come from the server.
  var canEditProfile: Bool { currentUser != nil && !isProfileFromCache }

  /// Whether a signed-in user's profile is on its way: neither loaded nor failed. A retry
  /// clears `profileLoadError` as it starts, so the profile counts as loading again.
  var isProfileLoading: Bool {
    currentUserID != nil && currentUser == nil && profileLoadError == nil
  }

  /// Whether the profile could not load, so the You tab shows its empty state instead.
  var isProfileUnavailable: Bool {
    currentUser == nil && profileLoadError != nil
  }

  /// The user the You tab's header shows: the placeholder while bones stand in for the profile,
  /// the loaded profile otherwise.
  var displayedUser: User? {
    isProfileLoading ? .placeholder : currentUser
  }

  /// Which root screen the app shows. A signed-in user reaches the app as soon as the session
  /// is known; their profile loads inside it.
  var sessionState: SessionState {
    if isLoadingAuth { return .loading }
    return currentUserID == nil ? .signedOut : .ready
  }

  // MARK: - Init
  init(
    repository: (any UserRepository)? = nil,
    authService: (any AuthService)? = nil,
    networkMonitor: (any NetworkMonitor)? = nil,
    storageService: (any PhotoStorage)? = nil,
    accountDeletionService: (any AccountDeletionService)? = nil,
    defaults: UserDefaults = .standard
  ) {
    self.defaults = defaults
    self.repository = repository ?? UserFirestoreRepository()
    self.authService = authService ?? FirebaseAuthService()
    self.networkMonitor = networkMonitor ?? NWPathNetworkMonitor()
    self.storageService = storageService ?? StorageService()
    self.accountDeletionService = accountDeletionService ?? FirebaseAccountDeletionService()
    self.authService.observeAuthState { [weak self] account in
      await self?.authStateDidChange(account)
    }
    self.networkMonitor.observe { [weak self] isConnected in
      await self?.connectivityDidChange(isConnected)
    }
  }

  // MARK: - Functions
  /// Validates the current Firebase session, signing out if the token is invalid, and
  /// loads the profile again if it couldn't load or came from the phone's copy.
  func validateSession() async {
    await authService.validateSession()
    await reloadProfileIfNeeded()
  }

  /// Completes a sign-in from a URL the app was opened with — a Google Sign-In redirect or
  /// a Firebase email sign-in link. An email link opened while someone is signed in is ignored,
  /// so an old link can neither switch accounts nor leave an error for the next login screen.
  /// A link that arrives before the session is known waits until it is.
  func handleOpenURL(_ url: URL) async {
    authService.handleGoogleSignInURL(url)
    guard currentUserID == nil, authService.isSignInLink(url) else { return }
    guard !isLoadingAuth else {
      pendingSignInLink = url.absoluteString
      return
    }

    await handleEmailLink(url.absoluteString)
  }

  /// Signs the current user out of Firebase.
  func signOut() throws {
    try authService.signOut()
  }

  /// Deletes the signed-in account on the server, then signs out. Fails at once when offline,
  /// before any sheet. The account's sign-in methods are read again under the deleting screen,
  /// then Apple, then Google, when linked, are disconnected, with their sheets over the deleting
  /// screen: Firebase can only revoke for an account that still exists. Each is best effort,
  /// and one left connected goes in `stillConnected` once the deletion is done. A connection
  /// lost during the sheets fails the same way, before the server is asked, so the user isn't
  /// told data may be gone. Any other failure leaves the user signed in and throws
  /// `accountDeleteFailed`, unless the session check after it finds the account already gone,
  /// as when the server deleted it but its reply was lost; that counts as done and reports
  /// nothing.
  func deleteAccount(presenting window: UIWindow?) async throws {
    guard await networkMonitor.isConnected() else { throw AppError.noInternetConnection }

    isDeletingAccount = true
    let methods = await authService.signInMethods()
    var leftConnected: [SignInMethod] = []
    for provider in [SignInMethod.apple, .google] where methods.contains(provider) {
      if await !disconnect(provider, presenting: window) {
        leftConnected.append(provider)
      }
    }
    guard await networkMonitor.isConnected() else {
      isDeletingAccount = false
      throw AppError.noInternetConnection
    }
    do {
      try await accountDeletionService.deleteAccount()
      try authService.signOut()
      stillConnected = leftConnected
    } catch {
      guard await authService.validateSession() else {
        stillConnected = leftConnected
        return
      }
      isDeletingAccount = false
      throw AppError.accountDeleteFailed
    }
  }

  /// Persists an updated profile to Firestore, uploading a new photo's checked JPEG to Storage
  /// first if provided.
  /// A removed or replaced photo is deleted only once the save succeeds, so a failed save never
  /// leaves the profile pointing at a deleted file; a photo uploaded for a failed save is deleted.
  func updateUser(_ user: User, photoData: Data? = nil) async throws {
    var updatedUser = user
    let previousPhotoUrl = currentUser?.photoUrl
    var uploadedPhotoUrl: String?
    if let photoData {
      uploadedPhotoUrl = try await storageService.uploadUserAvatar(
        uid: user.uid, jpegData: photoData)
      updatedUser.photoUrl = uploadedPhotoUrl
    }
    do {
      try await repository.updateUser(updatedUser)
    } catch {
      if let uploadedPhotoUrl {
        try? await storageService.deletePhoto(url: uploadedPhotoUrl, ownedBy: .user(uid: user.uid))
      }
      throw error
    }
    self.currentUser = updatedUser
    if let previousPhotoUrl, previousPhotoUrl != updatedUser.photoUrl {
      try? await storageService.deletePhoto(url: previousPhotoUrl, ownedBy: .user(uid: user.uid))
    }
  }

  // MARK: - Private Functions
  /// Completes an email link sign-in using the URL opened by the user, reporting a failure
  /// in `signInError`. The saved email is kept after a failure so the link can be tried again.
  /// A failure is not reported once someone is signed in, such as by the same link opened
  /// twice, so no error waits for the next login screen.
  private func handleEmailLink(_ link: String) async {
    guard let email = defaults.string(forKey: FirebaseAuthService.pendingEmailSignInKey) else {
      signInError = .emailLinkFromAnotherDevice
      return
    }
    do {
      try await authService.signInWithEmailLink(email: email, link: link)
      defaults.removeObject(forKey: FirebaseAuthService.pendingEmailSignInKey)
    } catch {
      guard currentUserID == nil else { return }
      signInError = .emailLinkSignInFailed
    }
  }

  /// Follows a sign-in or sign-out reported by `authService`, then loads the new account's
  /// profile. A sign-in, by any method, drops any link error still waiting for the login
  /// screen and forgets the email a link was sent to, so an unused link can't sign in after a
  /// later sign-out. A link held from launch is used only when nobody is signed in.
  private func authStateDidChange(_ account: (uid: String, email: String?)?) async {
    if account != nil {
      signInError = nil
      stillConnected = []
      defaults.removeObject(forKey: FirebaseAuthService.pendingEmailSignInKey)
    }
    isDeletingAccount = false
    currentUserID = account?.uid
    currentUserEmail = account?.email
    currentUser = nil
    profileLoadError = nil
    isProfileFromCache = false
    isLoadingAuth = false
    let heldLink = pendingSignInLink
    pendingSignInLink = nil
    guard account != nil else {
      if let heldLink { await handleEmailLink(heldLink) }
      return
    }

    await loadProfile()
  }

  /// Whether `provider` was disconnected. Without a window its sheet can't show, so it stays
  /// connected.
  private func disconnect(_ provider: SignInMethod, presenting window: UIWindow?) async -> Bool {
    guard let window else { return false }

    switch provider {
    case .apple: return await authService.disconnectApple(presenting: window)
    case .google: return await authService.disconnectGoogle(presenting: window)
    case .email: return true
    }
  }

  /// Loads the signed-in user's profile, creating it on first sign-in once the session check
  /// finds the account still exists, so a device still signed in to a deleted account can't
  /// bring its profile back. When it can't load, no profile stands in for it: `currentUser`
  /// stays nil and `profileLoadError` says why. A result that arrives after the account has
  /// changed is dropped.
  private func loadProfile() async {
    guard let uid = currentUserID else { return }
    let email = currentUserEmail

    profileLoadError = nil
    do {
      let profile: User
      let isFromCache: Bool
      if let fetched = try await repository.fetchUser(uid: uid) {
        profile = fetched.user
        isFromCache = fetched.isFromCache
      } else {
        guard await authService.validateSession() else { return }
        profile = User(uid: uid, email: email)
        try await repository.createUser(profile)
        isFromCache = false
      }
      guard currentUserID == uid else { return }
      currentUser = profile
      isProfileFromCache = isFromCache
    } catch {
      guard currentUserID == uid else { return }
      profileLoadError = error as? AppError ?? .unknown
    }
  }

  /// Once the device is back online, loads the profile again if it couldn't load or came
  /// from the phone's copy.
  private func connectivityDidChange(_ isConnected: Bool) async {
    guard isConnected else { return }

    await reloadProfileIfNeeded()
  }

  /// Loads the profile again if the last attempt failed, or replaces the phone's copy with
  /// the server's. Never while the account is being deleted, which would create it again.
  private func reloadProfileIfNeeded() async {
    guard !isDeletingAccount, isProfileUnavailable || isProfileFromCache else { return }

    await loadProfile()
  }
}

// MARK: - SessionState
extension UserManager {
  /// The root screens the app moves between as the session loads.
  enum SessionState {
    /// Working out who is signed in.
    case loading
    case signedOut
    case ready
  }
}
