import Foundation

nonisolated enum AppLanguage: String, CaseIterable, Identifiable {
    case system
    case english = "en"
    case french = "fr"
    case spanish = "es"
    case german = "de"

    static let storageKey = "appLanguage"

    nonisolated var id: String { rawValue }

    /// `nil` means the system's preferred language should be used.
    nonisolated var locale: Locale? {
        self == .system ? nil : Locale(identifier: rawValue)
    }

    nonisolated static var current: AppLanguage {
        guard let raw = UserDefaults.standard.string(forKey: storageKey) else {
            return .system
        }
        return AppLanguage(rawValue: raw) ?? .system
    }

    /// Locale for AppKit APIs, which don't read SwiftUI's environment.
    nonisolated static var currentLocale: Locale {
        current.locale ?? .autoupdatingCurrent
    }
}
