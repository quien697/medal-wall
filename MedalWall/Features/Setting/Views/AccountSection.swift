//
//  AccountSection.swift
//  MedalWall
//
//  Created by Quien on 2026-11-25.
//

import SwiftUI

/// Settings' Account section: one row, Delete account, which asks for confirmation first.
struct AccountSection: View {
  let onDeleteAccount: () -> Void

  var body: some View {
    Section {
      Button(action: onDeleteAccount) {
        Text("Delete account")
          .font(.TypeScale.Field.label)
          .foregroundStyle(Color.Status.error)
      }  // Button
    } header: {
      Text("Account")
        .sectionTitleStyle()
    }  // Section
    .listRowBackground(Color.Surface.primary)
  }
}

#Preview {
  List {
    AccountSection(onDeleteAccount: {})
  }  // List
  .scrollContentBackground(.hidden)
  .background(Color.Background.primary)
}
