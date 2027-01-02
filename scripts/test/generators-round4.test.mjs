/*
 * The committed catalogues say what the corpus says: the release a port needs
 * (catalogue-derived.json), the library it is filed under (SAMPLES.md) and the
 * hold-out / upstream-drift rows of STATUS.md.
 *
 * The corpus is built in code, like the one in tooling.test.mjs: every script
 * resolves its root from its own location, so a copy of it in a temp directory
 * works on the files written here.
 */
import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'fs';
import os from 'os';
import path from 'path';
import { spawnSync } from 'child_process';
import { fileURLToPath } from 'url';

const REPO = path.join(path.dirname(fileURLToPath(import.meta.url)), '..', '..');

const write = (root, rel, value) => {
  const at = path.join(root, rel);
  fs.mkdirSync(path.dirname(at), { recursive: true });
  fs.writeFileSync(at, typeof value === 'string' ? value : `${JSON.stringify(value, null, 2)}\n`);
};
const read = (root, rel) => fs.readFileSync(path.join(root, rel), 'utf8');

const abap = (cls, control) => `" @keywords fixture words
" @summary A fixture port.
CLASS ${cls} DEFINITION PUBLIC.
  PUBLIC SECTION.
    INTERFACES z2ui5_if_app.
ENDCLASS.

CLASS ${cls} IMPLEMENTATION.
  METHOD z2ui5_if_app~main.

    DATA(view) = z2ui5_cl_ui5_view_builder=>factory( ).

    view->ele( n = \`View\` ns = \`mvc\`
        )->a( n = \`xmlns:mvc\` v = \`sap.ui.core.mvc\`
        )->a( n = \`xmlns\`     v = \`sap.m\`

        )->ele( \`Page\`
            )->tag( \`${control}\` ).

    client->view_display( view->stringify( ) ).

  ENDMETHOD.
ENDCLASS.
`;

/** A corpus of the given ports; `ports` is [{ nr, entity, control, folder, deviations }]. */
function corpus(script, ports) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'demokit-generators-test-'));
  for (const p of ports) {
    const cls = `z2ui5_cl_smpc_app_${p.nr}`;
    const file = `${p.folder || 'src/01/01'}/${cls}.clas.abap`;
    write(root, file, abap(cls, p.control || 'Text'));
    write(root, file.replace('.abap', '.xml'), '<DESCRIPT>sap.m - Fixture</DESCRIPT>\n');
    write(root, `meta/${cls}.json`, {
      class: cls, sample: `sap.m.sample.Fixture${p.nr}`, entity: p.entity || 'sap.m.Page', file,
      audit: {}, evidence: {}, deviations: p.deviations || [],
    });
  }
  write(root, 'ui5/universe.json', {
    release: '1.152.0',
    libs: ['sap.m', 'sap.ui.core', 'sap.ui.layout'].map((lib) => ({ lib, samples: [] })),
  });
  write(root, 'ui5/descriptions.json', { demokit: {}, written: {} });
  write(root, 'STATUS.md', '<!-- state:start -->\n<!-- state:end -->\n');
  for (const s of ['lib-packages.mjs', 'lib-universe.mjs', script]) {
    write(root, `scripts/${s}`, read(REPO, `scripts/${s}`));
  }
  fs.cpSync(path.join(REPO, 'scripts', 'lib'), path.join(root, 'scripts', 'lib'), { recursive: true });
  // generate-derived imports the linter package
  fs.symlinkSync(path.join(REPO, 'node_modules'), path.join(root, 'node_modules'), 'dir');
  return root;
}

const run = (root, script, ...args) => {
  const r = spawnSync(process.execPath, [path.join(root, 'scripts', script), ...args], { encoding: 'utf8' });
  return { code: r.status, out: `${r.stdout}${r.stderr}` };
};

function withCorpus(script, ports, body) {
  const root = corpus(script, ports);
  try { body(root); } finally { fs.rmSync(root, { recursive: true, force: true }); }
}

