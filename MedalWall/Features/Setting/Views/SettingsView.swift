//
//  SettingsView.swift
//  MedalWall
//
//  Created by Quien on 2025-12-02.
//

import SwiftUI

struct SettingsView: View {
  // MARK: - Environment
  @Environment(UserManager.self) private var userManager

  // MARK: - State
  @AppStorage(AppTheme.storageKey) private var appTheme: AppTheme = .system
  @AppStorage(AppLanguage.storageKey) private var appLanguage: AppLanguage = .system
  @AppStorage(DistanceUnit.storageKey) private var distanceUnit: DistanceUnit = .deviceDefault
  @State private var viewModel = SettingsViewModel()
  @State private var errorWrapper: ErrorWrapper?
  @State private var isPresentingDeleteAccountConfirm = false

  // MARK: - Body
  var body: some View {
    List {
      Section {
        AppearancePicker(appTheme: $appTheme)

        LanguagePicker(appLanguage: $appLanguage)

        DistanceUnitPicker(distanceUnit: $distanceUnit)
      } header: {
        Text("Preferences")
          .sectionTitleStyle()
      } footer: {
        Text(
          """
          Distance sets the pace unit (/km or /mi) and the starting unit for a custom \
          distance. Distances always show as they were entered.
          """
        )
        .font(.TypeScale.caption)
        .foregroundStyle(Color.Text.secondary)
      }  // Section
      .listRowBackground(Color.Surface.primary)

      AccountSection(onDeleteAccount: { isPresentingDeleteAccountConfirm = true })

      Section {
        Button("Sign out") {
          try? userManager.signOut()
        }  // Button
        .actionStyle(.plain, shape: .roundedRectangle)
      }  // Section
      .listRowBackground(Color.Surface.primary)
      .listRowInsets(.all, 0)
    }  // List
    .navigationTitle("Settings")
    .toolbarTitleDisplayMode(.inline)
    .scrollContentBackground(.hidden)
    .background(Color.Background.primary)
    .alert(isPresented: $isPresentingDeleteAccountConfirm) {
      .deleteConfirmation(
        viewModel.deletePrompt,
        onDelete: {
          Task {
            await viewModel.deleteAccount(userManager: userManager)
          }
        }
      )
    }
    .sheet(
      item: $errorWrapper,
      onDismiss: { viewModel.error = nil },
      content: { wrapper in
        ErrorView(errorWrapper: wrapper)
      }
    )
    .onChange(of: viewModel.error) { _, error in
      if let error {
        errorWrapper = ErrorWrapper(error: error)
      }
    }
  }
}

#Preview {
  NavigationStack {
    SettingsView()
  }  // NavigationStack
  .environment(UserManager())
}
