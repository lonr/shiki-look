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
  __shikiEvalGrammar: (name) => {
    const p = path.join(resDir, 'grammars', `${name}.js`);
    if (!fs.existsSync(p)) return false;
    vm.runInContext(fs.readFileSync(p, 'utf8'), sandbox);
    return true;
  },
};
sandbox.globalThis = sandbox;

vm.createContext(sandbox);
vm.runInContext(coreCode, sandbox);

assert.equal(sandbox.ShikiLookRuntime.init(manifestRaw), true);

const samples = [
  { lang: 'swift', code: 'import Foundation\n// italic comment\nstruct Greeting {\n    let message = "Hello ShikiLook"\n}\n' },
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
  if (res.resolvedLang !== 'text') {
    assert.ok(res.uniqueTokenClasses > 0, `Expected interned token classes for ${sample.lang}`);
    assert.ok(res.tokenCss.includes('light-dark('), `Expected light-dark() rules in tokenCss for ${sample.lang}`);
    assert.ok(!res.html.includes('<span style='), `Expected inline token styles to be replaced by classes for ${sample.lang}`);
    assert.ok(res.html.includes('class="c0"'), `Expected interned class="c0" in HTML for ${sample.lang}`);
  }
  console.log(`✓ ${sample.lang} -> ${res.resolvedLang} (${res.languageDisplayName}), ${res.lineCount} lines, ${res.uniqueTokenClasses} CSS classes`);
}

// Verify chunking and tiered fast-first highlighting
const longCode = Array.from({ length: 450 }, (_, i) => `const x${i} = ${i};`).join('\n');
const tiered = sandbox.ShikiLookRuntime.highlight({
  code: longCode,
  lang: 'ts',
  lightTheme: 'github-light',
  darkTheme: 'github-dark',
  chunkSize: 200,
  maxFullHighlightLines: 300,
});
assert.equal(tiered.lineCount, 450);
assert.equal(tiered.isPartiallyHighlighted, true);
assert.equal(tiered.fullHighlightedLines, 300);
assert.ok(tiered.html.includes('class="code-chunk"'));
assert.ok(tiered.html.includes('class="code-chunk deferred-chunk"'));
assert.ok(tiered.html.includes('data-line="450"'));
console.log('✓ 450-line TypeScript precompiled + class-interned + tiered fast-first verified');

// Verify empty lines emit <br> in both highlighted head and plain deferred tail
const blankLineSample = ['first: 1', '', 'third: 3', '', 'fifth: 5', ''].join('\n');
const blankRes = sandbox.ShikiLookRuntime.highlight({
  code: blankLineSample + '\nseventh: 7',
  lang: 'yaml',
  lightTheme: 'github-light',
  darkTheme: 'github-dark',
  chunkSize: 200,
  maxFullHighlightLines: 3,
});
assert.equal(blankRes.lineCount, 7);
assert.ok(blankRes.html.includes('<span class="line" data-line="2"><br></span>'));
assert.ok(blankRes.html.includes('<span class="line" data-line="4"><br></span>'));
assert.ok(blankRes.html.includes('<span class="line" data-line="6"><br></span>'));
assert.ok(!/<span class="line" data-line="\d+"><\/span>/.test(blankRes.html));
console.log('✓ Empty lines emit <br> across highlighted and deferred sections');
