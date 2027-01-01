// The comparison check-upstream-drift is built on: what counts as the same
// file, what counts as drift a port can feel, and where a unit lives upstream.
// The readers are injected, so none of this needs an OpenUI5 checkout.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {
  listUnits, compareUnit, carriesChange, unitDigest, normalizeText, fileKind, isRelevantKind,
} from '../lib/archive-units.mjs';
import { loadArchiveLock, lockedCommit, unitKeyOfSample } from '../lib/archive-lock.mjs';

function fixture(files) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'archive-units-'));
  for (const [rel, text] of Object.entries(files)) {
    const abs = path.join(root, rel);
    fs.mkdirSync(path.dirname(abs), { recursive: true });
    fs.writeFileSync(abs, text);
  }
  return root;
}
const readers = (tree) => ({
  read: (p) => (p in tree ? Buffer.from(tree[p]) : null),
  list: (dir) => {
    const hit = Object.keys(tree).filter((p) => p.startsWith(`${dir}/`)).map((p) => p.slice(dir.length + 1));
    return hit.length ? hit : null;
  },
});
const UP = 'src/sap.m/test/sap/m/demokit/sample/Foo';
const MANIFEST = JSON.stringify({ 'sap.ui5': { config: { sample: { files: ['V.view.xml', 'C.controller.js'] } } } });

test('units: a sample folder, a mock file and a demo app each name their upstream path', () => {
  const root = fixture({
    'ui5/sap.m/Foo/manifest.json': MANIFEST,
    'ui5/sap.ui.table/TreeTable.JSONTreeBinding/manifest.json': '{}',
    'ui5/mock/products.json': '{}',
    'ui5/mock/README.md': 'ours',
    'ui5/demoapps/sap.m/tutorial/testing/webapp/manifest.json': '{}',
    'ui5/demoapps.json': JSON.stringify({ apps: { 'sap.m/tutorial/testing': { library: 'sap.m', ref: 'test-resources/sap/m/demokit/tutorial/testing/14/webapp/test/mockServer.html' } } }),
    'ui5/universe.json': '{}',
  });
  const units = Object.fromEntries(listUnits(root).map((u) => [u.key, u]));
  assert.deepEqual(Object.keys(units), ['demoapps/sap.m/tutorial/testing', 'mock/products.json', 'sap.m/Foo', 'sap.ui.table/TreeTable.JSONTreeBinding']);
  assert.equal(units['sap.m/Foo'].upstream, UP);
  assert.equal(units['sap.ui.table/TreeTable.JSONTreeBinding'].upstream, 'src/sap.ui.table/test/sap/ui/table/demokit/sample/TreeTable/JSONTreeBinding', 'a group-nested sample is a nested folder');
  assert.equal(units['demoapps/sap.m/tutorial/testing'].upstream, 'src/sap.m/test/sap/m/demokit/tutorial/testing/14', 'the step folder comes from the demo kit link');
  assert.equal(units['mock/products.json'].upstream, 'src/sap.ui.documentation/test/sap/ui/documentation/sdk/products.json');
});

test('compare: whitespace a checkout changes is not drift, a changed line is', () => {
  const root = fixture({
    'ui5/sap.m/Foo/manifest.json': MANIFEST,
    'ui5/sap.m/Foo/V.view.xml': '<View>\n\t<Button/>\n</View>\n',
    'ui5/sap.m/Foo/C.controller.js': 'a();\n',
  });
  const [unit] = listUnits(root);
  const same = { [`${UP}/manifest.json`]: MANIFEST, [`${UP}/V.view.xml`]: '\uFEFF<View>  \r\n\t<Button/>\r\n</View>', [`${UP}/C.controller.js`]: 'a();\n\n' };
  assert.deepEqual(compareUnit(unit, readers(same)).files, []);
  const moved = { ...same, [`${UP}/V.view.xml`]: '<View>\n\t<Switch/>\n</View>\n' };
  assert.deepEqual(compareUnit(unit, readers(moved)).files, [{ file: 'V.view.xml', kind: 'view', change: 'changed' }]);
});

test('compare: removed upstream, newly listed upstream, and a unit that is gone', () => {
  const root = fixture({
    'ui5/sap.m/Foo/manifest.json': MANIFEST,
    'ui5/sap.m/Foo/V.view.xml': '<View/>',
    'ui5/sap.m/Foo/C.controller.js': 'a();',
  });
  const [unit] = listUnits(root);
  const next = JSON.stringify({ 'sap.ui5': { config: { sample: { files: ['V.view.xml', 'F.fragment.xml', '../Other/x.view.xml', 'logo.png'] } } } });
  const tree = { [`${UP}/manifest.json`]: next, [`${UP}/V.view.xml`]: '<View/>', [`${UP}/F.fragment.xml`]: '<f/>', [`${UP}/unlisted.js`]: 'x' };
  assert.deepEqual(compareUnit(unit, readers(tree)).files, [
    { file: 'C.controller.js', kind: 'controller', change: 'removed' },
    { file: 'F.fragment.xml', kind: 'fragment', change: 'added' },
    { file: 'manifest.json', kind: 'manifest', change: 'changed' },
  ], 'only what the upstream manifest lists counts as added - not a cross-sample file, a binary or an unlisted one');
  assert.equal(compareUnit(unit, readers({})).missing, true);
});

