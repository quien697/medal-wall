//
//  FirebaseAuthServiceTests.swift
//  MedalWall
//
//  Created by Quien on 2026-10-03.
//

import FirebaseAuth
import Foundation
import Testing

@testable import MedalWall

/// Covers the decisions made in Swift rather than by Firebase Auth or Google Sign-In: which
/// reload errors end the session on this device, and which errors mean the user cancelled.
@MainActor
struct FirebaseAuthServiceTests {

  // Firebase Auth's error codes, written out so a renumbering shows up here.
  private let userNotFound = NSError(domain: "FIRAuthErrorDomain", code: 17011)
  private let userDisabled = NSError(domain: "FIRAuthErrorDomain", code: 17005)
  private let networkError = NSError(domain: "FIRAuthErrorDomain", code: 17020)

  // MARK: - Session
  @Test("a deleted account ends the session")
  func testDeletedAccountEndsSession() {
    #expect(FirebaseAuthService.endsSession(userNotFound))
  }

  @Test("a disabled account ends the session")
  func testDisabledAccountEndsSession() {
    #expect(FirebaseAuthService.endsSession(userDisabled))
  }

  @Test("being offline keeps the session")
  func testNetworkErrorKeepsSession() {
    #expect(!FirebaseAuthService.endsSession(networkError))
  }

  // MARK: - Google cancel
  @Test("Google's cancel code in Google's domain is a cancel")
  func testGoogleCancelIsCancellation() {
    let canceled = NSError(domain: "com.google.GIDSignIn", code: -5)

    #expect(FirebaseAuthService.isGoogleCancellation(canceled))
  }

  @Test("the same code from another domain is a failure, not a cancel")
  func testOtherDomainIsNotCancellation() {
    let otherError = NSError(domain: NSURLErrorDomain, code: -5)

    #expect(!FirebaseAuthService.isGoogleCancellation(otherError))
  }

  @Test("another Google error is a failure, not a cancel")
  func testOtherGoogleErrorIsNotCancellation() {
    let unknown = NSError(domain: "com.google.GIDSignIn", code: -1)

    #expect(!FirebaseAuthService.isGoogleCancellation(unknown))
  }

  // MARK: - Apple cancel
  // Apple's authorization error domain and codes, written out so a renumbering shows up here.
  private let appleDomain = "com.apple.AuthenticationServices.AuthorizationError"

  @Test("Apple's cancel code is a cancel")
  func testAppleCancelIsCancellation() {
    #expect(FirebaseAuthService.isAppleCancellation(NSError(domain: appleDomain, code: 1001)))
  }

  @Test("Apple's unknown code is a cancel too")
  func testAppleUnknownIsCancellation() {
    #expect(FirebaseAuthService.isAppleCancellation(NSError(domain: appleDomain, code: 1000)))
  }

  @Test("another Apple error is a failure, not a cancel")
  func testOtherAppleErrorIsNotCancellation() {
    #expect(!FirebaseAuthService.isAppleCancellation(NSError(domain: appleDomain, code: 1004)))
  }

  @Test("Apple's cancel code from another domain is a failure, not a cancel")
  func testOtherDomainIsNotAppleCancellation() {
    #expect(!FirebaseAuthService.isAppleCancellation(NSError(domain: NSURLErrorDomain, code: 1001)))
  }

  // MARK: - Sign-in methods
  @Test("provider IDs map to email, Apple and Google, in that order")
  func testProviderIDsMapInOrder() {
    let providerIDs = [AuthProviderID.google, .email, .apple].map(\.rawValue)

    #expect(
      FirebaseAuthService.signInMethods(providerIDs: providerIDs) == [.email, .apple, .google])
  }

  @Test("providers the app doesn't offer are left out")
  func testOtherProvidersAreLeftOut() {
    let providerIDs = [AuthProviderID.phone, .email, .gitHub].map(\.rawValue)

    #expect(FirebaseAuthService.signInMethods(providerIDs: providerIDs) == [.email])
  }

  @Test("an account with no providers has no methods")
  func testNoProvidersHaveNoMethods() {
    #expect(FirebaseAuthService.signInMethods(providerIDs: []).isEmpty)
  }

  // MARK: - Time limit
  @Test("a slow reload is waited for no longer than the time limit")
  func testSlowWorkStopsBeingWaitedFor() async {
    let start = ContinuousClock.now

    await FirebaseAuthService.wait(atMost: .milliseconds(100)) {
      try? await Task.sleep(for: .seconds(10))
    }

    #expect(ContinuousClock.now - start < .seconds(5))
  }

  @Test("a quick reload is waited for until it finishes")
  func testQuickWorkIsWaitedFor() async {
    let flag = Flag()

    await FirebaseAuthService.wait(atMost: .seconds(10)) {
      await flag.set()
    }

    #expect(await flag.isSet)
  }
}

/// Whether work handed to `FirebaseAuthService.wait(atMost:for:)` ran to the end.
private actor Flag {
  private(set) var isSet = false

  func set() {
    isSet = true
  }
}
