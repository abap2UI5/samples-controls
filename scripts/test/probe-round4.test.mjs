// The porting tools that write: scaffold, close-live-tests and the score half
// of holdout-probe. Each runs as a copy in a small tree of its own, so a
// regression cannot write into this one.
import '../lib/blocking-stdio.mjs';
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'fs';
import os from 'os';
import path from 'path';
import { spawnSync } from 'child_process';
import { fileURLToPath } from 'url';
import { GATE_DONE, isUnattributed, sidecarProblem } from '../lib/probe-score.mjs';

const REPO = path.join(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const write = (f, text) => { fs.mkdirSync(path.dirname(f), { recursive: true }); fs.writeFileSync(f, text); };
const json = (v) => `${JSON.stringify(v, null, 2)}\n`;
const readJson = (f) => JSON.parse(fs.readFileSync(f, 'utf8'));

function tree(t) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'probe-r4-'));
  t.after(() => fs.rmSync(root, { recursive: true, force: true }));
  fs.cpSync(path.join(REPO, 'scripts'), path.join(root, 'scripts'), {
    recursive: true, filter: (f) => path.relative(REPO, f) !== path.join('scripts', 'test'),
  });
  // `import 'x'` in a copied script resolves from the copy
  fs.symlinkSync(path.join(REPO, 'node_modules'), path.join(root, 'node_modules'), 'dir');
  return root;
}
const run = (root, script, args, env = {}) => {
  const clean = Object.fromEntries(Object.entries(process.env).filter(([k]) => !/^npm_/.test(k)));
  const r = spawnSync('node', [path.join(root, 'scripts', script), ...args], { cwd: root, encoding: 'utf8', env: { ...clean, ...env } });
  return { status: r.status, out: `${r.stdout}${r.stderr}` };
};
/** Every file below `dir`, for "nothing was written". */
const listing = (dir) => fs.readdirSync(dir, { recursive: true }).map(String).filter((f) => !/^(scripts|node_modules)/.test(f)).sort();

/* ------------------------------------------------------------- scaffold */

const PORTED = {
  class: 'z2ui5_cl_smpc_app_001', sample: 'sap.m.sample.Switch', entity: 'sap.m.Switch',
  file: 'src/01/01/z2ui5_cl_smpc_app_001.clas.abap', batch: 'b01', deviations: [],
};
function scaffoldTree(t) {
  const root = tree(t);
  write(path.join(root, 'ui5', 'universe.json'), json({
    libs: [{ lib: 'sap.m', samples: ['Switch', 'Label', 'Table'].map((name) => ({ name, entity: `sap.m.${name}` })) }],
  }));
  write(path.join(root, 'ui5', 'holdout.json'), json({ samples: [] }));
  write(path.join(root, 'ui5', 'mock', 'products.json'), '{}');
  write(path.join(root, 'ui5', 'sap.m', 'Switch', 'V.view.xml'), '<old/>');
  write(path.join(root, 'meta', `${PORTED.class}.json`), json(PORTED));
  write(path.join(root, 'src', '01', 'package.devc.xml'), 'x');
  const up = (name, files) => {
    for (const [f, text] of Object.entries(files)) write(path.join(root, 'openui5', 'src', 'sap.m', 'test', 'sap', 'm', 'demokit', 'sample', name, f), text);
  };
  up('Switch', { 'V.view.xml': '<new/>' });
  up('Label', { 'V.view.xml': '<label/>' });
  up('Table', {
    'Table.controller.js': 'new JSONModel(sap.ui.require.toUrl("sap/ui/demo/mock/products.json"));',
    'C.controller.js': 'a(sap.ui.require.toUrl("sap/m/sample/Table/model/cities.json")); b(sap.ui.require.toUrl("sap/m/sample/Other/other.json"));',
    'model/cities.json': '{}',
  });
  return root;
}
const OWN = { OPENUI5_SRC: '' };

test('scaffold: a sample that is already ported is refused, archive untouched, --force or not', (t) => {
  const root = scaffoldTree(t);
  const before = listing(root);
  for (const extra of [[], ['--force'], ['--dry-run']]) {
    const r = run(root, 'scaffold.mjs', ['sap.m/Switch', ...extra], OWN);
    assert.equal(r.status, 1, r.out);
    assert.match(r.out, /already ported as z2ui5_cl_smpc_app_001/);
  }
  assert.deepEqual(listing(root), before);
  assert.equal(fs.readFileSync(path.join(root, 'ui5', 'sap.m', 'Switch', 'V.view.xml'), 'utf8'), '<old/>');
});

