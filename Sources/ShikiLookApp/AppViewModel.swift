import AppKit
import Foundation
import ShikiLookCore
import SwiftUI
import UniformTypeIdentifiers

enum ExtensionRegistrationState: Equatable {
    case checking
    case registeredEnabled
    case registeredDisabled
    case notRegistered
}

@MainActor
final class AppViewModel: ObservableObject {
    @Published var settings: ShikiSettings {
        didSet {
            if settings != oldValue {
                ShikiSettingsStore.save(settings)
                scheduleRender()
            }
        }
    }

    @Published private(set) var lightThemes: [ShikiThemeInfo] = []
    @Published private(set) var darkThemes: [ShikiThemeInfo] = []
    @Published private(set) var totalLanguageCount: Int = 0
    @Published private(set) var renderedHTML: String = ""
    @Published private(set) var extensionState: ExtensionRegistrationState = .checking

    @Published var selectedSampleID: String = SampleSnippet.all[0].id {
        didSet {
            if selectedSampleID != oldValue {
                customFileURL = nil
                scheduleRender()
            }
        }
    }

    @Published var customFileURL: URL? {
        didSet {
            scheduleRender()
        }
    }

    private var renderTask: Task<Void, Never>?

    init() {
        self.settings = ShikiSettingsStore.load()
        loadManifestMetadata()
        refreshExtensionStatus()
        scheduleRender()
    }

    func resetDefaults() {
        settings = ShikiSettings()
    }

    func chooseFile() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Preview"
        if panel.runModal() == .OK, let url = panel.url {
            customFileURL = url
        }
    }

    func openQuickLookSystemSettings() {
        let candidates = [
            "x-apple.systempreferences:com.apple.LoginItems-Settings.extension",
            "x-apple.systempreferences:com.apple.ExtensionsPreferences"
        ]
        for raw in candidates {
            if let url = URL(string: raw), NSWorkspace.shared.open(url) {
                return
            }
        }
    }

    func refreshExtensionStatus() {
        extensionState = .checking
        let extID = ShikiSettings.extensionBundleIdentifier
        Task.detached(priority: .utility) {
            let state = Self.queryPluginKitState(extensionBundleID: extID)
            await MainActor.run {
                self.extensionState = state
            }
        }
    }

    private nonisolated static func queryPluginKitState(extensionBundleID: String) -> ExtensionRegistrationState {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/pluginkit")
        process.arguments = ["-m", "-A", "-D", "-i", extensionBundleID]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = Pipe()

        do {
            try process.run()
            process.waitUntilExit()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            let output = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !output.isEmpty, output.contains(extensionBundleID) else {
                return .notRegistered
            }
            if output.hasPrefix("-") {
                return .registeredDisabled
            }
            return .registeredEnabled
        } catch {
            return .notRegistered
        }
    }

    private func loadManifestMetadata() {
        if let manifest = try? ShikiHighlighter.shared.loadManifest() {
            self.lightThemes = manifest.lightThemes
            self.darkThemes = manifest.darkThemes
            self.totalLanguageCount = manifest.languages.count
        }
    }

    private func scheduleRender() {
        renderTask?.cancel()
        let currentSettings = settings
        let fileURL = customFileURL
        let sample = SampleSnippet.all.first(where: { $0.id == selectedSampleID }) ?? SampleSnippet.all[0]

        renderTask = Task.detached(priority: .userInitiated) {
            let html: String
            do {
                if let fileURL {
                    html = try ShikiHighlighter.shared.highlightFile(at: fileURL, settings: currentSettings)
                } else {
                    let result = try ShikiHighlighter.shared.highlight(
                        code: sample.code,
                        language: sample.language,
                        settings: currentSettings
                    )
                    let snapshot = SourceFileSnapshot(
                        fileName: sample.fileName,
                        fileExtension: (sample.fileName as NSString).pathExtension,
                        content: .text(sample.code),
                        totalByteCount: Int64(sample.code.utf8.count),
                        previewByteCount: sample.code.utf8.count,
                        encodingName: "UTF-8"
                    )
                    html = PreviewHTMLBuilder.buildDocument(
                        highlightResult: result,
                        snapshot: snapshot,
                        settings: currentSettings
                    )
                }
            } catch {
                html = "<pre style=\"padding:16px;font-family:monospace;\">Preview error: \(PreviewHTMLBuilder.escapeHTML(error.localizedDescription))</pre>"
            }

            guard !Task.isCancelled else { return }
            await MainActor.run {
                self.renderedHTML = html
            }
        }
    }
}
