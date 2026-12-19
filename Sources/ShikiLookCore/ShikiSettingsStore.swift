import Foundation

public enum ShikiSettingsStore {
    private static let settingsKey = "ShikiLookSettingsV1"
    private static var domain: CFString { ShikiSettings.appBundleIdentifier as CFString }

    public static func load() -> ShikiSettings {
        CFPreferencesAppSynchronize(domain)

        if let data = CFPreferencesCopyAppValue(settingsKey as CFString, domain) as? Data,
           let decoded = try? JSONDecoder().decode(ShikiSettings.self, from: data) {
            return sanitize(decoded)
        }

        if let suite = UserDefaults(suiteName: ShikiSettings.appBundleIdentifier),
           let data = suite.data(forKey: settingsKey),
           let decoded = try? JSONDecoder().decode(ShikiSettings.self, from: data) {
            return sanitize(decoded)
        }

        return ShikiSettings()
    }

    public static func save(_ settings: ShikiSettings) {
        let clean = sanitize(settings)
        guard let data = try? JSONEncoder().encode(clean) else { return }

        CFPreferencesSetAppValue(settingsKey as CFString, data as CFData, domain)
        CFPreferencesAppSynchronize(domain)

        if let suite = UserDefaults(suiteName: ShikiSettings.appBundleIdentifier) {
            suite.set(data, forKey: settingsKey)
        }
    }

    public static func sanitize(_ settings: ShikiSettings) -> ShikiSettings {
        var copy = settings
        copy.fontSize = min(max(copy.fontSize, 10.0), 28.0)
        copy.lineHeight = min(max(copy.lineHeight, 1.15), 2.4)
        copy.tabSize = [2, 4, 8].contains(copy.tabSize) ? copy.tabSize : 4
        copy.maxFileSizeKB = min(max(copy.maxFileSizeKB, 64), 4096)
        copy.maxLines = min(max(copy.maxLines, 200), 25000)
        if copy.maxFullHighlightLines != 0 {
            copy.maxFullHighlightLines = min(max(copy.maxFullHighlightLines, 200), 25000)
        }
        return copy
    }
}