test('scaffold: an argument it would have dropped stops it before anything is written', (t) => {
  const root = scaffoldTree(t);
  const before = listing(root);
  for (const [args, message, env] of [
    [['sap.m/Label', '--dryrun'], /unknown argument --dryrun/],
    [['sap.m/Label', 'b99'], /one sample at a time/],
    [['sap.m/Label', '--batch'], /--batch needs/],
    [['sap.m/Label', '--batch', '--dry-run'], /--batch needs/],
    [['sap.m/Label'], /npm run scaffold -- <sample> --dry-run/, { npm_lifecycle_event: 'scaffold', npm_config_dry_run: 'true' }],
    [['sap.m/Label'], /npm swallowed --batch/, { npm_lifecycle_event: 'scaffold', npm_config_batch: 'b99' }],
  ]) {
    const r = run(root, 'scaffold.mjs', args, { ...OWN, ...env });
    assert.equal(r.status, 2, `${args.join(' ')}: ${r.out}`);
    assert.match(r.out, message);
  }
  assert.deepEqual(listing(root), before);

  // another npm script's --force is none of its business, nor is a flag that arrived
  for (const [args, env] of [
    [['sap.m/Label', '--dry-run'], { npm_lifecycle_event: 'probe', npm_config_force: 'true' }],
    [['sap.m/Label', '--dry-run'], { npm_lifecycle_event: 'scaffold', npm_config_dry_run: 'true' }],
  ]) {
    const r = run(root, 'scaffold.mjs', args, { ...OWN, ...env });
    assert.equal(r.status, 0, r.out);
  }
});

test('scaffold: every controller is read for JSON files, and the stub has no RETURN abaplint refuses', (t) => {
  const root = scaffoldTree(t);
  const r = run(root, 'scaffold.mjs', ['sap.m/Table'], OWN);
  assert.equal(r.status, 0, r.out);
  assert.match(r.out, /json-to-abap\.mjs ui5\/mock\/products\.json /);
  assert.match(r.out, /json-to-abap\.mjs ui5\/sap\.m\/Table\/model\/cities\.json /);
  assert.match(r.out, /json-to-abap\.mjs <path-to>\/other\.json /);
  assert.equal(r.out.match(/json-to-abap\.mjs /g).length, 3);
  assert.doesNotMatch(fs.readFileSync(path.join(root, 'src/01/01/z2ui5_cl_smpc_app_002.clas.abap'), 'utf8'), /\bRETURN\b/);
});

/* ----------------------------------------------------- close-live-tests */

test('close-live-tests: 43 is 043, and a number nothing was closed for is reported', (t) => {
  const root = tree(t);
  const meta = (n) => path.join(root, 'meta', `z2ui5_cl_smpc_app_${n}.json`);
  const reset = () => {
    write(meta('043'), json({ class: 'z2ui5_cl_smpc_app_043', deviations: [{ type: 'LIVE_TEST', what: 'press' }] }));
    write(meta('044'), json({ class: 'z2ui5_cl_smpc_app_044', deviations: [] }));
    write(path.join(root, 'meta', 'interactions', 'z2ui5_cl_smpc_app_043.mjs'), '');
  };
  const type = () => readJson(meta('043')).deviations[0].type;

  reset();
  let r = run(root, 'close-live-tests.mjs', ['--close', '43']);
  assert.equal(r.status, 0, r.out);
  assert.equal(type(), 'NOTE');

  reset();
  r = run(root, 'close-live-tests.mjs', ['--close', '043', '44', '999']);
  assert.equal(r.status, 1, r.out);
  assert.equal(type(), 'NOTE');
  assert.match(r.out, /044: no open LIVE_TEST/);
  assert.match(r.out, /999: no open LIVE_TEST/);

  reset();
  for (const args of [['--close', '43', 'app_044'], ['43'], ['--close']]) {
    r = run(root, 'close-live-tests.mjs', args);
    assert.equal(r.status, 2, `${args.join(' ')}: ${r.out}`);
  }
  assert.equal(type(), 'LIVE_TEST');
});

/* -------------------------------------------------------- holdout-probe */

