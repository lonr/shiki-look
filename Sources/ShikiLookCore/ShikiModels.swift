import Foundation

public enum AppearanceMode: String, Codable, CaseIterable, Sendable, Identifiable {
    case auto
    case light
    case dark

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .auto: return "Auto (System)"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }
}

public struct ShikiSettings: Codable, Equatable, Hashable, Sendable {
    public static let appBundleIdentifier = "com.lonr.ShikiLook"
    public static let extensionBundleIdentifier = "com.lonr.ShikiLook.QuickLookExtension"

    public var appearance: AppearanceMode
    public var lightTheme: String
    public var darkTheme: String
    public var fontFamily: String
    public var fontSize: Double
    public var lineHeight: Double
    public var showLineNumbers: Bool
    public var wordWrap: Bool
    public var showHeader: Bool
    public var tabSize: Int
    public var maxFileSizeKB: Int
    public var maxLines: Int
    /// Maximum number of leading lines to fully tokenize with Shiki before rendering remaining lines as fast plain text (0 = all lines).
    public var maxFullHighlightLines: Int

    public init(
        appearance: AppearanceMode = .auto,
        lightTheme: String = "github-light",
        darkTheme: String = "github-dark",
        fontFamily: String = "SF Mono",
        fontSize: Double = 13.0,
        lineHeight: Double = 1.55,
        showLineNumbers: Bool = true,
        wordWrap: Bool = false,
        showHeader: Bool = true,
        tabSize: Int = 4,
        maxFileSizeKB: Int = 512,
        maxLines: Int = 5000,
        maxFullHighlightLines: Int = 1500
    ) {
        self.appearance = appearance
        self.lightTheme = lightTheme
        self.darkTheme = darkTheme
        self.fontFamily = fontFamily
        self.fontSize = fontSize
        self.lineHeight = lineHeight
        self.showLineNumbers = showLineNumbers
        self.wordWrap = wordWrap
        self.showHeader = showHeader
        self.tabSize = tabSize
        self.maxFileSizeKB = maxFileSizeKB
        self.maxLines = maxLines
        self.maxFullHighlightLines = maxFullHighlightLines
    }

    enum CodingKeys: String, CodingKey {
        case appearance
        case lightTheme
        case darkTheme
        case fontFamily
        case fontSize
        case lineHeight
        case showLineNumbers
        case wordWrap
        case showHeader
        case tabSize
        case maxFileSizeKB
        case maxLines
        case maxFullHighlightLines
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.appearance = try c.decodeIfPresent(AppearanceMode.self, forKey: .appearance) ?? .auto
        self.lightTheme = try c.decodeIfPresent(String.self, forKey: .lightTheme) ?? "github-light"
        self.darkTheme = try c.decodeIfPresent(String.self, forKey: .darkTheme) ?? "github-dark"
        self.fontFamily = try c.decodeIfPresent(String.self, forKey: .fontFamily) ?? "SF Mono"
        self.fontSize = try c.decodeIfPresent(Double.self, forKey: .fontSize) ?? 13.0
        self.lineHeight = try c.decodeIfPresent(Double.self, forKey: .lineHeight) ?? 1.55
        self.showLineNumbers = try c.decodeIfPresent(Bool.self, forKey: .showLineNumbers) ?? true
        self.wordWrap = try c.decodeIfPresent(Bool.self, forKey: .wordWrap) ?? false
        self.showHeader = try c.decodeIfPresent(Bool.self, forKey: .showHeader) ?? true
        self.tabSize = try c.decodeIfPresent(Int.self, forKey: .tabSize) ?? 4
        self.maxFileSizeKB = try c.decodeIfPresent(Int.self, forKey: .maxFileSizeKB) ?? 512
        self.maxLines = try c.decodeIfPresent(Int.self, forKey: .maxLines) ?? 5000
        self.maxFullHighlightLines = try c.decodeIfPresent(Int.self, forKey: .maxFullHighlightLines) ?? 1500
    }

    public static let availableFonts: [String] = [
        "SF Mono",
        "JetBrains Mono",
        "Fira Code",
        "Cascadia Code",
        "Menlo",
        "Monaco",
        "IBM Plex Mono",
        "Source Code Pro"
    ]

    public var cssFontStack: String {
        let escaped = fontFamily.replacingOccurrences(of: "\"", with: "")
        if escaped == "SF Mono" {
            return "ui-monospace, 'SF Mono', SFMono-Regular, Menlo, Monaco, Consolas, monospace"
        }
        return "'\(escaped)', ui-monospace, 'SF Mono', SFMono-Regular, Menlo, Monaco, monospace"
    }
}

public struct ShikiThemeInfo: Codable, Equatable, Sendable, Identifiable {
    public let id: String
    public let displayName: String
    public let type: String // "light" or "dark"

    public var isDark: Bool { type == "dark" }
}

public struct ShikiLanguageInfo: Codable, Equatable, Sendable, Identifiable {
    public let id: String
    public let name: String
    public let grammars: [String]
    public let aliases: [String]
}

public struct ShikiManifest: Sendable {
    public let version: Int
    public let themes: [ShikiThemeInfo]
    public let languages: [String: ShikiLanguageInfo]
    public let aliases: [String: String]

