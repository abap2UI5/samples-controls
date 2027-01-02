// Three ways evidence used to be overstated: a lost id vouched for by a
// field of the same name, a --stale list that looked at one kind only, and a
// stamp that recorded something else than it was told.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'fs';
import os from 'os';
import path from 'path';
import { spawnSync } from 'child_process';
import { fileURLToPath } from 'url';
import { codeHash, isCalendarDate, isFutureDate } from '../lib/evidence.mjs';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const SCRIPTS = path.join(HERE, '..');

// the fixture corpus (two ports) with the script under test next to it
function withRoot(script, fn) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'demokit-evidence-'));
  try {
    fs.cpSync(path.join(HERE, 'fixtures', 'repo'), root, { recursive: true });
    fs.cpSync(path.join(SCRIPTS, 'lib'), path.join(root, 'scripts', 'lib'), { recursive: true });
    fs.copyFileSync(path.join(SCRIPTS, script), path.join(root, 'scripts', script));
    const metaFile = (n) => path.join(root, 'meta', `z2ui5_cl_smpc_app_00${n}.json`);
    fn({
      root,
      run: (...args) => {
        const r = spawnSync(process.execPath, [path.join(root, 'scripts', script), ...args], { encoding: 'utf8' });
        return { code: r.status, out: r.stdout, err: r.stderr };
      },
      read: (n) => JSON.parse(fs.readFileSync(metaFile(n), 'utf8')),
      raw: () => [1, 2].map((n) => fs.readFileSync(metaFile(n), 'utf8')).join('\n'),
      edit: (n, change) => {
        const m = JSON.parse(fs.readFileSync(metaFile(n), 'utf8'));
        change(m);
        fs.writeFileSync(metaFile(n), `${JSON.stringify(m, null, 2)}\n`);
      },
      hash: (n) => codeHash(fs.readFileSync(path.join(root, JSON.parse(fs.readFileSync(metaFile(n), 'utf8')).file), 'utf8')),
    });
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
}

