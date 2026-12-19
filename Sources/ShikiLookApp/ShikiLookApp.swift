import AppKit
import ShikiLookCore
import SwiftUI
import UniformTypeIdentifiers

@main
struct ShikiLookApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var viewModel = AppViewModel()

    var body: some Scene {
        WindowGroup("ShikiLook") {
            ContentView(viewModel: viewModel)
                .frame(minWidth: 920, minHeight: 620)
        }
        .defaultSize(width: 1080, height: 700)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApplication.shared.setActivationPolicy(.regular)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

struct ContentView: View {
    @ObservedObject var viewModel: AppViewModel

    var body: some View {
        HSplitView {
            settingsSidebar
                .frame(minWidth: 320, idealWidth: 350, maxWidth: 400)

            previewPane
                .frame(minWidth: 540, maxWidth: .infinity, maxHeight: .infinity)
        }
        .onDrop(of: [.fileURL], isTargeted: nil) { providers in
            guard let provider = providers.first else { return false }
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                if let url {
                    Task { @MainActor in
                        viewModel.customFileURL = url
                    }
                }
            }
            return true
        }
    }

    private var settingsSidebar: some View {
        Form {
            Section {
                extensionStatusRow
            } header: {
                Text("Quick Look Extension")
            }

            Section {
                Picker("Appearance", selection: $viewModel.settings.appearance) {
                    ForEach(AppearanceMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                .pickerStyle(.segmented)

                Picker("Light Theme", selection: $viewModel.settings.lightTheme) {
                    if viewModel.lightThemes.isEmpty {
                        Text("GitHub Light").tag("github-light")
                    } else {
                        ForEach(viewModel.lightThemes) { theme in
                            Text(theme.displayName).tag(theme.id)
                        }
                    }
                }

                Picker("Dark Theme", selection: $viewModel.settings.darkTheme) {
                    if viewModel.darkThemes.isEmpty {
                        Text("GitHub Dark").tag("github-dark")
                    } else {
                        ForEach(viewModel.darkThemes) { theme in
                            Text(theme.displayName).tag(theme.id)
                        }
                    }
                }
            } header: {
                Text("Shiki Themes")
            }

            Section {
                Picker("Font", selection: $viewModel.settings.fontFamily) {
                    ForEach(ShikiSettings.availableFonts, id: \.self) { font in
                        Text(font).tag(font)
                    }
                }

                LabeledContent("Font Size") {
                    HStack(spacing: 8) {
                        Slider(value: $viewModel.settings.fontSize, in: 11...22, step: 0.5)
                        Text(String(format: "%.1f pt", viewModel.settings.fontSize))
                            .monospacedDigit()
                            .frame(width: 52, alignment: .trailing)
                    }
                }

                LabeledContent("Line Height") {
                    HStack(spacing: 8) {
                        Slider(value: $viewModel.settings.lineHeight, in: 1.25...2.0, step: 0.05)
                        Text(String(format: "%.2f", viewModel.settings.lineHeight))
                            .monospacedDigit()
                            .frame(width: 52, alignment: .trailing)
                    }
                }

                Picker("Tab Width", selection: $viewModel.settings.tabSize) {
                    Text("2").tag(2)
                    Text("4").tag(4)
                    Text("8").tag(8)
                }
                .pickerStyle(.segmented)

                Toggle("Show Line Numbers", isOn: $viewModel.settings.showLineNumbers)
                Toggle("Word Wrap Long Lines", isOn: $viewModel.settings.wordWrap)
                Toggle("Show File Info Header", isOn: $viewModel.settings.showHeader)
            } header: {
                Text("Typography & Layout")
            }

            Section {
                Picker("Max File Size", selection: $viewModel.settings.maxFileSizeKB) {
                    Text("256 KB").tag(256)
                    Text("512 KB").tag(512)
                    Text("1 MB").tag(1024)
                    Text("2 MB").tag(2048)
                }

                Picker("Max Lines", selection: $viewModel.settings.maxLines) {
                    Text("2,000 lines").tag(2000)
                    Text("5,000 lines").tag(5000)
                    Text("10,000 lines").tag(10000)
                }

                Picker("Full Highlight Limit", selection: $viewModel.settings.maxFullHighlightLines) {
                    Text("500 lines (Instant)").tag(500)
                    Text("1,500 lines (Balanced)").tag(1500)
                    Text("3,000 lines").tag(3000)
                    Text("All Lines").tag(0)
                }

                HStack {
                    if viewModel.totalLanguageCount > 0 {
                        Text("\(viewModel.totalLanguageCount) Shiki grammars bundled")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Reset Defaults") {
                        viewModel.resetDefaults()
                    }
                    .controlSize(.small)
                }
            } header: {
                Text("Preview Limits")
            }
        }
        .formStyle(.grouped)
    }

    private var extensionStatusRow: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 9, height: 9)
                Text(statusTitle)
                    .font(.subheadline.weight(.medium))
                Spacer()
                Button {
                    viewModel.refreshExtensionStatus()
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(.borderless)
                .help("Refresh extension registration status")
            }

            Text(statusSubtitle)
                .font(.caption)
                .foregroundStyle(.secondary)

            Button("Open Quick Look Extensions Settings…") {
                viewModel.openQuickLookSystemSettings()
            }
            .controlSize(.small)
        }
    }

    private var statusColor: Color {
        switch viewModel.extensionState {
        case .checking: return .gray
        case .registeredEnabled: return .green
        case .registeredDisabled: return .orange
        case .notRegistered: return .yellow
        }
    }

    private var statusTitle: String {
        switch viewModel.extensionState {
        case .checking: return "Checking PlugInKit…"
        case .registeredEnabled: return "Quick Look Extension Active"
        case .registeredDisabled: return "Extension Disabled in Settings"
        case .notRegistered: return "Extension Not Yet Registered"
        }
    }

    private var statusSubtitle: String {
        switch viewModel.extensionState {
        case .checking:
            return "Querying macOS PlugInKit registry."
        case .registeredEnabled:
            return "Select any source file in Finder and press Space to preview with Shiki."
        case .registeredDisabled:
            return "Enable ShikiLook Preview under System Settings → General → Login Items & Extensions → Quick Look."
        case .notRegistered:
            return "Place ShikiLook.app in /Applications (or ~/Applications) and launch it once so macOS registers the extension."
        }
    }

    private var previewPane: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Text("Live Preview")
                    .font(.headline)

                Spacer()

                if let customURL = viewModel.customFileURL {
                    HStack(spacing: 6) {
                        Image(systemName: "doc.text")
                            .foregroundStyle(.secondary)
                        Text(customURL.lastPathComponent)
                            .font(.subheadline)
                            .lineLimit(1)
                        Button {
                            viewModel.customFileURL = nil
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .help("Return to sample snippets")
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(.quaternary, in: Capsule())
                } else {
                    Picker("Sample", selection: $viewModel.selectedSampleID) {
                        ForEach(SampleSnippet.all) { sample in
                            Text(sample.title).tag(sample.id)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 175)
                }

                Button("Open File…") {
                    viewModel.chooseFile()
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(.bar)

            Divider()

            HTMLPreviewWebView(html: viewModel.renderedHTML)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