test('generate-derived: a release only the sidecar knows raises minUi5', () => {
  const long = `the boundFilters\n   parameter ${'of the binding '.repeat(20)}`;
  withCorpus('generate-derived.mjs', [
    { nr: '001' },
    { nr: '002', folder: 'src/02/01', deviations: [
      { type: 'POST_171', since: '1.74', what: 'core:require', target: ['api:x'] },
      { type: 'POST_171', since: '1.146.2', what: long },
      { type: 'DROPPED_171', since: '1.150', what: 'dropped, so nothing needs it' },
      { type: 'POST_171', since: null, what: 'no release can be named' },
    ] },
    // IllustratedMessage is 1.98: the linter's finding is the higher one
    { nr: '003', folder: 'src/02/01', control: 'IllustratedMessage', deviations: [{ type: 'POST_171', since: '1.84', what: 'an older member' }] },
  ], (root) => {
    const r = run(root, 'generate-derived.mjs', '--quiet');
    assert.equal(r.code, 0, r.out);
    const [plain, declared, found] = JSON.parse(read(root, 'catalogue-derived.json')).ports;

    assert.equal(plain.minUi5, '1.71');
    assert.deepEqual(plain.needs, []);

    assert.equal(declared.minUi5, '1.146', 'the highest POST_171, as a minor release');
    assert.deepEqual(declared.needs.map((n) => [n.type, n.since]),
      [['declared-post-171', '1.146'], ['declared-post-171', '1.74']]);
    assert.match(declared.needs[0].name, /^the boundFilters parameter of the binding .*\.\.\.$/, 'the sentence, on one line, clipped');
    assert.ok(declared.needs[0].name.length <= 120);
    assert.equal(declared.needs[1].name, 'core:require', 'the sentence, not the target');

    assert.equal(found.minUi5, '1.98');
    assert.ok(found.needs.length > 0 && found.needs.every((n) => n.type !== 'declared-post-171'),
      'a declaration below what the linter found adds nothing');
  });
});

test('generate-samples-md: a section is a UI5 library, never a namespace', () => {
  withCorpus('generate-samples-md.mjs', [
    { nr: '001', entity: 'sap.ui.layout.form.SimpleForm' },
    { nr: '002', entity: 'sap.ui.layout.Grid' },
    { nr: '003', entity: 'sap.ui.model.type.Date' },
    { nr: '004', entity: 'sap.m.p13n.Engine' },
  ], (root) => {
    const r = run(root, 'generate-samples-md.mjs');
    assert.equal(r.code, 0, r.out);
    const page = read(root, 'SAMPLES.md');
    assert.deepEqual([...page.matchAll(/^### (.*)$/gm)].map((m) => m[1]), ['sap.ui.layout', 'sap.m', 'sap.ui.core']);
    assert.match(page, /### sap\.ui\.layout\n\n2 port\(s\)\./);
    assert.match(page, /\*\*sap\.ui\.layout\.form\.SimpleForm\*\*/, 'the row still carries the full control name');
    assert.match(page, /verification marker comes from the sidecar's\s+`evidence`/);
    assert.doesNotMatch(page, /sidecar's `status`/);
  });
});

test('generate-status: a journal entry about the probe script is not a probe', () => {
  withCorpus('generate-status.mjs', [{ nr: '001' }], (root) => {
    write(root, 'docs/history.md', ['# journal',
      '## 2027-01-01 — the hold-out probe is a script',
      '## Hold-out probe #2 (2026-02-01) — second',
      '## Hold-out regeneration probe #1 (2026-01-01) — baseline', ''].join('\n\n'));
    const r = run(root, 'generate-status.mjs');
    assert.equal(r.code, 0, r.out);
    const status = read(root, 'STATUS.md');
    assert.match(status, /2 earlier probe section\(s\)/);
    assert.match(status, /: "Hold-out probe #2 \(2026-02-01\) — second" · "Hold-out regeneration probe #1 \(2026-01-01\) — baseline" \|/);
  });
});

test('generate-status: the drift row accounts for every drifted unit and for shared mocks', () => {
  withCorpus('generate-status.mjs', [{ nr: '001' }], (root) => {
    const drift = (unjudged) => ({
      upstream: { commit: '0123456789abcdef', committed: '2026-12-18' },
      counts: { units: 9, drifted: 5 + unjudged, portsRelevant: 3, impact: { fail: 1, pass: 4, unjudged, portsFailing: 7 } },
      drifted: [],
    });
    write(root, 'ui5/drift.json', drift(2));
    let r = run(root, 'generate-status.mjs');
    assert.equal(r.code, 0, r.out);
    let status = read(root, 'STATUS.md');
    assert.match(status, /\*\*3\*\* port\(s\) rebuild one of them/);
    assert.match(status, /\*\*1\*\* unit\(s\) no longer pass their gates \(7 port\(s\), counting those that only read a drifted shared mock\), 4 the gates cannot tell apart, 2 not judged/);

    write(root, 'ui5/drift.json', drift(0));
    r = run(root, 'generate-status.mjs');
    assert.equal(r.code, 0, r.out);
    status = read(root, 'STATUS.md');
    assert.match(status, /4 the gates cannot tell apart \(`node/);
    assert.doesNotMatch(status, /not judged/);
  });
});

test('generate-summary: the hint for an unlisted demo app names a key the file has', () => {
  withCorpus('generate-summary.mjs', [], (root) => {
    write(root, 'src/04/z2ui5_cl_smpc_demo_009.clas.abap', abap('z2ui5_cl_smpc_demo_009', 'Text'));
    const r = run(root, 'generate-summary.mjs', '--check');
    assert.equal(r.code, 1, r.out);
    assert.match(r.out, /"app": "<key from `apps`>", "evidence": \{\}/);
    assert.doesNotMatch(r.out, /"status"/);
  });
});
