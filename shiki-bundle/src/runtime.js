import { createHighlighterCoreSync } from 'shiki/core';
import { createJavaScriptRegexEngine } from 'shiki/engine/javascript';

let highlighter = null;
let manifest = null;
const loadedThemes = new Set();
const loadedGrammars = new Set();
const themePalettes = new Map();

function normalizeHex(hex, fallback) {
  if (typeof hex !== 'string') return fallback;
  const trimmed = hex.trim();
  if (/^#[0-9a-fA-F]{3}$/.test(trimmed)) {
    const r = trimmed[1];
    const g = trimmed[2];
    const b = trimmed[3];
    return `#${r}${r}${g}${g}${b}${b}`;
  }
  if (/^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$/.test(trimmed)) {
    return trimmed;
  }
  return fallback;
}

function hexToRgb(hex) {
  const clean = normalizeHex(hex, '#000000').slice(1, 7);
  const int = Number.parseInt(clean, 16);
  return {
    r: (int >> 16) & 255,
    g: (int >> 8) & 255,
    b: int & 255,
  };
}

function mixHex(hexA, hexB, weightB) {
  const a = hexToRgb(hexA);
  const b = hexToRgb(hexB);
  const wA = 1 - weightB;
  const toHex = (v) => Math.round(Math.max(0, Math.min(255, v))).toString(16).padStart(2, '0');
  return `#${toHex(a.r * wA + b.r * weightB)}${toHex(a.g * wA + b.g * weightB)}${toHex(a.b * wA + b.b * weightB)}`;
}

function extractThemePalette(themeObj, fallbackType) {
  const colors = themeObj?.colors || {};
  const isDark = (themeObj?.type || fallbackType) === 'dark';
  const defaultBg = isDark ? '#1e1e2e' : '#ffffff';
  const defaultFg = isDark ? '#cdd6f4' : '#24292e';

  const bg = normalizeHex(colors['editor.background'] || themeObj?.bg, defaultBg).slice(0, 7);
  const fg = normalizeHex(colors['editor.foreground'] || themeObj?.fg, defaultFg).slice(0, 7);

  const surfaceBg = normalizeHex(
    colors['editorGroupHeader.tabsBackground'] ||
      colors['sideBar.background'] ||
      colors['titleBar.activeBackground'],
    mixHex(bg, fg, isDark ? 0.045 : 0.035)
  ).slice(0, 7);

  const borderColor = normalizeHex(
    colors['editorGroup.border'] ||
      colors['panel.border'] ||
      colors['sideBar.border'],
    mixHex(bg, fg, isDark ? 0.14 : 0.12)
  ).slice(0, 7);

  const gutterFg = normalizeHex(
    colors['editorLineNumber.foreground'],
    mixHex(bg, fg, 0.42)
  ).slice(0, 7);

  const mutedFg = mixHex(bg, fg, 0.62);
  const badgeBg = mixHex(bg, fg, isDark ? 0.11 : 0.08);
  // Ensure >= 3:1 contrast ratio against both track and editor background for macOS overlay scrollbars
  const scrollbarThumb = mixHex(bg, fg, isDark ? 0.46 : 0.48);
  const scrollbarTrack = surfaceBg;
  const selectionBg = mixHex(bg, isDark ? '#58a6ff' : '#0969da', isDark ? 0.30 : 0.20);

  return {
    id: themeObj?.name || '',
    displayName: themeObj?.displayName || themeObj?.name || '',
    type: isDark ? 'dark' : 'light',
    bg,
    fg,
    surfaceBg,
    borderColor,
    gutterFg,
    mutedFg,
    badgeBg,
    scrollbarThumb,
    scrollbarTrack,
    selectionBg,
  };
}

function init(manifestInput) {
  manifest = typeof manifestInput === 'string' ? JSON.parse(manifestInput) : manifestInput;
  if (!highlighter) {
    highlighter = createHighlighterCoreSync({
      themes: [],
      langs: [],
      engine: createJavaScriptRegexEngine({ forgiving: true }),
    });
  }
  return true;
}

function ensureTheme(requestedId, fallbackId) {
  if (!manifest || !highlighter) {
    throw new Error('ShikiLookRuntime not initialized');
  }
  const id = manifest.themes[requestedId] ? requestedId : fallbackId;
  if (!loadedThemes.has(id)) {
    const raw = globalThis.__shikiLoadThemeJSON(id);
    if (!raw) {
      throw new Error(`Unable to load Shiki theme JSON for "${id}"`);
    }
    const themeObj = JSON.parse(raw);
    highlighter.loadThemeSync(themeObj);
    loadedThemes.add(id);
    themePalettes.set(id, extractThemePalette(themeObj, manifest.themes[id]?.type || 'dark'));
  }
  return id;
}