const SUMMARY = {
  'pattern-lint': 'pattern-lint: 0 error(s), 0 warning(s)',
  'validate-meta': 'validate-meta: 2 sidecars, 2 ports, 1 error(s).',
  'structural-diff': '2 ports checked, 1 with structural diffs',
  'data-fidelity': 'data-fidelity: 2 ports checked, 0 skipped',
  'view-gates': 'view-gates: 2 ports, 0 failing',
};
const A = 'z2ui5_cl_smpc_app_901';
const B = 'z2ui5_cl_smpc_app_902';

/* A probe as `prepare` leaves it, with gates that print canned output - what
 * is under test is the bookkeeping around them. */
function probe(t, { sidecar = {}, gates = {} } = {}) {
  const root = tree(t);
  const dir = path.join(root, 'work');
  const samples = [[A, 'sap.m.sample.Label'], [B, 'sap.m.sample.Table']].map(([cls, sample]) => ({
    sample, class: cls, file: `src/01/01/${cls}.clas.abap`, sidecar: `meta/${cls}.json`, original: 'x',
  }));
  for (const s of samples) {
    const skeleton = { class: s.class, sample: s.sample, entity: 'sap.m.X', file: s.file, deviations: [] };
    write(path.join(dir, s.file), 'TODO: port x');
    write(path.join(dir, s.file.replace(/\.abap$/, '.xml')), '<x/>');
    write(path.join(dir, s.sidecar), json(skeleton));
    write(path.join(dir, 'probe', s.class, 'out', `${s.class}.clas.abap`), 'CLASS ported');
    const own = sidecar[s.class];
    write(path.join(dir, 'probe', s.class, 'out', `${s.class}.json`), typeof own === 'string' ? own : json({ ...skeleton, ...own }));
  }
  write(path.join(dir, 'probe', 'manifest.json'), json({ commit: 'c', samples }));
  for (const [name, summary] of Object.entries(SUMMARY)) {
    const { lines = [], exit = 0, done = true } = gates[name] || {};
    write(path.join(dir, 'scripts', `${name}.mjs`), `console.log(${JSON.stringify([...lines, ...(done ? [summary] : [])].join('\n'))});\nprocess.exitCode = ${exit};\n`);
  }
  for (const [name, line] of [['npx', 'abaplint: 0 issue(s) found'], ['npm', 'abap2ui5-linter: 2 files, 0 failing']]) {
    write(path.join(root, 'bin', name), `#!/bin/sh\necho '${line}'\n`);
    fs.chmodSync(path.join(root, 'bin', name), 0o755);
  }
  const file = path.join(root, 'result.json');
  const r = run(root, 'holdout-probe.mjs', ['score', '--dir', dir, '--model', 'm', '--out', file],
    { PATH: `${path.join(root, 'bin')}${path.delimiter}${process.env.PATH}` });
  const result = fs.existsSync(file) ? readJson(file) : null;
  return { ...r, dir, result, of: (cls) => result.samples.find((s) => s.class === cls) };
}

test('holdout-probe score: an unreadable sidecar is its own port\'s finding, the others stay measured', (t) => {
  for (const broken of ['{ "deviations": [], }', json({ deviations: {} })]) {
    const p = probe(t, {
      sidecar: { [A]: broken },
      gates: { 'structural-diff': { lines: [`${B} (sap.m.sample.Table)`, '  ! UNDECLARED missing Text'], exit: 1 } },
    });
    assert.equal(p.status, 0, p.out);
    assert.match(p.out, new RegExp(`${A} {2}unreadable sidecar`));
    assert.deepEqual([p.of(A).green, p.of(A).gates.validate_meta], [false, 1]);
    assert.deepEqual([p.of(B).green, p.of(B).gates.structural_diff], [false, 1]);
    assert.equal(p.result.totals.failing.validate_meta, 1);
    assert.deepEqual(readJson(path.join(p.dir, 'meta', `${A}.json`)).deviations, [], 'the skeleton sidecar stands in');
  }
});

test('holdout-probe score: a gate that breaks halfway ends the run without a result', (t) => {
  const p = probe(t, { gates: { 'data-fidelity': { lines: [`ERROR ${A}: row 1`, 'TypeError: boom'], exit: 1, done: false } } });
  assert.notEqual(p.status, 0);
  assert.equal(p.result, null);
  assert.match(p.out, /data_fidelity did not finish/);
  assert.match(p.out, /TypeError: boom/);
});

