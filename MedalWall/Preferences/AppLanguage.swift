//
//  AppLanguage.swift
//  MedalWall
//
//  Created by Quien on 2026-08-11.
//

import Foundation

nonisolated enum AppLanguage: String, CaseIterable {
  case system, english, zhTW

  /// The `@AppStorage` / `UserDefaults` key backing the language preference.
  static let storageKey = "appLanguage"

  var label: String {
    switch self {
    case .system: .appLocalized("System")
    case .english: "English"
    case .zhTW: "繁體中文"
    }
  }

  /// The fixed locale this option pins the app to, or `nil` to follow the device.
  var locale: Locale? {
    switch self {
    case .system: nil
    case .english: Locale(identifier: "en")
    case .zhTW: Locale(identifier: "zh-TW")
    }
  }

  /// The locale this option resolves to, following the device when no locale is pinned.
  var resolvedLocale: Locale {
    locale ?? Locale.autoupdatingCurrent
  }

  /// Reads the stored preference, falling back to `.system` when unset or unrecognized.
  static func stored(in defaults: UserDefaults = .standard) -> AppLanguage {
    guard let rawValue = defaults.string(forKey: storageKey),
      let language = AppLanguage(rawValue: rawValue)
    else { return .system }

    return language
  }

  /// The effective locale for the stored preference, for string construction outside
  /// the SwiftUI environment (model and ViewModel computed properties).
  static func resolvedLocale(from defaults: UserDefaults = .standard) -> Locale {
    stored(in: defaults).resolvedLocale
  }

  /// The locale for values formatted inside a sentence `.appLocalized` built, such as a list,
  /// so they read in the sentence's language with the device's region.
  static func formattingLocale(from defaults: UserDefaults = .standard) -> Locale {
    formattingLocale(
      forPreference: resolvedLocale(from: defaults).identifier, region: Locale.current.region)
  }

  /// The language comes from the localization `resolvedBundle` picks for `identifier`, not from
  /// `identifier` itself: a device in a language the app doesn't have gets English sentences, so
  /// its lists must be English too. A localization without a region takes `region`, which decides
  /// details such as the comma before "and".
  static func formattingLocale(forPreference identifier: String, region: Locale.Region?) -> Locale {
    let localization =
      Bundle.preferredLocalizations(
        from: Bundle.main.localizations,
        forPreferences: [identifier]
      ).first ?? "en"
    guard Locale.Language(identifier: localization).region == nil, let region else {
      return Locale(identifier: localization)
    }

    return Locale(identifier: "\(localization)_\(region.identifier)")
  }

  /// The bundle holding the localization table for the stored preference.
  ///
  /// `String(localized:locale:)` uses `locale` only for formatting interpolated values —
  /// it does not select a localization table. Non-SwiftUI code therefore has to look the
  /// key up in the matching `.lproj` bundle explicitly. Falls back to `Bundle.main`, whose
  /// lookup returns the English source string.
  static func resolvedBundle(from defaults: UserDefaults = .standard) -> Bundle {
    let identifier = resolvedLocale(from: defaults).identifier
    let preferred = Bundle.preferredLocalizations(
      from: Bundle.main.localizations,
      forPreferences: [identifier]
    )
    guard let localization = preferred.first,
      let path = Bundle.main.path(forResource: localization, ofType: "lproj"),
      let bundle = Bundle(path: path)
    else { return .main }

    return bundle
  }
}
