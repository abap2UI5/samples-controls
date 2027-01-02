/*
 * Fixture tests for the gate/generator tooling (node:test, no dependencies).
 *
 * Each test copies the tiny fixture corpus (scripts/test/fixtures/repo — two
 * ported samples, one open backlog row) into a temp directory, copies the
 * script under test next to it (the scripts resolve everything relative to
 * their own location, ROOT = <scripts>/..), spawns it as a black box and
 * compares stdout / generated files against the golden files under
 * scripts/test/fixtures/golden/.
 *
 *   node --test scripts/test/            (or: npm test)
 *   UPDATE_GOLDEN=1 npm test             rewrite the goldens after an
 *                                        INTENDED output change — review the
 *                                        golden diff like any other diff
 *
 * The fixture is built to exercise both verdicts of each gate:
 *   app_001 (FixtureGood) — a clean port: its one structural diff (dropped
 *     Text.wrapping) is declared in a deviation; its seeded values match the
 *     archived mock verbatim.
 *   app_002 (FixtureBad)  — the failure classes: an UNDECLARED missing attr
 *     (List.headerText), an UNDECLARED extra control (Button), a lost binding
 *     (title {title} -> literal), an invented table value (city "Atlantis")
 *     and an asset the sample never mentions (wrong-HT-9999.jpg).
 */

import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'fs';
import os from 'os';
import path from 'path';
import { spawnSync } from 'child_process';
import { fileURLToPath } from 'url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const REPO = path.join(HERE, '..', '..');
const FIXTURE = path.join(HERE, 'fixtures', 'repo');
const GOLDEN = path.join(HERE, 'fixtures', 'golden');

// scripts under test (plus their only local import); copied into the fixture
// root so their ROOT resolution lands on the fixture corpus
const SCRIPTS = ['structural-diff.mjs', 'data-fidelity.mjs', 'generate-coverage.mjs', 'lib-universe.mjs',
  'generate-summary.mjs'];

// every script imports scripts/lib/blocking-stdio.mjs, so a fixture that takes
// one script alone takes that file with it
function withStdio(root) {
  fs.mkdirSync(path.join(root, 'scripts', 'lib'), { recursive: true });
  fs.copyFileSync(path.join(REPO, 'scripts', 'lib', 'blocking-stdio.mjs'), path.join(root, 'scripts', 'lib', 'blocking-stdio.mjs'));
}

function makeFixtureRoot() {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'demokit-tooling-test-'));
  fs.cpSync(FIXTURE, root, { recursive: true });
  for (const s of SCRIPTS) {
    fs.copyFileSync(path.join(REPO, 'scripts', s), path.join(root, 'scripts', s));
  }
  /* The scripts under test import from scripts/lib/, so the fixture needs it
   * too — copying only the entry point made them fail to RESOLVE, which the
   * assertions then reported as wrong output rather than as a missing file. */
  fs.cpSync(path.join(REPO, 'scripts', 'lib'), path.join(root, 'scripts', 'lib'), { recursive: true });
  return root;
}

function run(root, script, ...args) {
  const r = spawnSync(process.execPath, [path.join(root, 'scripts', script), ...args], { encoding: 'utf8' });
  return { code: r.status, out: r.stdout, errout: r.stderr };
}

function assertGolden(name, actual) {
  const p = path.join(GOLDEN, name);
  if (process.env.UPDATE_GOLDEN) {
    fs.mkdirSync(GOLDEN, { recursive: true });
    fs.writeFileSync(p, actual);
    return;
  }
  assert.ok(fs.existsSync(p), `golden ${name} missing — run UPDATE_GOLDEN=1 npm test once and review it`);
  assert.equal(actual, fs.readFileSync(p, 'utf8'), `${name} differs from its golden (UPDATE_GOLDEN=1 npm test to regenerate after an INTENDED change)`);
}

