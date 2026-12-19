# ShikiLook

A native macOS Quick Look preview extension and companion configuration app that renders source code files using [Shiki](https://shiki.style) (`JavaScriptCore` + TextMate grammars + VS Code themes).

## Highlights

- **Offline Shiki 4 Engine**: Bundles **242 programming languages** and **65 official Shiki themes** into deduplicated JSON grammars/themes lazily loaded into a warm `JavaScriptCore` (`JSContext`) runtime (< 1 ms warm highlight latency, zero network calls).
- **Modern Data-Based Quick Look Extension (`QLPreviewProvider`)**: Uses `QLIsDataBasedPreview = true` and `QLPreviewReply(dataOfContentType: .html)` for sandboxed, out-of-process rendering in Finder, Open/Save dialogs, and Spotlight.
- **Adaptive Light & Dark Mode**: Supports `Auto (System)` dual-theme CSS rendering (`light-dark()` + `color-scheme` with `prefers-color-scheme` fallbacks), as well as fixed `Light` or `Dark` themes.
- **Copy-Friendly Line Numbers & Fast Large-File Rendering**: Renders line numbers via unselectable CSS pseudo-elements (`::before`) so `⌘C` copies only clean code, chunks off-screen lines (`201+`) with `content-visibility: auto`, auto-converts binary `.plist` (`bplist00`) files to formatted XML, and safely bounds huge files.
- **Broad File & UTI Coverage**: Declares 48 imported UTIs (`TypeScript`, `TSX`, `Rust`, `Go`, `Zig`, `Vue`, `Svelte`, `Astro`, `TOML`, `Prisma`, `GraphQL`, `Terraform`, `Nix`, `Kotlin`, `Shaders`, etc.) and supports 100 content types plus exact filenames (`Dockerfile`, `Makefile`, `CMakeLists.txt`, `tsconfig.json`, `.env.*`, `.zshrc`) and `#!` shebang detection.
- **Companion macOS App (`ShikiLook.app`)**: Configure light/dark Shiki themes, font family, font size, line height, tab width, word wrap, line numbers, header bar, and preview limits with an instant live preview and drag-and-drop file testing.

## Requirements

- macOS 14.0 (Sonoma) or newer (works with Apple Command Line Tools alone — full Xcode.app is not required)
- Swift 6+ (`xcrun swiftc`)
- Node.js 20+ and `pnpm`

## Build, Test & Install

```bash
# Build dist/ShikiLook.app (including embedded ShikiLookExtension.appex)
make build

# Run Shiki JS runtime tests and Swift Testing unit/integration suite
make test

# Install to ~/Applications/ShikiLook.app and register the Quick Look extension
make install
```

To install into `/Applications` instead of `~/Applications`:

```bash
make install INSTALL_DIR=/Applications
```

After installing, launch `ShikiLook.app` once (or open **System Settings → General → Login Items & Extensions → Quick Look** and ensure **ShikiLook Preview** is enabled), then select any source file in Finder and press **Space**.

## Project Layout

- `shiki-bundle/` — Node/esbuild bundler producing `Resources/shiki/shiki-core.js`, `manifest.json`, 65 `themes/*.json`, and 260 deduplicated `grammars/*.json`
- `Sources/ShikiLookCore/` — Shared Swift library (`ShikiHighlighter`, `LanguageDetector`, `SourceFileReader`, `PreviewHTMLBuilder`, `ShikiSettingsStore`)
- `Sources/ShikiLookExtension/` — Data-based Quick Look preview extension (`PreviewProvider` / `ShikiLookPreviewProvider`)
- `Sources/ShikiLookApp/` — Native SwiftUI companion settings & live preview application
- `Packaging/` & `scripts/` — Entitlements, `Info.plist` UTI generator, procedural Retina `AppIcon.icns` generator, and code-signing bundle assembler
- `Tests/ShikiLookCoreTests/` — Automated Swift Testing suite
