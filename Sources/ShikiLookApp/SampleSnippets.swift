import Foundation

public struct SampleSnippet: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let fileName: String
    public let language: String
    public let code: String

    public static let all: [SampleSnippet] = [
        SampleSnippet(
            id: "swift",
            title: "Swift",
            fileName: "PreviewEngine.swift",
            language: "swift",
            code: """
            import Foundation
            import QuickLookUI

            /// Renders syntax-highlighted previews via Shiki + JavaScriptCore.
            @MainActor
            public struct CodePreviewViewModel {
                public let title: String
                public private(set) var renderedLines: Int = 0

                public init(title: String) {
                    self.title = title
                }

                public func formatSummary(byteCount: Int64) -> String {
                    let size = ByteCountFormatter.string(fromByteCount: byteCount, countStyle: .file)
                    return "\\(title) — \\(renderedLines) lines (\\(size))"
                }
            }
            """
        ),
        SampleSnippet(
            id: "tsx",
            title: "TypeScript (TSX)",
            fileName: "CodeCard.tsx",
            language: "tsx",
            code: """
            import { useMemo, useState } from 'react';

            interface CodeCardProps {
              filename: string;
              tokens: readonly string[];
              defaultExpanded?: boolean;
            }

            export function CodeCard({ filename, tokens, defaultExpanded = true }: CodeCardProps) {
              const [expanded, setExpanded] = useState(defaultExpanded);
              const badge = useMemo(() => `${tokens.length} tokens`, [tokens.length]);

              return (
                <section className="code-card" data-expanded={expanded}>
                  <header onClick={() => setExpanded((prev) => !prev)}>
                    <h3>{filename}</h3>
                    <span className="badge">{badge}</span>
                  </header>
                </section>
              );
            }
            """
        ),
        SampleSnippet(
            id: "rust",
            title: "Rust",
            fileName: "highlighter.rs",
            language: "rust",
            code: """
            use std::collections::HashMap;
            use std::path::Path;

            #[derive(Debug, Clone)]
            pub struct GrammarRegistry<'a> {
                by_ext: HashMap<&'a str, &'a str>,
            }

            impl<'a> GrammarRegistry<'a> {
                pub fn new() -> Self {
                    let mut by_ext = HashMap::new();
                    by_ext.insert("rs", "rust");
                    by_ext.insert("swift", "swift");
                    Self { by_ext }
                }

                pub fn resolve(&self, path: &Path) -> &'a str {
                    path.extension()
                        .and_then(|ext| ext.to_str())
                        .and_then(|ext| self.by_ext.get(ext).copied())
                        .unwrap_or("text")
                }
            }
            """
        ),
        SampleSnippet(
            id: "python",
            title: "Python",
            fileName: "pipeline.py",
            language: "python",
            code: """
            from dataclasses import dataclass
            from pathlib import Path
            from typing import Iterable


            @dataclass(frozen=True, slots=True)
            class FileStats:
                path: Path
                lines: int
                bytes_size: int


            def summarize_sources(paths: Iterable[Path]) -> list[FileStats]:
                results: list[FileStats] = []
                for path in paths:
                    if not path.is_file():
                        continue
                    text = path.read_text(encoding="utf-8", errors="replace")
                    results.append(FileStats(path=path, lines=len(text.splitlines()), bytes_size=path.stat().st_size))
                return sorted(results, key=lambda item: item.bytes_size, reverse=True)
            """
        ),
        SampleSnippet(
            id: "vue",
            title: "Vue SFC",
            fileName: "ThemeBadge.vue",
            language: "vue",
            code: """
            <script setup lang="ts">
            import { computed } from 'vue';

            const props = defineProps<{ theme: string; dark: boolean }>();
            const modeLabel = computed(() => (props.dark ? 'Dark' : 'Light'));
            </script>

            <template>
              <span class="pill" :data-mode="modeLabel.toLowerCase()">
                <strong>{{ props.theme }}</strong>
                <em>{{ modeLabel }}</em>
              </span>
            </template>

            <style scoped>
            .pill {
              display: inline-flex;
              gap: 0.5rem;
              padding: 0.25rem 0.65rem;
              border-radius: 999px;
            }
            </style>
            """
        ),
        SampleSnippet(
            id: "toml",
            title: "TOML",
            fileName: "Cargo.toml",
            language: "toml",
            code: """
            [package]
            name = "shiki-look"
            version = "1.0.0"
            edition = "2024"
            description = "macOS Quick Look syntax highlighting powered by Shiki"

            [dependencies]
            serde = { version = "1.0", features = ["derive"] }
            tokio = { version = "1.43", features = ["rt-multi-thread", "macros"] }
            """
        )
    ]
}
