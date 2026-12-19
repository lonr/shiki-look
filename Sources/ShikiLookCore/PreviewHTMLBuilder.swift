import Foundation

public enum PreviewHTMLBuilder {
    public static func buildDocument(
        highlightResult: ShikiHighlightResult,
        snapshot: SourceFileSnapshot,
        settings: ShikiSettings
    ) -> String {
        let light = highlightResult.lightPalette
        let dark = highlightResult.darkPalette

        let metaColorScheme: String
        let cssColorScheme: String
        switch settings.appearance {
        case .auto:
            metaColorScheme = "light dark"
            cssColorScheme = "light dark"
        case .light:
            metaColorScheme = "only light"
            cssColorScheme = "only light"
        case .dark:
            metaColorScheme = "only dark"
            cssColorScheme = "only dark"
        }

        let digits = max(2, String(highlightResult.lineCount).count)
        let gutterCh = digits + 2
        let lineHeightPx = Int(ceil(settings.fontSize * settings.lineHeight))
        let chunkIntrinsicPx = max(1200, 200 * lineHeightPx)

        let escapedTitle = escapeHTML(snapshot.fileName)
        let escapedLanguage = escapeHTML(highlightResult.languageDisplayName)
        let escapedSize = escapeHTML(snapshot.formattedFileSize)
        let escapedEncoding = escapeHTML(snapshot.encodingName)
        let lineWord = highlightResult.lineCount == 1 ? "line" : "lines"

        var noticesHTML = ""
        if snapshot.isTruncated {
            let shownBytes = ByteCountFormatter.string(fromByteCount: Int64(snapshot.previewByteCount), countStyle: .file)
            let reason = snapshot.isTruncatedByLines
                ? "Showing first \(highlightResult.lineCount) lines of \(escapedSize) to keep Quick Look instant."
                : "Showing first \(escapeHTML(shownBytes)) of \(escapedSize) (\(highlightResult.lineCount) lines) to keep Quick Look instant."
            noticesHTML = """
            <div class="truncation-banner" role="note">
              <span>\(reason)</span>
            </div>
            """
        }

        let headerHTML: String
        if settings.showHeader {
            headerHTML = """
            <header class="preview-header">
              <div class="file-meta">
                <span class="file-name" title="\(escapedTitle)">\(escapedTitle)</span>
                <span class="badge badge-lang">\(escapedLanguage)</span>
              </div>
              <div class="file-stats">
                <span>\(highlightResult.lineCount) \(lineWord)</span>
                <span class="dot" aria-hidden="true">·</span>
                <span>\(escapedSize)</span>
                <span class="dot" aria-hidden="true">·</span>
                <span>\(escapedEncoding)</span>
                <span class="copy">
                  <button type="button" class="copy-button" command="--copy" commandfor="code-content" aria-label="Copy source code">
                    <svg class="icon icon-copy" aria-hidden="true" viewBox="0 0 16 16" width="14" height="14" fill="none" stroke="currentColor" stroke-width="1.4" stroke-linecap="round" stroke-linejoin="round">
                      <rect x="5.5" y="5.5" width="8" height="8" rx="1.6"></rect>
                      <path d="M10.5 5.5V3.6A1.6 1.6 0 0 0 8.9 2H3.6A1.6 1.6 0 0 0 2 3.6v5.3a1.6 1.6 0 0 0 1.6 1.6h1.9"></path>
                    </svg>
                    <svg class="icon icon-check" aria-hidden="true" viewBox="0 0 16 16" width="14" height="14" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">
                      <path d="M3.2 8.5 6.5 11.8 12.8 4.5"></path>
                    </svg>
                  </button>
                  <span class="tip" role="status"></span>
                </span>
              </div>
            </header>
            """
        } else {
            headerHTML = ""
        }

        let lineNumbersClass = settings.showLineNumbers ? "has-line-numbers" : "no-line-numbers"
        let wrapClass = settings.wordWrap ? "wrap-lines" : "no-wrap"

        return """
        <!DOCTYPE html>
        <html lang="en" data-appearance="\(settings.appearance.rawValue)">
        <head>
          <meta charset="utf-8">
          <meta name="viewport" content="width=device-width, initial-scale=1">
          <meta name="color-scheme" content="\(metaColorScheme)">
          <title>\(escapedTitle)</title>
          <style>
            :root {
              --sl-bg-light: \(light.bg);
              --sl-bg-dark: \(dark.bg);
              --sl-fg-light: \(light.fg);
              --sl-fg-dark: \(dark.fg);
              --sl-surface-light: \(light.surfaceBg);
              --sl-surface-dark: \(dark.surfaceBg);
              --sl-border-light: \(light.borderColor);
              --sl-border-dark: \(dark.borderColor);
              --sl-gutter-light: \(light.gutterFg);
              --sl-gutter-dark: \(dark.gutterFg);
              --sl-muted-light: \(light.mutedFg);
              --sl-muted-dark: \(dark.mutedFg);
              --sl-badge-light: \(light.badgeBg);
              --sl-badge-dark: \(dark.badgeBg);
              --sl-scroll-thumb-light: \(light.scrollbarThumb);
              --sl-scroll-thumb-dark: \(dark.scrollbarThumb);
              --sl-scroll-track-light: \(light.scrollbarTrack);
              --sl-scroll-track-dark: \(dark.scrollbarTrack);
              --sl-selection-light: \(light.selectionBg);
              --sl-selection-dark: \(dark.selectionBg);

              /* Default light tokens (or forced dark below) */
              --sl-bg: var(--sl-bg-light);
              --sl-fg: var(--sl-fg-light);
              --sl-surface: var(--sl-surface-light);
              --sl-border: var(--sl-border-light);
              --sl-gutter: var(--sl-gutter-light);
              --sl-muted: var(--sl-muted-light);
              --sl-badge: var(--sl-badge-light);
              --scrollbar-thumb: var(--sl-scroll-thumb-light);
              --scrollbar-track: var(--sl-scroll-track-light);
              --sl-selection: var(--sl-selection-light);

              --sl-font-family: \(settings.cssFontStack);
              --sl-font-size: \(String(format: "%.1fpx", settings.fontSize));
              --sl-line-height: \(String(format: "%.2f", settings.lineHeight));
              --sl-tab-size: \(settings.tabSize);
              --sl-gutter-width: \(gutterCh)ch;
              --chunk-intrinsic-height: \(chunkIntrinsicPx)px;

              @media (prefers-color-scheme: dark) {
                --sl-bg: var(--sl-bg-dark);
                --sl-fg: var(--sl-fg-dark);
                --sl-surface: var(--sl-surface-dark);
                --sl-border: var(--sl-border-dark);
                --sl-gutter: var(--sl-gutter-dark);
                --sl-muted: var(--sl-muted-dark);
                --sl-badge: var(--sl-badge-dark);
                --scrollbar-thumb: var(--sl-scroll-thumb-dark);
                --scrollbar-track: var(--sl-scroll-track-dark);
                --sl-selection: var(--sl-selection-dark);
              }

              @supports (color: light-dark(white, black)) {
                --sl-bg: light-dark(var(--sl-bg-light), var(--sl-bg-dark));
                --sl-fg: light-dark(var(--sl-fg-light), var(--sl-fg-dark));
                --sl-surface: light-dark(var(--sl-surface-light), var(--sl-surface-dark));
                --sl-border: light-dark(var(--sl-border-light), var(--sl-border-dark));
                --sl-gutter: light-dark(var(--sl-gutter-light), var(--sl-gutter-dark));
                --sl-muted: light-dark(var(--sl-muted-light), var(--sl-muted-dark));
                --sl-badge: light-dark(var(--sl-badge-light), var(--sl-badge-dark));
                --scrollbar-thumb: light-dark(var(--sl-scroll-thumb-light), var(--sl-scroll-thumb-dark));
                --scrollbar-track: light-dark(var(--sl-scroll-track-light), var(--sl-scroll-track-dark));
                --sl-selection: light-dark(var(--sl-selection-light), var(--sl-selection-dark));
              }

              color-scheme: \(cssColorScheme);
              background-color: var(--sl-bg);
              color: var(--sl-fg);
              scrollbar-color: var(--scrollbar-thumb) var(--scrollbar-track);
            }

            html[data-appearance="light"] {
              color-scheme: only light;
              --sl-bg: var(--sl-bg-light);
              --sl-fg: var(--sl-fg-light);
              --sl-surface: var(--sl-surface-light);
              --sl-border: var(--sl-border-light);
              --sl-gutter: var(--sl-gutter-light);
              --sl-muted: var(--sl-muted-light);
              --sl-badge: var(--sl-badge-light);
              --scrollbar-thumb: var(--sl-scroll-thumb-light);
              --scrollbar-track: var(--sl-scroll-track-light);
              --sl-selection: var(--sl-selection-light);
              background-color: var(--sl-bg);
              color: var(--sl-fg);
            }

            html[data-appearance="dark"] {
              color-scheme: only dark;
              --sl-bg: var(--sl-bg-dark);
              --sl-fg: var(--sl-fg-dark);
              --sl-surface: var(--sl-surface-dark);
              --sl-border: var(--sl-border-dark);
              --sl-gutter: var(--sl-gutter-dark);
              --sl-muted: var(--sl-muted-dark);
              --sl-badge: var(--sl-badge-dark);
              --scrollbar-thumb: var(--sl-scroll-thumb-dark);
              --scrollbar-track: var(--sl-scroll-track-dark);
              --sl-selection: var(--sl-selection-dark);
              background-color: var(--sl-bg);
              color: var(--sl-fg);
            }

            @supports not (scrollbar-color: auto) {
              :root, .code-viewport {
                scrollbar-width: auto;
              }
              ::-webkit-scrollbar {
                width: 12px;
                height: 12px;
              }
              ::-webkit-scrollbar-thumb {
                background: var(--scrollbar-thumb);
              }
              ::-webkit-scrollbar-track {
                background: var(--scrollbar-track);
              }
            }

            *, *::before, *::after {
              box-sizing: border-box;
            }

            html, body {
              margin: 0;
              padding: 0;
              min-block-size: 100%;
              background-color: var(--sl-bg);
              color: var(--sl-fg);
              -webkit-font-smoothing: antialiased;
              text-rendering: optimizeLegibility;
            }

            ::selection {
              background-color: var(--sl-selection);
            }

            .preview-header {
              position: sticky;
              inset-block-start: 0;
              z-index: 10;
              display: flex;
              align-items: center;
              justify-content: space-between;
              gap: 12px;
              padding: 8px 14px;
              background-color: var(--sl-surface);
              border-block-end: 1px solid var(--sl-border);
              font-family: -apple-system, BlinkMacSystemFont, "SF Pro Text", sans-serif;
              font-size: 12px;
              line-height: 1.4;
              user-select: none;
              -webkit-user-select: none;
            }

            .file-meta {
              display: flex;
              align-items: center;
              gap: 8px;
              min-inline-size: 0;
            }

            .file-name {
              font-weight: 600;
              color: var(--sl-fg);
              white-space: nowrap;
              overflow: hidden;
              text-overflow: ellipsis;
            }

            .badge-lang {
              flex: none;
              padding: 2px 7px;
              border-radius: 5px;
              background-color: var(--sl-badge);
              border: 1px solid var(--sl-border);
              color: var(--sl-muted);
              font-size: 11px;
              font-weight: 500;
            }

            .file-stats {
              display: flex;
              align-items: center;
              gap: 6px;
              flex: none;
              color: var(--sl-muted);
              font-variant-numeric: tabular-nums;
            }

            .dot {
              opacity: 0.55;
            }

            .truncation-banner {
              padding: 6px 14px;
              background-color: var(--sl-badge);
              border-block-end: 1px solid var(--sl-border);
              color: var(--sl-muted);
              font-family: -apple-system, BlinkMacSystemFont, "SF Pro Text", sans-serif;
              font-size: 11.5px;
            }

            /* Accessible copy button following modern-web-guidance copy-button */
            .copy {
              position: relative;
              display: inline-flex;
              align-items: center;
              margin-inline-start: 4px;
            }

            .copy-button {
              display: inline-flex;
              align-items: center;
              justify-content: center;
              min-inline-size: 26px;
              min-block-size: 26px;
              padding: 4px;
              border-radius: 6px;
              border: 1px solid var(--sl-border);
              background-color: var(--sl-bg);
              color: var(--sl-muted);
              cursor: pointer;
              transition: background-color 0.14s ease, color 0.14s ease, border-color 0.14s ease;
            }

            .copy-button:hover,
            .copy-button:focus-visible {
              color: var(--sl-fg);
              background-color: var(--sl-badge);
            }

            .copy-button .icon-check {
              display: none;
            }

            .copy-button[data-copied] .icon-copy {
              display: none;
            }

            .copy-button[data-copied] .icon-check {
              display: block;
            }

            .tip {
              position: absolute;
              inset-inline-end: calc(100% + 6px);
              inset-block-start: 50%;
              transform: translateY(-50%);
              padding: 2px 7px;
              border-radius: 5px;
              background-color: var(--sl-bg);
              border: 1px solid var(--sl-border);
              color: var(--sl-fg);
              font-size: 11px;
              white-space: nowrap;
              pointer-events: none;
              opacity: 0;
              transition: opacity 0.15s ease;
            }

            .copy-button[data-copied] + .tip,
            .copy-button[data-failed] + .tip {
              opacity: 1;
            }

            @media (prefers-reduced-motion: reduce) {
              .copy-button, .tip {
                transition: opacity 0.12s linear;
              }
            }

            .code-viewport {
              inline-size: 100%;
              overflow-x: auto;
              scrollbar-color: var(--scrollbar-thumb) var(--scrollbar-track);
            }

            /* Shiki dual-theme variable resolution */
            pre.shiki {
              margin: 0;
              padding: 12px 0 18px 0;
              font-family: var(--sl-font-family);
              font-size: var(--sl-font-size);
              line-height: var(--sl-line-height);
              tab-size: var(--sl-tab-size);
              white-space: normal;
              background-color: var(--shiki-light-bg);
              color: var(--shiki-light);
              outline: none;
            }

            .shiki span {
              color: var(--shiki-light);
              font-style: var(--shiki-light-font-style, normal);
              font-weight: var(--shiki-light-font-weight, inherit);
              text-decoration: var(--shiki-light-text-decoration, none);
            }

            @media (prefers-color-scheme: dark) {
              html[data-appearance="auto"] pre.shiki {
                background-color: var(--shiki-dark-bg);
                color: var(--shiki-dark);
              }
              html[data-appearance="auto"] .shiki span {
                color: var(--shiki-dark);
                font-style: var(--shiki-dark-font-style, normal);
                font-weight: var(--shiki-dark-font-weight, inherit);
                text-decoration: var(--shiki-dark-text-decoration, none);
              }
            }

            html[data-appearance="dark"] pre.shiki {
              background-color: var(--shiki-dark-bg);
              color: var(--shiki-dark);
            }

            html[data-appearance="dark"] .shiki span {
              color: var(--shiki-dark);
              font-style: var(--shiki-dark-font-style, normal);
              font-weight: var(--shiki-dark-font-weight, inherit);
              text-decoration: var(--shiki-dark-text-decoration, none);
            }

            @supports (color: light-dark(white, black)) {
              pre.shiki {
                background-color: light-dark(var(--shiki-light-bg), var(--shiki-dark-bg));
                color: light-dark(var(--shiki-light), var(--shiki-dark));
              }
              .shiki span {
                color: light-dark(var(--shiki-light), var(--shiki-dark));
              }
            }

            pre.shiki code {
              display: block;
              font-family: inherit;
              font-size: inherit;
              line-height: inherit;
            }

            /* Remove raw newline whitespace between block-level .line spans */
            .code-chunk {
              display: block;
            }

            /* Strictly off-screen chunks (lines 201+) use content-visibility: auto + contain-intrinsic-size */
            .deferred-chunk {
              content-visibility: auto;
              contain-intrinsic-size: auto none auto var(--chunk-intrinsic-height);
            }

            pre.shiki .line {
              display: block;
              padding-inline-end: 18px;
              min-block-size: calc(1em * var(--sl-line-height));
            }

            .no-line-numbers pre.shiki .line {
              padding-inline-start: 16px;
            }

            .has-line-numbers pre.shiki .line {
              position: relative;
              padding-inline-start: calc(var(--sl-gutter-width) + 20px);
            }

            .has-line-numbers pre.shiki .line::before {
              content: attr(data-line);
              position: absolute;
              inset-inline-start: 0;
              inline-size: var(--sl-gutter-width);
              padding-inline-end: 6px;
              text-align: right;
              color: var(--sl-gutter);
              font-variant-numeric: tabular-nums;
              user-select: none;
              -webkit-user-select: none;
              pointer-events: none;
            }

            .wrap-lines .code-viewport {
              overflow-x: hidden;
            }

            .wrap-lines pre.shiki {
              inline-size: 100%;
            }

            .wrap-lines pre.shiki .line {
              white-space: pre-wrap;
              overflow-wrap: anywhere;
            }

            .no-wrap pre.shiki {
              min-inline-size: 100%;
              inline-size: max-content;
            }

            .no-wrap pre.shiki .line {
              white-space: pre;
            }
          </style>
        </head>
        <body class="\(lineNumbersClass) \(wrapClass)">
          \(headerHTML)
          \(noticesHTML)
          <main class="code-viewport">
            \(highlightResult.html)
          </main>
          <script>
            (() => {
              const timers = new WeakMap();
              let lastMessage = '';

              function legacyCopy(text) {
                const previousFocus = document.activeElement;
                const field = Object.assign(document.createElement('textarea'), { value: text });
                field.setAttribute('readonly', '');
                field.style.cssText = 'position:fixed;inset-block-start:0;opacity:0';
                document.body.append(field);
                field.select();
                try {
                  return document.execCommand('copy');
                } finally {
                  field.remove();
                  previousFocus?.focus?.({ preventScroll: true });
                }
              }

              function report(button, ok) {
                const tip = button.nextElementSibling;
                if (!tip) return;
                clearTimeout(timers.get(button));
                button.removeAttribute('data-copied');
                button.removeAttribute('data-failed');
                let message = ok ? 'Copied' : 'Copy failed';
                if (message === lastMessage) message += '\u{00A0}';
                lastMessage = message;
                tip.textContent = '';
                void button.offsetWidth;
                button.setAttribute(ok ? 'data-copied' : 'data-failed', '');
                requestAnimationFrame(() => { tip.textContent = message; });
                timers.set(button, setTimeout(() => {
                  button.removeAttribute('data-copied');
                  button.removeAttribute('data-failed');
                  tip.textContent = '';
                }, 2000));
              }

              async function copy(button, target) {
                const text = target.innerText;
                if (!text) return;
                try {
                  await navigator.clipboard.writeText(text);
                  report(button, true);
                } catch {
                  if (legacyCopy(text)) {
                    report(button, true);
                  } else {
                    report(button, false);
                  }
                }
              }

              if ('CommandEvent' in window) {
                document.addEventListener('command', (event) => {
                  if (event.command && event.command.startsWith('--copy')) {
                    copy(event.source, event.target);
                  }
                }, true);
              } else {
                document.addEventListener('click', (event) => {
                  if (event.defaultPrevented) return;
                  const button = event.target.closest('button[command^="--copy"]');
                  if (!button) return;
                  const target = document.getElementById(button.getAttribute('commandfor'));
                  if (target) copy(button, target);
                });
              }
            })();
          </script>
        </body>
        </html>
        """
    }

