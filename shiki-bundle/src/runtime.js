import { EmulatedRegExp } from 'oniguruma-to-es';
import { createHighlighterCoreSync } from 'shiki/core';
import { createJavaScriptRawEngine } from 'shiki/engine/javascript';

// Expose EmulatedRegExp so precompiled grammar chunks can instantiate emulated patterns
// without duplicating oniguruma-to-es across 260 grammar files.
globalThis.__EmulatedRegExp = EmulatedRegExp;

let highlighter = null;
let manifest = null;
const loadedThemes = new Set();
const loadedGrammars = new Set();
const registeredGrammarObjects = new Map();
const themePalettes = new Map();

globalThis.__shikiRegisterGrammar = (name, grammarObj) => {
  registeredGrammarObjects.set(name, grammarObj);
};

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
      engine: createJavaScriptRawEngine(),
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
      if (!registeredGrammarObjects.has(grammarName)) {
        const ok = globalThis.__shikiEvalGrammar(grammarName);
        if (!ok || !registeredGrammarObjects.has(grammarName)) {
          return 'text';
        }
      }
      missingGrammars.push({
        name: grammarName,
        obj: registeredGrammarObjects.get(grammarName),
      });
    }
  }

  if (missingGrammars.length > 0) {
    try {
      highlighter.loadLanguageSync(missingGrammars.map((g) => g.obj));
      for (const g of missingGrammars) {
        loadedGrammars.add(g.name);
        // Free temporary reference map entry once registered inside highlighter
        registeredGrammarObjects.delete(g.name);
      }
    } catch {
      return 'text';
    }
  }

  return canonical;
}

function parseDualThemeStyle(styleStr) {
  let lCol = null;
  let dCol = null;
  let lStyle = null;
  let dStyle = null;
  let lWeight = null;
  let dWeight = null;
  let lDec = null;
  let dDec = null;

  const parts = styleStr.split(';');
  for (let i = 0; i < parts.length; i++) {
    const part = parts[i];
    if (!part) continue;
    const colon = part.indexOf(':');
    if (colon === -1) continue;
    const key = part.slice(0, colon).trim();
    const val = part.slice(colon + 1).trim();
    switch (key) {
      case '--shiki-light': lCol = val; break;
      case '--shiki-dark': dCol = val; break;
      case '--shiki-light-font-style': lStyle = val; break;
      case '--shiki-dark-font-style': dStyle = val; break;
      case '--shiki-light-font-weight': lWeight = val; break;
      case '--shiki-dark-font-weight': dWeight = val; break;
      case '--shiki-light-text-decoration': lDec = val; break;
      case '--shiki-dark-text-decoration': dDec = val; break;
      default: break;
    }
  }

  return { lCol, dCol, lStyle, dStyle, lWeight, dWeight, lDec, dDec };
}

