import fs from 'node:fs/promises';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const packagingDir = path.resolve(__dirname, '..', 'Packaging');

// Imported UTI declarations so macOS LaunchServices maps modern code extensions
// to concrete UTIs conforming to public.source-code rather than dynamic dyn.* UTIs
// (Quick Look extensions cannot match dyn.* UTIs).
const importedTypes = [
  { id: 'com.microsoft.typescript', desc: 'TypeScript Source', exts: ['ts', 'mts', 'cts'] },
  { id: 'com.microsoft.typescript-jsx', desc: 'TSX Source', exts: ['tsx'] },
  { id: 'com.react.jsx-source', desc: 'JSX Source', exts: ['jsx'] },
  { id: 'com.netscape.javascript-module', desc: 'JavaScript Module', exts: ['mjs', 'cjs'] },
  { id: 'org.rust-lang.rust-source', desc: 'Rust Source', exts: ['rs'] },
  { id: 'org.golang.go-source', desc: 'Go Source', exts: ['go'] },
  { id: 'org.ziglang.zig-source', desc: 'Zig Source', exts: ['zig', 'zon'] },
  { id: 'org.jetbrains.kotlin-source', desc: 'Kotlin Source', exts: ['kt', 'kts'] },
  { id: 'org.dartlang.dart-source', desc: 'Dart Source', exts: ['dart'] },
  { id: 'org.vuejs.vue-source', desc: 'Vue Component', exts: ['vue'] },
  { id: 'dev.svelte.source', desc: 'Svelte Component', exts: ['svelte'] },
  { id: 'build.astro.files', desc: 'Astro Component', exts: ['astro'] },
  { id: 'io.toml.toml', desc: 'TOML Configuration', exts: ['toml'] },
  { id: 'com.json.jsonc', desc: 'JSON with Comments', exts: ['jsonc', 'json5', 'jsonl', 'ndjson'] },
  { id: 'com.dotenv.env', desc: 'Dotenv Configuration', exts: ['env'] },
  { id: 'com.sass-lang.scss', desc: 'SCSS Stylesheet', exts: ['scss', 'sass', 'less', 'styl', 'pcss'] },
  { id: 'com.docker.dockerfile', desc: 'Dockerfile', exts: ['dockerfile'] },
  { id: 'io.terraform.hcl', desc: 'Terraform / HCL', exts: ['tf', 'tfvars', 'hcl'] },
  { id: 'dev.nix.source', desc: 'Nix Expression', exts: ['nix'] },
  { id: 'io.prisma.schema', desc: 'Prisma Schema', exts: ['prisma'] },
  { id: 'org.graphql.schema', desc: 'GraphQL Document', exts: ['graphql', 'gql'] },
  { id: 'com.google.protobuf', desc: 'Protocol Buffers', exts: ['proto'] },
  { id: 'org.lua.lua-source', desc: 'Lua Source', exts: ['lua', 'luau'] },
  { id: 'org.elixir-lang.source', desc: 'Elixir Source', exts: ['ex', 'exs', 'heex'] },
  { id: 'org.erlang.source', desc: 'Erlang Source', exts: ['erl', 'hrl'] },
  { id: 'org.haskell.source', desc: 'Haskell Source', exts: ['hs', 'lhs'] },
  { id: 'org.clojure.source', desc: 'Clojure Source', exts: ['clj', 'cljs', 'cljc', 'edn'] },
  { id: 'org.scala-lang.source', desc: 'Scala Source', exts: ['scala', 'sc', 'sbt'] },
  { id: 'com.microsoft.csharp-source', desc: 'C# Source', exts: ['cs', 'csx'] },
  { id: 'com.microsoft.fsharp-source', desc: 'F# Source', exts: ['fs', 'fsi', 'fsx'] },
  { id: 'org.ocaml.source', desc: 'OCaml Source', exts: ['ml', 'mli'] },
  { id: 'run.gleam.source', desc: 'Gleam Source', exts: ['gleam'] },
  { id: 'org.nim-lang.source', desc: 'Nim Source', exts: ['nim'] },
  { id: 'org.odin-lang.source', desc: 'Odin Source', exts: ['odin'] },
  { id: 'org.julialang.source', desc: 'Julia Source', exts: ['jl'] },
  { id: 'org.r-project.source', desc: 'R Source', exts: ['r', 'rmd'] },
  { id: 'org.cmake.source', desc: 'CMake Script', exts: ['cmake'] },
  { id: 'org.SQL.sql-source', desc: 'SQL Query', exts: ['sql', 'psql', 'plsql'] },
  { id: 'com.mdxjs.mdx', desc: 'MDX Document', exts: ['mdx'] },
  { id: 'app.typst.source', desc: 'Typst Document', exts: ['typ'] },
  { id: 'org.ethereum.solidity', desc: 'Solidity Contract', exts: ['sol'] },
  { id: 'org.khronos.shader-source', desc: 'Shader Source', exts: ['wgsl', 'glsl', 'vert', 'frag', 'comp', 'hlsl'] },
  { id: 'com.fishshell.script', desc: 'Fish Script', exts: ['fish', 'nu'] },
  { id: 'com.microsoft.powershell-script', desc: 'PowerShell Script', exts: ['ps1', 'psm1', 'psd1'] },
  { id: 'org.gnu.diff-patch', desc: 'Diff / Patch', exts: ['diff', 'patch'] },
  { id: 'org.ini.configuration', desc: 'Configuration File', exts: ['ini', 'cfg', 'conf', 'properties', 'xcconfig'] },
  { id: 'org.webassembly.wat', desc: 'WebAssembly Text', exts: ['wat', 'wast'] },
  { id: 'org.mermaid.diagram', desc: 'Mermaid Diagram', exts: ['mermaid', 'mmd'] },
];

