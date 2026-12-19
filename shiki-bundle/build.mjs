import fs from 'node:fs/promises';
import path from 'node:path';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';
import esbuild from 'esbuild';
import { bundledLanguagesInfo, bundledThemesInfo } from 'shiki';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const require = createRequire(import.meta.url);
const outDir = path.resolve(__dirname, '..', 'Resources', 'shiki');
const grammarsDir = path.join(outDir, 'grammars');
const themesDir = path.join(outDir, 'themes');

const precompiledIndex = require.resolve('@shikijs/langs-precompiled');
const precompiledDistDir = path.dirname(precompiledIndex);

async function buildPrecompiledGrammarJS(grammarName) {
  const mjsPath = path.join(precompiledDistDir, `${grammarName}.mjs`);
  const outFile = path.join(grammarsDir, `${grammarName}.js`);

  // Deduplicate sibling sub-grammar imports and share globalThis.__EmulatedRegExp from shiki-core.js
  const deduplicatePlugin = {
    name: 'shiki-look-precompiled-dedup',
    setup(build) {
      build.onResolve({ filter: /^oniguruma-to-es$/ }, () => ({
        path: 'oniguruma-to-es-shim',
        namespace: 'shim',
      }));
      build.onLoad({ filter: /^oniguruma-to-es-shim$/, namespace: 'shim' }, () => ({
        contents: 'export const EmulatedRegExp = globalThis.__EmulatedRegExp;',
        loader: 'js',
      }));

      build.onResolve({ filter: /^\.\/.+\.mjs$/ }, (args) => {
        // Allow resolving the entry target itself, stub out its already-ordered sub-grammar imports
        const resolved = path.resolve(args.resolveDir, args.path);
        if (resolved === mjsPath) {
          return { path: resolved };
        }
        return { path: args.path, namespace: 'empty-dep' };
      });
      build.onLoad({ filter: /.*/, namespace: 'empty-dep' }, () => ({
        contents: 'export default [];',
        loader: 'js',
      }));
    },
  };

  await esbuild.build({
    stdin: {
      contents: `import arr from ${JSON.stringify(mjsPath)};\nglobalThis.__shikiRegisterGrammar(${JSON.stringify(grammarName)}, arr[arr.length - 1]);`,
      resolveDir: precompiledDistDir,
      loader: 'js',
    },
    bundle: true,
    minify: true,
    format: 'iife',
    platform: 'neutral',
    target: ['es2024'],
    plugins: [deduplicatePlugin],
    outfile: outFile,
  });
}

async function main() {
  console.log('Building optimized ShikiLook precompiled runtime bundle...');
  await fs.rm(outDir, { recursive: true, force: true });
  await fs.mkdir(grammarsDir, { recursive: true });
  await fs.mkdir(themesDir, { recursive: true });

  // 1. Bundle Shiki core + Raw RegExp engine + EmulatedRegExp runtime into a compact IIFE
  const coreOut = path.join(outDir, 'shiki-core.js');
  await esbuild.build({
    entryPoints: [path.join(__dirname, 'src', 'runtime.js')],
    bundle: true,
    minify: true,
    format: 'iife',
    platform: 'neutral',
    target: ['es2022'],
    mainFields: ['module', 'main'],
    outfile: coreOut,
  });

  const coreStat = await fs.stat(coreOut);
  console.log(`  shiki-core.js: ${(coreStat.size / 1024).toFixed(1)} KB`);

  // 2. Export all 65 bundled Shiki themes
  const themesManifest = {};
  for (const themeInfo of bundledThemesInfo) {
    const mod = await themeInfo.import();
    const themeObj = mod.default;
    await fs.writeFile(
      path.join(themesDir, `${themeInfo.id}.json`),
      JSON.stringify(themeObj),
      'utf8'
    );
    themesManifest[themeInfo.id] = {
      displayName: themeInfo.displayName,
      type: themeInfo.type,
    };
  }
  console.log(`  Exported ${Object.keys(themesManifest).length} themes`);

  // 3. Collect all 242 languages and their ordered unique grammar dependencies
  const languagesManifest = {};
  const aliasesManifest = {};
  const uniqueGrammarNames = new Set();

  for (const langInfo of bundledLanguagesInfo) {
    const mod = await langInfo.import();
    const grammarList = mod.default;
    const orderedNames = [];
    const seenInLang = new Set();

    for (const grammarObj of grammarList) {
      const gName = grammarObj.name;
      if (!seenInLang.has(gName)) {
        seenInLang.add(gName);
        orderedNames.push(gName);
      }
      uniqueGrammarNames.add(gName);
    }

    languagesManifest[langInfo.id] = {
      name: langInfo.name,
      grammars: orderedNames,
      aliases: langInfo.aliases || [],
    };

    if (Array.isArray(langInfo.aliases)) {
      for (const alias of langInfo.aliases) {
        aliasesManifest[alias.toLowerCase()] = langInfo.id;
      }
    }
  }

  // Compile all unique precompiled grammar modules in parallel batches
  const grammarList = Array.from(uniqueGrammarNames);
  const batchSize = 24;
  for (let i = 0; i < grammarList.length; i += batchSize) {
    const batch = grammarList.slice(i, i + batchSize);
    await Promise.all(batch.map((gName) => buildPrecompiledGrammarJS(gName)));
  }

  // Add common extra developer aliases
  const extraAliases = {
    golang: 'go',
    objc: 'objective-c',
    objcpp: 'objective-cpp',
    'objective-c++': 'objective-cpp',
    plist: 'xml',
    entitlements: 'xml',
    xcconfig: 'properties',
    env: 'dotenv',
    gitignore: 'ini',
    editorconfig: 'ini',
    conf: 'ini',
    cfg: 'ini',
    svg: 'xml',
    xhtml: 'xml',
    htm: 'html',
    mjs: 'javascript',
    cjs: 'javascript',
    mts: 'typescript',
    cts: 'typescript',
    pyi: 'python',
    pyw: 'python',
    rbw: 'ruby',
    gemspec: 'ruby',
    podspec: 'ruby',
    rakefile: 'ruby',
    gemfile: 'ruby',
    justfile: 'makefile',
    containerfile: 'dockerfile',
    tf: 'terraform',
    tfvars: 'terraform',
    nomad: 'hcl',
  };
  for (const [alias, target] of Object.entries(extraAliases)) {
    const cleanAlias = alias.trim().toLowerCase();
    if (!aliasesManifest[cleanAlias] && !languagesManifest[cleanAlias] && languagesManifest[target]) {
      aliasesManifest[cleanAlias] = target;
    }
  }

  const manifest = {
    version: 2,
    precompiled: true,
    themes: themesManifest,
    languages: languagesManifest,
    aliases: aliasesManifest,
  };

  await fs.writeFile(
    path.join(outDir, 'manifest.json'),
    JSON.stringify(manifest),
    'utf8'
  );

  console.log(
    `  Exported ${Object.keys(languagesManifest).length} precompiled languages (${grammarList.length} unique grammar JS chunks, ${Object.keys(aliasesManifest).length} aliases)`
  );
  console.log(`Done! Output written to ${outDir}`);
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
