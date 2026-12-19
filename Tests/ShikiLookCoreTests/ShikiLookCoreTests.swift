import Foundation
import Testing
@testable import ShikiLookCore

@Suite("ShikiLookCore Tests")
struct ShikiLookCoreTests {

    @Test("Loads bundled Shiki manifest with themes and languages")
    func loadsManifest() throws {
        let manifest = try ShikiHighlighter.shared.loadManifest()
        #expect(manifest.lightThemes.count >= 15)
        #expect(manifest.darkThemes.count >= 40)
        #expect(manifest.languages.count >= 200)
        #expect(manifest.languages["swift"]?.name == "Swift")
        #expect(manifest.languages["tsx"] != nil)
        #expect(manifest.aliases["ts"] == "typescript")
        #expect(manifest.aliases["rs"] == "rust")
    }

    @Test("Highlights multiple languages including composite grammars")
    func highlightsLanguages() throws {
        let settings = ShikiSettings(
            appearance: .auto,
            lightTheme: "catppuccin-latte",
            darkTheme: "catppuccin-mocha"
        )

        let vueCode = """
        <script setup lang="ts">
        const count: number = 42;
        </script>
        <template>
          <button>{{ count }}</button>
        </template>
        """
        let result = try ShikiHighlighter.shared.highlight(
            code: vueCode,
            language: "vue",
            settings: settings
        )

        #expect(result.resolvedLanguage == "vue")
        #expect(result.languageDisplayName == "Vue")
        #expect(result.lineCount == 6)
        #expect(result.html.contains("id=\"code-content\""))
        #expect(result.html.contains("data-line=\"1\""))
        #expect(result.html.contains("class=\"c0\""))
        #expect(!result.html.contains("<span style="))
        #expect(result.uniqueTokenClasses > 0)
        #expect(result.tokenCss.contains("light-dark("))
        #expect(result.lightPalette.bg.hasPrefix("#"))
        #expect(result.darkPalette.bg.hasPrefix("#"))
    }

    @Test("Chunks large files and defers only chunks strictly below the initial fold")
    func defersOnlyOffscreenChunks() throws {
        let code = (1...450).map { "let value\($0) = \($0)" }.joined(separator: "\n")
        let result = try ShikiHighlighter.shared.highlight(
            code: code,
            language: "swift",
            chunkSize: 200
        )

        #expect(result.lineCount == 450)
        #expect(result.html.contains("class=\"code-chunk\""))
        #expect(result.html.contains("class=\"code-chunk deferred-chunk\""))
        #expect(result.html.contains("data-line=\"450\""))
    }

    @Test("Preserves inline line boxes on empty lines across highlighted and deferred sections")
    func preservesEmptyLineBoxesForSelection() throws {
        let yamlCode = """
        settings:
          autoInstallPeers: true

        importers:

          .:
        """
        let settings = ShikiSettings(maxFullHighlightLines: 3)
        let result = try ShikiHighlighter.shared.highlight(
            code: yamlCode,
            language: "yaml",
            settings: settings,
            chunkSize: 200
        )

        #expect(result.lineCount == 6)
        #expect(result.isPartiallyHighlighted == true)
        #expect(result.html.contains("<span class=\"line\" data-line=\"3\"><br></span>"))
        #expect(result.html.contains("<span class=\"line\" data-line=\"5\"><br></span>"))
        #expect(!result.html.contains("<span class=\"line\" data-line=\"3\"></span>"))
        #expect(!result.html.contains("<span class=\"line\" data-line=\"5\"></span>"))
    }

