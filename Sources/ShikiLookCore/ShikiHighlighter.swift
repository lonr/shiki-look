import Foundation
import JavaScriptCore
import UniformTypeIdentifiers

public enum ShikiHighlighterError: Error, LocalizedError {
    case resourcesNotFound
    case jsContextCreationFailed
    case runtimeInitializationFailed(String)
    case highlightFailed(String)

    public var errorDescription: String? {
        switch self {
        case .resourcesNotFound:
            return "Shiki runtime resources directory (shiki-core.js / manifest.json) could not be found."
        case .jsContextCreationFailed:
            return "Failed to create JavaScriptCore JSContext."
        case .runtimeInitializationFailed(let reason):
            return "Failed to initialize Shiki runtime: \(reason)"
        case .highlightFailed(let reason):
            return "Shiki syntax highlighting failed: \(reason)"
        }
    }
}

public enum ShikiResourceLocator {
    public static func locateResourcesDirectory(explicitURL: URL? = nil) -> URL? {
        var candidates: [URL] = []
        if let explicitURL {
            candidates.append(explicitURL)
        }

        // 1. Main bundle Resources/shiki (works inside both ShikiLook.app and ShikiLookExtension.appex)
        if let mainRes = Bundle.main.resourceURL {
            candidates.append(mainRes.appendingPathComponent("shiki", isDirectory: true))
        }

        // 2. If running inside .app/Contents/PlugIns/*.appex, check parent .app/Contents/Resources/shiki
        let bundleURL = Bundle.main.bundleURL
        if bundleURL.pathExtension == "appex" {
            let parentResources = bundleURL
                .deletingLastPathComponent() // PlugIns
                .deletingLastPathComponent() // Contents
                .appendingPathComponent("Resources/shiki", isDirectory: true)
            candidates.append(parentResources)
        }

        // 3. Current working directory & source tree fallback (for `swift test` and `swift run`)
        let cwd = URL(fileURLWithPath: FileManager.default.currentDirectoryPath, isDirectory: true)
        candidates.append(cwd.appendingPathComponent("Resources/shiki", isDirectory: true))

        let sourceRelative = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // ShikiLookCore
            .deletingLastPathComponent() // Sources
            .deletingLastPathComponent() // project root
            .appendingPathComponent("Resources/shiki", isDirectory: true)
        candidates.append(sourceRelative)

        let fm = FileManager.default
        for dir in candidates {
            let corePath = dir.appendingPathComponent("shiki-core.js").path
            let manifestPath = dir.appendingPathComponent("manifest.json").path
            if fm.fileExists(atPath: corePath) && fm.fileExists(atPath: manifestPath) {
                return dir
            }
        }
        return nil
    }
}

public final class ShikiHighlighter: @unchecked Sendable {
    public static let shared = ShikiHighlighter()

    private let queue = DispatchQueue(label: "com.lonr.ShikiLook.ShikiHighlighter", qos: .userInitiated)
    private let explicitResourcesURL: URL?

    private var resourcesDir: URL?
    private var jsContext: JSContext?
    private var runtimeObject: JSValue?
    private var cachedManifest: ShikiManifest?
    private var lastJSException: String?

    public init(resourcesURL: URL? = nil) {
        self.explicitResourcesURL = resourcesURL
    }

    public func loadManifest() throws -> ShikiManifest {
        try queue.sync {
            try ensureInitializedLocked()
            guard let cachedManifest else {
                throw ShikiHighlighterError.resourcesNotFound
            }
            return cachedManifest
        }
    }

    public func highlightFile(
        at fileURL: URL,
        contentType: UTType? = nil,
        settings: ShikiSettings = ShikiSettingsStore.load()
    ) throws -> String {
        let maxBytes = max(64, settings.maxFileSizeKB) * 1024
        let snapshot = try SourceFileReader.read(
            url: fileURL,
            maxBytes: maxBytes,
            maxLines: settings.maxLines
        )

        switch snapshot.content {
        case .binary:
            return PreviewHTMLBuilder.buildBinaryNoticeDocument(
                snapshot: snapshot,
                settings: settings
            )
        case .text(let sourceText):
            let detectedLanguage = LanguageDetector.detectLanguage(
                fileURL: fileURL,
                contentType: contentType,
                firstLinesSample: String(sourceText.prefix(512)),
                isConvertedBinaryPlist: snapshot.isConvertedBinaryPlist
            )
            let result = try highlight(
                code: sourceText,
                language: detectedLanguage,
                settings: settings
            )
            return PreviewHTMLBuilder.buildDocument(
                highlightResult: result,
                snapshot: snapshot,
                settings: settings
            )
        }
    }

