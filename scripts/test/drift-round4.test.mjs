// check-upstream-drift end to end, over a small archive and a small OpenUI5
// repository: what it may write, what it must refuse, and what it must not
// report as done. The script finds its root from where it lies, so each case
// runs a copy of scripts/ in a temporary tree.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { execFileSync, spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { cosmeticOnly, jsTokens } from '../lib/cosmetic-diff.mjs';
import { checkoutHead } from '../lib/archive-lock.mjs';
import { capture, crashed } from '../lib/probe-attribute.mjs';

const SCRIPTS = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const tmp = [];
test.after(() => { for (const d of tmp) fs.rmSync(d, { recursive: true, force: true }); });
const mk = () => { const d = fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), 'drift-round4-'))); tmp.push(d); return d; };
const write = (root, files) => {
  for (const [rel, text] of Object.entries(files)) {
    const abs = path.join(root, rel);
    fs.mkdirSync(path.dirname(abs), { recursive: true });
    fs.writeFileSync(abs, text);
  }
};
const git = (dir, ...args) => execFileSync('git', ['-C', dir, '-c', 'user.name=t', '-c', 'user.email=t@example.com', '-c', 'commit.gpgsign=false', '-c', 'core.hooksPath=/dev/null', ...args], { stdio: ['ignore', 'pipe', 'ignore'] }).toString().trim();
const commit = (dir, files, msg = 'c') => { write(dir, files); git(dir, 'add', '-A'); git(dir, 'commit', '-q', '-m', msg); return git(dir, 'rev-parse', 'HEAD'); };

const SAMPLE = 'src/sap.m/test/sap/m/demokit/sample';
const manifest = (...files) => JSON.stringify({ 'sap.ui5': { config: { sample: { files } } } });
const V1 = '<View>\n\t<Switch/>\n</View>\n';
const V2 = '<View>\n\t<Switch state="true"/>\n</View>\n';

/** An OpenUI5 repository with the sample Foo in two states, and a tree that
 *  archives the older one. */
function setup() {
  const up = mk();
  git(up, 'init', '-q');
  const older = commit(up, { [`${SAMPLE}/Foo/manifest.json`]: manifest('V.view.xml'), [`${SAMPLE}/Foo/V.view.xml`]: V1 });
  const head = commit(up, { [`${SAMPLE}/Foo/V.view.xml`]: V2 });
  const root = mk();
  fs.cpSync(SCRIPTS, path.join(root, 'scripts'), { recursive: true, filter: (f) => path.basename(f) !== 'test' });
  write(root, {
    'ui5/sap.m/Foo/manifest.json': manifest('V.view.xml'),
    'ui5/sap.m/Foo/V.view.xml': V1,
    'ui5/demoapps.json': '{"apps":{}}',
    'meta/z2ui5_cl_smpc_app_001.json': JSON.stringify({ class: 'z2ui5_cl_smpc_app_001', sample: 'sap.m.sample.Foo' }),
  });
  const run = (...args) => {
    const r = spawnSync(process.execPath, [path.join(root, 'scripts/check-upstream-drift.mjs'), ...args], { cwd: root, encoding: 'utf8', env: { ...process.env, OPENUI5_DIR: '' } });
    return { status: r.status, out: r.stdout + r.stderr };
  };
  const json = (f) => JSON.parse(fs.readFileSync(path.join(root, 'ui5', f), 'utf8'));
  const has = (rel) => fs.existsSync(path.join(root, 'ui5', rel));
  return { up, root, older, head, run, json, has, lock: () => json('archive-lock.json').units };
}

test('cosmetic: JavaScript that differs is never the same', () => {
  for (const [a, b] of [
    ['if (x) /a  b/.test(y);', 'if (x) /a b/.test(y);'],
    ['if (x) /[//] a/.test(y) && foo();\nz', 'if (x) /[//] b/.test(y) && bar();\nz'],
    ['for await (const x of y) /a  b/.test(x);', 'for await (const x of y) /a b/.test(x);'],
    ['`${/a  b/.exec(y)}`', '`${/a b/.exec(y)}`'],
    ['x = a\n++b', 'x = a++\nb'],
    ['x = a\n--b', 'x = a--\nb'],
    ['async\nfunction f(){}', 'async function f(){}'],
    ['// header\rfoo();', '// header\rbar();'],
    ['// header\u2028foo();', '// header\u2028bar();'],
    ['x = `a\u2028b`;', 'x = `a\nb`;'],
    ['return\u00A0/a  b/.test(y)', 'return\u00A0/a b/.test(y)'],
    ['a++ / b; f("/ c   d"), g("")', 'a++ / b; f("/ c d"), g("")'],
  ]) assert.equal(cosmeticOnly('controller', a, b), false, JSON.stringify(a));
});

