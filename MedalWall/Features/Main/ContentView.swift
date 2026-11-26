//
//  ContentView.swift
//  MedalWall
//
//  Created by Quien on 2025-10-20.
//

import SwiftUI

struct ContentView: View {
  @Environment(UserManager.self) private var userManager

  var body: some View {
    TabView {
      Tab("You", systemImage: "person.crop.circle") {
        ProfileView()
      }  // Tab

      Tab("Medal", systemImage: "medal") {
        MedalsView()
      }  // Tab

      Tab("Race", systemImage: "figure.run") {
        RacesView()
      }  // Tab

      Tab("Search", systemImage: "magnifyingglass", role: .search) {
        SearchView()
      }  // Tab
    }  // TabView
    .overlay {
      if userManager.isDeletingAccount {
        DeletingAccountOverlay()
      }
    }
  }
}

#Preview {
  ContentView()
    .environment(UserManager())
}