    @Test("Detects languages across filenames, dotfiles, extensions, and shebangs")
    func detectsLanguagesAccurately() {
        #expect(LanguageDetector.detectLanguage(fileURL: URL(fileURLWithPath: "/tmp/Dockerfile")) == "dockerfile")
        #expect(LanguageDetector.detectLanguage(fileURL: URL(fileURLWithPath: "/tmp/Dockerfile.prod")) == "dockerfile")
        #expect(LanguageDetector.detectLanguage(fileURL: URL(fileURLWithPath: "/tmp/Makefile")) == "makefile")
        #expect(LanguageDetector.detectLanguage(fileURL: URL(fileURLWithPath: "/tmp/CMakeLists.txt")) == "cmake")
        #expect(LanguageDetector.detectLanguage(fileURL: URL(fileURLWithPath: "/tmp/tsconfig.json")) == "jsonc")
        #expect(LanguageDetector.detectLanguage(fileURL: URL(fileURLWithPath: "/tmp/.env.local")) == "dotenv")
        #expect(LanguageDetector.detectLanguage(fileURL: URL(fileURLWithPath: "/tmp/.zshrc")) == "shellscript")
        #expect(LanguageDetector.detectLanguage(fileURL: URL(fileURLWithPath: "/tmp/types.d.ts")) == "typescript")
        #expect(LanguageDetector.detectLanguage(fileURL: URL(fileURLWithPath: "/tmp/App.svelte")) == "svelte")
        #expect(LanguageDetector.detectLanguage(fileURL: URL(fileURLWithPath: "/tmp/main.zig")) == "zig")
        #expect(LanguageDetector.detectLanguage(fileURL: URL(fileURLWithPath: "/tmp/schema.prisma")) == "prisma")

        let pyScript = LanguageDetector.detectLanguage(
            fileURL: URL(fileURLWithPath: "/tmp/run-job"),
            firstLinesSample: "#!/usr/bin/env python3\nimport sys\n"
        )
        #expect(pyScript == "python")

        let denoScript = LanguageDetector.detectLanguage(
            fileURL: URL(fileURLWithPath: "/tmp/cli-tool"),
            firstLinesSample: "#!/usr/bin/env -S deno run\nconsole.log(1);\n"
        )
        #expect(denoScript == "javascript")
    }

    @Test("Reads UTF-16 BOM, binary files, binary plists, and repairs truncated UTF-8")
    func readsDiverseFilesSafely() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("ShikiLookTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        // 1. UTF-16 LE with BOM must NOT be treated as binary despite zero bytes
        let utf16URL = tempDir.appendingPathComponent("sample.ts")
        var utf16Data = Data([0xFF, 0xFE])
        utf16Data.append("const x = 1;\n".data(using: .utf16LittleEndian)!)
        try utf16Data.write(to: utf16URL)

        let utf16Snap = try SourceFileReader.read(url: utf16URL)
        #expect(utf16Snap.encodingName == "UTF-16 LE")
        #expect(utf16Snap.content == .text("const x = 1;\n"))

        // 2. Binary file containing NUL bytes
        let binURL = tempDir.appendingPathComponent("archive.bin")
        try Data([0x89, 0x50, 0x4E, 0x47, 0x00, 0x0D, 0x0A]).write(to: binURL)
        let binSnap = try SourceFileReader.read(url: binURL)
        #expect(binSnap.content == .binary)

        // 3. Binary Apple plist auto-converts to XML and highlights cleanly
        let bplistURL = tempDir.appendingPathComponent("Info.plist")
        let plistObj: [String: Any] = ["CFBundleName": "ShikiLook", "Version": 1]
        let bplistData = try PropertyListSerialization.data(fromPropertyList: plistObj, format: .binary, options: 0)
        try bplistData.write(to: bplistURL)

        let bplistSnap = try SourceFileReader.read(url: bplistURL)
        #expect(bplistSnap.isConvertedBinaryPlist == true)
        if case .text(let xml) = bplistSnap.content {
            #expect(xml.contains("<key>CFBundleName</key>"))
            #expect(xml.contains("<string>ShikiLook</string>"))
        } else {
            Issue.record("Expected converted XML text from binary plist")
        }

        // 4. Truncation in the middle of multibyte UTF-8 characters repairs cleanly
        let emojiURL = tempDir.appendingPathComponent("emoji.js")
        let repeated = String(repeating: "const rocket = '🚀';\n", count: 120) // '🚀' is 4 UTF-8 bytes
        try Data(repeated.utf8).write(to: emojiURL)
        let truncatedSnap = try SourceFileReader.read(url: emojiURL, maxBytes: 1025, maxLines: 5000)
        #expect(truncatedSnap.isTruncatedByBytes == true)
        if case .text(let partial) = truncatedSnap.content {
            #expect(!partial.isEmpty)
            #expect(!partial.contains("\u{FFFD}"))
        } else {
            Issue.record("Expected valid UTF-8 truncated text")
        }
    }

    @Test("Builds modern accessible HTML preview document with appearance modes and escaping")
    func buildsHTMLDocument() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("ShikiLookHTML-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let fileURL = tempDir.appendingPathComponent("hello<world>.swift")
        try "let greeting = \"Hi\"\n".write(to: fileURL, atomically: true, encoding: .utf8)

        let darkSettings = ShikiSettings(appearance: .dark, darkTheme: "tokyo-night")
        let doc = try ShikiHighlighter.shared.highlightFile(at: fileURL, settings: darkSettings)

        #expect(doc.contains("data-appearance=\"dark\""))
        #expect(doc.contains("<meta name=\"color-scheme\" content=\"only dark\">"))
        #expect(doc.contains("hello&lt;world&gt;.swift"))
        #expect(doc.contains("command=\"--copy\" commandfor=\"code-content\""))
        #expect(doc.contains("scrollbar-color: var(--scrollbar-thumb) var(--scrollbar-track);"))
        #expect(doc.contains("content-visibility: auto;"))
    }

