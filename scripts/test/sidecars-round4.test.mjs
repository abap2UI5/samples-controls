// validate-meta: an interaction module must be able to FAIL (read off its
// code, not its comments), and a sidecar must not say the same thing twice.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'fs';
import os from 'os';
import path from 'path';
import { spawnSync } from 'child_process';
import { fileURLToPath } from 'url';
import { canFail, codeOnly, ASSERTING_HELPERS, SYNC_MATCHERS } from '../lib/module-asserts.mjs';

const REPO = path.join(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const mod = (body, head = '') => `${head}export default async (page, expect) => {\n  ${body}\n};\n`;
const HELPERS = "import { waitForUi5, ui5All, waitForIdle } from '../../scripts/lib-e2e.mjs';\n";

test('canFail: a comment or a text that mentions an assertion is none', () => {
  for (const [what, src] of [
    ['a throw in a line comment', mod('// would throw if the toast never came\n  console.log(await page.content());')],
    ['an expect( ) in a block comment', mod("/* await expect(page.locator('x'), 'y').toContainText('z'); */ await page.content();")],
    ['the lib-e2e path in a trailing comment', mod('await page.content(); // see lib-e2e')],
    ['a throw in a log text', mod("console.log('must throw here', \"await expect(a).toBe(b)\", `throw ${1}`);")],
    ['a lib-e2e import alone', mod('console.log(await page.content());', HELPERS)],
    ['a helper that only reads', mod('await waitForIdle(page);', HELPERS)],
    ['a helper nobody waits for', mod("waitForUi5(page, () => ui5All().length, 'x');", HELPERS)],
  ]) assert.equal(canFail(src), false, what);
});

test('canFail: an expect( ) needs its matcher, and an async matcher its await', () => {
  assert.equal(canFail(mod("expect(page.locator('body'), 'x');")), false, 'no matcher');
  assert.equal(canFail(mod("await expect(page.locator('body'), 'x');")), false, 'awaited, but no matcher');
  assert.equal(canFail(mod("expect(page.locator('body'), 'x').toContainText('y');")), false, 'an async matcher nobody waits for');
  assert.equal(canFail(mod("await expect(page.locator('a (b'), 'x')\n    .toContainText('y');")), true);
  assert.equal(canFail(mod("expect(await page.title(), 'x').toBe('y');")), true, 'toBe is synchronous in this harness');
});

test('canFail: a throw and a waited-for helper are assertions', () => {
  assert.equal(canFail(mod("if (!(await page.title())) throw new Error('no title');")), true);
  assert.equal(canFail(mod("await waitForUi5(page, () => ui5All().length, 'x');", HELPERS)), true);
  assert.equal(canFail("import { formFieldValues } from '../../scripts/lib-e2e.mjs';\n\nexport default (page) => formFieldValues(page);\n"), true);
});

test('codeOnly: a URL, a regex and a nested template do not cut the code short', () => {
  const code = codeOnly("const a = 'https://x/y'; const b = /[/'\"]\\/\\//g; const c = `u ${f(`v // ${1}`)} // w`; done();");
  assert.match(code, /done\(\);$/);
  assert.match(code, /f\(/);
  assert.doesNotMatch(code, /https|[uvw] /);
});

test('the helper and matcher lists agree with the harness', () => {
  const lib = fs.readFileSync(path.join(REPO, 'scripts', 'lib-e2e.mjs'), 'utf8');
  for (const h of ASSERTING_HELPERS) assert.match(lib, new RegExp(`^export async function ${h}\\(`, 'm'), h);
  const smoke = fs.readFileSync(path.join(REPO, 'scripts', 'e2e-smoke.mjs'), 'utf8');
  const sync = [...smoke.matchAll(/^ {4}(to[A-Z]\w*)\(/gm)].map((m) => m[1]);
  assert.deepEqual([...SYNC_MATCHERS].sort(), sync.sort());
});

/* validate-meta itself, over the smallest tree it accepts */
function corpus(t, { deviations, interaction }) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'sidecars-round4-'));
  t.after(() => fs.rmSync(root, { recursive: true, force: true }));
  const put = (rel, content) => {
    fs.mkdirSync(path.dirname(path.join(root, rel)), { recursive: true });
    fs.writeFileSync(path.join(root, rel), typeof content === 'string' ? content : JSON.stringify(content, null, 2));
  };
  const cls = 'z2ui5_cl_smpc_app_001';
  put(`src/01/01/${cls}.clas.abap`, `CLASS ${cls} DEFINITION PUBLIC.\nENDCLASS.\nCLASS ${cls} IMPLEMENTATION.\nENDCLASS.\n`);
  put(`meta/${cls}.json`, {
    class: cls, sample: 'sap.m.sample.FixtureGood', entity: 'sap.m.Page', file: `src/01/01/${cls}.clas.abap`,
    batch: 'b01', audit: { frontend_action: false, event_t_arg: false }, evidence: {}, deviations,
  });
  if (interaction) put(`meta/interactions/${cls}.mjs`, interaction);
  put('ui5/universe.json', { release: '1.152.0', libs: [{ lib: 'sap.m', samples: [{ name: 'FixtureGood', entity: 'sap.m.Page', since: '1.12', deprecated: null }] }] });
  put('ui5/holdout.json', { samples: [] });
  put('ui5/descriptions.json', { source: { version: '1.152.0' }, demokit: { 'sap.m.sample.FixtureGood': { name: 'Fixture Good', description: 'A fixture port.' } }, written: {} });
  put('ui5/sap.m/FixtureGood/V.view.xml', '<mvc:View/>\n');
  fs.cpSync(path.join(REPO, 'scripts', 'lib'), path.join(root, 'scripts', 'lib'), { recursive: true });
  for (const s of ['lib-packages.mjs', 'lib-universe.mjs', 'validate-meta.mjs']) fs.copyFileSync(path.join(REPO, 'scripts', s), path.join(root, 'scripts', s));
  const r = spawnSync(process.execPath, [path.join(root, 'scripts', 'validate-meta.mjs')], { encoding: 'utf8' });
  return { code: r.status, out: r.stdout + r.stderr };
}
const note = (what) => ({ type: 'NOTE', what });

test('validate-meta: a deviation repeated word for word fails', (t) => {
  assert.equal(corpus(t, { deviations: [note('the tree stops early'), note('the title is shorter')] }).code, 0);
  const r = corpus(t, { deviations: [note('the tree stops early'), note('the tree stops early')] });
  assert.equal(r.code, 1);
  assert.match(r.out, /deviation repeated word for word: "the tree stops early/);
});

test('validate-meta: a recon module with an assertion in its comment fails', (t) => {
  const r = corpus(t, {
    deviations: [],
    interaction: mod('// would throw if the toast (see expect() in lib-e2e) never came\n  console.log(await page.content());'),
  });
  assert.equal(r.code, 1);
  assert.match(r.out, /asserts nothing/);
  assert.equal(corpus(t, { deviations: [], interaction: mod("await expect(page.locator('body'), 'x').toContainText('y');") }).code, 0);
});
