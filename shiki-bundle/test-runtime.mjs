import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import vm from 'node:vm';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const resDir = path.resolve(__dirname, '..', 'Resources', 'shiki');

const coreCode = fs.readFileSync(path.join(resDir, 'shiki-core.js'), 'utf8');
const manifestRaw = fs.readFileSync(path.join(resDir, 'manifest.json'), 'utf8');

const sandbox = {
  __shikiLoadThemeJSON: (id) => {
    const p = path.join(resDir, 'themes', `${id}.json`);
    return fs.existsSync(p) ? fs.readFileSync(p, 'utf8') : null;
  },
  __shikiLoadGrammarJSON: (name) => {
    const p = path.join(resDir, 'grammars', `${name}.json`);
    return fs.existsSync(p) ? fs.readFileSync(p, 'utf8') : null;
  },
};
sandbox.globalThis = sandbox;

vm.createContext(sandbox);
vm.runInContext(coreCode, sandbox);

assert.equal(sandbox.ShikiLookRuntime.init(manifestRaw), true);

const samples = [
  { lang: 'swift', code: 'import Foundation\nstruct Greeting {\n    let message = "Hello ShikiLook"\n}\n' },
  { lang: 'tsx', code: 'export const App = () => <div className="hi">Hello</div>;\n' },
  { lang: 'vue', code: '<template><div class="box">{{ msg }}</div></template>\n<script setup lang="ts">\nconst msg: string = "Vue";\n</script>\n' },
  { lang: 'rust', code: 'fn main() {\n    println!("Hello, world!");\n}\n' },
  { lang: 'unknown-xyz', code: 'plain fallback line 1\nline 2' },
];

for (const sample of samples) {
  const res = sandbox.ShikiLookRuntime.highlight({
    code: sample.code,
    lang: sample.lang,
    lightTheme: 'catppuccin-latte',
    darkTheme: 'catppuccin-mocha',
    chunkSize: 2,
  });
  assert.ok(res.html.includes('id="code-content"'), `Missing code-content id for ${sample.lang}`);
  assert.ok(res.html.includes('data-line="1"'), `Missing line attribute for ${sample.lang}`);
  assert.ok(res.lightPalette.bg.startsWith('#'));
  assert.ok(res.darkPalette.bg.startsWith('#'));
  console.log(`✓ ${sample.lang} -> ${res.resolvedLang} (${res.languageDisplayName}), ${res.lineCount} lines`);
}

// Verify chunking strictly defers chunks after the first chunk
const longCode = Array.from({ length: 450 }, (_, i) => `const x${i} = ${i};`).join('\n');
const chunked = sandbox.ShikiLookRuntime.highlight({
  code: longCode,
  lang: 'ts',
  lightTheme: 'github-light',
  darkTheme: 'github-dark',
  chunkSize: 200,
});
assert.equal(chunked.lineCount, 450);
assert.ok(chunked.html.includes('class="code-chunk"'));
assert.ok(chunked.html.includes('class="code-chunk deferred-chunk"'));
console.log('✓ 450-line TypeScript chunking verified (above-the-fold + deferred chunks)');