test('structural-diff: only an id the port sets keeps an id, not a field or a reference of that name', () => {
  withRoot('structural-diff.mjs', ({ root, run, read, edit }) => {
    edit(2, (m) => { m.structural_diff = { skip: true, reason: 'fixture: out of this test' }; });
    const view = path.join(root, 'ui5', 'sap.m', 'FixtureGood', 'V.view.xml');
    fs.writeFileSync(view, fs.readFileSync(view, 'utf8').replace('<Text text="{name}"', '<Text id="country" text="{name}"'));
    // the id ATTRIBUTE missing on every Text is a finding of its own; declare it
    edit(1, (m) => { m.deviations.push({ type: 'NOTE', target: ['view:Text.id'], what: 'fixture' }); });
    const file = path.join(root, read(1).file);
    const src = fs.readFileSync(file, 'utf8');
    for (const [what, text] of [
      ['a field', '    DATA country TYPE string.\n'],
      ['a comment', '* the country field\n'],
      ['a dangling reference', '*\n    DATA(x) = `country`.\n'],
    ]) {
      fs.writeFileSync(file, src + text);
      const r = run('--strict');
      assert.equal(r.code, 1, `${what} named like the lost id must not vouch for it`);
      assert.match(r.out, /absent from the port and undeclared: country /);
    }
    // the id set on the control itself is what keeps it
    edit(1, (m) => { m.deviations.pop(); });
    const kept = src.replace(/(->\s*(?:ele|tag)\(\s*(?:n\s*=\s*)?`Text`[^\n]*\n)/, '$1    )->a( n = `id` v = `country`\n');
    assert.notEqual(kept, src, 'the fixture port builds a Text');
    fs.writeFileSync(file, kept);
    const r = run('--strict');
    assert.equal(r.code, 0, r.out);
  });
});

test('evidence --stale: lists either kind and names the old one; live|read narrows it', () => {
  withRoot('evidence.mjs', ({ run, edit, hash }) => {
    const old = 'aaaaaaaaaaaa';
    // run on today's code, read on an older one - the case the list left out
    edit(1, (m) => { m.evidence = { read: { date: '2026-08-13', code: old }, live: { date: '2026-11-15', scope: 'collective', code: hash(1) } }; });
    edit(2, (m) => { m.evidence = { read: { date: '2026-08-14', code: old }, live: { date: '2026-07-20', scope: 'port', code: old } }; });
    const list = (...a) => run('--stale', ...a).out.split('\n').filter((l) => l.startsWith('z2ui5_')).map((l) => `${l.split('\t')[0].slice(-3)} ${l.split('\t')[2]}`);
    assert.deepEqual(list(), ['001 stale: read 2026-08-13', '002 stale: live 2026-07-20, read 2026-08-14']);
    assert.deepEqual(list('live'), ['002 stale: live 2026-07-20']);
    assert.deepEqual(list('read'), ['001 stale: read 2026-08-13', '002 stale: read 2026-08-14']);
    // the narrowed lists are as long as the tallies of the same run say
    const tally = run().out;
    assert.match(tally, new RegExp(`; ${list('live').length} on code that changed since\\)`));
    assert.match(tally, new RegExp(`\\(${list('read').length} changed since\\)`));
    for (const bad of [['--stale', 'both'], ['--stale', 'live', 'read'], ['--stale=live'], ['stale']]) assert.equal(run(...bad).code, 1, bad.join(' '));
  });
});

test('evidence stamp: a call it does not fully understand writes nothing', () => {
  withRoot('evidence.mjs', ({ run, raw }) => {
    const before = raw();
    const tomorrow2 = new Date(Date.now() + 2 * 86400000).toISOString().slice(0, 10);
    for (const [args, message] of [
      [['001', 'live', '--scope=collective'], /unknown option --scope=collective/],
      [['001', 'live', '--notes', 'x'], /unknown option --notes/],
      [['001', 'live', '--note'], /--note needs a value/],
      [['001', 'live', '--note', '--date', '2026-08-01'], /--note needs a value/],
      [['001', 'live', '--date', '2026-08-01', '--date', '2026-08-02'], /given twice/],
      [['001', 'live', '--scope', 'all'], /--scope is one of/],
      [['001', 'read', '--note', 'checked tab order'], /--note belongs to live/],
      [['001', 'read', '--scope', 'port'], /--scope belongs to live/],
      [['001', 'live', '--date', '2026-13-45'], /not a calendar day/],
      [['001', 'live', '--date', tomorrow2], /in the future/],
      [['001', 'read', 'live'], /one kind per call/],
      [['001', '999', 'read'], /no sidecar for z2ui5_cl_smpc_app_999/],
      [['001'], /usage:/],
      [['read'], /name at least one class/],
    ]) {
      const r = run('stamp', ...args);
      assert.equal(r.code, 1, args.join(' '));
      assert.match(r.err, message, args.join(' '));
      assert.equal(raw(), before, `${args.join(' ')}: a failed call changes no file`);
    }
  });
});

test('evidence stamp: what was said is what is recorded', () => {
  withRoot('evidence.mjs', ({ run, read, hash }) => {
    // a note that is exactly a kind stays a note, wherever it stands
    assert.equal(run('stamp', '--note', 'read', '--scope', 'collective', '--date', '2026-08-01', '1', 'z2ui5_cl_smpc_app_002', 'live').code, 0);
    for (const n of [1, 2]) assert.deepEqual(read(n).evidence.live, { date: '2026-08-01', scope: 'collective', code: hash(n), note: 'read' });
    assert.equal(run('stamp', '1', 'read', '--date', '2026-08-02').code, 0);
    assert.deepEqual(Object.keys(read(1).evidence), ['read', 'live'], 'read stands before live');
    assert.deepEqual(read(1).evidence.read, { date: '2026-08-02', code: hash(1) });
  });
});

test('isCalendarDate / isFutureDate', () => {
  for (const d of ['2026-08-13', '2028-02-29']) assert.equal(isCalendarDate(d), true, d);
  for (const d of ['2026-13-45', '2026-02-30', '2027-02-29', '2026-8-1', '', undefined, 20260813]) assert.equal(isCalendarDate(d), false, String(d));
  const noon = Date.parse('2026-08-13T12:00:00Z');
  assert.equal(isFutureDate('2026-08-14', noon), false, 'already that day east of UTC');
  assert.equal(isFutureDate('2026-08-15', noon), true);
});
