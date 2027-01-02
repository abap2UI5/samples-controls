// The generated overview app: what generate-overview.mjs writes, asked of a
// class generated into a temporary folder - the tree itself stays untouched.
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const ROOT = path.join(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const readJson = (...p) => JSON.parse(fs.readFileSync(path.join(ROOT, ...p), 'utf8'));

const out = fs.mkdtempSync(path.join(os.tmpdir(), 'overview-'));
test.after(() => fs.rmSync(out, { recursive: true, force: true }));
const run = spawnSync(process.execPath, [path.join(ROOT, 'scripts', 'generate-overview.mjs'), '--out', out], { encoding: 'utf8' });
assert.equal(run.status, 0, run.stderr);
const abap = fs.readFileSync(path.join(out, 'z2ui5_cl_smpc_app_000.clas.abap'), 'utf8');

const method = (name) => {
  const m = abap.match(new RegExp(`\\n  METHOD ${name}\\.\\n([\\s\\S]*?)\\n  ENDMETHOD\\.`));
  assert.ok(m, `METHOD ${name} is generated`);
  return m[1];
};

test('overview: the not-installed popover is anchored to the id the icon carries', () => {
  const body = method('header_button');
  const id = body.match(/a\( n = `id` t = (\w+) \)/)?.[1];
  const anchor = body.match(/`INSTALL`\s+t_arg = VALUE #\( \( (\w+) \)/)?.[1];
  assert.ok(id && anchor, 'the icon id and the INSTALL event are both generated');
  assert.equal(anchor, id);
});

test('overview: the Since column sorts by release, not by the text of it', () => {
  const sortPaths = [...abap.matchAll(/\( `sort` \) \( `(\w+)` \)/g)].map((m) => m[1]);
  assert.equal(sortPaths.filter((p) => p === 'SINCE_SORT').length, 2, 'ascending and descending');
  assert.ok(!sortPaths.includes('SINCE'), 'no sorter on the display text');
  // the key is filled, and reaches the bound row
  assert.match(method('derive'), /SPLIT app-since AT `\.`[\s\S]*?WIDTH = 4 ALIGN = RIGHT PAD = '0'/);
  assert.match(method('view_display'), /since_sort\s+= <app>-since_sort/);
  // four digits hold every part of every release in the catalogue
  const parts = [...abap.matchAll(/\n +since = `([^`]+)`/g)].flatMap((m) => m[1].split('.'));
  assert.ok(parts.length > 100);
  assert.deepEqual(parts.filter((p) => !/^\d{1,4}$/.test(p)), []);
});

test('overview: the search matches the full control name', () => {
  const blob = method('derive').match(/app-filter = ([\s\S]*?)\.\n/)[1];
  assert.match(blob, /app-control\b/);
});

test('overview: an empty table says that the Hide checkboxes may be the reason', () => {
  const body = method('view_display');
  assert.match(body, /`noDataText` v = `[^`]*Hide checkboxes[^`]*`/);
});

test('overview: Since follows ui5/entity-overrides.json like the coverage docs', () => {
  const { overrides } = readJson('ui5', 'entity-overrides.json');
  const { controls } = readJson('ui5', 'properties.json');
  let checked = 0;
  for (const file of fs.readdirSync(path.join(ROOT, 'meta')).filter((f) => f.endsWith('.json'))) {
    const meta = readJson('meta', file);
    const since = controls[overrides[meta.sample]]?.since;
    if (!since) continue;
    const name = path.basename(file, '.json').replace(/^z2ui5_/, '');
    const row = abap.split(`class = \`${name}\``)[1]?.split('( module = ')[0];
    assert.ok(row, `${name} is in the catalogue`);
    assert.match(row, new RegExp(`\\n +since = \`${since.replace(/\./g, '\\.')}\``), `${name} (${meta.sample})`);
    checked++;
  }
  assert.ok(checked > 0, 'at least one ported sample has an entity override');
});
