import Foundation
import Observation

/// Interface languages. The choice can be changed at runtime; views update immediately.
enum AppLanguage: String, CaseIterable, Identifiable {
    case de
    case en

    var id: String { rawValue }

    /// Shown in the language pickers, always in the language itself.
    var displayName: String {
        switch self {
        case .de: "Deutsch"
        case .en: "English"
        }
    }

    var locale: Locale { Locale(identifier: self == .de ? "de_DE" : "en_US") }

    /// German if the Mac prefers German, English otherwise.
    static var system: AppLanguage {
        Locale.preferredLanguages.first?.lowercased().hasPrefix("de") == true ? .de : .en
    }
}

@Observable
final class Localizer: @unchecked Sendable {
    static let shared = Localizer()

    var language: AppLanguage {
        didSet {
            guard language != oldValue else { return }
            UserDefaults.standard.set(language.rawValue, forKey: "language")
            // System-provided texts (menu bar, open/save panels) follow this on the next launch.
            UserDefaults.standard.set([language.rawValue], forKey: "AppleLanguages")
        }
    }

    /// The language the app was launched with; menus and panels use it until the next launch.
    let launchLanguage: AppLanguage

    private init() {
        let stored = UserDefaults.standard.string(forKey: "language").flatMap(AppLanguage.init(rawValue:))
        language = stored ?? .system
        launchLanguage = stored ?? .system
    }
}

/// Returns the German or English text for the current interface language.
func L(_ de: String, _ en: String) -> String {
    Localizer.shared.language == .de ? de : en
}