// Standard Apple + well-known third-party editor UTIs so ShikiLook handles files even when
// Xcode, VS Code, Cursor, BBEdit, or other tools already own the file extension's UTI.
const extraSupportedUTIs = [
  'public.source-code',
  'public.script',
  'public.shell-script',
  'public.unix-executable',
  'public.c-source',
  'public.c-header',
  'public.c-plus-plus-source',
  'public.c-plus-plus-header',
  'public.objective-c-source',
  'public.objective-c-plus-plus-source',
  'public.swift-source',
  'public.assembly-source',
  'public.make-source',
  'public.python-script',
  'public.ruby-script',
  'public.perl-script',
  'public.php-script',
  'public.csh-script',
  'public.ksh-script',
  'public.tcsh-script',
  'public.zsh-script',
  'public.bash-script',
  'public.applescript',
  'public.css',
  'public.json',
  'public.yaml',
  'public.xml',
  'public.sql',
  'public.patch-file',
  'net.daringfireball.markdown',
  'com.apple.property-list',
  'com.apple.xml-property-list',
  'com.apple.binary-property-list',
  'com.apple.dt.document.ascii-property-list',
  'com.apple.xcode.entitlements-property-list',
  'com.apple.xcode.strings-text',
  'com.apple.xcode.configsettings',
  'com.apple.terminal.shell-script',
  'com.netscape.javascript-source',
  'com.sun.java-source',
  'com.sun.java-properties',
  'com.barebones.bbedit.go-source',
  'com.barebones.bbedit.rust-source',
  'com.barebones.bbedit.typescript-source',
  'com.barebones.bbedit.lua-source',
  'com.barebones.bbedit.scss-source',
  'com.barebones.bbedit.sql-source',
  'com.barebones.bbedit.ini-configuration',
  'com.barebones.bbedit.r-source',
  'com.barebones.bbedit.tex-source',
  'org.tug.tex',
  'io.terraform.tfvars',
];

function escapeXml(str) {
  return String(str)
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;');
}