test('cosmetic: layout around the same constructs still is no difference', () => {
  for (const [a, b] of [
    ['f(x)\n/2', 'f(x) / 2'],
    ['o.if(x) / 2', 'o.if( x )/2'],
    ['o.of / 2', 'o.of/2'],
    ['for (;;) /a/.test(b)', 'for(;;)/a/.test( b )'],
    ['if ((a) / 2) b()', 'if ((a)/2)\n\tb()'],
    ['x = `${ f(a) / 2 } z`', 'x = `${f(a)/2} z`'],
    ['a +\nb', 'a + b'],
    ['// one\r\nfoo();\r\n', '// two\nfoo();\n'],
    ['return\u00A0x', 'return x'],
  ]) {
    assert.ok(jsTokens(a), a);
    assert.ok(cosmeticOnly('controller', a, b), JSON.stringify(a));
  }
});

test('crashed: a gate that dies is told from one that reports findings', () => {
  const dir = mk();
  write(dir, {
    'dies.mjs': 'console.log("checked 3 ports"); throw new Error("boom");',
    'import.mjs': 'import "./nope.mjs";',
    'finds.mjs': 'console.log("z2ui5_cl_smpc_app_001\\n  ! UNDECLARED x"); process.exit(1);',
    'usage.mjs': 'process.exit(2);',
    'green.mjs': 'console.log("0 error(s)");',
  });
  const c = (f) => crashed(capture(process.execPath, [path.join(dir, f)]));
  assert.deepEqual(['dies.mjs', 'import.mjs', 'usage.mjs', 'finds.mjs', 'green.mjs'].map(c), [true, true, true, false, false]);
  assert.equal(crashed(capture(path.join(dir, 'no-such-command'), [])), true);
});

test('checkoutHead: only a repository of its own dates a checkout', () => {
  const outer = mk();
  git(outer, 'init', '-q');
  const sha = commit(outer, { 'ck/src/sap.m/x.txt': 'x' });
  assert.equal(checkoutHead(outer).commit, sha);
  assert.equal(checkoutHead(path.join(outer, 'ck')), null);
  assert.equal(checkoutHead(mk()), null);
});

test('drift: a checkout without git metadata locks without a commit, and the offline runs can read the result', () => {
  const t = setup();
  fs.rmSync(path.join(t.up, '.git'), { recursive: true });
  assert.equal(t.run('--openui5', t.up).status, 0);
  assert.equal(t.lock()['sap.m/Foo'].commit, null);
  const off = t.run();
  assert.equal(off.status, 0, off.out);
  assert.match(off.out, /without git metadata/);
  const list = t.run('--list');
  assert.equal(list.status, 0, list.out);
});

test('drift: an edited archive is reported, not re-locked; an archive without an entry is locked', () => {
  const t = setup();
  const first = t.run('--openui5', t.up);
  assert.equal(first.status, 0, first.out);
  const entry = t.lock()['sap.m/Foo'];
  assert.equal(entry.commit, t.older);
  write(t.root, { 'ui5/sap.m/Foo/V.view.xml': `${V1}<!-- mine -->` });
  const r = t.run('--openui5', t.up);
  assert.equal(r.status, 1);
  assert.match(r.out, /sap\.m\/Foo no longer matches its lock/);
  assert.deepEqual(t.lock()['sap.m/Foo'], entry, 'the entry and its commit are kept');
  assert.equal(t.run().status, 1, 'the offline gate stays red');
  // today's files are an upstream state, so taking them by hand is accepted
  write(t.root, { 'ui5/sap.m/Foo/V.view.xml': V2 });
  assert.equal(t.run('--openui5', t.up).status, 0);
  assert.equal(t.lock()['sap.m/Foo'].commit, t.head);
});