function resolveLanguageId(rawLang) {
  if (!rawLang || !manifest) return 'text';
  const normalized = String(rawLang).trim().toLowerCase();
  if (!normalized || normalized === 'text' || normalized === 'plaintext' || normalized === 'txt' || normalized === 'plain') {
    return 'text';
  }
  if (manifest.languages[normalized]) {
    return normalized;
  }
  if (manifest.aliases[normalized]) {
    return manifest.aliases[normalized];
  }
  return 'text';
}

function ensureLanguage(rawLang) {
  const canonical = resolveLanguageId(rawLang);
  if (canonical === 'text') {
    return 'text';
  }
  const entry = manifest.languages[canonical];
  if (!entry) {
    return 'text';
  }

  const missingGrammars = [];
  for (const grammarName of entry.grammars) {
    if (!loadedGrammars.has(grammarName)) {
      const raw = globalThis.__shikiLoadGrammarJSON(grammarName);
      if (!raw) {
        return 'text';
      }
      missingGrammars.push({ name: grammarName, obj: JSON.parse(raw) });
    }
  }

  if (missingGrammars.length > 0) {
    try {
      highlighter.loadLanguageSync(missingGrammars.map((g) => g.obj));
      for (const g of missingGrammars) {
        loadedGrammars.add(g.name);
      }
    } catch {
      return 'text';
    }
  }

  return canonical;
}

function createLineAndChunkTransformer(chunkSize) {
  return {
    name: 'shiki-look:lines-and-chunks',
    code(codeNode) {
      codeNode.properties = codeNode.properties || {};
      codeNode.properties.id = 'code-content';

      // Extract only element line nodes (Shiki inserts '\n' text nodes between <span class="line">)
      const lineElements = [];
      for (const child of codeNode.children) {
        if (child.type === 'element' && child.tagName === 'span') {
          lineElements.push(child);
        }
      }

      for (let i = 0; i < lineElements.length; i++) {
        const lineEl = lineElements[i];
        lineEl.properties = lineEl.properties || {};
        lineEl.properties['data-line'] = String(i + 1);
      }

      if (chunkSize > 0 && lineElements.length > chunkSize) {
        const chunkNodes = [];
        for (let start = 0; start < lineElements.length; start += chunkSize) {
          const slice = lineElements.slice(start, start + chunkSize);
          const interleaved = [];
          for (let j = 0; j < slice.length; j++) {
            if (j > 0) {
              interleaved.push({ type: 'text', value: '\n' });
            }
            interleaved.push(slice[j]);
          }
          // Only defer chunks strictly below the initial viewport fold (start >= chunkSize)
          const isDeferred = start >= chunkSize;
          chunkNodes.push({
            type: 'element',
            tagName: 'div',
            properties: {
              class: isDeferred ? 'code-chunk deferred-chunk' : 'code-chunk',
            },
            children: interleaved,
          });
          if (start + chunkSize < lineElements.length) {
            chunkNodes.push({ type: 'text', value: '\n' });
          }
        }
        codeNode.children = chunkNodes;
      }
    },
  };
}

function normalizeSourceCode(input) {
  if (typeof input !== 'string' || input.length === 0) {
    return '';
  }
  let normalized = input.replace(/\r\n?/g, '\n');
  // Strip a single trailing POSIX newline so line count matches editors without adding a phantom blank line
  if (normalized.endsWith('\n')) {
    normalized = normalized.slice(0, -1);
  }
  return normalized;
}

function highlight(options) {
  const code = normalizeSourceCode(options?.code ?? '');
  const lightTheme = ensureTheme(options?.lightTheme || 'github-light', 'github-light');
  const darkTheme = ensureTheme(options?.darkTheme || 'github-dark', 'github-dark');
  const resolvedLang = ensureLanguage(options?.lang || 'text');
  const chunkSize = typeof options?.chunkSize === 'number' ? options.chunkSize : 200;

  const lineCount = code.length === 0 ? 1 : code.split('\n').length;

  let html;
  try {
    html = highlighter.codeToHtml(code, {
      lang: resolvedLang,
      themes: {
        light: lightTheme,
        dark: darkTheme,
      },
      defaultColor: false,
      transformers: [createLineAndChunkTransformer(chunkSize)],
    });
  } catch {
    html = highlighter.codeToHtml(code, {
      lang: 'text',
      themes: {
        light: lightTheme,
        dark: darkTheme,
      },
      defaultColor: false,
      transformers: [createLineAndChunkTransformer(chunkSize)],
    });
  }

  const languageDisplayName =
    resolvedLang === 'text'
      ? 'Plain Text'
      : manifest.languages[resolvedLang]?.name || resolvedLang;

  return {
    html,
    resolvedLang,
    languageDisplayName,
    lineCount,
    lightPalette: themePalettes.get(lightTheme),
    darkPalette: themePalettes.get(darkTheme),
  };
}

globalThis.ShikiLookRuntime = {
  init,
  highlight,
  resolveLanguageId,
};