test('holdout-probe score: the numbering gaps prepare makes are no unattributed failure, a corpus-level error is', (t) => {
  const gap = 'ERROR port numbering has a gap at 098 - renumber the tail';
  let p = probe(t, { gates: { 'validate-meta': { lines: [gap], exit: 1 } } });
  assert.equal(p.status, 0, p.out);
  assert.equal(p.result.gates.validate_meta.unattributed, undefined);
  assert.equal(p.result.totals.first_try_green, 2);

  p = probe(t, { gates: { 'validate-meta': { lines: [gap, 'ERROR 1999 deviation text(s) longer than 300 characters, budget 1919'], exit: 1 } } });
  assert.equal(p.status, 0, p.out);
  assert.equal(p.result.gates.validate_meta.unattributed, true);
});

test('holdout-probe score: a POST_171 port is moved whichever path its sidecar names', (t) => {
  const target = `src/02/01/${A}.clas.abap`;
  for (const file of [undefined, target]) {
    const p = probe(t, { sidecar: { [A]: { deviations: [{ type: 'POST_171', what: 'x' }], ...(file && { file }) } } });
    assert.equal(p.status, 0, p.out);
    assert.ok(fs.existsSync(path.join(p.dir, target)));
    assert.ok(fs.existsSync(path.join(p.dir, target.replace(/\.abap$/, '.xml'))));
    assert.ok(!fs.existsSync(path.join(p.dir, `src/01/01/${A}.clas.abap`)));
    assert.equal(readJson(path.join(p.dir, 'meta', `${A}.json`)).file, target);
  }
});

test('holdout-probe prepare: a relative --openui5 reaches the scaffolder as an absolute path', (t) => {
  const root = tree(t);
  const git = (...args) => assert.equal(spawnSync('git', ['-c', 'user.name=t', '-c', 'user.email=t@example.invalid', ...args], { cwd: root }).status, 0);
  // the worktree's scaffolder only says what it was given
  write(path.join(root, 'scripts', 'scaffold.mjs'), 'console.log(`GOT ${process.env.OPENUI5_SRC}`); process.exitCode = 1;\n');
  write(path.join(root, 'ui5', 'holdout.json'), json({ samples: ['sap.m.sample.Label'] }));
  write(path.join(root, 'meta', 'README.md'), '');
  write(path.join(root, '.gitignore'), 'node_modules\nup\ndeep\n');
  fs.mkdirSync(path.join(root, 'up', 'openui5', 'src'), { recursive: true });
  git('init', '-q');
  git('add', '-A');
  git('commit', '-q', '-m', 'x');
  const r = run(root, 'holdout-probe.mjs', ['prepare', '--openui5', 'up/openui5', '--dir', 'deep/a/probe']);
  assert.ok(r.out.includes(`GOT ${path.join(fs.realpathSync(root), 'up', 'openui5')}`), r.out);
});

/* The closing lines are other scripts' wording. Read them where they are
 * written, so a reworded one fails here and not in the next probe. */
test('probe-score: every script gate still prints the closing line score looks for', () => {
  for (const [id, script] of [
    ['pattern_lint', 'pattern-lint'], ['validate_meta', 'validate-meta'], ['structural_diff', 'structural-diff'],
    ['data_fidelity', 'data-fidelity'], ['view_gates', 'view-gates'],
  ]) {
    const printed = fs.readFileSync(path.join(REPO, 'scripts', `${script}.mjs`), 'utf8')
      .replace(/`/g, '\n').replace(/\\n/g, '\n').replace(/\$\{[^}]*\}/g, '1');
    assert.match(printed, GATE_DONE[id], script);
  }
});

test('probe-score: sidecarProblem and isUnattributed', () => {
  assert.equal(sidecarProblem('{"deviations":[{}]}'), null);
  for (const bad of ['{', '[]', 'null', '{}', '{"deviations":{}}', '{"deviations":[null]}', '{"deviations":["x"]}']) assert.ok(sidecarProblem(bad), bad);
  assert.equal(isUnattributed('view_gates', { status: 1, output: '' }, 0), true);
  assert.equal(isUnattributed('view_gates', { status: 1, output: '' }, 2), false);
  assert.equal(isUnattributed('validate_meta', { status: 1, output: 'no error line' }, 0), true);
});