test('drift: a blob git cannot read ends the run and deletes nothing', () => {
  const t = setup();
  // Aaa sorts first and could be refreshed: it must not be, half a run is worse than none
  commit(t.up, { [`${SAMPLE}/Aaa/manifest.json`]: manifest('V.view.xml'), [`${SAMPLE}/Aaa/V.view.xml`]: V2 });
  write(t.root, { 'ui5/sap.m/Aaa/manifest.json': manifest('V.view.xml'), 'ui5/sap.m/Aaa/V.view.xml': V1 });
  const only = '<View>\n\t<Switch enabled="false"/>\n</View>\n';
  commit(t.up, { [`${SAMPLE}/Foo/V.view.xml`]: only });
  const sha = git(t.up, 'rev-parse', `HEAD:${SAMPLE}/Foo/V.view.xml`);
  fs.rmSync(path.join(t.up, '.git/objects', sha.slice(0, 2), sha.slice(2)), { force: true });
  fs.rmSync(path.join(t.up, SAMPLE, 'Foo/V.view.xml'));
  const r = t.run('--openui5', t.up, '--refresh', 'sap.m/Aaa', 'sap.m/Foo');
  assert.equal(r.status, 1);
  assert.match(r.out, new RegExp(`cannot read blob ${sha} \\(.*Foo/V\\.view\\.xml\\)`));
  assert.ok(t.has('sap.m/Foo/V.view.xml'));
  assert.equal(fs.readFileSync(path.join(t.root, 'ui5/sap.m/Aaa/V.view.xml'), 'utf8'), V1);
});

test('drift: an argument mistake never ends as a green offline check', () => {
  const t = setup();
  assert.equal(t.run('--openui5', t.up).status, 0);
  for (const args of [
    ['--refresh', 'sap.m/Foo'], ['--refresh', 'nonsense/x'], ['--impact'], ['--openui5'], ['--openui5='],
    ['--openui5', t.up, '--refresh'], ['--list', 'fial'], ['--list', '--impact'], ['--frobnicate'], ['stray'],
    ['--openui5', t.up, '--refresh', 'sap.m/Nope'],
  ]) {
    const r = t.run(...args);
    assert.equal(r.status, 1, `${args.join(' ')}\n${r.out}`);
  }
  assert.equal(t.run('--list', 'fail').status, 0);
  assert.equal(t.run('--list').status, 0);
  // either order, and the = form
  const r = t.run('--refresh', 'sap.m/Foo', `--openui5=${t.up}`);
  assert.equal(r.status, 0, r.out);
  assert.match(r.out, /1 refreshed/);
  assert.equal(t.lock()['sap.m/Foo'].commit, t.head);
});

test('drift: a named unit that is gone upstream was not refreshed, and the run says so', () => {
  const t = setup();
  t.run('--openui5', t.up);
  git(t.up, 'rm', '-rq', `${SAMPLE}/Foo`);
  commit(t.up, { 'src/keep.txt': 'x' });
  const r = t.run('--openui5', t.up, '--refresh', 'sap.m/Foo');
  assert.equal(r.status, 1);
  assert.match(r.out, /sap\.m\/Foo is gone upstream/);
  assert.ok(t.has('sap.m/Foo/V.view.xml'));
});

test('impact: a gate that dies ends the run, it does not count as a pass', () => {
  const t = setup();
  const gate = (text) => write(t.root, Object.fromEntries(['structural-diff', 'data-fidelity', 'view-gates'].map((g) => [`scripts/${g}.mjs`, text])));
  gate('');
  assert.equal(t.run('--openui5', t.up, '--impact').status, 0);
  assert.equal(t.json('drift.json').drifted[0].impact.gates, 'pass');
  write(t.root, { 'scripts/structural-diff.mjs': 'import "./nope.mjs";' });
  const r = t.run('--openui5', t.up, '--impact');
  assert.equal(r.status, 1);
  assert.match(r.out, /structural_diff died/);
  // a gate that fails without naming a port is said, but is not fatal
  write(t.root, { 'scripts/structural-diff.mjs': 'console.log("no ports found"); process.exitCode = 1;' });
  const w = t.run('--openui5', t.up, '--impact');
  assert.equal(w.status, 0, w.out);
  assert.match(w.out, /warning — structural_diff failed without naming a port/);
});

