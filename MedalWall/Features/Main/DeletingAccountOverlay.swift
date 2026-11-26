//
//  DeletingAccountOverlay.swift
//  MedalWall
//
//  Created by Quien on 2026-11-25.
//

import SwiftUI

/// Covers the whole app while the account is being deleted, so nothing beneath can be tapped or
/// read by VoiceOver until the login screen takes over or the deletion fails. The iOS mockup's
/// Deleting account screen.
struct DeletingAccountOverlay: View {
  /// The mockup's 72 pt bar on its 390 pt screen, as on the launch screen.
  private let barWidthRatio: CGFloat = 72 / 390

  var body: some View {
    GeometryReader { proxy in
      VStack(spacing: .Space.gutter) {
        ProgressBar()
          .frame(width: proxy.size.width * barWidthRatio)

        Text("Deleting your account…")
          .font(.TypeScale.headline)
          .foregroundStyle(Color.Text.primary)

        Text("Keep Medal Wall open until this finishes.")
          .font(.TypeScale.caption)
          .foregroundStyle(Color.Text.secondary)
      }  // VStack
      .multilineTextAlignment(.center)
      .padding(.horizontal, .Space.section)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
    }  // GeometryReader
    .background(Color.Background.primary)
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(.isModal)
  }
}

#Preview {
  DeletingAccountOverlay()
}