function renderImportedTypesXml(types) {
  return types
    .map(
      (t) => `    <dict>
      <key>UTTypeConformsTo</key>
      <array>
        <string>public.source-code</string>
        <string>public.plain-text</string>
      </array>
      <key>UTTypeDescription</key>
      <string>${escapeXml(t.desc)}</string>
      <key>UTTypeIdentifier</key>
      <string>${escapeXml(t.id)}</string>
      <key>UTTypeTagSpecification</key>
      <dict>
        <key>public.filename-extension</key>
        <array>
${t.exts.map((e) => `          <string>${escapeXml(e)}</string>`).join('\n')}
        </array>
      </dict>
    </dict>`
    )
    .join('\n');
}

async function main() {
  await fs.mkdir(packagingDir, { recursive: true });

  const allContentTypes = Array.from(
    new Set([...extraSupportedUTIs, ...importedTypes.map((t) => t.id)])
  ).sort();

  const appPlist = `<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>en</string>
  <key>CFBundleDisplayName</key>
  <string>ShikiLook</string>
  <key>CFBundleExecutable</key>
  <string>ShikiLook</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
  <key>CFBundleIdentifier</key>
  <string>com.lonr.ShikiLook</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>ShikiLook</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>1.0.0</string>
  <key>CFBundleSupportedPlatforms</key>
  <array>
    <string>MacOSX</string>
  </array>
  <key>CFBundleVersion</key>
  <string>1</string>
  <key>LSApplicationCategoryType</key>
  <string>public.app-category.developer-tools</string>
  <key>LSMinimumSystemVersion</key>
  <string>14.0</string>
  <key>NSHighResolutionCapable</key>
  <true/>
  <key>NSPrincipalClass</key>
  <string>NSApplication</string>
  <key>NSSupportsAutomaticTermination</key>
  <true/>
  <key>UTImportedTypeDeclarations</key>
  <array>
${renderImportedTypesXml(importedTypes)}
  </array>
</dict>
</plist>
`;

  const extPlist = `<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>en</string>
  <key>CFBundleDisplayName</key>
  <string>ShikiLook Preview</string>
  <key>CFBundleExecutable</key>
  <string>ShikiLookExtension</string>
  <key>CFBundleIdentifier</key>
  <string>com.lonr.ShikiLook.QuickLookExtension</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>ShikiLookExtension</string>
  <key>CFBundlePackageType</key>
  <string>XPC!</string>
  <key>CFBundleShortVersionString</key>
  <string>1.0.0</string>
  <key>CFBundleSupportedPlatforms</key>
  <array>
    <string>MacOSX</string>
  </array>
  <key>CFBundleVersion</key>
  <string>1</string>
  <key>LSMinimumSystemVersion</key>
  <string>14.0</string>
  <key>NSExtension</key>
  <dict>
    <key>NSExtensionAttributes</key>
    <dict>
      <key>QLIsDataBasedPreview</key>
      <true/>
      <key>QLSupportedContentTypes</key>
      <array>
${allContentTypes.map((u) => `        <string>${escapeXml(u)}</string>`).join('\n')}
      </array>
      <key>QLSupportsSearchableItems</key>
      <false/>
    </dict>
    <key>NSExtensionPointIdentifier</key>
    <string>com.apple.quicklook.preview</string>
    <key>NSExtensionPrincipalClass</key>
    <string>ShikiLookPreviewProvider</string>
  </dict>
</dict>
</plist>
`;

  const appPlistPath = path.join(packagingDir, 'AppInfo.plist');
  const extPlistPath = path.join(packagingDir, 'ExtensionInfo.plist');

  await fs.writeFile(appPlistPath, appPlist, 'utf8');
  await fs.writeFile(extPlistPath, extPlist, 'utf8');

  execFileSync('/usr/bin/plutil', ['-lint', appPlistPath], { stdio: 'inherit' });
  execFileSync('/usr/bin/plutil', ['-lint', extPlistPath], { stdio: 'inherit' });
  console.log(`Generated AppInfo.plist (${importedTypes.length} imported UTIs) and ExtensionInfo.plist (${allContentTypes.length} supported content types)`);
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