/** Foo loads Data.json from the sibling sample Bar, and the archive keeps a copy in Foo. */
function withCopy(t, { script = 'toUrl("sap/m/sample/Bar")', listed = false, data = '{"a":1}' } = {}) {
  const foo = { [`${SAMPLE}/Foo/manifest.json`]: manifest('V.view.xml', 'C.controller.js', ...(listed ? ['Data.json'] : [])), [`${SAMPLE}/Foo/C.controller.js`]: script };
  const bar = { [`${SAMPLE}/Bar/manifest.json`]: manifest('Data.json'), [`${SAMPLE}/Bar/Data.json`]: data };
  commit(t.up, { ...foo, ...bar });
  write(t.root, Object.fromEntries(Object.entries({ ...foo, ...bar }).map(([k, v]) => [`ui5/sap.m/${k.slice(SAMPLE.length + 1)}`, v])));
  write(t.root, { 'ui5/sap.m/Foo/V.view.xml': V2, 'ui5/sap.m/Foo/Data.json': data });
}

test('copy: a file archived from a sibling sample is not drift and survives --refresh', () => {
  const t = setup();
  withCopy(t);
  assert.equal(t.run('--openui5', t.up).status, 0);
  assert.deepEqual(t.json('drift.json').drifted, []);
  assert.equal(t.lock()['sap.m/Foo'].commit, git(t.up, 'rev-parse', 'HEAD'), 'the copy no longer keeps the unit from matching a commit');
  assert.deepEqual(t.lock()['sap.m/Foo'].copies, { 'Data.json': 'sap.m/Bar' });

  // the rest of the unit moves: a refresh takes that and leaves the copy
  commit(t.up, { [`${SAMPLE}/Foo/V.view.xml`]: V1 });
  const r = t.run('--openui5', t.up, '--refresh', 'sap.m/Foo');
  assert.equal(r.status, 0, r.out);
  assert.equal(fs.readFileSync(path.join(t.root, 'ui5/sap.m/Foo/V.view.xml'), 'utf8'), V1);
  assert.ok(t.has('sap.m/Foo/Data.json'));

  // the sibling's data moves, and is refreshed there first: the copy follows its source
  commit(t.up, { [`${SAMPLE}/Bar/Data.json`]: '{"a":2}' });
  assert.equal(t.run('--openui5', t.up, '--refresh', 'sap.m/Bar').status, 0);
  assert.deepEqual(t.json('drift.json').drifted.map((d) => [d.unit, d.files]), [['sap.m/Foo', [{ file: 'Data.json', kind: 'data', change: 'changed', copyOf: 'sap.m/Bar' }]]]);
  assert.equal(t.run('--openui5', t.up, '--refresh', 'sap.m/Foo').status, 0);
  assert.equal(fs.readFileSync(path.join(t.root, 'ui5/sap.m/Foo/Data.json'), 'utf8'), '{"a":2}');

  // the offline digest covers it like any other file
  write(t.root, { 'ui5/sap.m/Foo/Data.json': '{"a":3}' });
  assert.equal(t.run().status, 1);
});

test('copy: a file is only taken for one when everything says so', () => {
  const removed = (t) => {
    assert.equal(t.run('--openui5', t.up).status, 0);
    return t.json('drift.json').drifted.flatMap((d) => d.files).filter((f) => f.change === 'removed').map((f) => f.file);
  };
  const plain = setup();
  withCopy(plain, { script: 'toUrl("sap/m/sample/Barn")' });
  assert.deepEqual(removed(plain), ['Data.json'], 'no script names the sibling');

  const listed = setup();
  withCopy(listed, { listed: true });
  assert.deepEqual(removed(listed), ['Data.json'], 'the archived manifest lists it');

  const held = setup();
  commit(held.up, { [`${SAMPLE}/Foo/Data.json`]: '{"a":1}' });
  git(held.up, 'rm', '-q', `${SAMPLE}/Foo/Data.json`);
  withCopy(held);
  assert.deepEqual(removed(held), ['Data.json'], 'upstream did hold it once');

  const other = setup();
  withCopy(other);
  write(other.root, { 'ui5/sap.m/Foo/Data.json': '{"a": 1}' });
  assert.deepEqual(removed(other), ['Data.json'], 'not the same bytes');
});
