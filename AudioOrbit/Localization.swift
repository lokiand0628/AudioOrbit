import Foundation

/// Lightweight localization helpers for strings that are assembled in code
/// (AppModel notices, AppKit menus, formatted labels). SwiftUI literals are
/// localized by SwiftUI through Localizable.xcstrings directly.
enum L10n {
    /// Looks up a localized string by its English development key.
    static func t(_ key: String) -> String {
        Bundle.main.localizedString(forKey: key, value: key, table: nil)
    }

    /// Formats a localized string whose catalog key contains printf-style
    /// placeholders (`%@` for strings, `%ld` for integers).
    static func f(_ key: String, _ arguments: CVarArg...) -> String {
        String(
            format: t(key),
            locale: Locale.current,
            arguments: arguments
        )
    }
}
