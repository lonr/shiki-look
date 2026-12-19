import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import esbuild from 'esbuild';
import { bundledLanguagesInfo, bundledThemesInfo } from 'shiki';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const outDir = path.resolve(__dirname, '..', 'Resources', 'shiki');
const grammarsDir = path.join(outDir, 'grammars');
const themesDir = path.join(outDir, 'themes');

async function main() {
  console.log('Building ShikiLook runtime bundle...');
  await fs.rm(outDir, { recursive: true, force: true });
  await fs.mkdir(grammarsDir, { recursive: true });
  await fs.mkdir(themesDir, { recursive: true });

  // 1. Bundle Shiki core + JS RegExp engine into a compact IIFE for JavaScriptCore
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

  // 3. Export all 242 bundled Shiki languages with deduplicated TextMate grammars
  const languagesManifest = {};
  const aliasesManifest = {};
  const writtenGrammars = new Set();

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
      if (!writtenGrammars.has(gName)) {
        writtenGrammars.add(gName);
        await fs.writeFile(
          path.join(grammarsDir, `${gName}.json`),
          JSON.stringify(grammarObj),
          'utf8'
        );
      }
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
    version: 1,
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
    `  Exported ${Object.keys(languagesManifest).length} languages (${writtenGrammars.size} unique grammars, ${Object.keys(aliasesManifest).length} aliases)`
  );
  console.log(`Done! Output written to ${outDir}`);
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