test('structural-diff: declared vs undeclared diffs on the fixture corpus', () => {
  const root = makeFixtureRoot();
  try {
    const plain = run(root, 'structural-diff.mjs');
    assert.equal(plain.code, 0, 'advisory run must exit 0');
    assertGolden('structural-diff.out', plain.out);
    // app_001's dropped wrapping is declared; app_002's three diffs are not
    assert.match(plain.out, /declared\s+attr missing\s+Text\.wrapping/);
    assert.match(plain.out, /! UNDECLARED\s+attr missing\s+List\.headerText/);
    assert.match(plain.out, /! UNDECLARED\s+control extra\s+Button/);
    assert.match(plain.out, /! UNDECLARED\s+binding value\s+Page\.title/);
    const strict = run(root, 'structural-diff.mjs', '--strict');
    assert.equal(strict.code, 1, '--strict must fail on the undeclared diffs');
    assert.equal(strict.out, plain.out, 'strict changes only the exit code, not the report');
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});

test('structural-diff: a deviation declares a difference by its target, never by its prose', () => {
  const root = makeFixtureRoot();
  try {
    // a sentence that names both differences declares neither: the prose is
    // for a reader (it was a word search until 2027-01, a substring search
    // before that - "ToggleButton" declared `Button`)
    const metaFile = path.join(root, 'meta', 'z2ui5_cl_smpc_app_002.json');
    const meta = JSON.parse(fs.readFileSync(metaFile, 'utf8'));
    meta.deviations = [{ type: 'NOTE', what: 'the extra Button, and List.headerText (dropped)' }];
    fs.writeFileSync(metaFile, JSON.stringify(meta, null, 2));
    let r = run(root, 'structural-diff.mjs');
    assert.match(r.out, /! UNDECLARED\s+attr missing\s+List\.headerText\s+— declare it in a deviation: "target": \["view:List\.headerText"\]/);
    assert.match(r.out, /! UNDECLARED\s+control extra\s+Button/);
    // a near-miss target is not the name either
    meta.deviations = [{ type: 'NOTE', target: ['view:ToggleButton', 'view:List.subheaderText'], what: 'x' }];
    fs.writeFileSync(metaFile, JSON.stringify(meta, null, 2));
    r = run(root, 'structural-diff.mjs');
    assert.match(r.out, /! UNDECLARED\s+attr missing\s+List\.headerText/);
    assert.match(r.out, /! UNDECLARED\s+control extra\s+Button/);
    assert.match(r.out, /! STALE target "view:ToggleButton"/, 'and a target nothing asks for is reported');
    // the exact targets declare them
    meta.deviations = [{ type: 'NOTE', target: ['view:Button', 'view:List.headerText'], what: 'x' }];
    fs.writeFileSync(metaFile, JSON.stringify(meta, null, 2));
    r = run(root, 'structural-diff.mjs');
    assert.match(r.out, /declared\s+attr missing\s+List\.headerText/);
    assert.match(r.out, /declared\s+control extra\s+Button/);
    assert.doesNotMatch(r.out, /STALE target/);
    // the control's own target covers an attribute difference on it
    meta.deviations = [{ type: 'NOTE', target: ['view:Button', 'view:List'], what: 'x' }];
    fs.writeFileSync(metaFile, JSON.stringify(meta, null, 2));
    r = run(root, 'structural-diff.mjs');
    assert.match(r.out, /declared\s+attr missing\s+List\.headerText/);
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});

test('structural-diff: an enum literal is compared per instance, aligned by id', () => {
  const root = makeFixtureRoot();
  try {
    // the metadata snapshot says Text.textAlign is enum-typed; nothing else is
    fs.writeFileSync(path.join(root, 'ui5', 'properties.json'), JSON.stringify({
      enums: { 'sap.m.TextAlign': ['Begin', 'End'] },
      controls: { 'sap.m.Text': { parent: 'sap.ui.core.Control', properties: { textAlign: { type: 'sap.m.TextAlign' }, text: { type: 'string' } } } },
    }));
    const view = path.join(root, 'ui5', 'sap.m', 'FixtureGood', 'V.view.xml');
    fs.writeFileSync(view, fs.readFileSync(view, 'utf8').replace('<Text text="{name}"', '<Text id="t1" text="{name}" textAlign="End"'));
    const abapFile = path.join(root, 'src', '01', 'z2ui5_cl_smpc_app_001.clas.abap');
    const abap = fs.readFileSync(abapFile, 'utf8');
    const withText = (id, align) => abap.replace(")->a( n = `text` v = `{NAME}`",
      `)->a( n = \`id\` v = \`${id}\`\n          )->a( n = \`text\` v = \`{NAME}\`\n          )->a( n = \`textAlign\` v = \`${align}\``);
    const finding = /! UNDECLARED\s+enum value\s+Text#t1\.textAlign: original "End" vs port "Begin"/;
    fs.writeFileSync(abapFile, withText('t1', 'Begin'));
    let r = run(root, 'structural-diff.mjs');
    assert.match(r.out, finding);
    // the same value passes
    fs.writeFileSync(abapFile, withText('t1', 'End'));
    assert.doesNotMatch(run(root, 'structural-diff.mjs').out, /enum value/);
    // no shared id, no comparison: instances are aligned by id only
    fs.writeFileSync(abapFile, withText('t2', 'Begin'));
    assert.doesNotMatch(run(root, 'structural-diff.mjs').out, /enum value/);
    // a deviation targeting Control.attribute declares it
    fs.writeFileSync(abapFile, withText('t1', 'Begin'));
    const metaFile = path.join(root, 'meta', 'z2ui5_cl_smpc_app_001.json');
    const meta = JSON.parse(fs.readFileSync(metaFile, 'utf8'));
    meta.deviations.push({ type: 'NOTE', target: ['view:Text.textAlign'], what: 'Text.textAlign is Begin on purpose' });
    fs.writeFileSync(metaFile, JSON.stringify(meta, null, 2));
    r = run(root, 'structural-diff.mjs');
    assert.match(r.out, /declared\s+enum value\s+Text#t1\.textAlign/);
    assert.doesNotMatch(r.out, /UNDECLARED\s+enum value/);
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});

test('structural-diff: a boolean literal is compared per instance too, b = constants included', () => {
  const root = makeFixtureRoot();
  try {
    fs.writeFileSync(path.join(root, 'ui5', 'properties.json'), JSON.stringify({
      enums: {},
      controls: { 'sap.m.Text': { parent: 'sap.ui.core.Control', properties: { wrapping: { type: 'boolean' }, text: { type: 'string' } } } },
    }));
    const view = path.join(root, 'ui5', 'sap.m', 'FixtureGood', 'V.view.xml');
    fs.writeFileSync(view, fs.readFileSync(view, 'utf8').replace('<Text text="{name}" wrapping="true"', '<Text id="t1" text="{name}" wrapping="false"'));
    const abapFile = path.join(root, 'src', '01', 'z2ui5_cl_smpc_app_001.clas.abap');
    const abap = fs.readFileSync(abapFile, 'utf8');
    const withText = (id, wrap) => abap.replace(")->a( n = `text` v = `{NAME}`",
      `)->a( n = \`id\` v = \`${id}\`\n          )->a( n = \`text\` v = \`{NAME}\`\n          )->a( n = \`wrapping\` ${wrap}`);
    // the fixture's own deviation names Text.wrapping (its dropped attr) -
    // take it out, or it would declare the value diff as well
    const metaFile = path.join(root, 'meta', 'z2ui5_cl_smpc_app_001.json');
    const meta = JSON.parse(fs.readFileSync(metaFile, 'utf8'));
    meta.deviations = [];
    fs.writeFileSync(metaFile, JSON.stringify(meta, null, 2));
    const finding = /! UNDECLARED\s+boolean value\s+Text#t1\.wrapping: original "false" vs port "true"/;
    fs.writeFileSync(abapFile, withText('t1', 'v = `true`'));
    assert.match(run(root, 'structural-diff.mjs').out, finding);
    // a constant through b = is the same literal
    fs.writeFileSync(abapFile, withText('t1', 'b = abap_true'));
    assert.match(run(root, 'structural-diff.mjs').out, finding);
    // the same value passes, in either spelling and in either case
    fs.writeFileSync(abapFile, withText('t1', 'b = abap_false'));
    assert.doesNotMatch(run(root, 'structural-diff.mjs').out, /boolean value/);
    fs.writeFileSync(abapFile, withText('t1', 'v = `False`'));
    assert.doesNotMatch(run(root, 'structural-diff.mjs').out, /boolean value/);
    // a variable through b = is state, not a literal: never compared
    fs.writeFileSync(abapFile, withText('t1', 'b = flag'));
    assert.doesNotMatch(run(root, 'structural-diff.mjs').out, /boolean value/);
    // no shared id, no comparison
    fs.writeFileSync(abapFile, withText('t2', 'v = `true`'));
    assert.doesNotMatch(run(root, 'structural-diff.mjs').out, /boolean value/);
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});

test('structural-diff: an original id the port lost fails --strict, and --ids prints the section', () => {
  const root = makeFixtureRoot();
  try {
    // app_002 carries undeclared diffs of its own; declare them away so the
    // lost id is the ONLY thing --strict can fail on
    const meta2File = path.join(root, 'meta', 'z2ui5_cl_smpc_app_002.json');
    const meta2 = JSON.parse(fs.readFileSync(meta2File, 'utf8'));
    meta2.structural_diff = { skip: true, reason: 'fixture: out of this test' };
    fs.writeFileSync(meta2File, JSON.stringify(meta2, null, 2));
    assert.equal(run(root, 'structural-diff.mjs', '--strict').code, 0, 'the baseline is clean');
    // nothing lost: --ids prints the empty section, the default run omits it
    assert.match(run(root, 'structural-diff.mjs', '--ids').out, /original control ids the port lost \(0 port\(s\)[^\n]*\n  \(none\)/);
    assert.doesNotMatch(run(root, 'structural-diff.mjs').out, /original control ids/);

    const view = path.join(root, 'ui5', 'sap.m', 'FixtureGood', 'V.view.xml');
    fs.writeFileSync(view, fs.readFileSync(view, 'utf8').replace('<Text text="{name}"', '<Text id="nameText" text="{name}"'));
    const finding = /z2ui5_cl_smpc_app_001 \(sap\.m\.sample\.FixtureGood\): 1 original id\(s\) absent from the port and undeclared: nameText/;
    let r = run(root, 'structural-diff.mjs');
    assert.match(r.out, finding, 'a lost id is reported without --ids');
    assert.equal(r.code, 0, 'the advisory run still exits 0');
    r = run(root, 'structural-diff.mjs', '--strict');
    assert.equal(r.code, 1, 'a lost id fails --strict');
    assert.match(r.out, /1 port\(s\) with lost ids/);
    // declaring the id in a deviation clears it
    const metaFile = path.join(root, 'meta', 'z2ui5_cl_smpc_app_001.json');
    const meta = JSON.parse(fs.readFileSync(metaFile, 'utf8'));
    // two findings, two targets: the id itself, and the `id` attribute no
    // Text in the port carries any more
    meta.deviations.push({ type: 'NOTE', target: ['view:#nameText', 'view:Text.id'], what: 'the Text drops its id nameText' });
    fs.writeFileSync(metaFile, JSON.stringify(meta, null, 2));
    r = run(root, 'structural-diff.mjs', '--strict');
    assert.doesNotMatch(r.out, /absent from the port/);
    assert.equal(r.code, 0, `a declared id passes\n${r.out}`);
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});

test('data-fidelity: invented value and unknown asset fail, verbatim data passes', () => {
  const root = makeFixtureRoot();
  try {
    const r = run(root, 'data-fidelity.mjs');
    assert.equal(r.code, 1, 'the invented fixture data must fail the gate');
    assertGolden('data-fidelity.out', r.out);
    assert.match(r.out, /z2ui5_cl_smpc_app_002: asset `wrong-HT-9999\.jpg` appears nowhere/);
    assert.match(r.out, /z2ui5_cl_smpc_app_002: table row 2 field `city` = "Atlantis"/);
    assert.ok(!r.out.includes('z2ui5_cl_smpc_app_001:'), 'the verbatim port must produce no finding');
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});

test('data-fidelity: a deviation declares a field by its target, never by its prose', () => {
  const root = makeFixtureRoot();
  try {
    const metaFile = path.join(root, 'meta', 'z2ui5_cl_smpc_app_002.json');
    const meta = JSON.parse(fs.readFileSync(metaFile, 'utf8'));
    const setDev = (dev) => {
      meta.deviations = [{ type: 'NOTE', ...dev }];
      fs.writeFileSync(metaFile, JSON.stringify(meta, null, 2));
    };
    const finding = /z2ui5_cl_smpc_app_002: table row 2 field `city`/;
    // prose naming the value and the field declares nothing (until 2027-01
    // the value as a whole word did, and before that any substring: `G`
    // inside "Gram")
    setDev({ what: 'row 2 seeds the city Atlantis on purpose - the `city` field' });
    assert.match(run(root, 'data-fidelity.mjs').out, finding);
    // the target does
    setDev({ target: ['data:city'], what: 'row 2 seeds another city on purpose' });
    let r = run(root, 'data-fidelity.mjs');
    assert.doesNotMatch(r.out, finding);
    // the same for an asset the archive does not hold
    assert.match(r.out, /asset `wrong-HT-9999\.jpg` appears nowhere/);
    setDev({ target: ['data:city', 'asset:wrong-HT-9999.jpg'], what: 'x' });
    r = run(root, 'data-fidelity.mjs');
    assert.doesNotMatch(r.out, /wrong-HT-9999/);
    // and a target nothing needs is an error of its own
    setDev({ target: ['data:city', 'data:name', 'asset:nothing.png'], what: 'x' });
    r = run(root, 'data-fidelity.mjs');
    assert.match(r.out, /declares "data:name" but no seeded value in that field differs/);
    assert.match(r.out, /declares "asset:nothing\.png" but the port has no such asset/);
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});

test('data-fidelity: a block is paired with the nested array that holds its values, not a same-shaped sibling', () => {
  const root = makeFixtureRoot();
  try {
    // the sample's products sit one level down, in a tree with two groups of
    // the same shape; the decoy group comes FIRST, so neither the old
    // "top two levels only" walk nor a source-order tie-break reaches the
    // right array — the port's block must be paired with Groups/1
    const row = (Name, City, Image) => ({ Name, City, Image });
    fs.writeFileSync(path.join(root, 'ui5', 'sap.m', 'FixtureBad', 'data.json'), JSON.stringify({
      Groups: [
        { Title: 'Decoy', ProductCollection: [row('Other A', 'Munich', 'img/x1.jpg'), row('Other B', 'Bonn', 'img/x2.jpg')] },
        { Title: 'Real', ProductCollection: [row('Gladiator MX', 'Hamburg', 'img/product1.jpg'), row('Proctra X', 'Berlin', 'img/product2.jpg')] },
      ],
    }, null, 2));
    const r = run(root, 'data-fidelity.mjs');
    assert.match(r.out, /app_002: table row 2 field `city` = "Atlantis" but the mock Groups\/1\/ProductCollection row has "Berlin"/);
    assert.doesNotMatch(r.out, /Groups\/0\//);
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});

test('data-fidelity: a port-seeded UI5 default does not steer the match, and a longer block is checked too', () => {
  const root = makeFixtureRoot();
  try {
    const abapFile = path.join(root, 'src', '01', 'z2ui5_cl_smpc_app_002.clas.abap');
    const dataFile = path.join(root, 'ui5', 'sap.m', 'FixtureBad', 'data.json');
    const abap = fs.readFileSync(abapFile, 'utf8');
    // every row seeds design = `Default` (a UI5 enum member - the snapshot
    // is absent here, so only `true`/`false` and the enums of a written
    // snapshot count; give it one)
    fs.writeFileSync(path.join(root, 'ui5', 'properties.json'), JSON.stringify({ enums: { 'sap.m.ButtonType': ['Default', 'Emphasized'] }, controls: {} }));
    fs.writeFileSync(abapFile, abap.replace(/image = (`img\/product\d\.jpg`)/g, 'image = $1 design = `Default`'));
    // the decoy is the one array that HAS a Design key: by field overlap
    // alone (4 against 3) it wins, and its 3 rows put the 2-row block in
    // the unchecked "fewer rows" branch's mirror image
    const row = (Name, City, Image, Design) => (Design ? { Name, City, Image, Design } : { Name, City, Image });
    fs.writeFileSync(dataFile, JSON.stringify({
      Decoy: [row('Other A', 'Munich', 'img/x1.jpg', 'Emphasized'), row('Other B', 'Bonn', 'img/x2.jpg', 'Emphasized'), row('Other C', 'Ulm', 'img/x3.jpg', 'Emphasized')],
      ProductCollection: [row('Gladiator MX', 'Hamburg', 'img/product1.jpg'), row('Proctra X', 'Berlin', 'img/product2.jpg')],
    }, null, 2));
    let r = run(root, 'data-fidelity.mjs');
    assert.match(r.out, /app_002: table row 2 field `city` = "Atlantis" but the mock ProductCollection row has "Berlin"/);
    assert.doesNotMatch(r.out, /Decoy|field `design`/, 'the seeded default neither picks the decoy nor is compared');

    // a block LONGER than every array (a flattened tree): its values are
    // looked up anywhere in the mock, so a value from another level passes
    // and an invented one fails
    fs.writeFileSync(dataFile, JSON.stringify({
      Suppliers: [
        { Name: 'Gladiator MX', City: 'Hamburg', Image: 'img/product1.jpg', Products: [row('Proctra X', 'Berlin', 'img/product2.jpg'), row('Proctra Y', 'Bremen', 'img/product3.jpg')] },
        { Name: 'Other', City: 'Kiel', Image: 'img/product4.jpg', Products: [] },
      ],
    }, null, 2));
    const third = '\n                      ( name  = `Proctra Y`\n                        city  = `Bremen`\n                        image = `img/product3.jpg` ) ).';
    fs.writeFileSync(abapFile, abap.replace('`Atlantis`', '`Berlin`').replace(/(image = `img\/product2\.jpg` \)) \)\./, `$1${third}`));
    r = run(root, 'data-fidelity.mjs');
    assert.doesNotMatch(r.out, /app_002: table row/, `values from two levels of one mock are verbatim\n${r.out}`);
    fs.writeFileSync(abapFile, fs.readFileSync(abapFile, 'utf8').replace('`Bremen`', '`Atlantis`'));
    r = run(root, 'data-fidelity.mjs');
    assert.match(r.out, /app_002: table row 3 field `city` = "Atlantis" appears nowhere in the sample's mocks \(block of 3 rows, longer than its best match/);
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});

test('generate-coverage: golden api.md and README coverage block', () => {
  const root = makeFixtureRoot();
  try {
    const r = run(root, 'generate-coverage.mjs');
    assert.equal(r.code, 0, `coverage must succeed on the in-scope fixture\n${r.errout}`);
    assertGolden('generate-coverage.out', r.out);
    assertGolden('api.md', fs.readFileSync(path.join(root, 'api.md'), 'utf8'));
    assertGolden('README.md', fs.readFileSync(path.join(root, 'README.md'), 'utf8'));
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});

test('generate-coverage: a ported out-of-scope sample without an exception is a hard failure', () => {
  const root = makeFixtureRoot();
  try {
    const uniPath = path.join(root, 'ui5', 'universe.json');
    const uni = JSON.parse(fs.readFileSync(uniPath, 'utf8'));
    const bad = uni.libs[0].samples.find((s) => s.name === 'FixtureBad');
    bad.deprecated = { since: '1.100', text: 'gone' };
    fs.writeFileSync(uniPath, JSON.stringify(uni, null, 1) + '\n');
    const r = run(root, 'generate-coverage.mjs');
    assert.equal(r.code, 1, 'the scope gate must exit 1');
    assert.match(r.errout, /ported sample sap\.m\.sample\.FixtureBad is out of scope \(deprecated\)/);
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});

test('generate-coverage: a scope exception must name the class that ports its sample', () => {
  const root = makeFixtureRoot();
  try {
    const uniPath = path.join(root, 'ui5', 'universe.json');
    const uni = JSON.parse(fs.readFileSync(uniPath, 'utf8'));
    const bad = uni.libs[0].samples.find((s) => s.name === 'FixtureBad');
    bad.deprecated = { since: '1.100', text: 'gone' };
    fs.writeFileSync(uniPath, JSON.stringify(uni, null, 1) + '\n');
    const entry = (cls) => ({ exceptions: [{
      sample: 'sap.m.sample.FixtureBad', class: cls, reason: 'fixture decision',
      decided: { scope: 'deprecated', since: bad.since ?? null, deprecated: '1.100' },
    }] });
    const excPath = path.join(root, 'ui5', 'scope-exceptions.json');

    fs.writeFileSync(excPath, JSON.stringify(entry('z2ui5_cl_smpc_app_002')));
    const right = run(root, 'generate-coverage.mjs');
    assert.equal(right.code, 0, `the matching entry is a valid decision\n${right.errout}`);

    // lib-packages.mjs files the port by this field, so a wrong class moves
    // the wrong port while every sample-keyed check stays green
    fs.writeFileSync(excPath, JSON.stringify(entry('z2ui5_cl_smpc_app_001')));
    const wrong = run(root, 'generate-coverage.mjs');
    assert.equal(wrong.code, 1, 'an entry naming another class must fail');
    assert.match(wrong.errout, /names class "z2ui5_cl_smpc_app_001", but the sample's port is z2ui5_cl_smpc_app_002/);
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});

/* generate-summary — the fixture carries both sources: FixtureGood is described
 * by the (fixture) demo kit snapshot, FixtureBad only by a `written` entry. */

test('generate-summary: writes the demo kit sentence, under the keywords line, cut at a sentence', () => {
  const root = makeFixtureRoot();
  try {
    const app = path.join(root, 'src', '01', 'z2ui5_cl_smpc_app_001.clas.abap');
    fs.writeFileSync(app, `" @keywords page list fixture\n${fs.readFileSync(app, 'utf8')}`);

    const r = run(root, 'generate-summary.mjs');
    assert.equal(r.code, 0, `writing must succeed\n${r.errout}`);
    assert.match(r.out, /summary: 2 written, 0 already current/);
    assert.match(r.out, /1 from the demo kit, 1 written by hand \(with a reason\), 0 derived/);

    const [first, second] = fs.readFileSync(app, 'utf8').split('\n');
    assert.equal(first, '" @keywords page list fixture', 'the keywords line stays first');
    assert.match(second, /^" @summary A Page with a list, used by the tooling tests\./, 'markup stripped');
    assert.ok(second.length <= 255, `one line, ${second.length} characters`);
    assert.ok(second.endsWith('.'), `cut at a sentence, not mid-word: ${second}`);
    assert.ok(!second.includes('filler'), 'the sentence that does not fit is dropped whole');

    // an app with no keywords line gets the summary as its first line
    const bad = fs.readFileSync(path.join(root, 'src', '01', 'z2ui5_cl_smpc_app_002.clas.abap'), 'utf8');
    assert.match(bad, /^" @summary The failure fixture, described here rather than upstream\.\n/);

    // and running again is a no-op: the line is what the snapshot implies
    const again = run(root, 'generate-summary.mjs', '--check');
    assert.equal(again.code, 0, `the check must pass on what the generator just wrote\n${again.out}${again.errout}`);
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});

test('generate-summary: a missing line, an edited line and an undescribed sample all fail the check', () => {
  const root = makeFixtureRoot();
  const app = path.join(root, 'src', '01', 'z2ui5_cl_smpc_app_001.clas.abap');
  try {
    const write = run(root, 'generate-summary.mjs');
    assert.equal(write.code, 0, `writing must succeed\n${write.errout}`);

    const written = fs.readFileSync(app, 'utf8');
    assert.match(written, /^" @summary /m, 'the three cases below start from a written line');
    fs.writeFileSync(app, written.replace(/^" @summary .*\n/m, ''));
    const missing = run(root, 'generate-summary.mjs', '--check');
    assert.equal(missing.code, 1, 'a removed line must fail');
    assert.match(missing.errout, /z2ui5_cl_smpc_app_001: no `" @summary` line/);

    fs.writeFileSync(app, written.replace(/^" @summary .*$/m, '" @summary something a human typed'));
    const edited = run(root, 'generate-summary.mjs', '--check');
    assert.equal(edited.code, 1, 'an edited line must fail — the sentence is the demo kit\'s');
    assert.match(edited.errout, /z2ui5_cl_smpc_app_001: the @summary line is out of date/);

    fs.writeFileSync(app, written);
    const dPath = path.join(root, 'ui5', 'descriptions.json');
    const d = JSON.parse(fs.readFileSync(dPath, 'utf8'));
    delete d.demokit['sap.m.sample.FixtureGood'];
    fs.writeFileSync(dPath, `${JSON.stringify(d, null, 2)}\n`);
    const gone = run(root, 'generate-summary.mjs', '--check');
    assert.equal(gone.code, 1, 'a sample nothing describes must fail rather than be skipped');
    assert.match(gone.errout, /z2ui5_cl_smpc_app_001: nothing describes sap\.m\.sample\.FixtureGood/);
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});

/* ------------------------------------------------------- abap-scope.mjs */

// No fixture corpus: the decision is a pure function of a list of paths, so
// the tests are the list. What they hold is the SHAPE of the answer - that
// the ABAP runs the downport, that the site does not, and above all that an
// unclassified path runs it. The last one is what keeps a new folder from
// silently switching the gate off.

test('abap-scope: the ABAP and what the 702 lint reads run the downport', async () => {
  const { reachesAbap } = await import('../abap-scope.mjs');

  for (const file of [
    'src/01/sap.m/z2ui5_cl_smpc_app_001.clas.abap',
    '.github/abaplint/abap_702.jsonc',
    '.github/workflows/abap-702.yaml',
    '.github/workflows/auto-downport.yaml',
    'package.json',
    'package-lock.json',
    'abaplint.jsonc',
    'A2UI5_PIN',
  ]) {
    const { run } = reachesAbap([file]);
    assert.equal(run, true, `${file} must run the downport`);
  }
});

test('abap-scope: the page, the sidecars and prose do not', async () => {
  const { reachesAbap } = await import('../abap-scope.mjs');

  const inert = [
    'web/README.md',
    'meta/z2ui5_cl_smpc_app_001.json',
    'catalogue.json',
    'ui5/descriptions.json',
    'scripts/generate-derived.mjs',
    'catalogue-derived.json',
    '.claude/skills/run-the-gates/SKILL.md',
    'README.md',
    'AGENTS.md',
  ];
  const { run, reason } = reachesAbap(inert);
  assert.equal(run, false, `none of these reach the ABAP:\n${inert.join('\n')}`);
  assert.match(reason, /none of them ABAP/);

  // one ABAP file among them is enough
  const mixed = reachesAbap([...inert, 'src/01/sap.m/z2ui5_cl_smpc_app_001.clas.abap']);
  assert.equal(mixed.run, true, 'a single changed class must run the downport');
});

test('abap-scope: a path in neither list, and an empty list, run the downport', async () => {
  const { reachesAbap } = await import('../abap-scope.mjs');

  const unknown = reachesAbap(['tools/whatever.mjs']);
  assert.equal(unknown.run, true, 'an unclassified path must run the gate, not skip it');
  assert.match(unknown.reason, /neither list/);

  assert.equal(reachesAbap([]).run, true, 'no file list means CI could not tell - run');
  assert.equal(reachesAbap(['']).run, true, 'an empty line is not a file list either');
});

/*
 * The CLI half answers on stdout, and the two workflows read that answer into
 * $GITHUB_OUTPUT. Its main guard compared import.meta.url with a hand-built
 * `file://${argv[1]}`, which a path with a space never matches (the URL is
 * percent-encoded) - the script printed nothing and the empty `run` read as
 * "skip". Run from a directory with a space in its name.
 */
test('abap-scope: the CLI answers from a path with a space in it', () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'abap scope '));
  fs.copyFileSync(path.join(REPO, 'scripts', 'abap-scope.mjs'), path.join(dir, 'abap-scope.mjs'));
  const r = spawnSync(process.execPath, [path.join(dir, 'abap-scope.mjs')], { encoding: 'utf8', input: 'src/x.clas.abap\n' });
  assert.equal(r.status, 0, r.stderr);
  assert.match(r.stdout, /^run=true$/m);
  assert.match(r.stdout, /^reason=src\/x\.clas\.abap is ABAP/m);
});

/* ------------------------------------------------- json-to-abap.mjs */

/*
 * AGENTS §8 names this emitter as the one that writes the two-line TYPES
 * layout (`TYPES:` alone, then `BEGIN OF`), the form pattern-lint's
 * `types-layout` holds the corpus to. An emitter that drifts back to
 * `TYPES: BEGIN OF` on one line would put every scaffolded port straight
 * into the lint's error list, so the shape is pinned here character for
 * character - the TYPE column aligned, the table type on the same statement.
 */
test('json-to-abap: rowsToAbapType emits the two-line TYPES layout with an aligned TYPE column', async () => {
  const { rowsToAbapType, inferFields } = await import(path.join(REPO, 'scripts', 'json-to-abap.mjs'));
  const fields = inferFields([{ ProductId: 'HT-1000', Name: 'Notebook', Price: 956 }]);
  assert.equal(rowsToAbapType(fields, 'ty_s_product', 'ty_t_product'),
    [
      '    TYPES:',
      '      BEGIN OF ty_s_product,',
      '        productid TYPE string,',
      '        name      TYPE string,',
      '        price     TYPE i,',
      '      END OF ty_s_product,',
      '      ty_t_product TYPE STANDARD TABLE OF ty_s_product WITH EMPTY KEY.',
    ].join('\n'));
  assert.doesNotMatch(rowsToAbapType(fields), /TYPES: BEGIN OF/, 'the one-line form is the layout the corpus retired');
});

/*
 * ABAP `i` is four bytes. An integer column with a value past 2^31-1 (an
 * epoch in milliseconds, a byte count) inferred as `i` would overflow on the
 * assignment, so it is emitted as a string literal for a TYPE p field - the
 * route decimals already take. The boundary values themselves stay `i`.
 */
test('json-to-abap: an integer outside the range of TYPE i is not inferred as i', async () => {
  const { inferFields, rowsToAbapValue } = await import(path.join(REPO, 'scripts', 'json-to-abap.mjs'));
  const rows = [
    { Small: 2147483647, Low: -2147483648, Big: 1, Neg: 1 },
    { Small: 1, Low: 1, Big: 2147483648, Neg: -2147483649 },
  ];
  const types = Object.fromEntries(inferFields(rows).map((f) => [f.json, f.type]));
  assert.deepEqual(types, { Small: 'i', Low: 'i', Big: 'string', Neg: 'string' });
  const value = rowsToAbapValue(rows);
  assert.match(value, /big = `2147483648`/, 'the out-of-range value travels verbatim, as a literal');
  assert.match(value, /small = 2147483647/, 'the in-range maximum stays a bare integer');
});

/*
 * The names are ABAP component names and have to activate: distinct (two keys
 * that lowercase/strip to one name were the same component twice), starting
 * with a letter or underscore, never empty, at most 30 characters - also
 * after a de-duplicating suffix. --fields names go through the same rule.
 */
test('json-to-abap: field names are distinct, valid ABAP names of at most 30 characters', async () => {
  const { inferFields, abapName } = await import(path.join(REPO, 'scripts', 'json-to-abap.mjs'));
  const long = 'x'.repeat(40);
  const names = inferFields([{ 'Product-Id': 1, ProductId: 2, productid: 3, '2ndPrice': 4, '€': 5, '': 6,
    [`${long}a`]: 7, [`${long}b`]: 8 }]).map((f) => f.abap);
  assert.deepEqual(names, ['productid', 'productid_2', 'productid_3', 'f_2ndprice', 'field', 'field_2',
    'x'.repeat(30), `${'x'.repeat(28)}_2`]);
  assert.equal(new Set(names).size, names.length);
  for (const n of names) assert.match(n, /^[a-z_][a-z0-9_]{0,29}$/);
  assert.equal(abapName('12345678901234567890123456789012'), 'f_1234567890123456789012345678', 'the prefix counts against the 30');

  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'json-to-abap-'));
  fs.writeFileSync(path.join(tmp, 'rows.json'), JSON.stringify([{ a: 'x', b: 'y' }]));
  const spec = spawnSync(process.execPath, [path.join(REPO, 'scripts', 'json-to-abap.mjs'), path.join(tmp, 'rows.json'),
    '--fields', 'a:Name,b:name'], { encoding: 'utf8' });
  assert.equal(spec.status, 0, spec.stderr);
  assert.match(spec.stdout, /\( name = `x` name_2 = `y` \)/, 'two --fields names that collide are told apart too');
});

/*
 * The out-of-range and decimal route writes a number as a literal for a
 * TYPE p field, and String(n) writes 1e21 as "1e+21" and 1.5e-7 as "1.5e-7" -
 * which does not convert to packed. Plain digits, the same value.
 */
test('json-to-abap: a number literal never carries an exponent', async () => {
  const { plainNumber, rowsToAbapValue } = await import(path.join(REPO, 'scripts', 'json-to-abap.mjs'));
  const cases = { 1e21: '1000000000000000000000', '-1e21': '-1000000000000000000000', 1.5e-7: '0.00000015',
    1.2345e25: '12345000000000000000000000', '-2.5e-10': '-0.00000000025', 123.45: '123.45', 0.000001: '0.000001' };
  for (const [n, want] of Object.entries(cases)) {
    assert.equal(plainNumber(Number(n)), want, n);
    assert.equal(Number(want), Number(n), `${n}: the same value`);
  }
  const value = rowsToAbapValue([{ big: 1e21, tiny: 1.5e-7, ok: 1 }, { big: 1, tiny: 0.5, ok: 2 }]);
  assert.doesNotMatch(value, /e[+-]\d/);
  assert.match(value, /big = `1000000000000000000000` tiny = `0.00000015`/);
});

/* ------------------------------------------- form-family-to-abap.mjs */

/*
 * AGENTS §6 states a machine-checkable property in prose and asks for it to be
 * re-checked BY HAND: "Regenerating 312..337 with it is byte-identical below
 * the two generated header lines — re-verify that after any corpus-wide
 * sweep". A manual re-verify is a re-verify that gets skipped, and this one
 * did: between 2026-08-16 and 2026-08-21 the emitter rotted through FOUR
 * sweeps and emitted `open( )`/`leaf( )`, builder methods that no longer
 * exist, so the sentence pointed at 26 classes that could not activate.
 *
 * So it is a test. All 26, against the real corpus, into a temp directory —
 * the property is about THESE ports and this emitter, not about a fixture, and
 * a fixture would only prove the emitter reproduces itself. 1.7 s for the set.
 *
 * The generated header lines are excluded because the emitter deliberately
 * does not write them: `npm run keywords`, `npm run summary` and
 * `npm run origin` own `" @keywords`, `" @summary` and `" @origin`, and two
 * generators writing one file would fight. Stripped by shape rather than by
 * count, so a fourth line one day does not turn this test red for the wrong
 * reason.
 */
test('form-family-to-abap: all 26 ports regenerate byte-identically below their header lines', () => {
  const out = fs.mkdtempSync(path.join(os.tmpdir(), 'demokit-form-family-'));
  try {
    const emitter = path.join(REPO, 'scripts', 'form-family-to-abap.mjs');
    assert.ok(fs.existsSync(emitter), 'the emitter must exist — AGENTS §6 names it');

    const family = [];
    for (let n = 312; n <= 337; n++) {
      const cls = `z2ui5_cl_smpc_app_${n}`;
      const sidecar = path.join(REPO, 'meta', `${cls}.json`);
      if (!fs.existsSync(sidecar)) continue;
      const meta = JSON.parse(fs.readFileSync(sidecar, 'utf8'));
      if (!/^sap\.ui\.layout\.sample\./.test(meta.sample)) continue;
      family.push({ cls, meta });
    }
    assert.equal(family.length, 26,
      `the family is apps 312..337 — found ${family.length}. If a port left it, move the range with it.`);

    for (const { cls, meta } of family) {
      const name = meta.sample.split('.').pop();
      const template = path.join(REPO, 'ui5', 'sap.ui.layout', name);
      assert.ok(fs.existsSync(template), `${cls}: ${template} is not archived`);

      const emitted = path.join(out, `${cls}.abap`);
      const r = spawnSync(process.execPath, [emitter, template, cls, meta.sample, emitted], { encoding: 'utf8' });
      assert.equal(r.status, 0,
        `${cls}: the emitter failed — it has rotted behind a corpus sweep\n${r.stderr}`);

      const committed = fs.readFileSync(path.join(REPO, meta.file), 'utf8').replace(/^(" @\w+ .*\n)+/, '');
      assert.equal(fs.readFileSync(emitted, 'utf8'), committed,
        `${cls}: regenerating it does NOT reproduce the committed class.\n`
        + 'Either a sweep moved the ports and left the emitter behind (fix the emitter — this is the\n'
        + 'case that shipped open( )/leaf( ) in 2026-08), or the class was edited by hand in a way the\n'
        + 'emitter cannot express (then say so in AGENTS §6, because the claim there stops being true).');
    }
  } finally {
    fs.rmSync(out, { recursive: true, force: true });
  }
});

/* ---------------------------------------------- the sidecar-shaped scripts */

/*
 * A second, SMALLER fixture, built in code rather than committed.
 *
 * scripts/test/fixtures/repo files its two ports at `src/01/<class>` — one
 * level — which is all structural-diff, data-fidelity and generate-summary
 * look at. The scripts below judge the PACKAGE SCHEME itself
 * (`src/<category>/<library>/`, AGENTS §3), so that corpus would fail them for
 * the wrong reason. Writing this one in the test keeps both readable: the
 * committed fixture stays a two-port corpus with a declared diff, and every
 * file here is visible next to the assertion that depends on it.
 */
function writeJson(at, value) {
  fs.mkdirSync(path.dirname(at), { recursive: true });
  fs.writeFileSync(at, `${JSON.stringify(value, null, 2)}\n`);
}

const PORT_ABAP = (cls) => `" @keywords page sap.m fixture page text
" @summary A fixture port.
CLASS ${cls} DEFINITION PUBLIC.

  PUBLIC SECTION.
    INTERFACES z2ui5_if_app.

  PROTECTED SECTION.
    DATA client TYPE REF TO z2ui5_if_client.

    METHODS view_display.

  PRIVATE SECTION.
ENDCLASS.


CLASS ${cls} IMPLEMENTATION.

  METHOD z2ui5_if_app~main.

    me->client = client.
    IF client->check_on_navigated( ).
      view_display( ).
    ENDIF.

  ENDMETHOD.


  METHOD view_display.

    DATA(view) = z2ui5_cl_ui5_view_builder=>factory( ).

    view->ele( n = \`View\` ns = \`mvc\`
        )->a( n = \`xmlns:mvc\` v = \`sap.ui.core.mvc\`
        )->a( n = \`xmlns\`     v = \`sap.m\`

        )->ele( \`Page\`
            )->tag( \`Text\`
                )->a( n = \`text\` v = \`hello\` ).

    client->view_display( view->stringify( ) ).

  ENDMETHOD.

ENDCLASS.
`;

/** A minimal, VALID two-level corpus: one sap.m port, filed where §3 says. */
function makeMetaRoot(scripts = []) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'demokit-meta-test-'));
  const cls = 'z2ui5_cl_smpc_app_001';

  fs.mkdirSync(path.join(root, 'src', '01', '01'), { recursive: true });
  fs.writeFileSync(path.join(root, 'src', '01', '01', `${cls}.clas.abap`), PORT_ABAP(cls));

  writeJson(path.join(root, 'meta', `${cls}.json`), {
    class: cls,
    sample: 'sap.m.sample.FixtureGood',
    entity: 'sap.m.Page',
    file: 'src/01/01/z2ui5_cl_smpc_app_001.clas.abap',
    batch: 'b01',
    audit: { frontend_action: false, event_t_arg: false },
    evidence: {},
    deviations: [{ type: 'NOTE', what: 'the fixture port declares nothing interesting' }],
  });

  writeJson(path.join(root, 'ui5', 'universe.json'), {
    release: '1.152.0',
    libs: [{ lib: 'sap.m', samples: [{ name: 'FixtureGood', entity: 'sap.m.Page', since: '1.12', deprecated: null }] }],
  });
  writeJson(path.join(root, 'ui5', 'holdout.json'), { samples: [] });
  writeJson(path.join(root, 'ui5', 'descriptions.json'), {
    source: { version: '1.152.0-SNAPSHOT' },
    demokit: { 'sap.m.sample.FixtureGood': { name: 'Fixture Good', description: 'A fixture port.' } },
    written: {},
  });
  fs.mkdirSync(path.join(root, 'ui5', 'sap.m', 'FixtureGood'), { recursive: true });
  fs.writeFileSync(path.join(root, 'ui5', 'sap.m', 'FixtureGood', 'V.view.xml'), '<mvc:View/>\n');

  fs.mkdirSync(path.join(root, 'scripts'), { recursive: true });
  for (const s of ['lib-packages.mjs', 'lib-universe.mjs', ...scripts]) {
    fs.copyFileSync(path.join(REPO, 'scripts', s), path.join(root, 'scripts', s));
  }
  fs.cpSync(path.join(REPO, 'scripts', 'lib'), path.join(root, 'scripts', 'lib'), { recursive: true });
  return { root, cls, sidecar: path.join(root, 'meta', `${cls}.json`) };
}

/* ------------------------------------------------------ lib-packages.mjs */

/*
 * The module that decides the folder every port is filed under. A wrong
 * verdict does not break anything visibly — it MISFILES a class, and
 * `src/01` vs `src/02` is the level an installer reads as "runs on the oldest
 * supported stack". App 443 sat in the wrong half for two weeks on a wrong
 * POST_171 (AGENTS §6), which is the same fact reached from the other side.
 *
 * Pure functions over a sidecar, so no fixture: import and ask.
 */
test('lib-packages: the library comes from the SAMPLE, not from the entity', async () => {
  const { sampleLib, libFolder, portPath } = await import('../lib-packages.mjs');

  assert.equal(sampleLib('sap.m.sample.ContainerNoPadding'), 'sap.m');
  // the FULL library of the sample; libFolder is what folds sap.ui.* onto one
  // package number, and keeping those two steps apart is what lets
  // generate-overview group by the real library name
  assert.equal(sampleLib('sap.ui.layout.sample.Form354'), 'sap.ui.layout');
  assert.equal(libFolder(sampleLib('sap.ui.layout.sample.Form354')), '02');
  assert.equal(sampleLib('sap.uxap.sample.ObjectPageHeader'), 'sap.uxap');

  // the case AGENTS §3 names: a sap.ui.core ENTITY in a sap.m sample stays sap.m
  assert.equal(
    portPath({ class: 'x', sample: 'sap.m.sample.ContainerNoPadding', entity: 'sap.ui.core.CSSSize', deviations: [] }),
    'src/01/01/x.clas.abap',
  );
  assert.equal(libFolder('sap.m'), '01');
  assert.equal(libFolder('sap.ui'), '02');
  assert.equal(libFolder('sap.uxap'), '03');
  assert.equal(libFolder('sap.f'), '04');
  assert.equal(libFolder('sap.tnt'), '05');
  assert.equal(libFolder('sap.nonesuch'), null, 'an unknown library has no folder — the caller must say so');
});

test('lib-packages: the FIRST POST_171 deviation moves a port from src/01 to src/02', async () => {
  const { catFolder, portPath } = await import('../lib-packages.mjs');

  const base = { class: 'z2ui5_cl_smpc_app_001', sample: 'sap.m.sample.FixtureGood', entity: 'sap.m.Page' };

  const clean = { ...base, deviations: [{ type: 'NOTE', what: 'nothing' }] };
  assert.equal(catFolder(clean), '01');
  assert.equal(portPath(clean), 'src/01/01/z2ui5_cl_smpc_app_001.clas.abap');

  const post = { ...base, deviations: [{ type: 'NOTE', what: 'nothing' }, { type: 'POST_171', what: 'Text.renderWhitespace is @since 1.51' }] };
  assert.equal(catFolder(post), '02', 'a kept post-1.71 member raises the release requirement');
  assert.equal(portPath(post), 'src/02/01/z2ui5_cl_smpc_app_001.clas.abap');

  // and dropping the last one moves it back — the property that makes the
  // path DERIVED rather than chosen
  assert.equal(portPath({ ...post, deviations: post.deviations.filter((d) => d.type !== 'POST_171') }),
    'src/01/01/z2ui5_cl_smpc_app_001.clas.abap');
});

test('lib-packages: a SAPUI5-only library lands in the collection half', async () => {
  const { isSapui5Only, catFolder } = await import('../lib-packages.mjs');

  assert.equal(isSapui5Only('sap.suite.ui.microchart'), true);
  assert.equal(isSapui5Only('sap.ui.comp'), true);
  assert.equal(isSapui5Only('sap.m'), false);
  assert.equal(isSapui5Only('sap.ui.layout'), false);

  const sapui5 = { class: 'x', sample: 'sap.suite.sample.Chart', entity: 'sap.suite.ui.microchart.BulletMicroChart', deviations: [] };
  assert.equal(catFolder(sapui5), '03');
});

/* ------------------------------------------------------ validate-meta.mjs */

/*
 * 19 KB, and the schema gate everything else trusts: the overview app, the
 * coverage tables, SAMPLES.md and catalogue.json all read `meta/` and assume
 * it is well-formed because this ran. It had no test at all.
 *
 * The cases below are the ones whose absence has actually cost something —
 * a misfiled port (AGENTS §3), a drifted audit flag (the 2026-08-03 sweep
 * found 24), an e2e module that cannot fail (three recon scripts sat in
 * meta/interactions/ for weeks) and a sidecar paragraph that breaks the
 * generated ABAP (2026-08-28).
 */
function runIn(root, script, ...args) {
  const r = spawnSync(process.execPath, [path.join(root, 'scripts', script), ...args], { encoding: 'utf8' });
  return { code: r.status, out: r.stdout, errout: r.stderr };
}

test('validate-meta: the minimal valid corpus passes', () => {
  const { root } = makeMetaRoot(['validate-meta.mjs']);
  try {
    const r = runIn(root, 'validate-meta.mjs');
    assert.equal(r.code, 0, `the fixture corpus must be valid\n${r.out}${r.errout}`);
    assert.match(r.out, /validate-meta: 1 sidecars, 1 ports, 0 error\(s\)/);
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});

test('validate-meta: a port filed in the wrong package fails, naming the folder it belongs in', () => {
  const { root, sidecar } = makeMetaRoot(['validate-meta.mjs']);
  try {
    // the class moves to src/02/01 without gaining a POST_171 — the exact
    // shape "declaring the first POST_171 moves a port" exists to prevent
    const meta = JSON.parse(fs.readFileSync(sidecar, 'utf8'));
    fs.mkdirSync(path.join(root, 'src', '02', '01'), { recursive: true });
    fs.renameSync(path.join(root, meta.file), path.join(root, 'src', '02', '01', `${meta.class}.clas.abap`));
    meta.file = `src/02/01/${meta.class}.clas.abap`;
    writeJson(sidecar, meta);

    const r = runIn(root, 'validate-meta.mjs');
    assert.equal(r.code, 1, 'a misfiled port must fail');
    assert.match(r.out, /must be "src\/01\/01\/z2ui5_cl_smpc_app_001\.clas\.abap"/);
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});

test('validate-meta: the audit flags are derived from the class, not believed', () => {
  const { root, sidecar } = makeMetaRoot(['validate-meta.mjs']);
  try {
    const meta = JSON.parse(fs.readFileSync(sidecar, 'utf8'));
    meta.audit.frontend_action = true;          // the class calls neither
    writeJson(sidecar, meta);

    const r = runIn(root, 'validate-meta.mjs');
    assert.equal(r.code, 1, 'a drifted audit flag must fail');
    assert.match(r.out, /audit\.frontend_action is true but the class does NOT call/);
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});

test('validate-meta: `evidence` is required and shaped, the retired ladder keys are refused', () => {
  const { root, sidecar } = makeMetaRoot(['validate-meta.mjs']);
  try {
    const meta = JSON.parse(fs.readFileSync(sidecar, 'utf8'));
    const check = (m) => { writeJson(sidecar, m); return runIn(root, 'validate-meta.mjs'); };

    const { evidence, ...without } = meta;
    const missing = check(without);
    assert.equal(missing.code, 1, 'an absent `evidence` must fail');
    assert.match(missing.out, /missing field "evidence" — write `"evidence": \{\}`/);
    assert.equal(check(meta).code, 0, 'an empty object is the documented shape');

    const old = check({ ...meta, status: 'checked', checked: { date: '2026-07-20', note: 'x' } });
    assert.equal(old.code, 1);
    assert.match(old.out, /"status" is retired/);
    assert.match(old.out, /"checked" is retired/);

    // a date and the code it was taken on, and for a live check its scope
    let r = check({ ...meta, evidence: { live: { date: '2026-07-20', code: 'abcdefabcdef' } } });
    assert.match(r.out, /evidence\.live\.scope must be one of port, collective/);
    r = check({ ...meta, evidence: { read: { date: 'yesterday', code: 'nope' } } });
    assert.match(r.out, /evidence\.read\.date must be a calendar day, YYYY-MM-DD/);
    assert.match(r.out, /evidence\.read\.code must be the 12-hex code hash/);
    r = check({ ...meta, evidence: { seen: { date: '2026-07-20', code: 'abcdefabcdef' } } });
    assert.match(r.out, /unknown evidence "seen"/);

    // evidence on code the class no longer is: reported, not an error
    r = check({ ...meta, evidence: { live: { date: '2026-07-20', scope: 'port', code: 'abcdefabcdef' } } });
    assert.equal(r.code, 0, r.out);
    assert.match(r.out, /evidence - 1 port\(s\) run live \(1 on code that has changed since\)/);
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});

test('validate-meta: a hold-out port says so itself, and only a hold-out port does', () => {
  const { root, sidecar } = makeMetaRoot(['validate-meta.mjs']);
  try {
    const meta = JSON.parse(fs.readFileSync(sidecar, 'utf8'));
    writeJson(sidecar, { ...meta, holdout: true });
    assert.match(runIn(root, 'validate-meta.mjs').out, /"holdout": true, but "sap\.m\.sample\.FixtureGood" is not in ui5\/holdout\.json/);
    writeJson(path.join(root, 'ui5', 'holdout.json'), { samples: ['sap.m.sample.FixtureGood'] });
    assert.equal(runIn(root, 'validate-meta.mjs').code, 0);
    writeJson(sidecar, meta);
    assert.match(runIn(root, 'validate-meta.mjs').out, /the sidecar must carry "holdout": true/);
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});

test('validate-meta: a newline in sidecar text fails — it cannot survive an ABAP literal', () => {
  const { root, sidecar } = makeMetaRoot(['validate-meta.mjs']);
  try {
    const meta = JSON.parse(fs.readFileSync(sidecar, 'utf8'));
    meta.deviations[0].what = 'first paragraph\n\nsecond paragraph';
    writeJson(sidecar, meta);

    const r = runIn(root, 'validate-meta.mjs');
    assert.equal(r.code, 1, 'a multi-line deviation must fail');
    assert.match(r.out, /deviations\[0\]\.what carries a control character \(\\u000a\)/);
    assert.match(r.out, /baked into an ABAP string literal, which cannot span lines/);
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});

test('validate-meta: an interaction module that cannot fail is rejected, comments do not count', () => {
  const { root, cls } = makeMetaRoot(['validate-meta.mjs']);
  const at = path.join(root, 'meta', 'interactions');
  try {
    fs.mkdirSync(at, { recursive: true });

    // the recon-script shape: reads the DOM, asserts nothing
    fs.writeFileSync(path.join(at, `${cls}.mjs`),
      'export default async (page) => {\n  console.log(await page.content());\n};\n');
    const recon = runIn(root, 'validate-meta.mjs');
    assert.equal(recon.code, 1, 'a module that only logs must fail');
    assert.match(recon.out, /asserts nothing — it can never fail/);

    // the tightened rule: a COMMENT mentioning a wait is not an assertion.
    // `waitFor` used to satisfy CAN_FAIL as a bare substring of the source.
    fs.writeFileSync(path.join(at, `${cls}.mjs`),
      'export default async (page) => {\n  // waitFor the popover to settle\n  console.log(await page.content());\n};\n');
    const commented = runIn(root, 'validate-meta.mjs');
    assert.equal(commented.code, 1, 'a comment about waiting is not an assertion');
    assert.match(commented.out, /asserts nothing/);

    // and a real one passes
    fs.writeFileSync(path.join(at, `${cls}.mjs`),
      "export default async (page, expect) => {\n  await expect(page.locator('body'), 'the page').toContainText('hello');\n};\n");
    assert.equal(runIn(root, 'validate-meta.mjs').code, 0, 'an expect( ) is an assertion');

    // an orphan module is a renamed port's leftover and would never run again
    fs.writeFileSync(path.join(at, 'z2ui5_cl_smpc_app_999.mjs'),
      "export default async (page, expect) => { await expect(page, 'x').toContainText('y'); };\n");
    const orphan = runIn(root, 'validate-meta.mjs');
    assert.equal(orphan.code, 1, 'an orphan module must fail');
    assert.match(orphan.out, /matches no port sidecar.* orphan interaction module/);
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});

test('validate-meta: interaction coverage is reported over the PORT set, split by rung', () => {
  const { root, cls } = makeMetaRoot(['validate-meta.mjs']);
  try {
    // no LIVE_TEST deviation anywhere — the advisory this replaced would have
    // been silent here, which is exactly how it went dead when the backlog
    // reached 0
    const bare = runIn(root, 'validate-meta.mjs');
    assert.equal(bare.code, 0);
    assert.match(bare.out, /1 of 1 port\(s\) \(100%\) have no meta\/interactions\/<class>\.mjs — 1\/1 no evidence/);

    fs.mkdirSync(path.join(root, 'meta', 'interactions'), { recursive: true });
    fs.writeFileSync(path.join(root, 'meta', 'interactions', `${cls}.mjs`),
      "export default async (page, expect) => {\n  await expect(page.locator('body'), 'the page').toContainText('hello');\n};\n");
    const covered = runIn(root, 'validate-meta.mjs');
    assert.equal(covered.code, 0);
    assert.ok(!covered.out.includes('have no meta/interactions'), 'a covered corpus reports no gap');
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});

/* ---------------------------------------------------------- check-pins.mjs */

/*
 * The whole pin policy, and every clause of it was written after something
 * went wrong: a stale `"branch"` shadowing the intended one (2026-08-10), a
 * property snapshot behind its universe (sap.f.HeroBanner), a description
 * snapshot six weeks behind with no refresh path, `^1.151.0` on half the
 * runtime packages, and seven documents left claiming the old pin after a
 * bump. Each gets a case, because a policy nothing tests is a policy that
 * loosens by accident.
 */
function makePinRoot() {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'demokit-pins-test-'));
  const pin = 'a'.repeat(40);
  fs.writeFileSync(path.join(root, 'A2UI5_PIN'), `${pin}\n`);
  const dep = (branch) => `{
  // a fixture config
  "dependencies": [
    { "url": "https://github.com/abap2UI5/abap2UI5", "branch": "${branch}", "files": "/src/**/*.*" }
  ]
}
`;
  fs.writeFileSync(path.join(root, 'abaplint.jsonc'), dep('main'));
  fs.mkdirSync(path.join(root, '.github', 'abaplint'), { recursive: true });
  fs.writeFileSync(path.join(root, '.github', 'abaplint', 'abap_cloud.jsonc'), dep('main'));
  fs.writeFileSync(path.join(root, '.github', 'abaplint', 'abap_702.jsonc'), dep('702'));

  writeJson(path.join(root, 'ui5', 'universe.json'), { release: '1.152.0', libs: [] });
  writeJson(path.join(root, 'ui5', 'properties.json'), { ui5Version: '1.152.0-SNAPSHOT', controls: {} });
  writeJson(path.join(root, 'ui5', 'descriptions.json'), { source: { version: '1.152.0-SNAPSHOT' }, demokit: {}, written: {} });
  writeJson(path.join(root, 'package.json'), {
    name: 'fixture',
    devDependencies: { '@openui5/sap.m': '1.151.0', '@sapui5/sap.viz': '1.151.0' },
  });
  fs.mkdirSync(path.join(root, 'meta'), { recursive: true });
  fs.mkdirSync(path.join(root, 'scripts'), { recursive: true });
  fs.copyFileSync(path.join(REPO, 'scripts', 'check-pins.mjs'), path.join(root, 'scripts', 'check-pins.mjs'));
  withStdio(root);
  return { root, pin };
}

test('check-pins: the fixture pin policy passes, and a malformed pin does not', () => {
  const { root } = makePinRoot();
  try {
    const ok = runIn(root, 'check-pins.mjs');
    assert.equal(ok.code, 0, `the fixture must satisfy the policy\n${ok.out}`);
    assert.match(ok.out, /A2UI5_PIN well-formed/);
    assert.match(ok.out, /on main/);

    fs.writeFileSync(path.join(root, 'A2UI5_PIN'), 'main\n');
    const bad = runIn(root, 'check-pins.mjs');
    assert.equal(bad.code, 1, 'a branch name is not a commit');
    assert.match(bad.out, /not a well-formed 40-hex commit SHA/);

    fs.writeFileSync(path.join(root, 'A2UI5_PIN'), `${'a'.repeat(40)}\n${'b'.repeat(40)}\n`);
    const two = runIn(root, 'check-pins.mjs');
    assert.equal(two.code, 1, 'two SHAs are two pins');
    assert.match(two.out, /more than one non-empty line/);
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});

test('check-pins: the bump workflow commits every prose file --fix can rewrite', () => {
  const { root } = makePinRoot();
  try {
    fs.writeFileSync(path.join(root, 'AGENTS.md'), '# fixture\n');
    const wf = path.join(root, '.github', 'workflows', 'bump-a2ui5.yaml');
    fs.mkdirSync(path.dirname(wf), { recursive: true });
    const workflow = (paths) => `jobs:
  bump:
    steps:
    - uses: peter-evans/create-pull-request@v8
      with:
        add-paths: |
${paths.map((p) => `          ${p}`).join('\n')}
        delete-branch: true
`;
    // the #270 shape: the pin and the configs, none of the prose
    fs.writeFileSync(wf, workflow(['A2UI5_PIN', 'abaplint.jsonc', '.github/abaplint']));
    const short = runIn(root, 'check-pins.mjs');
    assert.equal(short.code, 1, 'a prose file --fix may rewrite must be committed by the bump');
    assert.match(short.out, /add-paths does not list AGENTS\.md/);

    fs.writeFileSync(wf, workflow(['A2UI5_PIN', 'abaplint.jsonc', '.github/abaplint', 'AGENTS.md']));
    const ok = runIn(root, 'check-pins.mjs');
    assert.equal(ok.code, 0, `every existing prose file is listed\n${ok.out}`);
    assert.match(ok.out, /bump add-paths cover the/);
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});

test('check-pins: a duplicate branch key, a stray branch and a release pin all fail', () => {
  const { root } = makePinRoot();
  try {
    // the 2026-08-10 incident: a deleted branch left NEXT to the intended one.
    // JSON.parse takes the last, so every consumer sees only one.
    const at = path.join(root, 'abaplint.jsonc');
    fs.writeFileSync(at, fs.readFileSync(at, 'utf8')
      .replace('"branch": "main"', '"branch": "some-merged-branch", "branch": "main"'));
    const dup = runIn(root, 'check-pins.mjs');
    assert.equal(dup.code, 1);
    assert.match(dup.out, /carries 2 "branch" keys/);

    fs.writeFileSync(at, fs.readFileSync(at, 'utf8')
      .replace('"branch": "some-merged-branch", "branch": "main"', '"branch": "my-feature"'));
    const stray = runIn(root, 'check-pins.mjs');
    assert.equal(stray.code, 1, 'a feature-branch re-point must fail after the merge');
    assert.match(stray.out, /resolve the framework's "main"/);

    // the pre-2026-08-31 policy value: a release tag no longer belongs here -
    // releases are monthly snapshots and never gate a merge
    fs.writeFileSync(at, fs.readFileSync(at, 'utf8').replace('"branch": "my-feature"', '"branch": "1.144.0"'));
    const tag = runIn(root, 'check-pins.mjs');
    assert.equal(tag.code, 1, 'a release tag is the OLD policy and must fail');
    assert.match(tag.out, /releases are monthly snapshots/);
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});

test('check-pins: either snapshot behind the universe fails, with the cost named', () => {
  const { root } = makePinRoot();
  try {
    writeJson(path.join(root, 'ui5', 'properties.json'), { ui5Version: '1.151.0-SNAPSHOT', controls: {} });
    const props = runIn(root, 'check-pins.mjs');
    assert.equal(props.code, 1);
    assert.match(props.out, /ui5\/properties\.json is 1\.151\.0-SNAPSHOT, older than the universe/);
    assert.match(props.out, /scopeOf lets those controls through/);

    writeJson(path.join(root, 'ui5', 'properties.json'), { ui5Version: '1.152.0-SNAPSHOT', controls: {} });
    writeJson(path.join(root, 'ui5', 'descriptions.json'), { source: { version: '1.151.0-SNAPSHOT' }, demokit: {}, written: {} });
    const desc = runIn(root, 'check-pins.mjs');
    assert.equal(desc.code, 1, 'the description snapshot is held to the same line');
    assert.match(desc.out, /ui5\/descriptions\.json is 1\.151\.0-SNAPSHOT, older than the universe/);
    assert.match(desc.out, /check:summary fails HARD/);
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});

test('check-pins: the UI5 runtime packages must be one EXACT version', () => {
  const { root } = makePinRoot();
  const pkg = path.join(root, 'package.json');
  try {
    writeJson(pkg, { name: 'fixture', devDependencies: { '@openui5/sap.m': '^1.151.0', '@sapui5/sap.viz': '1.151.0' } });
    const ranged = runIn(root, 'check-pins.mjs');
    assert.equal(ranged.code, 1, 'a caret moves the render harness with no diff to read');
    assert.match(ranged.out, /carry a RANGE, not a pin/);

    writeJson(pkg, { name: 'fixture', devDependencies: { '@openui5/sap.m': '1.152.0', '@sapui5/sap.viz': '1.151.0' } });
    const split = runIn(root, 'check-pins.mjs');
    assert.equal(split.code, 1, 'a partial bump splits the render gate from scope-of');
    assert.match(split.out, /name 2 different versions/);

    // the universe ahead of the runtime is a NOTE, not a failure: the universe
    // comes from a checkout and legitimately runs ahead of npm
    writeJson(pkg, { name: 'fixture', devDependencies: { '@openui5/sap.m': '1.151.0', '@sapui5/sap.viz': '1.151.0' } });
    const ok = runIn(root, 'check-pins.mjs');
    assert.equal(ok.code, 0);
    assert.match(ok.out, /note: the sample universe is 1\.152\.0, ahead of the runtime/);
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});

test('check-pins: prose asserting a stale pin fails; past-tense prose is history and passes', () => {
  const { root, pin } = makePinRoot();
  const status = path.join(root, 'STATUS.md');
  try {
    fs.writeFileSync(status, `# fixture\n\n\`A2UI5_PIN\` is \`${pin.slice(0, 8)}\`, which carries the fix.\n`);
    assert.equal(runIn(root, 'check-pins.mjs').code, 0, 'prose naming the real pin passes');

    fs.writeFileSync(status, '# fixture\n\n`A2UI5_PIN` is still `bf92a79c` (2026-08-14), so the port is blocked.\n');
    const stale = runIn(root, 'check-pins.mjs');
    assert.equal(stale.code, 1, 'a stale pin claim must fail');
    assert.match(stale.out, /STATUS\.md: says the pin is `bf92a79c`/);
    assert.match(stale.out, /write it in the past tense so it reads as history/);

    // the same SHA in a sentence about a state that has PASSED is a true
    // record of a run and must NOT fail — that is what bump-a2ui5.yaml's
    // header carries about three runs that died in 2026-08
    fs.writeFileSync(status, '# fixture\n\nA2UI5_PIN sat at bf92a79c while abap2UI5 main moved 61 commits.\n');
    assert.equal(runIn(root, 'check-pins.mjs').code, 0, 'past tense is history, not drift');

    // a sidecar deviation is prose too — six of the seven stale claims were there
    fs.writeFileSync(status, '# fixture\n');
    writeJson(path.join(root, 'meta', 'z2ui5_cl_smpc_app_001.json'), {
      class: 'z2ui5_cl_smpc_app_001',
      deviations: [{ type: 'NOTE', what: 'not wired yet: `A2UI5_PIN` is `bf92a79c`, which predates the fix.' }],
    });
    const sidecar = runIn(root, 'check-pins.mjs');
    assert.equal(sidecar.code, 1, 'a sidecar deviation is in scope');
    assert.match(sidecar.out, /deviations\[0\]\.what: says the pin is `bf92a79c`/);
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});

/*
 * `--fix` is what bump-a2ui5.yaml calls in the same step that moves
 * A2UI5_PIN, because moving the pin alone left AGENTS.md naming the previous
 * commit and every bump pull request born red on this gate - and once, on
 * 2026-09-09, red on `main`, because the PR's own gate set sat unapproved.
 *
 * Three properties, and the last two are the whole reason the fix reuses
 * PIN_CLAIMS instead of a regex of its own: it must not be able to rewrite
 * more than the check rejects.
 */
test('check-pins --fix: rewrites a stale claim, leaves history and sidecars alone', () => {
  const { root, pin } = makePinRoot();
  const status = path.join(root, 'STATUS.md');
  try {
    // 1. a stale present-tense claim is rewritten, and the gate then passes
    fs.writeFileSync(status, '# fixture\n\n`A2UI5_PIN` is still `bf92a79c` (2026-08-14), so the port is blocked.\n');
    const fixed = runIn(root, 'check-pins.mjs', '--fix');
    assert.equal(fixed.code, 0, `--fix must leave the policy satisfied\n${fixed.out}`);
    assert.match(fixed.out, /check-pins --fix: STATUS\.md now cites/);
    const after = fs.readFileSync(status, 'utf8');
    assert.match(after, new RegExp(`\`${pin.slice(0, 8)}\``), 'the claim now names the real pin');
    assert.doesNotMatch(after, /bf92a79c/, 'and no longer the stale one');
    // the sentence AROUND it is untouched - only the SHA moved
    assert.match(after, /is still `[0-9a-f]{8}` \(2026-08-14\), so the port is blocked\./);
    // idempotent: a second pass has nothing to say
    const again = runIn(root, 'check-pins.mjs', '--fix');
    assert.equal(again.code, 0);
    assert.doesNotMatch(again.out, /check-pins --fix:/, 'nothing left to rewrite');

    // 2. a PAST-tense sentence is a record of a run, and --fix must not touch
    // it - it is not a claim about now, so PIN_CLAIMS never matches it
    fs.writeFileSync(status, '# fixture\n\nA2UI5_PIN sat at bf92a79c while abap2UI5 main moved 61 commits.\n');
    const history = runIn(root, 'check-pins.mjs', '--fix');
    assert.equal(history.code, 0);
    assert.match(fs.readFileSync(status, 'utf8'), /sat at bf92a79c/, 'history is left as written');

    // 3. a sidecar deviation is prose the gate DOES reject and --fix does NOT
    // rewrite: it is somebody's measurement of a wire at that commit, and a
    // machine restating it would claim a measurement nobody made
    fs.writeFileSync(status, '# fixture\n');
    writeJson(path.join(root, 'meta', 'z2ui5_cl_smpc_app_001.json'), {
      class: 'z2ui5_cl_smpc_app_001',
      deviations: [{ type: 'NOTE', what: 'not wired yet: `A2UI5_PIN` is `bf92a79c`, which predates the fix.' }],
    });
    const sidecar = runIn(root, 'check-pins.mjs', '--fix');
    assert.equal(sidecar.code, 1, 'the sidecar claim still fails');
    assert.match(sidecar.out, /deviations\[0\]\.what: says the pin is `bf92a79c`/);
    assert.match(fs.readFileSync(path.join(root, 'meta', 'z2ui5_cl_smpc_app_001.json'), 'utf8'), /bf92a79c/,
      'and the sidecar is left for a person to decide');
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});

/* ----------------------------- generate-status / -catalogue / -keywords /
                                                          pattern-lint       */

test('generate-status: the state block counts every escape hatch, not two of them', () => {
  const { root, sidecar } = makeMetaRoot(['generate-status.mjs']);
  try {
    fs.writeFileSync(path.join(root, 'STATUS.md'),
      '# fixture\n\n<!-- state:start -->\nstale\n<!-- state:end -->\n\ntail\n');

    const meta = JSON.parse(fs.readFileSync(sidecar, 'utf8'));
    meta.render_smoke = { skip: true, reason: 'the fixture cannot render' };
    meta.property_gate = { skip: true, types: ['unknown-property'], reason: 'the fixture member is newer than the snapshot' };
    writeJson(sidecar, meta);

    const r = runIn(root, 'generate-status.mjs');
    assert.equal(r.code, 0, `${r.out}${r.errout}`);
    const out = fs.readFileSync(path.join(root, 'STATUS.md'), 'utf8');

    // the narrowest hatch is the one that most needs to be visible, and it was
    // the one missing: property_gate names the finding TYPES it suppresses
    assert.match(out, /\| Declared gate skips \| 0 structural-diff · 1 render-smoke · 0 data-fidelity · 1 property-gate \(each re-verified per run/);
    assert.match(out, /\| Ports \| \*\*1\*\* sidecars/);
    assert.match(out, /\| Evidence \| \*\*0\*\* run live — 0 per port, 0 as part of a collective run · \*\*0\*\* read against the original · 1 with none/);
    assert.ok(out.startsWith('# fixture\n'), 'only the marked block is rewritten');
    assert.ok(out.trimEnd().endsWith('tail'), 'the hand-maintained backlog below survives');
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});

test('generate-catalogue: --check is a real gate, and the entry carries the joined facts', () => {
  const { root, cls } = makeMetaRoot(['generate-catalogue.mjs']);
  try {
    const write = runIn(root, 'generate-catalogue.mjs');
    assert.equal(write.code, 0, `${write.out}${write.errout}`);

    const cat = JSON.parse(fs.readFileSync(path.join(root, 'catalogue.json'), 'utf8'));
    const entry = cat.ports.find((a) => a.class === cls);
    assert.ok(entry, 'the port must be in the catalogue');
    assert.equal(entry.sample, 'sap.m.sample.FixtureGood');
    assert.equal(entry.entity, 'sap.m.Page');
    assert.equal(entry.status, 'generated');
    assert.equal(entry.category, 'src/01', 'the category is derived from the path, not stored');
    assert.equal(entry.library, 'sap.m');
    assert.equal(entry.file, 'src/01/01/z2ui5_cl_smpc_app_001.clas.abap');
    assert.equal(entry.summary, 'A fixture port.', 'the summary is read off the class');

    assert.equal(runIn(root, 'generate-catalogue.mjs', '--check').code, 0, 'freshly written is current');

    // the drift the gate exists for: a sidecar changes and nobody regenerates
    const meta = JSON.parse(fs.readFileSync(path.join(root, 'meta', `${cls}.json`), 'utf8'));
    meta.evidence = { read: { date: '2026-08-01', code: 'abcdefabcdef' } };
    writeJson(path.join(root, 'meta', `${cls}.json`), meta);
    const stale = runIn(root, 'generate-catalogue.mjs', '--check');
    assert.equal(stale.code, 1, 'a stale catalogue must fail');
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});

/*
 * generate-keywords is the script with the documented 7051-occurrence blind
 * spot: its control matcher accepted only the POSITIONAL `)->tag( \`Label\` )`
 * and never the NAMED `)->tag( n = \`Label\` ns = \`z2ui5\` )` — the only shape
 * that can carry a namespace, so a companion control could not reach a keyword
 * line at all. 469 of 622 ports wrote the named form somewhere. A golden-file
 * test would have caught it the day the named form arrived, so here it is.
 */
test('generate-keywords: both builder call shapes reach the line', () => {
  const { root, cls } = makeMetaRoot(['generate-keywords.mjs']);
  const at = path.join(root, 'src', '01', '01', `${cls}.clas.abap`);
  try {
    // the port builds a POSITIONAL Text and a NAMED, namespaced companion
    fs.writeFileSync(at, fs.readFileSync(at, 'utf8')
      .replace('    )->tag( `Text`', '    )->tag( n = `MultiInputExt` ns = `z2ui5`\n            )->tag( `Text`'));

    const r = runIn(root, 'generate-keywords.mjs');
    assert.equal(r.code, 0, `${r.out}${r.errout}`);
    const line = fs.readFileSync(at, 'utf8').split('\n')[0];
    assert.match(line, /^" @keywords /);
    assert.match(line, /\btext\b/, 'the POSITIONAL )->tag( `Text` ) must reach the line');
    assert.match(line, /\bmultiinputext\b/,
      'the NAMED )->tag( n = `…` ns = `…` ) must reach the line too — this is the shape the matcher '
      + 'could not see until 2026-08-23, which hid 7051 control occurrences across 469 ports');
    assert.match(line, /\bsap\.m\b/, "the sidecar's entity library is a term");
    assert.ok(!/\bpage\b/.test(line), '`page` is in NOISE — a term every port carries separates none of them');

    assert.equal(runIn(root, 'generate-keywords.mjs', '--check').code, 0, 'the check passes on what it wrote');

    fs.writeFileSync(at, fs.readFileSync(at, 'utf8').replace(/^" @keywords .*$/m, '" @keywords whatever'));
    const edited = runIn(root, 'generate-keywords.mjs', '--check');
    assert.equal(edited.code, 1, 'a hand-edited line must fail — the terms come from the sources');
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});

test('pattern-lint: an ABAP Doc header on a port is an error, and the clean fixture passes', () => {
  const { root } = makeMetaRoot(['pattern-lint.mjs']);
  const at = path.join(root, 'src', '01', '01', 'z2ui5_cl_smpc_app_001.clas.abap');
  try {
    const clean = runIn(root, 'pattern-lint.mjs');
    assert.equal(clean.code, 0, `the fixture port must be clean\n${clean.out}`);
    assert.match(clean.out, /pattern-lint: 0 error\(s\)/);

    // AGENTS §5: a port carries NO ABAP Doc header — everything that
    // identifies it lives in meta/<class>.json
    fs.writeFileSync(at, `"! <p>A port with a header</p>\n${fs.readFileSync(at, 'utf8')}`);
    const header = runIn(root, 'pattern-lint.mjs');
    assert.equal(header.code, 1, 'a "! header on a port must fail');
    assert.match(header.out, /header-in-port|abapdoc/);

    // ABAP Doc usually sits INDENTED, above a declaration inside the class;
    // both rules matched column 0 only until 2026-10-08
    const plain = fs.readFileSync(at, 'utf8').replace(/^"! .*\n/, '');
    fs.writeFileSync(at, plain.replace(/^(\s*)PROTECTED SECTION\./m, '$1"! documents the <Page> section\n$1PROTECTED SECTION.'));
    const indented = runIn(root, 'pattern-lint.mjs');
    assert.equal(indented.code, 1, 'an indented "! line on a port must fail too');
    assert.match(indented.out, /header-in-port/);
    assert.match(indented.out, /abapdoc-html-tag/);
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});

/*
 * check-archive reads three stylesheet declarations, and the manifest's
 * `sample.files` is only one of them. An early `continue` for a manifest
 * without that list skipped the other two as well, so a sample declaring its
 * CSS only through `resources.css` was never checked at all.
 */
test('check-archive: a missing stylesheet fails even when the manifest has no sample.files', () => {
  const { root } = makeMetaRoot(['check-archive.mjs']);
  const dir = path.join(root, 'ui5', 'sap.m', 'FixtureGood');
  try {
    writeJson(path.join(dir, 'manifest.json'), { 'sap.ui5': { resources: { css: [{ uri: 'style.css' }] } } });
    const missing = runIn(root, 'check-archive.mjs');
    assert.equal(missing.code, 1, `the unarchived style.css must fail\n${missing.out}`);
    assert.match(missing.errout, /declares the stylesheet style\.css, which is not archived/);

    fs.writeFileSync(path.join(dir, 'style.css'), '.x { color: red; }\n');
    const present = runIn(root, 'check-archive.mjs');
    assert.equal(present.code, 0, `the archived stylesheet passes\n${present.out}${present.errout}`);
    assert.match(present.out, /1 manifest-listed file\(s\), 0 error\(s\)/);
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});

/*
 * standalone-class (AGENTS §3): a sample is ONE snippet, so a port may not
 * name another class of this repository - the rule that a shared mock-data
 * provider was reverted for on 2026-09-12. The framework's own classes are
 * the runtime and stay allowed, and the generated overview app is the one
 * exemption (naming every port is its content).
 */
test('pattern-lint: a port naming another smpc class fails, the framework and the overview app do not', () => {
  const { root } = makeMetaRoot(['pattern-lint.mjs']);
  const at = path.join(root, 'src', '01', '01', 'z2ui5_cl_smpc_app_001.clas.abap');
  const base = fs.readFileSync(at, 'utf8');
  const lint = (source) => { fs.writeFileSync(at, source); return runIn(root, 'pattern-lint.mjs'); };
  const inMain = (code) => base.replace('    me->client = client.', `    me->client = client.\n${code}`);
  try {
    let r = lint(inMain('    t_products = z2ui5_cl_smpc_mock=>products( ).'));
    assert.equal(r.code, 1, 'a call into another class of this repository must fail');
    assert.match(r.out, /ERROR .*\[standalone-class\] names z2ui5_cl_smpc_mock/);

    // any mention counts, not only a call - a TYPE reference factors the
    // sample apart exactly the same way
    r = lint(inMain('    DATA row TYPE z2ui5_cl_smpc_app_002=>ty_s_product.'));
    assert.equal(r.code, 1, 'a type reference into another port must fail too');
    assert.match(r.out, /\[standalone-class\] names z2ui5_cl_smpc_app_002/);

    // the framework is the runtime, not "another class"
    r = lint(inMain('    DATA(view) = z2ui5_cl_ui5_view_builder=>factory( ).'));
    assert.equal(r.code, 0, `a framework class is installed before any sample\n${r.out}`);

    // the class may name ITSELF (a CLASS-METHODS call, its own CREATE OBJECT)
    r = lint(inMain('    DATA(copy) = NEW z2ui5_cl_smpc_app_001( ).'));
    assert.equal(r.code, 0, `naming itself is not a dependency\n${r.out}`);

    // the overview app is the launcher: the port names ARE its content
    fs.writeFileSync(at, base);
    const overview = path.join(root, 'src', 'z2ui5_cl_smpc_app_000.clas.abap');
    fs.writeFileSync(overview, base
      .replace(/z2ui5_cl_smpc_app_001/g, 'z2ui5_cl_smpc_app_000')
      .replace('    me->client = client.', '    me->client = client.\n    DATA(app) = `z2ui5_cl_smpc_app_042`.'));
    r = runIn(root, 'pattern-lint.mjs');
    assert.equal(r.code, 0, `the overview app is exempt\n${r.out}`);
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});

/*
 * The five rules of 2026-09-12. Each one is exercised on the clean fixture
 * port by injecting exactly the shape it exists for, and its counter-shape
 * where the rule has one (the two-line TYPES, a boolean's `is_` name) - so
 * the test holds the rule's BOUNDARY, not just that it fires.
 */
test('pattern-lint: statement budget, chain repetition, TYPES layout, Hungarian names, line headroom', () => {
  const { root } = makeMetaRoot(['pattern-lint.mjs']);
  const at = path.join(root, 'src', '01', '01', 'z2ui5_cl_smpc_app_001.clas.abap');
  const base = fs.readFileSync(at, 'utf8');
  const lint = (source) => { fs.writeFileSync(at, source); return runIn(root, 'pattern-lint.mjs'); };
  const inMain = (code) => base.replace('    me->client = client.', `    me->client = client.\n${code}`);
  try {
    // types-layout: the one-line form fails, the two-line form passes
    let r = lint(base.replace('  PROTECTED SECTION.\n',
      '  PROTECTED SECTION.\n    TYPES: BEGIN OF ty_s_row,\n             text TYPE string,\n           END OF ty_s_row.\n'));
    assert.equal(r.code, 1, '`TYPES: BEGIN OF` on one line must fail');
    assert.match(r.out, /ERROR .*\[types-layout\]/);
    r = lint(base.replace('  PROTECTED SECTION.\n',
      '  PROTECTED SECTION.\n    TYPES:\n      BEGIN OF ty_s_row,\n        text TYPE string,\n      END OF ty_s_row.\n'));
    assert.equal(r.code, 0, `the two-line form is the layout\n${r.out}`);

    // hungarian-prefix: a local lv_ fails, a parameter is_ fails, a boolean named is_… does not
    r = lint(inMain('    DATA(lv_count) = 1.'));
    assert.equal(r.code, 1);
    assert.match(r.out, /\[hungarian-prefix\] lv_count/);
    r = lint(base.replace('    METHODS view_display.',
      '    METHODS view_display.\n    METHODS helper\n      IMPORTING\n        is_row TYPE string.'));
    assert.match(r.out, /\[hungarian-prefix\] is_row/, 'is_ on a PARAMETER is the classic prefix');
    r = lint(inMain('    DATA(is_selected) = abap_true.'));
    assert.equal(r.code, 0, `is_selected is a boolean\'s English name, not a prefix\n${r.out}`);

    // line-headroom: a CODE line within 15 of 255 warns and does not fail; a
    // full-line comment does not - the generated `" @summary` / `" @origin`
    // headers are clipped at 255 by their own generators (AGENTS §8)
    r = lint(inMain(`    DATA(long) = \`${'x'.repeat(227)}\`.`));
    assert.equal(r.code, 0, 'headroom is a warning');
    assert.match(r.out, /WARN .*\[line-headroom\] 247 characters/);
    r = lint(`" @summary ${'x'.repeat(244)}\n${base}`);
    assert.doesNotMatch(r.out, /line-headroom/, 'a header comment line is outside the rule');

    // unrolled-chain-repetition: the same 5-line BLOCK (values masked, names
    // kept) 41 times in one method fails, 40 do not - and 41 identical single
    // lines do not, because a form view with 189 Labels is not an unrolled loop
    const block = (i) => [
      '                )->tag( `Button`',
      '                    )->a( n = `id` v = `btn' + i + '`',
      '                    )->a( n = `text` v = `Button ' + i + '`',
      '                    )->a( n = `press` v = `x`',
      '                    )->a( n = `type` v = `Default`',
    ].join('\n');
    const blocks = (n) => Array.from({ length: n }, (_, i) => block(i)).join('\n');
    r = lint(base.replace('                )->a( n = `text` v = `hello` ).', `${blocks(41)}\n                )->a( n = \`t\` v = \`h\` ).`));
    assert.equal(r.code, 1, 'an unrolled block over the budget fails');
    assert.match(r.out, /ERROR .*\[unrolled-chain-repetition\] view_display: a 5-line block repeats 41 x/);
    r = lint(base.replace('                )->a( n = `text` v = `hello` ).', `${blocks(40)}\n                )->a( n = \`t\` v = \`h\` ).`));
    assert.ok(!/unrolled-chain-repetition/.test(r.out), '40 is the budget, not over it');
    // a long run of varied lines (a form view: many controls, no period) stays under the budget
    const names = ['text', 'tooltip', 'width', 'class', 'visible', 'enabled', 'design'];
    const varied = (n) => Array.from({ length: n }, (_, i) => '                )->a( n = `' + names[i % names.length] + '` v = `v`').join('\n');
    r = lint(base.replace('                )->a( n = `text` v = `hello` ).', `${varied(120)}\n                )->a( n = \`t\` v = \`h\` ).`));
    assert.ok(!/unrolled-chain-repetition/.test(r.out), 'varied lines are content, not an unrolled loop');

    // statement-too-long: one statement over the budget fails, and the finding names the method
    r = lint(inMain(`    DATA(blob) = \`${'x'.repeat(76000)}\`.`));
    assert.equal(r.code, 1, 'a statement over STATEMENT_BUDGET must fail');
    assert.match(r.out, /ERROR .*\[statement-too-long\] z2ui5_if_app~main: 7601\d characters, 1 lines/);
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});


/*
 * xmlns-prefix (AGENTS §8): the canonical prefix table holds in both
 * directions, and scripts/lib/ns-prefixes.mjs - the rule's copy of it - is
 * held to the table in AGENTS.md, so the two can only change together.
 */
test('pattern-lint: xmlns-prefix holds the canonical prefix table both ways, and the map matches docs/conventions.md', async () => {
  const { root } = makeMetaRoot(['pattern-lint.mjs']);
  const at = path.join(root, 'src', '01', '01', 'z2ui5_cl_smpc_app_001.clas.abap');
  const base = fs.readFileSync(at, 'utf8');
  const lint = (source) => { fs.writeFileSync(at, source); return runIn(root, 'pattern-lint.mjs'); };
  const declare = (prefix, ns) => base.replace(')->a( n = `xmlns`     v = `sap.m`',
    `)->a( n = \`xmlns\`     v = \`sap.m\`\n        )->a( n = \`xmlns:${prefix}\` v = \`${ns}\``);
  try {
    // a listed namespace under another prefix
    let r = lint(declare('layout', 'sap.ui.layout'));
    assert.equal(r.code, 1, 'sap.ui.layout as `layout` must fail');
    assert.match(r.out, /ERROR .*\[xmlns-prefix\] sap\.ui\.layout is declared as `layout`, the canonical prefix is `l`/);
    // a listed prefix bound to another namespace
    r = lint(declare('f', 'sap.ui.layout.form'));
    assert.match(r.out, /\[xmlns-prefix\] sap\.ui\.layout\.form is declared as `f`, the canonical prefix is `form`/);
    r = lint(declare('table', 'sap.m.semantic'));
    assert.match(r.out, /\[xmlns-prefix\] `table` is the canonical prefix of sap\.ui\.table, not of sap\.m\.semantic/);
    // the canonical spelling, and an unlisted namespace under a free prefix, pass
    // (the realigned block keeps chain-value-column out of it)
    r = lint(declare('l', 'sap.ui.layout').replace('`xmlns:l` v', '`xmlns:l`   v'));
    assert.ok(!/xmlns-prefix/.test(r.out), `the canonical prefix passes\n${r.out}`);
    r = lint(declare('semantic', 'sap.m.semantic'));
    assert.ok(!/xmlns-prefix/.test(r.out), `an unlisted namespace is free\n${r.out}`);
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }

  // the rule's map IS the §8 table, row for row - the table is in
  // docs/conventions.md, the long form of AGENTS §8, since 2027-01-01
  const { CANONICAL_PREFIX } = await import('../lib/ns-prefixes.mjs');
  const agents = fs.readFileSync(path.join(REPO, 'docs', 'conventions.md'), 'utf8');
  const start = agents.indexOf('One canonical prefix per XML namespace');
  const table = agents.slice(start, agents.indexOf('Majority spelling won each row', start));
  const rows = {};
  for (const m of table.matchAll(/\| `([\w.]+)`(?: \(when not the default\))? \| `(\w+)` \|/g)) rows[m[1]] = m[2];
  assert.deepEqual(rows, { ...CANONICAL_PREFIX }, 'scripts/lib/ns-prefixes.mjs and the table in docs/conventions.md (AGENTS §8) must list the same rows');
});

/*
 * chain-value-column (view-chain-layout rule 5): the column of a control's
 * attribute block, one blank after its longest name. A comment, a blank
 * line and a wrapped value's continuation stay inside the block; another
 * chain call ends it.
 */
test('pattern-lint: chain-value-column holds a control\'s v = column, and only within one block', () => {
  const { root } = makeMetaRoot(['pattern-lint.mjs']);
  const at = path.join(root, 'src', '01', '01', 'z2ui5_cl_smpc_app_001.clas.abap');
  const base = fs.readFileSync(at, 'utf8');
  const lint = (source) => { fs.writeFileSync(at, source); return runIn(root, 'pattern-lint.mjs'); };
  const textBlock = (lines) => base.replace('                )->a( n = `text` v = `hello` ).', `${lines.join('\n')}\n            )->tag( \`Text\` ).`);
  try {
    // an unequal column fails
    let r = lint(base.replace(')->a( n = `xmlns`     v = `sap.m`', ')->a( n = `xmlns` v = `sap.m`'));
    assert.equal(r.code, 1, 'a ragged v = column must fail');
    assert.match(r.out, /ERROR .*\[chain-value-column\] value at col 27, the block's column is 31/);
    // an equal but over-padded column fails too: the column is the minimal one
    r = lint(base.replace(')->a( n = `xmlns:mvc` v', ')->a( n = `xmlns:mvc`  v').replace(')->a( n = `xmlns`     v', ')->a( n = `xmlns`      v'));
    assert.equal(r.code, 1, 'an over-padded block must fail');
    assert.match(r.out, /\[chain-value-column\]/);
    // b = and t = take part in the column like v =
    r = lint(textBlock(['                )->a( n = `text`     v = `hello`', '                )->a( n = `wrapping` b = abap_true',
      '                )->a( n = `tooltip` t = title']));
    assert.match(r.out, /\[chain-value-column\] value at col 37/);
    // a comment, a blank line and a continuation stay in the block - aligned, it passes
    r = lint(textBlock(['                )->a( n = `text`     v = `hello` &&', '                                         `world`',
      '                " a comment', '', '                )->a( n = `wrapping` b = abap_true']));
    assert.equal(r.code, 0, `an aligned block with a comment, a blank line and a continuation passes\n${r.out}`);
    // a value that starts on the next line takes no part in the column
    r = lint(textBlock(['                )->a( n = `maxLines`', '                         v = `2`', '                )->a( n = `text` v = `hello`']));
    assert.equal(r.code, 0, `an a( ) with its value on the next line has no column\n${r.out}`);
    // another control's block is another block: its own column
    r = lint(base.replace('                )->a( n = `text` v = `hello` ).',
      '                )->a( n = `text` v = `hello`\n            )->tag( `Text`\n                )->a( n = `wrapping` v = `false` ).'));
    assert.equal(r.code, 0, `two controls, two blocks\n${r.out}`);
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});

/*
 * chain-value-column --fix: realigns the block, moves a wrapped value's
 * continuation with it (both directions), leaves a value-on-the-next-line
 * a( ) alone, is idempotent, and the rule passes on what it wrote.
 */
test('pattern-lint --fix: chain-value-column realigns a block and its continuations, idempotently', () => {
  const { root } = makeMetaRoot(['pattern-lint.mjs']);
  const at = path.join(root, 'src', '01', '01', 'z2ui5_cl_smpc_app_001.clas.abap');
  const base = fs.readFileSync(at, 'utf8');
  const body = (lines) => base.replace('                )->a( n = `text` v = `hello` ).', `${lines.join('\n')}\n            )->tag( \`Text\` ).`);
  const fix = () => runIn(root, 'pattern-lint.mjs', '--fix', '--rule', 'chain-value-column');
  try {
    const want = body([
      '                )->a( n = `text`     v = `hello` &&',
      '                                         `world`',
      '                " a comment',
      '',
      '                )->a( n = `wrapping` b = abap_true',
      '                )->a( n = `maxLines`',
      '                         v = `2`',
      '                )->a( n = `id`       v = client->_event( val   = `X`',
      '                                                         t_arg = VALUE #( ( `a` )',
      '                                                                          ( `b` ) ) )']);
    // ragged: one value too far left (continuation with it), one too far right
    const ragged = want
      .replace(')->a( n = `text`     v = `hello` &&', ')->a( n = `text` v = `hello` &&')
      .replace('                                         `world`', '                                     `world`')
      .replace(')->a( n = `id`       v = client', ')->a( n = `id`          v = client')
      .replace('                                                         t_arg', '                                                            t_arg')
      .replace('                                                                          ( `b` )', '                                                                             ( `b` )');
    fs.writeFileSync(at, ragged);
    let r = runIn(root, 'pattern-lint.mjs', '--rule', 'chain-value-column');
    assert.equal(r.code, 1, 'the ragged block fails first');
    assert.match(r.out, /\[chain-value-column\] value at col 34, the block's column is 38/);
    r = fix();
    assert.equal(r.code, 0, `the fixed file passes\n${r.out}`);
    assert.match(r.out, /--fix: 1 file\(s\) rewritten/);
    assert.equal(fs.readFileSync(at, 'utf8'), want, 'fix restores the aligned block, continuations moved with their value');
    r = fix();
    assert.match(r.out, /--fix: 0 file\(s\) rewritten/, 'a second run changes nothing');
    r = runIn(root, 'pattern-lint.mjs');
    assert.ok(!/chain-value-column/.test(r.out), `the full lint finds no column left\n${r.out}`);
    // --rule narrows reporting too: an unknown rule is refused, not ignored
    assert.equal(runIn(root, 'pattern-lint.mjs', '--rule', 'no-such-rule').code, 2);
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});

/*
 * t-arg-hang (view-chain-layout rule 7): every row and comment line of a
 * wrapped t_arg list starts in the column of its first element. The fix moves
 * a row's own continuation (a row wrapped with &&) with it, leaves a list that
 * closes on its line and a `VALUE #(` inside a string alone, and is idempotent.
 */
test('pattern-lint --fix: t-arg-hang hangs a wrapped t_arg list under its first element, idempotently', () => {
  const { root } = makeMetaRoot(['pattern-lint.mjs']);
  const at = path.join(root, 'src', '01', '01', 'z2ui5_cl_smpc_app_001.clas.abap');
  const base = fs.readFileSync(at, 'utf8');
  const body = (lines) => base.replace('                )->a( n = `text` v = `hello` ).', `${lines.join('\n')} ).`);
  const fix = () => runIn(root, 'pattern-lint.mjs', '--fix', '--rule', 't-arg-hang');
  try {
    const want = body([
      '                )->a( n = `text` v = `t_arg = VALUE #( ( no list ) )`',
      '                )->a( n = `id`   v = client->_event( val   = `X`',
      '                                                     t_arg = VALUE #( ( `a` )',
      '                                                                      " a comment between rows',
      '                                                                      ( `b` &&',
      '                                                                        `c` )',
      '                                                                      ( `d` ) ) )',
      '                )->a( n = `id2`  v = client->_event( val = `Y` t_arg = VALUE #(',
      '                                    ( `e` )',
      '                                    ( `f` ) ) )',
      '                )->a( n = `id3`  v = client->_event( val = `Z` t_arg = VALUE #( ( `g` ) ( `h` ) ) )']);
    // the drift the rule exists for: under the # of VALUE #(, three columns
    // left, the wrapped row's continuation with it - and one row too far right
    const drifted = want
      .replace('                                                                      " a comment', '                                                                   " a comment')
      .replace('                                                                      ( `b` &&', '                                                                   ( `b` &&')
      .replace('                                                                        `c` )', '                                                                     `c` )')
      .replace('                                    ( `f` )', '                                        ( `f` )');
    fs.writeFileSync(at, drifted);
    let r = runIn(root, 'pattern-lint.mjs', '--rule', 't-arg-hang');
    assert.equal(r.code, 1, 'the drifted lists fail first');
    assert.equal((r.out.match(/\[t-arg-hang\]/g) || []).length, 3, `the comment, the wrapped row and the right-hand row - not the row's own continuation\n${r.out}`);
    assert.match(r.out, /\[t-arg-hang\] starts at col 68, the first element's \( is at col 71/);
    r = fix();
    assert.equal(r.code, 0, `the fixed file passes\n${r.out}`);
    assert.match(r.out, /--fix: 1 file\(s\) rewritten/);
    assert.equal(fs.readFileSync(at, 'utf8'), want, 'fix hangs every entry under the first element, the continuation moved with its row');
    assert.match(fix().out, /--fix: 0 file\(s\) rewritten/, 'a second run changes nothing');
    // both fixing rules in one pass, the way fmt:chains calls them
    r = runIn(root, 'pattern-lint.mjs', '--fix', '--rule', 'chain-value-column,t-arg-hang');
    assert.equal(r.code, 0, r.out);
    assert.equal(runIn(root, 'pattern-lint.mjs', '--rule', 'chain-value-column,no-such-rule').code, 2, 'an unknown id in a list is refused');
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});

/*
 * The same rule over the REAL corpus: every class with a wrapped t_arg list is
 * copied into a scratch tree and every list drifted three columns left (the
 * `#` of VALUE #(, rows, comments and a row's continuation alike). --fix must
 * give back the committed files byte for byte, and a second run must change
 * nothing - so the fixer is the exact inverse of the drift on every shape the
 * corpus actually writes, not only on the fixture's.
 */
test('pattern-lint --fix: t-arg-hang round-trips every wrapped t_arg list of the corpus byte-identically', () => {
  const { root } = makeMetaRoot(['pattern-lint.mjs']);
  const OPEN = /\bt_arg\s*=\s*VALUE\s+#\(\s*(\(|$)/;
  const files = [];
  (function walk(dir) {
    for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
      const p = path.join(dir, e.name);
      if (e.isDirectory()) walk(p);
      else if (e.name.endsWith('.clas.abap')) files.push(p);
    }
  })(path.join(REPO, 'src'));
  try {
    fs.rmSync(path.join(root, 'src'), { recursive: true, force: true });
    let lists = 0;
    const originals = new Map();
    for (const f of files) {
      const text = fs.readFileSync(f, 'utf8');
      const L = text.split('\n');
      let touched = false;
      for (let i = 0; i < L.length; i++) {
        const m = OPEN.exec(L[i]);
        if (!m || /^\s*"/.test(L[i])) continue;
        // depth at the start of each line, counted from VALUE #( - string and
        // comment aware - up to the line that closes the list
        let depth = 1;
        let firstLine = m[1] ? i : null;
        let li = i;
        let ci = m.index + m[0].length - (m[1] ? 1 : 0);
        const startDepth = new Map();
        walk: for (; li < L.length; li++, ci = 0) {
          if (li > i) startDepth.set(li, depth);
          let q = null;
          for (; ci < L[li].length; ci++) {
            const ch = L[li][ci];
            if (q) { if (ch === q) q = null; continue; }
            if (ch === '`' || ch === "'" || ch === '|') { q = ch; continue; }
            if (ch === '"') break;
            if (ch === '(') { if (depth === 1 && firstLine === null) firstLine = li; depth++; }
            if (ch === ')' && --depth === 0) break walk;
          }
        }
        if (li === i || firstLine === null) continue;
        // drift every entry after the first element's line - a row or a
        // comment starting between rows - and the lines inside its row
        let entry = false;
        let moved = 0;
        for (let k = firstLine + 1; k <= li; k++) {
          const d = startDepth.get(k);
          if (d === 1) entry = /^\s*[("]/.test(L[k]);
          if (entry && L[k].trim()) { L[k] = L[k].slice(3); moved++; }
        }
        if (moved) { lists++; touched = true; }
        i = li;
      }
      if (!touched) continue;
      const rel = path.relative(REPO, f);
      originals.set(rel, text);
      fs.mkdirSync(path.dirname(path.join(root, rel)), { recursive: true });
      fs.writeFileSync(path.join(root, rel), L.join('\n'));
    }
    assert.ok(lists >= 200, `the corpus still carries its wrapped t_arg lists (found ${lists})`);
    let r = runIn(root, 'pattern-lint.mjs', '--rule', 't-arg-hang');
    assert.equal(r.code, 1, 'the drifted corpus fails first');
    r = runIn(root, 'pattern-lint.mjs', '--fix', '--rule', 't-arg-hang');
    assert.equal(r.code, 0, `the fixed corpus passes\n${r.out.slice(-2000)}`);
    assert.match(r.out, new RegExp(`--fix: ${originals.size} file\\(s\\) rewritten`));
    for (const [rel, text] of originals) {
      assert.equal(fs.readFileSync(path.join(root, rel), 'utf8'), text, `${rel} is not byte-identical after drift + fix`);
    }
    assert.match(runIn(root, 'pattern-lint.mjs', '--fix', '--rule', 't-arg-hang').out, /--fix: 0 file\(s\) rewritten/, 'a second run changes nothing');
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});

/*
 * The hold-out row: three facts, all derived. The fixture's holdout.json is
 * empty, so the row says 0 reserved; reserving the fixture's own sample makes
 * it SPENT (a sidecar names it), and a probe heading in docs/history.md is
 * where the result is said to be recorded.
 */
test('generate-status: the hold-out row counts reserved, spent and recorded probes', () => {
  const { root } = makeMetaRoot(['generate-status.mjs']);
  try {
    fs.writeFileSync(path.join(root, 'STATUS.md'), '# fixture\n\n<!-- state:start -->\n<!-- state:end -->\n');
    let r = runIn(root, 'generate-status.mjs');
    assert.equal(r.code, 0, `${r.out}${r.errout}`);
    let out = fs.readFileSync(path.join(root, 'STATUS.md'), 'utf8');
    assert.match(out, /\| Hold-out set \(generator KPI\) \| \*\*0\*\* samples in `ui5\/holdout.json` · \*\*0\*\* ported · no scored probe in docs\/probes\/ yet .* · no probe section in docs\/history.md \|/);

    writeJson(path.join(root, 'ui5', 'holdout.json'), { samples: ['sap.m.sample.FixtureGood', 'sap.m.sample.NeverPorted'] });
    fs.mkdirSync(path.join(root, 'docs'), { recursive: true });
    fs.writeFileSync(path.join(root, 'docs', 'history.md'),
      '# journal\n\n## Hold-out probe #1 (2026-01-01) — fixture baseline\n\ntext\n\n## Batch b01 — not a probe\n');
    r = runIn(root, 'generate-status.mjs');
    assert.equal(r.code, 0, `${r.out}${r.errout}`);
    out = fs.readFileSync(path.join(root, 'STATUS.md'), 'utf8');
    assert.match(out, /\*\*2\*\* samples in `ui5\/holdout.json`/);
    assert.match(out, /\*\*1\*\* ported \(001\)/, 'a ported hold-out is counted');
    assert.match(out, /1 earlier probe section\(s\) in \[docs\/history.md\]\(docs\/history.md\): "Hold-out probe #1 \(2026-01-01\) — fixture baseline"/);
    assert.match(out, /\*\*1 without `holdout: true`\*\* \(z2ui5_cl_smpc_app_001\)/, 'a spent hold-out whose sidecar does not say so is named');

    // a scored probe is a file, and the row prints its number
    writeJson(path.join(root, 'docs', 'probes', '2027-01-02.json'), {
      date: '2027-01-02', commit: '0123456789abcdef', model: 'fixture-model',
      totals: { samples: 2, generated: 2, first_try_green: 1 },
    });
    r = runIn(root, 'generate-status.mjs');
    assert.equal(r.code, 0, `${r.out}${r.errout}`);
    out = fs.readFileSync(path.join(root, 'STATUS.md'), 'utf8');
    assert.match(out, /1 scored probe\(s\) in \[docs\/probes\/\]\(docs\/probes\) — latest \[2027-01-02\]\(docs\/probes\/2027-01-02\.json\): \*\*1 of 2\*\* generated ports green on the first try, fixture-model, commit `01234567`/);

    // regenerating is a no-op: the block is a function of meta/, holdout.json, docs/probes/ and the journal
    const before = out;
    // the exit code first: a run that crashes before writing leaves the file
    // as it was, and the equality below would pass on it
    r = runIn(root, 'generate-status.mjs');
    assert.equal(r.code, 0, `${r.out}${r.errout}`);
    assert.equal(fs.readFileSync(path.join(root, 'STATUS.md'), 'utf8'), before, 'idempotent');
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});

/* ----------------------------------------------------------- lib/clip.mjs */

test('clipAtWord: cuts at a whole word, marks the cut, leaves a fitting text alone', async () => {
  const { clipAtWord } = await import('../lib/clip.mjs');
  assert.equal(clipAtWord('sap.m.Input - This example shows different input value states', 60),
    'sap.m.Input - This example shows different input value...');
  assert.equal(clipAtWord('short', 60), 'short', 'a text that fits is untouched');
  assert.equal(clipAtWord('x'.repeat(60), 60), 'x'.repeat(60), 'exactly the limit fits');
  assert.equal(clipAtWord('x'.repeat(61), 60), `${'x'.repeat(57)}...`, 'no space: a hard cut, still marked');
  assert.equal(clipAtWord('a word, and then more', 12), 'a word...', 'trailing punctuation before the marker goes');
  for (const n of [10, 40, 60, 255]) {
    assert.ok(clipAtWord('the quick brown fox jumps over the lazy dog '.repeat(10), n).length <= n, `never longer than ${n}`);
  }
});

/* ------------------------------------------------------- e2e-changed.mjs */

/*
 * Which ports a pull request boots. Same shape as abap-scope.mjs and the same
 * safety property: a change the map cannot attribute to a subset answers
 * `all`, never "nothing" — a subset that quietly misses the change it should
 * have caught is worse than no PR job.
 */
test('e2e-changed: a port, its sidecar and its interaction module all name the port', async () => {
  const { portsToRun } = await import('../e2e-changed.mjs');

  assert.deepEqual(
    portsToRun(['src/01/01/z2ui5_cl_smpc_app_462.clas.abap']).classes,
    ['z2ui5_cl_smpc_app_462'],
  );
  assert.deepEqual(portsToRun(['meta/z2ui5_cl_smpc_app_101.json']).classes, ['z2ui5_cl_smpc_app_101']);
  assert.deepEqual(
    portsToRun(['meta/interactions/z2ui5_cl_smpc_app_350.mjs']).classes,
    ['z2ui5_cl_smpc_app_350'],
  );

  // deduplicated and sorted, so the --only list is stable
  assert.deepEqual(
    portsToRun([
      'meta/interactions/z2ui5_cl_smpc_app_350.mjs',
      'src/02/02/z2ui5_cl_smpc_app_350.clas.abap',
      'meta/z2ui5_cl_smpc_app_101.json',
    ]).classes,
    ['z2ui5_cl_smpc_app_101', 'z2ui5_cl_smpc_app_350'],
  );

  // the overview app is a port for this purpose — it sits directly under src/
  assert.deepEqual(portsToRun(['src/z2ui5_cl_smpc_app_000.clas.abap']).classes, ['z2ui5_cl_smpc_app_000']);
});

test('e2e-changed: prose and generated artefacts boot nothing', async () => {
  const { portsToRun } = await import('../e2e-changed.mjs');

  const inert = ['README.md', 'AGENTS.md', 'api.md', 'catalogue.json', 'SAMPLES.md',
    'ui5/sap.m/FixtureGood/V.view.xml', 'docs/history.md', 'scripts/generate-coverage.mjs',
    'scripts/lib/overview.md', 'scripts/lib/demoapps-notes.txt'];
  const r = portsToRun(inert);
  assert.equal(r.all, false);
  assert.deepEqual(r.classes, []);
  assert.match(r.reason, /no port, demo app, sidecar, interaction module or overview generator changed/);
});

/*
 * The overview app is GENERATED, so what builds it reaches it: the entry
 * point, every scripts/lib/overview-*.mjs module and the chain formatter it
 * lays the class out with all boot the overview - and only the overview.
 */
test('e2e-changed: the overview generator boots the overview app, and nothing else', async () => {
  const { portsToRun } = await import('../e2e-changed.mjs');

  for (const f of ['scripts/generate-overview.mjs', 'scripts/lib/overview-emit.mjs', 'scripts/lib/overview-model.mjs',
    'scripts/lib/overview-openui5.mjs', 'scripts/lib/format-chain.mjs']) {
    const r = portsToRun([f]);
    assert.equal(r.all, false, `${f} does not reach every port`);
    assert.deepEqual(r.classes, ['z2ui5_cl_smpc_app_000'], `${f} boots the overview app`);
  }
  // every overview module the generator imports is covered by the map
  const imports = fs.readFileSync(path.join(REPO, 'scripts/generate-overview.mjs'), 'utf8')
    .match(/from '\.\/lib\/[^']+'/g).map((s) => `scripts/lib/${s.slice(12, -1)}`);
  for (const f of imports) {
    assert.deepEqual(portsToRun([f]).classes, ['z2ui5_cl_smpc_app_000'], `${f} is imported by generate-overview.mjs`);
  }
  // together with a port: both, deduplicated with the class file itself
  assert.deepEqual(portsToRun(['scripts/lib/overview-emit.mjs', 'src/z2ui5_cl_smpc_app_000.clas.abap',
    'src/01/01/z2ui5_cl_smpc_app_462.clas.abap']).classes, ['z2ui5_cl_smpc_app_000', 'z2ui5_cl_smpc_app_462']);
});

/*
 * The src/04 demo apps. They are flat and sidecar-less, so the port pattern
 * (two numeric levels) did not see them and a pull request touching only a demo
 * app booted NOTHING - which is how six baked-in view flags reached main before
 * 2026-09-14. Their registry is ui5/demoapps.json, so a change to it reaches
 * all five.
 */
test('e2e-changed: a demo app, its interaction module and the registry all boot demo apps', async () => {
  const { portsToRun } = await import('../e2e-changed.mjs');

  assert.deepEqual(
    portsToRun(['src/04/z2ui5_cl_smpc_demo_003.clas.abap']).classes,
    ['z2ui5_cl_smpc_demo_003'],
  );
  assert.deepEqual(
    portsToRun(['src/04/z2ui5_cl_smpc_demo_004.clas.xml']).classes,
    ['z2ui5_cl_smpc_demo_004'],
  );
  assert.deepEqual(
    portsToRun(['meta/interactions/z2ui5_cl_smpc_demo_001.mjs']).classes,
    ['z2ui5_cl_smpc_demo_001'],
  );

  // the registry reaches every demo app, and only those
  const registry = portsToRun(['ui5/demoapps.json']);
  assert.equal(registry.all, false, 'the demo-app registry does not reach the 622 ports');
  assert.deepEqual(registry.classes, Object.keys(
    JSON.parse(fs.readFileSync(path.join(REPO, 'ui5/demoapps.json'), 'utf8')).ports,
  ).sort());

  // a port and a demo app in one change: both, sorted
  assert.deepEqual(
    portsToRun(['src/04/z2ui5_cl_smpc_demo_005.clas.abap', 'src/01/01/z2ui5_cl_smpc_app_462.clas.abap']).classes,
    ['z2ui5_cl_smpc_app_462', 'z2ui5_cl_smpc_demo_005'],
  );
});

/*
 * And the other half of the same change: e2e-smoke takes the demo-app list from
 * that registry, and validate-meta accepts an interaction module for each of
 * those classes (they have no sidecar to match). Asserted against the real
 * repository rather than the fixture, because the registry IS the contract.
 */
test('e2e-smoke and validate-meta read the demo apps from ui5/demoapps.json', async () => {
  const ports = Object.keys(JSON.parse(fs.readFileSync(path.join(REPO, 'ui5/demoapps.json'), 'utf8')).ports);
  assert.ok(ports.length, 'the registry names at least one demo app');

  // the reader itself returns exactly the registry's classes
  const { loadDemoApps } = await import('../lib/demoapps.mjs');
  assert.deepEqual(Object.keys(loadDemoApps(REPO).ports).sort(), [...ports].sort());

  // and both consumers USE what it returns — asserted by behaviour on a
  // fixture registry, not by grepping the source for the function name (a
  // script that imported it and then booted a hard-coded list passed that)
  const root = makeFixtureRoot();
  try {
    for (const s of ['e2e-smoke.mjs', 'validate-meta.mjs', 'lib-a2ui5.mjs', 'lib-smoke.mjs', 'lib-e2e.mjs', 'lib-packages.mjs']) {
      fs.copyFileSync(path.join(REPO, 'scripts', s), path.join(root, 'scripts', s));
    }
    fs.symlinkSync(path.join(REPO, 'node_modules'), path.join(root, 'node_modules'), 'dir');
    fs.writeFileSync(path.join(root, 'ui5', 'demoapps.json'), JSON.stringify({
      apps: { fixtureApp: { name: 'Fixture App' } },
      ports: { z2ui5_cl_smpc_demo_777: { app: 'fixtureApp', evidence: {} } },
    }));
    const listed = run(root, 'e2e-smoke.mjs', '--list-demo-apps');
    assert.equal(listed.code, 0, listed.out);
    assert.equal(listed.out.trim(), 'z2ui5_cl_smpc_demo_777', 'e2e-smoke boots exactly the registry\'s demo apps');

    const inter = path.join(root, 'meta', 'interactions');
    fs.mkdirSync(inter, { recursive: true });
    for (const c of ['z2ui5_cl_smpc_demo_777', 'z2ui5_cl_smpc_demo_999']) {
      fs.writeFileSync(path.join(inter, `${c}.mjs`), 'export default async (page, expect) => { expect(1).toBe(1); };\n');
    }
    const vm = run(root, 'validate-meta.mjs');
    assert.match(vm.out, /meta\/interactions\/z2ui5_cl_smpc_demo_999\.mjs matches no port sidecar/, 'an unmapped class is an orphan');
    assert.doesNotMatch(vm.out, /z2ui5_cl_smpc_demo_777\.mjs matches no port sidecar/, 'a mapped demo app is accepted');
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }

  // every demo class in src/04 is mapped there (the generators fail otherwise,
  // and the e2e list would silently miss it)
  for (const f of fs.readdirSync(path.join(REPO, 'src/04'))) {
    const m = /^(z2ui5_cl_smpc_demo_\d+)\.clas\.abap$/.exec(f);
    if (m) assert.ok(ports.includes(m[1]), `${m[1]} is not mapped in ui5/demoapps.json`);
  }
});

/* ---------------------------------------------------- lib/e2e-select.mjs */
test('e2e-select: the build of a shard holds exactly what its smoke boots, and the shards add up to the corpus', async () => {
  const { bootedPorts, buildFilter, numberedPorts } = await import('../lib/e2e-select.mjs');
  const ports = numberedPorts(path.join(REPO, 'meta'));
  assert.ok(ports.length > 600, 'the real corpus');
  const others = ['z2ui5_cl_smpc_app_000', 'z2ui5_cl_smpc_demo_001', 'z2ui5_cl_smpc_sapui5_001'];
  const built = [];
  for (let index = 1; index <= 4; index++) {
    const shard = { index, total: 4 };
    const wanted = buildFilter({ shard, only: null, ports });
    assert.deepEqual(ports.filter(wanted), bootedPorts({ shard, only: null, ports }));
    assert.deepEqual(others.filter(wanted), index === 1 ? others : [], 'what is no numbered port rides with shard 1');
    built.push(...[...ports, ...others].filter(wanted));
  }
  assert.deepEqual(built.sort(), [...ports, ...others].sort(), 'every class in exactly one shard');
});

test('e2e-select: without a flag everything, with --only the named apps, with both the slice of the named ones', async () => {
  const { bootedPorts, buildFilter } = await import('../lib/e2e-select.mjs');
  const ports = ['001', '002', '003', '004'].map((n) => `z2ui5_cl_smpc_app_${n}`);
  const all = [...ports, 'z2ui5_cl_smpc_app_000', 'z2ui5_cl_smpc_demo_003'];
  const pick = (shard, only) => all.filter(buildFilter({ shard, only, ports })).map((c) => c.replace('z2ui5_cl_smpc_', ''));
  assert.equal(pick(null, null).length, all.length, 'no flag is the whole corpus, not nothing');
  assert.equal(bootedPorts({ shard: null, only: null, ports }).length, ports.length);
  assert.deepEqual(pick(null, ['002', 'demo_003']), ['app_002', 'demo_003']);
  assert.deepEqual(pick(null, ['z2ui5_cl_smpc_app_000']), ['app_000']);
  for (const index of [1, 2]) {
    const shard = { index, total: 2 };
    const only = ['001', '003', '004'];
    assert.deepEqual(ports.filter(buildFilter({ shard, only, ports })), bootedPorts({ shard, only, ports }));
  }
});

test('e2e-select: a malformed flag is an error, never the whole corpus', async () => {
  const { readOnly, readShard } = await import('../lib/e2e-select.mjs');
  assert.equal(readShard([]), null);
  assert.equal(readOnly([]), null);
  assert.deepEqual(readShard(['--shard', '2/4']), { index: 2, total: 4 });
  assert.deepEqual(readOnly(['--only', 'a, b,']), ['a', 'b']);
  for (const bad of ['', '2', '0/4', '5/4', 'x/4']) assert.ok(readShard(['--shard', bad]) instanceof Error, bad);
  for (const bad of ['', ' , ']) assert.ok(readOnly(['--only', bad]) instanceof Error, bad);
  for (const script of ['e2e-build.mjs', 'e2e-smoke.mjs']) {
    const { code, out } = run(REPO, script, '--shard', '5/4');
    assert.equal(code, 2, out);
  }
});

test('e2e-changed: a corpus-wide change answers `all` rather than a subset', async () => {
  const { portsToRun } = await import('../e2e-changed.mjs');

  for (const f of ['A2UI5_PIN', 'package.json', 'package-lock.json', 'scripts/e2e-build.mjs',
    'scripts/e2e-smoke.mjs', 'scripts/lib-e2e.mjs', 'web/ci/patch_open_abap_xml.mjs',
    '.github/workflows/e2e-pr.yaml',
    // imported by the harness: which classes get built, which demo apps boot
    'scripts/lib/src-tree.mjs', 'scripts/lib/demoapps.mjs']) {
    assert.equal(portsToRun([f]).all, true, `${f} reaches every port`);
  }

  // and it wins over a port that happens to be in the same change: the subset
  // would be a guess about which ports the pin moved
  const mixed = portsToRun(['A2UI5_PIN', 'src/01/01/z2ui5_cl_smpc_app_462.clas.abap']);
  assert.equal(mixed.all, true);
  assert.match(mixed.reason, /A2UI5_PIN reaches every port/);
});

/*
 * waitForPopup( ) chooses among the OPEN popups only (the page side filters on
 * isOpen( ); what reaches the chooser is already open), a title match beats a
 * text match, and the most recently created wins a tie. The case it exists
 * for: the overflow popover that stays in the DOM is simply not a candidate,
 * so "the first popover" can no longer be the wrong one.
 */
test('lib-e2e: choosePopup prefers a title over text, the latest over an earlier one, and takes a RegExp', async () => {
  const { choosePopup } = await import('../lib-e2e.mjs');
  const notes = { id: 'notes', title: 'Generation notes', text: 'Generation notes NOTE: Rebuilt 1:1' };
  const dialog = { id: 'dlg', title: 'UI5 demo apps', text: 'UI5 demo apps Generation notes are elsewhere' };
  const older = { id: 'old', title: 'Popover', text: 'Popover Delete Save' };
  const newer = { id: 'new', title: 'Popover', text: 'Popover Delete Save' };
  const untitled = { id: 'ovf', title: '', text: 'OData Model Operation Mode: Server' };

  assert.equal(choosePopup([dialog, notes], 'Generation notes').id, 'notes', 'a title match beats an earlier text match');
  assert.equal(choosePopup([notes, dialog], 'Generation notes').id, 'notes', 'and a later text match');
  assert.equal(choosePopup([older, newer], 'Popover').id, 'new', 'two equal titles: the most recently created');
  assert.equal(choosePopup([notes, untitled], { source: '\\b(Default|Server|Client|Auto)\\b', flags: '' }).id, 'ovf', 'a RegExp reaches an untitled popover by its text');
  assert.equal(choosePopup([notes, dialog], 'View Settings'), null, 'nothing open shows it: null, so the wait keeps waiting');
  assert.equal(choosePopup([], 'Generation notes'), null);

  // it is stringified into the page, so it must not close over anything
  const inPage = new Function(`return (${choosePopup.toString()})`)();
  assert.equal(inPage([older, newer], 'Popover').id, 'new', 'the stringified chooser works on its own');
});

/*
 * --port moves the run's backend off 3000 so shards can run side by side, and
 * nothing in the run may still assume 3000: the interaction modules build
 * their URLs from the page's own origin.
 */
test('e2e-smoke: --port is validated, and no interaction module names a port', () => {
  const smoke = (...args) => spawnSync(process.execPath, [path.join(REPO, 'scripts', 'e2e-smoke.mjs'), ...args], { encoding: 'utf8', cwd: REPO });
  for (const bad of ['nope', '0', '70000']) {
    const r = smoke('--port', bad, '--list-demo-apps');
    assert.equal(r.status, 2, `--port ${bad} is refused`);
    assert.match(r.stderr, /--port wants a TCP port number/);
  }
  assert.equal(smoke('--port', '3007', '--list-demo-apps').status, 0, 'a valid port passes the parse');

  const src = fs.readFileSync(path.join(REPO, 'scripts', 'e2e-smoke.mjs'), 'utf8');
  assert.doesNotMatch(src.replace(/^\s*(\/\/|\*).*$/gm, ''), /'3000'|localhost:3000/, 'e2e-smoke itself uses PORT/ORIGIN everywhere');
  const dir = path.join(REPO, 'meta', 'interactions');
  for (const f of fs.readdirSync(dir).filter((x) => x.endsWith('.mjs'))) {
    const code = fs.readFileSync(path.join(dir, f), 'utf8').replace(/^\s*\/\/.*$/gm, '');
    assert.doesNotMatch(code, /localhost:\d+|\.port\s*===?\s*['"`]\d+/, `${f} names a backend port - use new URL(page.url()).origin`);
  }
});

/*
 * e2e-build warns before it builds in a checkout somebody else may be using:
 * uncommitted changes (the backend would not be a commit, and a framework
 * `verify` dirties the tree while it runs) and its own lock files (a second
 * build in flight, or a crashed one). A clean checkout says nothing, and a
 * directory without a repository of its own is not judged by its parent's.
 */
test('lib-a2ui5: checkoutWarnings names a dirty checkout and a build lock, and is silent on a clean one', async () => {
  const { checkoutWarnings, BUILD_LOCK_FILES } = await import('../lib-a2ui5.mjs');
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'demokit-a2ui5-test-'));
  const git = (...args) => spawnSync('git', ['-C', dir, '-c', 'user.email=t@example.invalid', '-c', 'user.name=t', ...args], { encoding: 'utf8' });
  try {
    // not a repository at all (an extracted backend): no git verdict, no throw
    const plain = path.join(dir, 'plain');
    fs.mkdirSync(plain);
    assert.deepEqual(checkoutWarnings(plain), []);

    assert.equal(git('init', '-q').status, 0);
    fs.writeFileSync(path.join(dir, '.gitignore'), `${BUILD_LOCK_FILES.join('\n')}\nplain/\n`);
    fs.mkdirSync(path.join(dir, 'src'));
    fs.writeFileSync(path.join(dir, 'src', 'a.abap'), 'WRITE 1.\n');
    git('add', '-A');
    assert.equal(git('commit', '-qm', 'init').status, 0);
    assert.deepEqual(checkoutWarnings(dir), [], 'a clean checkout is silent');

    // a directory inside the repository is not the repository
    fs.writeFileSync(path.join(dir, 'src', 'a.abap'), 'WRITE 2.\n');
    assert.deepEqual(checkoutWarnings(plain), [], 'the outer work tree is not this directory\'s state');

    let w = checkoutWarnings(dir);
    assert.equal(w.length, 1);
    assert.match(w[0], /1 uncommitted change\(s\) \(src\/a\.abap\)/);

    // the lock: named on its own, and not counted again as a dirty file even
    // where the checkout does not ignore it
    fs.writeFileSync(path.join(dir, '.gitignore'), 'plain/\n');
    git('commit', '-qam', 'unignore');
    git('checkout', '-q', '--', 'src');
    fs.writeFileSync(path.join(dir, 'e2e-downport.jsonc'), '{}');
    w = checkoutWarnings(dir);
    assert.equal(w.length, 1, w.join('\n'));
    assert.match(w[0], /e2e-downport\.jsonc is present - another e2e-build is running/);
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }

  // and e2e-build prints them before it touches anything
  const build = fs.readFileSync(path.join(REPO, 'scripts', 'e2e-build.mjs'), 'utf8');
  assert.ok(build.indexOf('checkoutWarnings(A2)') > 0 && build.indexOf('checkoutWarnings(A2)') < build.indexOf('fs.rmSync(downport'),
    'e2e-build warns before it wipes node/downport');
});

/* --------------------------------------------------------- lib-smoke.mjs */

/*
 * The harness relaxes the GET page's CSP for its SOURCE-ONLY UI5 and for
 * nothing else. Two framework changes each reddened every port at boot as a
 * harness effect: #2778 (no 'unsafe-eval') and #2790 (inline script by hash
 * only, which refused the dev bootstrap's two document.write()n scripts).
 */
test('lib-smoke: the CSP gets eval and the dev bootstrap hashes, and keeps an open inline policy open', async () => {
  const crypto = await import('crypto');
  const { allowEvalForSourceUi5, DEV_BOOTSTRAP_HASHES } = await import('../lib-smoke.mjs');
  const sha = (s) => `'sha256-${crypto.createHash('sha256').update(s, 'utf8').digest('base64')}'`;

  // the exact two scripts sap-ui-core.js of the @openui5 sources writes
  assert.deepEqual(DEV_BOOTSTRAP_HASHES, [
    sha('sap.ui.requireSync("sap/ui/core/Core");'),
    sha('sap.ui.getCore().boot && sap.ui.getCore().boot();'),
  ]);

  // a pin from #2790 on: hash-only inline script -> eval AND both hashes
  const hashed = `<meta http-equiv="Content-Security-Policy" content="default-src 'self'; script-src 'self' 'wasm-unsafe-eval' https://sdk.openui5.org 'sha256-PAGE='; style-src 'self' 'unsafe-inline'; object-src 'none'"/>`;
  const out = allowEvalForSourceUi5(hashed);
  const scriptSrc = out.match(/script-src([^;]*)/)[1];
  for (const token of ["'unsafe-eval'", ...DEV_BOOTSTRAP_HASHES, "'sha256-PAGE='", "'wasm-unsafe-eval'"]) {
    assert.ok(scriptSrc.includes(token), `script-src carries ${token}`);
  }
  assert.match(out, /style-src 'self' 'unsafe-inline'; object-src 'none'/, 'the other directives are untouched');
  assert.equal(allowEvalForSourceUi5(out), out, 'idempotent: nothing is added twice');

  // a pin before #2790: 'unsafe-inline' and no hash. A hash next to it would
  // make the browser ignore 'unsafe-inline' and refuse the page's own script.
  const open = `content="script-src 'self' 'unsafe-inline' https://sdk.openui5.org; style-src 'self'"`;
  assert.equal(allowEvalForSourceUi5(open), `content="script-src 'unsafe-eval' 'self' 'unsafe-inline' https://sdk.openui5.org; style-src 'self'"`);

  // a pin before #2778 that still carries both: returned as is
  const old = `content="script-src 'self' 'unsafe-eval' 'unsafe-inline'; style-src 'self'"`;
  assert.equal(allowEvalForSourceUi5(old), old);
});

/* ------------------------------------------------- locale-free sorting */

/*
 * A bare localeCompare( ) collates in the locale of whoever runs the
 * generator, so the committed order of a generated file would depend on the
 * machine that wrote it. Every generator sorts with Intl.Collator('en')
 * instead. check-prose-names.mjs is a pulled copy whose source is abap2UI5
 * (shared-file-gate), so it is not this repository's to change.
 */
test('no generator sorts with a bare localeCompare( )', () => {
  const offenders = [];
  const walk = (dir) => {
    for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
      const p = path.join(dir, e.name);
      if (e.isDirectory()) { if (e.name !== 'test' && e.name !== 'node_modules') walk(p); continue; }
      if (!e.name.endsWith('.mjs') || e.name === 'check-prose-names.mjs') continue;
      fs.readFileSync(p, 'utf8').split('\n').forEach((l, i) => {
        if (/\.localeCompare\(/.test(l)) offenders.push(`${path.relative(REPO, p)}:${i + 1}`);
      });
    }
  };
  walk(path.join(REPO, 'scripts'));
  assert.deepEqual(offenders, []);
});

/* ------------------------------------------------------ check-clean.mjs */

test('check-clean: a modified, a deleted and an UNTRACKED file fail; a clean tree passes', () => {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'check-clean-test-'));
  const git = (...a) => spawnSync('git', a, { cwd: root, encoding: 'utf8' });
  git('init', '-q');
  fs.mkdirSync(path.join(root, 'src'));
  fs.writeFileSync(path.join(root, 'src', 'a.abap'), 'a\n');
  fs.writeFileSync(path.join(root, 'README.md'), 'r\n');
  git('add', '-A');
  git('-c', 'user.name=t', '-c', 'user.email=t@t', 'commit', '-qm', 'init');
  const clean = () => spawnSync(process.execPath, [path.join(REPO, 'scripts', 'check-clean.mjs'), 'src', 'README.md'],
    { cwd: root, encoding: 'utf8' }).status;

  assert.equal(clean(), 0, 'clean tree');
  fs.writeFileSync(path.join(root, 'other.txt'), 'outside the listed paths\n');
  assert.equal(clean(), 0, 'a file outside the paths is not this gate\'s business');

  fs.writeFileSync(path.join(root, 'src', 'b.abap'), 'b\n');
  assert.equal(clean(), 1, 'an untracked regenerated file — git diff --exit-code passed this');
  fs.rmSync(path.join(root, 'src', 'b.abap'));

  fs.writeFileSync(path.join(root, 'README.md'), 'changed\n');
  assert.equal(clean(), 1, 'modified');
  git('checkout', '-q', '--', 'README.md');

  fs.rmSync(path.join(root, 'src', 'a.abap'));
  assert.equal(clean(), 1, 'deleted');
});

/* --------------------------------------------------- downport-fixes.mjs */

/*
 * The downport's text rewrites were `sed -i -e …` / `sed -i 's|…|'`, which
 * BSD and macOS sed read differently (the argument after -i is a backup
 * suffix there). The node version has to do what GNU sed did: per line,
 * every *.abap under the folder and nothing else, a symlink left alone.
 */
test('downport-fixes: strip-ws and pathfix rewrite what the sed did, and nothing else', () => {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'downport-fixes-'));
  const run = (...a) => spawnSync(process.execPath, [path.join(REPO, 'scripts', 'downport-fixes.mjs'), ...a],
    { cwd: root, encoding: 'utf8' });
  fs.mkdirSync(path.join(root, 'src', 'sub'), { recursive: true });
  const raise = ' RAISE EXCEPTION TYPE cx_sy_itab_line_not_found';
  fs.writeFileSync(path.join(root, 'src', 'sub', 'a.clas.abap'), `  IF x.${raise}.${raise} \t\r\n  ENDIF.  \nlast\t`);
  fs.writeFileSync(path.join(root, 'src', 'note.txt'), `${raise}  \n`);
  fs.writeFileSync(path.join(root, 'abaplint.jsonc'), '{ "files": "/../../src/**/*.*", "x": "/src/**/*.*" }\n');

  assert.equal(run('strip-ws', 'src').status, 0);
  assert.equal(fs.readFileSync(path.join(root, 'src', 'sub', 'a.clas.abap'), 'utf8'),
    `  IF x.${raise}.${raise}\n  ENDIF.\nlast`, 'a \\r is whitespace too; no final newline is added');
  assert.equal(fs.readFileSync(path.join(root, 'src', 'note.txt'), 'utf8'), `${raise}  \n`, 'only *.abap');

  assert.equal(run('pathfix', 'abaplint.jsonc').status, 0);
  assert.equal(fs.readFileSync(path.join(root, 'abaplint.jsonc'), 'utf8'), '{ "files": "/src/**/*.*", "x": "/src/**/*.*" }\n');

  assert.equal(run('sed', 'src').status, 2, 'an unknown command is a usage error');
  assert.equal(run('syfixes', 'src').status, 2, 'syfixes is gone (abaplint writes the ASSERT itself)');
  assert.equal(run('strip-ws').status, 2, 'so is a missing target');
});

/*
 * One statement over 28 KB does not import, and abaplint 2.120.128 on reports
 * it and leaves it unparsed (28 mock tables of this corpus were split by hand
 * on 2026-12-11). With --var the emitter splits by itself: no statement over
 * STATEMENT_CHUNK condensed characters, every one after the first appending
 * with BASE, every row written once and in order.
 */
test('json-to-abap: rowsToAbapValue splits a long table into VALUE #( BASE ) statements', async () => {
  const { rowsToAbapValue, STATEMENT_CHUNK } = await import(path.join(REPO, 'scripts', 'json-to-abap.mjs'));
  const { condense } = await import(path.join(REPO, 'scripts', 'lib', 'abap-condense.mjs'));
  const rows = Array.from({ length: 400 }, (_, i) => ({ Id: `ID-${i}`, Text: `row ${i} ${'x'.repeat(60)}` }));
  const out = rowsToAbapValue(rows, undefined, { indent: 6, var: 't_rows' });
  const stmts = out.split(/(?<=\)\.)\n/);
  assert.ok(stmts.length > 1, 'split into several statements');
  assert.match(stmts[0], /^t_rows = VALUE #\(\n/);
  for (const s of stmts.slice(1)) assert.match(s, /^ {4}t_rows = VALUE #\( BASE t_rows\n/);
  for (const s of stmts) assert.ok(condense(s).length <= STATEMENT_CHUNK, `statement of ${condense(s).length}`);
  const ids = [...out.matchAll(/id = `(ID-\d+)`/g)].map((m) => m[1]);
  assert.deepEqual(ids, rows.map((r) => r.Id));
  // a short table stays one statement
  assert.equal(rowsToAbapValue(rows.slice(0, 2), undefined, { var: 't_rows' }).match(/VALUE #\(/g).length, 1);
});

/* ------------------------------------------------------------ build-core */

/* The `core` branch is src/01 and an overview of src/01. Run over the real
 * repository: the fixture has no overview app to generate, and what matters
 * is exactly that the real tree stays a clean cut. */
test('build-core: the tree is src/01 plus an overview that lists exactly those ports', () => {
  const out = fs.mkdtempSync(path.join(os.tmpdir(), 'core-'));
  try {
    const r = spawnSync('node', [path.join(REPO, 'scripts', 'build-core.mjs'), '--out', out], { encoding: 'utf8' });
    assert.equal(r.status, 0, `${r.stdout}${r.stderr}`);

    assert.deepEqual(fs.readdirSync(out).sort(), ['.abapgit.xml', 'LICENSE', 'README.md', 'src']);
    assert.deepEqual(fs.readdirSync(path.join(out, 'src')).sort(),
      ['01', 'package.devc.xml', 'z2ui5_cl_smpc_app_000.clas.abap', 'z2ui5_cl_smpc_app_000.clas.xml']);

    const inCore = fs.readdirSync(path.join(REPO, 'meta'))
      .filter((f) => /^z2ui5_cl_smpc_app_\d+\.json$/.test(f))
      .map((f) => JSON.parse(fs.readFileSync(path.join(REPO, 'meta', f), 'utf8')))
      .filter((m) => m.file.startsWith('src/01/'));
    assert.match(r.stdout, new RegExp(`z2ui5_cl_smpc_app_000: ${inCore.length} apps across \\d+ controls, 0 demo apps`));
    for (const m of inCore) assert.ok(fs.existsSync(path.join(out, m.file)), `${m.file} is on the branch`);

    // a second run into the same folder must not silently merge two states
    const again = spawnSync('node', [path.join(REPO, 'scripts', 'build-core.mjs'), '--out', out], { encoding: 'utf8' });
    assert.equal(again.status, 2);
    assert.match(again.stderr, /is not empty/);
  } finally {
    fs.rmSync(out, { recursive: true, force: true });
  }
});

/* ----------------------------------------------------------- check-agents */

test('check-agents: the budget, the dated-paragraph pin, dead pointers and lost sections all fail', () => {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'agents-'));
  try {
    fs.mkdirSync(path.join(root, 'scripts'), { recursive: true });
    fs.mkdirSync(path.join(root, 'docs'), { recursive: true });
    fs.copyFileSync(path.join(REPO, 'scripts', 'check-agents.mjs'), path.join(root, 'scripts', 'check-agents.mjs'));
    withStdio(root);
    fs.writeFileSync(path.join(root, 'docs', 'reference.md'), '# long form\n');
    const sections = Array.from({ length: 10 }, (_, i) => `## ${i + 1}. Section\n\nA rule.\n`).join('\n');
    const shared = '## Metadata: what goes on the class, and what goes beside it\n\nShared.\n\n### In this repository\n\nOurs.\n';
    const write = (extra = '') => fs.writeFileSync(path.join(root, 'AGENTS.md'), `# AGENTS.md\n\nSee docs/reference.md.\n\n${sections}\n${extra}\n${shared}`);
    const run = () => spawnSync('node', [path.join(root, 'scripts', 'check-agents.mjs')], { encoding: 'utf8' });

    write();
    let r = run();
    assert.equal(r.status, 0, r.stdout);
    assert.match(r.stdout, /0 dated paragraph\(s\)/);

    write(`${'A sentence of reasoning that belongs in a guide. '.repeat(1000)}\n`);
    r = run();
    assert.equal(r.status, 1);
    assert.match(r.stdout, /over the 45000 budget/);

    write(Array.from({ length: 12 }, (_, i) => `Until 2026-08-${10 + i} this was different.\n`).join('\n'));
    r = run();
    assert.equal(r.status, 1);
    assert.match(r.stdout, /12 paragraphs carry a date/);

    write('Read docs/missing-guide.md first.\n');
    r = run();
    assert.equal(r.status, 1);
    assert.match(r.stdout, /names docs\/missing-guide\.md, which does not exist/);

    fs.writeFileSync(path.join(root, 'AGENTS.md'), '# AGENTS.md\n\n## 1. Only one\n');
    r = run();
    assert.equal(r.status, 1);
    assert.match(r.stdout, /section 6 is gone/);
    assert.match(r.stdout, /"### In this repository" is gone - the Metadata section is a checked copy/);
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});

// A gate prints its report and exits. Over a pipe that loses everything past
// what the pipe holds, unless the script made its stdio blocking first.
test('blocking-stdio: a report followed by process.exit( ) survives a slow pipe', () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'stdio-'));
  try {
    const lib = path.join(REPO, 'scripts', 'lib', 'blocking-stdio.mjs');
    fs.writeFileSync(path.join(dir, 'gate.mjs'), `import ${JSON.stringify(lib)};\nfor (let i = 0; i < 4000; i++) console.log(String(i).padStart(99, 'x'));\nconsole.log('verdict');\nprocess.exit(1);\n`);
    // the reader sleeps first, so the pipe is full long before anything is read
    const out = path.join(dir, 'out');
    spawnSync('sh', ['-c', `node ${JSON.stringify(path.join(dir, 'gate.mjs'))} | (sleep 0.5; cat > ${JSON.stringify(out)})`]);
    const got = fs.readFileSync(out, 'utf8');
    assert.equal(got.length, 4000 * 100 + 8);
    assert.ok(got.endsWith('verdict\n'));
  } finally { fs.rmSync(dir, { recursive: true, force: true }); }
});

test('blocking-stdio: every script of this repository that exits after printing imports it', () => {
  // the three copies abap2UI5 owns are synced from there and not edited here
  const shared = new Set(['check-app-rules.mjs', 'check-prose-names.mjs', 'check-catalogue-contract.mjs']);
  const missing = fs.readdirSync(path.join(REPO, 'scripts'))
    .filter((f) => f.endsWith('.mjs') && !shared.has(f))
    .filter((f) => {
      const src = fs.readFileSync(path.join(REPO, 'scripts', f), 'utf8');
      return src.includes('process.exit(') && !src.includes("import './lib/blocking-stdio.mjs';");
    });
  assert.deepEqual(missing, [], 'add `import \'./lib/blocking-stdio.mjs\';` as the first import');
});