    public var lightThemes: [ShikiThemeInfo] {
        themes.filter { !$0.isDark }.sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
    }

    public var darkThemes: [ShikiThemeInfo] {
        themes.filter { $0.isDark }.sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
    }

    public var sortedLanguages: [ShikiLanguageInfo] {
        languages.values.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
}

public struct ShikiThemePalette: Equatable, Sendable {
    public let id: String
    public let displayName: String
    public let type: String
    public let bg: String
    public let fg: String
    public let surfaceBg: String
    public let borderColor: String
    public let gutterFg: String
    public let mutedFg: String
    public let badgeBg: String
    public let scrollbarThumb: String
    public let scrollbarTrack: String
    public let selectionBg: String

    public init(dictionary: [AnyHashable: Any], isDarkFallback: Bool) {
        let defaultBg = isDarkFallback ? "#1e1e2e" : "#ffffff"
        let defaultFg = isDarkFallback ? "#cdd6f4" : "#24292e"
        self.id = dictionary["id"] as? String ?? ""
        self.displayName = dictionary["displayName"] as? String ?? ""
        self.type = dictionary["type"] as? String ?? (isDarkFallback ? "dark" : "light")
        self.bg = dictionary["bg"] as? String ?? defaultBg
        self.fg = dictionary["fg"] as? String ?? defaultFg
        self.surfaceBg = dictionary["surfaceBg"] as? String ?? defaultBg
        self.borderColor = dictionary["borderColor"] as? String ?? (isDarkFallback ? "#313244" : "#d0d7de")
        self.gutterFg = dictionary["gutterFg"] as? String ?? (isDarkFallback ? "#6c7086" : "#8c959f")
        self.mutedFg = dictionary["mutedFg"] as? String ?? (isDarkFallback ? "#a6adc8" : "#57606a")
        self.badgeBg = dictionary["badgeBg"] as? String ?? (isDarkFallback ? "#313244" : "#eaeef2")
        self.scrollbarThumb = dictionary["scrollbarThumb"] as? String ?? (isDarkFallback ? "#7f849c" : "#6e7781")
        self.scrollbarTrack = dictionary["scrollbarTrack"] as? String ?? self.surfaceBg
        self.selectionBg = dictionary["selectionBg"] as? String ?? (isDarkFallback ? "#384b6b" : "#cce5ff")
    }
}

public struct ShikiHighlightResult: Equatable, Sendable {
    public let html: String
    public let tokenCss: String
    public let uniqueTokenClasses: Int
    public let isPartiallyHighlighted: Bool
    public let fullHighlightedLines: Int
    public let resolvedLanguage: String
    public let languageDisplayName: String
    public let lineCount: Int
    public let lightPalette: ShikiThemePalette
    public let darkPalette: ShikiThemePalette

    public init(
        html: String,
        tokenCss: String = "",
        uniqueTokenClasses: Int = 0,
        isPartiallyHighlighted: Bool = false,
        fullHighlightedLines: Int = 0,
        resolvedLanguage: String,
        languageDisplayName: String,
        lineCount: Int,
        lightPalette: ShikiThemePalette,
        darkPalette: ShikiThemePalette
    ) {
        self.html = html
        self.tokenCss = tokenCss
        self.uniqueTokenClasses = uniqueTokenClasses
        self.isPartiallyHighlighted = isPartiallyHighlighted
        self.fullHighlightedLines = fullHighlightedLines
        self.resolvedLanguage = resolvedLanguage
        self.languageDisplayName = languageDisplayName
        self.lineCount = lineCount
        self.lightPalette = lightPalette
        self.darkPalette = darkPalette
    }
}

public enum SourceContentKind: Equatable, Sendable {
    case text(String)
    case binary
}

public struct SourceFileSnapshot: Equatable, Sendable {
    public let fileName: String
    public let fileExtension: String
    public let content: SourceContentKind
    public let totalByteCount: Int64
    public let previewByteCount: Int
    public let encodingName: String
    public let isTruncatedByBytes: Bool
    public let isTruncatedByLines: Bool
    public let isConvertedBinaryPlist: Bool

    public var isTruncated: Bool {
        isTruncatedByBytes || isTruncatedByLines
    }

    public init(
        fileName: String,
        fileExtension: String,
        content: SourceContentKind,
        totalByteCount: Int64,
        previewByteCount: Int,
        encodingName: String,
        isTruncatedByBytes: Bool = false,
        isTruncatedByLines: Bool = false,
        isConvertedBinaryPlist: Bool = false
    ) {
        self.fileName = fileName
        self.fileExtension = fileExtension
        self.content = content
        self.totalByteCount = totalByteCount
        self.previewByteCount = previewByteCount
        self.encodingName = encodingName
        self.isTruncatedByBytes = isTruncatedByBytes
        self.isTruncatedByLines = isTruncatedByLines
        self.isConvertedBinaryPlist = isConvertedBinaryPlist
    }

    public var formattedFileSize: String {
        ByteCountFormatter.string(fromByteCount: totalByteCount, countStyle: .file)
    }
}