    public func highlight(
        code: String,
        language: String,
        settings: ShikiSettings = ShikiSettings(),
        chunkSize: Int = 200
    ) throws -> ShikiHighlightResult {
        try queue.sync {
            try ensureInitializedLocked()
            guard let runtimeObject else {
                throw ShikiHighlighterError.runtimeInitializationFailed("Runtime object unavailable")
            }

            lastJSException = nil
            let options: [String: Any] = [
                "code": code,
                "lang": language,
                "lightTheme": settings.lightTheme,
                "darkTheme": settings.darkTheme,
                "appearance": settings.appearance.rawValue,
                "chunkSize": chunkSize
            ]

            guard let jsResult = runtimeObject.invokeMethod("highlight", withArguments: [options]),
                  !jsResult.isUndefined,
                  !jsResult.isNull,
                  let dict = jsResult.toDictionary() else {
                throw ShikiHighlighterError.highlightFailed(lastJSException ?? "Unknown JS error")
            }

            if let exc = lastJSException {
                throw ShikiHighlighterError.highlightFailed(exc)
            }

            let html = dict["html"] as? String ?? ""
            let resolvedLang = dict["resolvedLang"] as? String ?? "text"
            let displayName = dict["languageDisplayName"] as? String ?? "Plain Text"
            let lineCount = (dict["lineCount"] as? NSNumber)?.intValue ?? 1
            let lightDict = dict["lightPalette"] as? [AnyHashable: Any] ?? [:]
            let darkDict = dict["darkPalette"] as? [AnyHashable: Any] ?? [:]

            return ShikiHighlightResult(
                html: html,
                resolvedLanguage: resolvedLang,
                languageDisplayName: displayName,
                lineCount: lineCount,
                lightPalette: ShikiThemePalette(dictionary: lightDict, isDarkFallback: false),
                darkPalette: ShikiThemePalette(dictionary: darkDict, isDarkFallback: true)
            )
        }
    }

    private func ensureInitializedLocked() throws {
        if runtimeObject != nil && cachedManifest != nil {
            return
        }

        guard let dir = ShikiResourceLocator.locateResourcesDirectory(explicitURL: explicitResourcesURL) else {
            throw ShikiHighlighterError.resourcesNotFound
        }
        self.resourcesDir = dir

        let manifestURL = dir.appendingPathComponent("manifest.json")
        let manifestData = try Data(contentsOf: manifestURL)
        let manifestString = String(decoding: manifestData, as: UTF8.self)
        self.cachedManifest = try Self.parseManifest(data: manifestData)

        guard let ctx = JSContext() else {
            throw ShikiHighlighterError.jsContextCreationFailed
        }

        ctx.name = "ShikiLookRuntimeContext"
        ctx.exceptionHandler = { [weak self] _, exception in
            self?.lastJSException = exception?.toString() ?? "JS exception"
        }

        let themesBase = dir.appendingPathComponent("themes", isDirectory: true)
        let grammarsBase = dir.appendingPathComponent("grammars", isDirectory: true)

        let loadThemeBlock: @convention(block) (String) -> String? = { themeId in
            let safeId = (themeId as NSString).lastPathComponent
            let url = themesBase.appendingPathComponent("\(safeId).json")
            return try? String(contentsOf: url, encoding: .utf8)
        }

        let loadGrammarBlock: @convention(block) (String) -> String? = { grammarName in
            let safeName = (grammarName as NSString).lastPathComponent
            let url = grammarsBase.appendingPathComponent("\(safeName).json")
            return try? String(contentsOf: url, encoding: .utf8)
        }

        ctx.setObject(loadThemeBlock, forKeyedSubscript: "__shikiLoadThemeJSON" as NSString)
        ctx.setObject(loadGrammarBlock, forKeyedSubscript: "__shikiLoadGrammarJSON" as NSString)

        let coreJS = try String(contentsOf: dir.appendingPathComponent("shiki-core.js"), encoding: .utf8)
        lastJSException = nil
        ctx.evaluateScript(coreJS)
        if let exc = lastJSException {
            throw ShikiHighlighterError.runtimeInitializationFailed(exc)
        }

        guard let runtime = ctx.objectForKeyedSubscript("ShikiLookRuntime"), !runtime.isUndefined else {
            throw ShikiHighlighterError.runtimeInitializationFailed("ShikiLookRuntime global missing")
        }

        let ok = runtime.invokeMethod("init", withArguments: [manifestString])
        if let exc = lastJSException {
            throw ShikiHighlighterError.runtimeInitializationFailed(exc)
        }
        guard ok?.toBool() == true else {
            throw ShikiHighlighterError.runtimeInitializationFailed("ShikiLookRuntime.init returned false")
        }

        self.jsContext = ctx
        self.runtimeObject = runtime
    }

    private static func parseManifest(data: Data) throws -> ShikiManifest {
        struct RawThemeEntry: Decodable {
            let displayName: String
            let type: String
        }
        struct RawLanguageEntry: Decodable {
            let name: String
            let grammars: [String]
            let aliases: [String]?
        }
        struct RawManifest: Decodable {
            let version: Int
            let themes: [String: RawThemeEntry]
            let languages: [String: RawLanguageEntry]
            let aliases: [String: String]
        }

        let raw = try JSONDecoder().decode(RawManifest.self, from: data)
        let themes = raw.themes.map { id, info in
            ShikiThemeInfo(id: id, displayName: info.displayName, type: info.type)
        }
        var langs: [String: ShikiLanguageInfo] = [:]
        for (id, entry) in raw.languages {
            langs[id] = ShikiLanguageInfo(
                id: id,
                name: entry.name,
                grammars: entry.grammars,
                aliases: entry.aliases ?? []
            )
        }
        return ShikiManifest(
            version: raw.version,
            themes: themes,
            languages: langs,
            aliases: raw.aliases
        )
    }
}