    public static func buildBinaryNoticeDocument(
        snapshot: SourceFileSnapshot,
        settings: ShikiSettings
    ) -> String {
        let escapedTitle = escapeHTML(snapshot.fileName)
        let escapedSize = escapeHTML(snapshot.formattedFileSize)
        let metaScheme: String = switch settings.appearance {
        case .auto: "light dark"
        case .light: "only light"
        case .dark: "only dark"
        }

        return """
        <!DOCTYPE html>
        <html lang="en" data-appearance="\(settings.appearance.rawValue)">
        <head>
          <meta charset="utf-8">
          <meta name="color-scheme" content="\(metaScheme)">
          <title>\(escapedTitle)</title>
          <style>
            :root {
              --bg-l: #ffffff;
              --bg-d: #1e1e2e;
              --fg-l: #24292e;
              --fg-d: #cdd6f4;
              --muted-l: #57606a;
              --muted-d: #a6adc8;
              --card-l: #f6f8fa;
              --card-d: #27273a;
              --border-l: #d0d7de;
              --border-d: #3b3d54;
              --bg: var(--bg-l);
              --fg: var(--fg-l);
              --muted: var(--muted-l);
              --card: var(--card-l);
              --border: var(--border-l);
              @media (prefers-color-scheme: dark) {
                --bg: var(--bg-d);
                --fg: var(--fg-d);
                --muted: var(--muted-d);
                --card: var(--card-d);
                --border: var(--border-d);
              }
              @supports (color: light-dark(white, black)) {
                --bg: light-dark(var(--bg-l), var(--bg-d));
                --fg: light-dark(var(--fg-l), var(--fg-d));
                --muted: light-dark(var(--muted-l), var(--muted-d));
                --card: light-dark(var(--card-l), var(--card-d));
                --border: light-dark(var(--border-l), var(--border-d));
              }
              color-scheme: \(metaScheme);
              background-color: var(--bg);
              color: var(--fg);
            }
            html, body {
              margin: 0;
              block-size: 100%;
              display: grid;
              place-items: center;
              font-family: -apple-system, BlinkMacSystemFont, "SF Pro Text", sans-serif;
              background-color: var(--bg);
              color: var(--fg);
            }
            .binary-card {
              padding: 24px 32px;
              border-radius: 12px;
              background-color: var(--card);
              border: 1px solid var(--border);
              text-align: center;
            }
            .binary-title {
              margin: 0 0 6px;
              font-size: 15px;
              font-weight: 600;
            }
            .binary-sub {
              margin: 0;
              font-size: 13px;
              color: var(--muted);
            }
          </style>
        </head>
        <body>
          <div class="binary-card">
            <p class="binary-title">\(escapedTitle)</p>
            <p class="binary-sub">Binary file · \(escapedSize)</p>
          </div>
        </body>
        </html>
        """
    }

    public static func escapeHTML(_ text: String) -> String {
        var out = ""
        out.reserveCapacity(text.count)
        for ch in text {
            switch ch {
            case "&": out.append("&amp;")
            case "<": out.append("&lt;")
            case ">": out.append("&gt;")
            case "\"": out.append("&quot;")
            case "'": out.append("&#39;")
            default: out.append(ch)
            }
        }
        return out
    }
}