test('compare: a mock snapshot is compared as data, key order and formatting aside', () => {
  const root = fixture({ 'ui5/mock/products.json': '{"b":[{"y":2,"x":1}],"a":1}' });
  const [unit] = listUnits(root);
  const p = 'src/sap.ui.documentation/test/sap/ui/documentation/sdk/products.json';
  assert.deepEqual(compareUnit(unit, readers({ [p]: '{\n "a": 1,\n "b": [ { "x": 1, "y": 2 } ]\n}' })).files, []);
  assert.deepEqual(compareUnit(unit, readers({ [p]: '{"a":1,"b":[{"x":1,"y":3}]}' })).files, [{ file: 'products.json', kind: 'data', change: 'changed' }]);
});

test('relevance: a manifest or Component.js describes a sample, everything else can carry behaviour', () => {
  for (const f of ['manifest.json', 'Component.js', 'ui5.yaml']) assert.equal(isRelevantKind(fileKind(f)), false, f);
  for (const f of ['view/Page.view.xml', 'F.fragment.xml', 'C.controller.js', 'Formatter.js', 'model/data.json', 'style.css', 'i18n/i18n.properties']) {
    assert.equal(isRelevantKind(fileKind(f)), true, f);
  }
});

test('relevance: a cosmetic change carries nothing, an added or removed file always does', () => {
  assert.equal(carriesChange({ file: 'V.view.xml', kind: 'view', change: 'changed' }), true);
  assert.equal(carriesChange({ file: 'V.view.xml', kind: 'view', change: 'changed', cosmetic: true }), false);
  assert.equal(carriesChange({ file: 'manifest.json', kind: 'manifest', change: 'changed' }), false);
  assert.equal(carriesChange({ file: 'manifest.json', kind: 'manifest', change: 'removed' }), true);
  assert.equal(carriesChange({ file: 'C.controller.js', kind: 'controller', change: 'added' }), true);
});

test('compare: a view that gained a comment is changed AND cosmetic; one that gained a control is not', () => {
  const root = fixture({ 'ui5/sap.m/Foo/V.view.xml': '<View>\n\t<Button text="Go"/>\n</View>\n', 'ui5/sap.m/Foo/C.controller.js': 'f(1);\n' });
  const unit = listUnits(root).find((u) => u.key === 'sap.m/Foo');
  const up = (files) => ({ read: (p) => (p.slice(unit.upstream.length + 1) in files ? Buffer.from(files[p.slice(unit.upstream.length + 1)]) : null), list: () => Object.keys(files) });
  const cosmetic = compareUnit(unit, up({ 'V.view.xml': '<!-- why -->\n<View>\n  <Button text="Go" />\n</View>', 'C.controller.js': '// call\nf( 1 );\n' }));
  assert.deepEqual(cosmetic.files.map((f) => [f.file, f.change, f.cosmetic]), [['C.controller.js', 'changed', true], ['V.view.xml', 'changed', true]]);
  const real = compareUnit(unit, up({ 'V.view.xml': '<View><Button text="Go"/><Text/></View>', 'C.controller.js': 'f(2);\n' }));
  assert.deepEqual(real.files.map((f) => [f.file, f.change, f.cosmetic]), [['C.controller.js', 'changed', undefined], ['V.view.xml', 'changed', undefined]]);
});

test('digest: stable across what normalizeText ignores, moved by an edit; our own files are not part of it', () => {
  const a = fixture({ 'ui5/sap.m/Foo/V.view.xml': '<View/>\n', 'ui5/sap.m/Foo/README.md': 'note' });
  const b = fixture({ 'ui5/sap.m/Foo/V.view.xml': '<View/>  \r\n\r\n' });
  const c = fixture({ 'ui5/sap.m/Foo/V.view.xml': '<View id="x"/>\n' });
  const d = (root) => unitDigest(listUnits(root)[0]);
  assert.equal(d(a), d(b));
  assert.notEqual(d(a), d(c));
  assert.equal(normalizeText(Buffer.from('a \r\nb\t\n\n')), 'a\nb');
});

test('lock: the commit a ported sample links, and the moving ref when there is none', () => {
  const root = fixture({ 'ui5/archive-lock.json': JSON.stringify({ units: { 'sap.m/Foo': { commit: 'a'.repeat(40) }, 'sap.m/Bar': { commit: null, reason: 'r' } } }) });
  const lock = loadArchiveLock(root);
  assert.equal(lockedCommit(lock, 'sap.m', 'Foo'), 'a'.repeat(40));
  assert.equal(lockedCommit(lock, 'sap.m', 'Bar'), null);
  assert.equal(lockedCommit(lock, 'sap.m', 'Nope'), null);
  assert.equal(unitKeyOfSample('sap.ui.table.sample.TreeTable.JSONTreeBinding'), 'sap.ui.table/TreeTable.JSONTreeBinding');
  assert.deepEqual(loadArchiveLock(fixture({})), {});
});