function createOptimizingTransformer(chunkSize, styleCollector) {
  const classMap = new Map();
  const baseRules = [];
  const darkOverrideRules = [];
  const lightDarkColorRules = [];
  let nextId = 0;

  function internStyle(styleStr) {
    if (!styleStr) return null;
    let cls = classMap.get(styleStr);
    if (cls !== undefined) return cls;

    cls = `c${nextId++}`;
    classMap.set(styleStr, cls);

    const p = parseDualThemeStyle(styleStr);
    const sameFontProps =
      p.lStyle === p.dStyle &&
      p.lWeight === p.dWeight &&
      p.lDec === p.dDec;

    let lightDecls = '';
    if (p.lCol) lightDecls += `color:${p.lCol};`;
    if (p.lStyle) lightDecls += `font-style:${p.lStyle};`;
    else if (!sameFontProps && p.dStyle) lightDecls += 'font-style:normal;';
    if (p.lWeight) lightDecls += `font-weight:${p.lWeight};`;
    else if (!sameFontProps && p.dWeight) lightDecls += 'font-weight:normal;';
    if (p.lDec) lightDecls += `text-decoration:${p.lDec};`;
    else if (!sameFontProps && p.dDec) lightDecls += 'text-decoration:none;';

    if (lightDecls) {
      baseRules.push(`.shiki .${cls}{${lightDecls}}`);
    }

    let darkDecls = '';
    if (p.dCol && p.dCol !== p.lCol) darkDecls += `color:${p.dCol};`;
    if (!sameFontProps) {
      darkDecls += `font-style:${p.dStyle || 'normal'};`;
      if (p.lWeight || p.dWeight) darkDecls += `font-weight:${p.dWeight || 'normal'};`;
      if (p.lDec || p.dDec) darkDecls += `text-decoration:${p.dDec || 'none'};`;
    }

    if (darkDecls) {
      darkOverrideRules.push(`.${cls}{${darkDecls}}`);
    }

    if (p.lCol && p.dCol) {
      lightDarkColorRules.push(`.shiki .${cls}{color:light-dark(${p.lCol},${p.dCol})}`);
    }

    return cls;
  }

  function internChildrenRecursive(node) {
    if (!node.children) return;
    for (let i = 0; i < node.children.length; i++) {
      const child = node.children[i];
      if (child.type === 'element') {
        if (child.properties?.style) {
          const cls = internStyle(child.properties.style);
          delete child.properties.style;
          if (cls) {
            child.properties.class = child.properties.class
              ? `${child.properties.class} ${cls}`
              : cls;
          }
        }
        if (child.children && child.children.length > 0) {
          internChildrenRecursive(child);
        }
      }
    }
  }

  function hasLineContent(node) {
    if (!node.children || node.children.length === 0) return false;
    for (let i = 0; i < node.children.length; i++) {
      const child = node.children[i];
      if (child.type === 'text' && child.value.length > 0) return true;
      if (child.type === 'element' && (child.tagName === 'br' || hasLineContent(child))) return true;
    }
    return false;
  }

  return {
    name: 'shiki-look:class-intern-and-chunks',
    code(codeNode) {
      codeNode.properties = codeNode.properties || {};
      codeNode.properties.id = 'code-content';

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
        internChildrenRecursive(lineEl);
        // Ensure empty block-level .line spans establish an inline line box so WebKit
        // constrains multi-line selection to the content box (excluding the line-number gutter)
        // and preserves blank lines when copying.
        if (!hasLineContent(lineEl)) {
          lineEl.children = [{ type: 'element', tagName: 'br', properties: {}, children: [] }];
        }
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
    root() {
      let css = baseRules.join('');
      if (darkOverrideRules.length > 0) {
        const autoDark = darkOverrideRules.map((r) => `:where(html[data-appearance="auto"]) .shiki ${r}`).join('');
        const forcedDark = darkOverrideRules.map((r) => `:where(html[data-appearance="dark"]) .shiki ${r}`).join('');
        css += `@media(prefers-color-scheme:dark){${autoDark}}${forcedDark}`;
      }
      if (lightDarkColorRules.length > 0) {
        css += `@supports(color:light-dark(white,black)){${lightDarkColorRules.join('')}}`;
      }
      styleCollector.tokenCss = css;
      styleCollector.uniqueClasses = nextId;
    },
  };
}

function escapeHtmlFast(str) {
  if (!/[&<>"]/.test(str)) return str;
  return str
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;');
}

function normalizeSourceCode(input) {
  if (typeof input !== 'string' || input.length === 0) {
    return '';
  }
  let normalized = input.replace(/\r\n?/g, '\n');
  if (normalized.endsWith('\n')) {
    normalized = normalized.slice(0, -1);
  }
  return normalized;
}

function appendPlainDeferredLines(highlightedHtml, tailLines, startLineNumber, chunkSize) {
  const closingTag = '</code></pre>';
  if (!highlightedHtml.endsWith(closingTag) || tailLines.length === 0) {
    return highlightedHtml;
  }

  const effectiveChunk = chunkSize > 0 ? chunkSize : 200;
  const parts = [];
  // Ensure the head section is wrapped in code-chunk blocks if total lines exceed chunkSize
  for (let i = 0; i < tailLines.length; i++) {
    if (i % effectiveChunk === 0) {
      if (i > 0) parts.push('</div>\n');
      parts.push('<div class="code-chunk deferred-chunk">');
    } else {
      parts.push('\n');
    }
    const lineContent = tailLines[i].length > 0 ? escapeHtmlFast(tailLines[i]) : '<br>';
    parts.push(`<span class="line" data-line="${startLineNumber + i}">${lineContent}</span>`);
  }
  parts.push('</div>');

  return highlightedHtml.slice(0, -closingTag.length) + '\n' + parts.join('') + closingTag;
}

function highlight(options) {
  const code = normalizeSourceCode(options?.code ?? '');
  const lightTheme = ensureTheme(options?.lightTheme || 'github-light', 'github-light');
  const darkTheme = ensureTheme(options?.darkTheme || 'github-dark', 'github-dark');
  const resolvedLang = ensureLanguage(options?.lang || 'text');
  const chunkSize = typeof options?.chunkSize === 'number' ? options.chunkSize : 200;
  const maxFullHighlightLines =
    typeof options?.maxFullHighlightLines === 'number' ? options.maxFullHighlightLines : 0;

  const allLines = code.length === 0 ? [''] : code.split('\n');
  const lineCount = allLines.length;

  const shouldTier =
    resolvedLang !== 'text' &&
    maxFullHighlightLines > 0 &&
    lineCount > maxFullHighlightLines;

  const headCode = shouldTier
    ? allLines.slice(0, maxFullHighlightLines).join('\n')
    : code;

  const styleCollector = { tokenCss: '', uniqueClasses: 0 };

  let html;
  try {
    html = highlighter.codeToHtml(headCode, {
      lang: resolvedLang,
      themes: {
        light: lightTheme,
        dark: darkTheme,
      },
      defaultColor: false,
      transformers: [createOptimizingTransformer(chunkSize, styleCollector)],
    });
  } catch {
    styleCollector.tokenCss = '';
    html = highlighter.codeToHtml(headCode, {
      lang: 'text',
      themes: {
        light: lightTheme,
        dark: darkTheme,
      },
      defaultColor: false,
      transformers: [createOptimizingTransformer(chunkSize, styleCollector)],
    });
  }

  if (shouldTier) {
    html = appendPlainDeferredLines(
      html,
      allLines.slice(maxFullHighlightLines),
      maxFullHighlightLines + 1,
      chunkSize
    );
  }

  const languageDisplayName =
    resolvedLang === 'text'
      ? 'Plain Text'
      : manifest.languages[resolvedLang]?.name || resolvedLang;

  return {
    html,
    tokenCss: styleCollector.tokenCss,
    uniqueTokenClasses: styleCollector.uniqueClasses,
    isPartiallyHighlighted: shouldTier,
    fullHighlightedLines: shouldTier ? maxFullHighlightLines : lineCount,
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