    @Test("Supports tiered fast-first highlighting and invalidates LRU preview cache on file or settings changes")
    func verifiesTieredHighlightingAndLRUCache() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("ShikiLookCache-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let highlighter = ShikiHighlighter()
        let fileURL = tempDir.appendingPathComponent("large.ts")
        let sourceV1 = (1...600).map { "export const v1_\($0): number = \($0);" }.joined(separator: "\n")
        try sourceV1.write(to: fileURL, atomically: true, encoding: .utf8)

        let tieredSettings = ShikiSettings(
            appearance: .auto,
            lightTheme: "github-light",
            darkTheme: "catppuccin-mocha",
            maxFullHighlightLines: 250
        )

        #expect(highlighter.cachedPreviewCount == 0)
        let htmlFirst = try highlighter.highlightFile(at: fileURL, settings: tieredSettings)
        #expect(highlighter.cachedPreviewCount == 1)
        #expect(htmlFirst.contains("Syntax-highlighted first 250 of 600 lines"))
        #expect(htmlFirst.contains("data-line=\"600\""))

        // Second call hits the in-memory LRU cache
        let t0 = CFAbsoluteTimeGetCurrent()
        let htmlCached = try highlighter.highlightFile(at: fileURL, settings: tieredSettings)
        let hitMs = (CFAbsoluteTimeGetCurrent() - t0) * 1000.0
        #expect(htmlCached == htmlFirst)
        #expect(hitMs < 5.0)

        // Changing settings misses the cache and renders a distinct entry
        var darkForced = tieredSettings
        darkForced.appearance = .dark
        let htmlDark = try highlighter.highlightFile(at: fileURL, settings: darkForced)
        #expect(highlighter.cachedPreviewCount == 2)
        #expect(htmlDark.contains("data-appearance=\"dark\""))

        // Modifying the file invalidates the old mtime/size key
        let sourceV2 = "export const updatedMarker = 'v2_fresh';\n"
        try sourceV2.write(to: fileURL, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes(
            [.modificationDate: Date().addingTimeInterval(2.0)],
            ofItemAtPath: fileURL.path
        )
        let htmlUpdated = try highlighter.highlightFile(at: fileURL, settings: tieredSettings)
        #expect(htmlUpdated.contains("v2_fresh"))
    }

    @Test("Verifies packaged ShikiLookExtension.appex bundle resources and plist")
    func verifiesPackagedAppexBundle() throws {
        let rootDir = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let appexURL = rootDir.appendingPathComponent("dist/ShikiLook.app/Contents/PlugIns/ShikiLookExtension.appex")
        guard FileManager.default.fileExists(atPath: appexURL.path) else {
            return
        }

        let plistURL = appexURL.appendingPathComponent("Contents/Info.plist")
        let plistData = try Data(contentsOf: plistURL)
        let plist = try #require(
            try PropertyListSerialization.propertyList(from: plistData, options: [], format: nil) as? [String: Any]
        )
        let nsExt = try #require(plist["NSExtension"] as? [String: Any])
        #expect(nsExt["NSExtensionPointIdentifier"] as? String == "com.apple.quicklook.preview")
        #expect(nsExt["NSExtensionPrincipalClass"] as? String == "ShikiLookPreviewProvider")
        let attrs = try #require(nsExt["NSExtensionAttributes"] as? [String: Any])
        #expect(attrs["QLIsDataBasedPreview"] as? Bool == true)
        let types = try #require(attrs["QLSupportedContentTypes"] as? [String])
        #expect(types.contains("public.source-code"))
        #expect(types.contains("com.microsoft.typescript"))
        #expect(types.contains("org.rust-lang.rust-source"))

        let bundledShiki = appexURL.appendingPathComponent("Contents/Resources/shiki")
        let highlighter = ShikiHighlighter(resourcesURL: bundledShiki)
        let providerSource = rootDir.appendingPathComponent("Sources/ShikiLookExtension/PreviewProvider.swift")
        let html = try highlighter.highlightFile(at: providerSource)
        #expect(html.contains("ShikiLookPreviewProvider"))
        #expect(html.contains("PreviewProvider.swift"))
        #expect(html.contains(">Swift<"))
    }
}
