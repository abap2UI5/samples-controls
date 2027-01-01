// Evidence is about a piece of code: the hash has to move when the class
// does something else and stay put when it only reads differently.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { codeHash, evidenceOf, evidenceLabel, statusOf } from '../lib/evidence.mjs';

const SRC = [
  '" @keywords a b',
  '" @origin sap.m.sample.X - https://example.invalid (evidence: live 2026-07-20 - run in a system)',
  'CLASS z2ui5_cl_smpc_app_001 DEFINITION PUBLIC.',
  '  METHOD view_display.',
  '* a full-line comment',
  '    view->ele( `Button`',
  '        )->a( n = `text` v = `Say "hi"` ). " trailing',
  '  ENDMETHOD.',
  'ENDCLASS.',
].join('\n');

test('codeHash: comments, indentation, blank lines and line ends do not count', () => {
  const reflowed = SRC
    .replace('(evidence: live 2026-07-20 - run in a system)', '(evidence: live 2026-07-20 - run in a system; code changed since)')
    .replace('* a full-line comment', '* another comment entirely\n')
    .replace('" trailing', '" reworded')
    .replace('        )->a(', '  )->a(')
    .replace(/\n/g, '\r\n');
  assert.equal(codeHash(reflowed), codeHash(SRC), 'the generated header may change without ageing the evidence it prints');
  assert.match(codeHash(SRC), /^[0-9a-f]{12}$/);
});

test('codeHash: a literal, an attribute or a statement does count - and a quote inside a literal is text', () => {
  assert.notEqual(codeHash(SRC.replace('Say "hi"', 'Say "ho"')), codeHash(SRC), 'a `"` inside a backtick literal starts no comment');
  assert.notEqual(codeHash(SRC.replace('n = `text`', 'n = `tooltip`')), codeHash(SRC));
  assert.notEqual(codeHash(SRC.replace('  ENDMETHOD.', '    client->view_display( view ).\n  ENDMETHOD.')), codeHash(SRC));
});

test('evidenceOf / statusOf / evidenceLabel: what is known, and whether it is old', () => {
  const now = codeHash(SRC);
  const none = { evidence: {} };
  const read = { evidence: { read: { date: '2026-08-13', code: now } } };
  const live = { evidence: { read: { date: '2026-08-13', code: 'aaaaaaaaaaaa' }, live: { date: '2026-11-15', scope: 'collective', code: now } } };
  const old = { evidence: { live: { date: '2026-07-20', scope: 'port', code: 'aaaaaaaaaaaa' } } };

  assert.deepEqual([none, read, live, old].map(statusOf), ['generated', 'reviewed', 'checked', 'checked'], 'the ladder word is derived, and staleness does not lower it');
  assert.equal(evidenceOf(live, SRC).live.stale, false);
  assert.equal(evidenceOf(live, SRC).read.stale, true);
  assert.equal(evidenceOf(old, null).live.stale, false, 'without the source nothing is called stale');

  assert.equal(evidenceLabel(evidenceOf(none, SRC), false), 'no evidence - machine-written, not read against the original · e2e boot only');
  assert.equal(evidenceLabel(evidenceOf(read, SRC)), 'read 2026-08-13');
  assert.equal(evidenceLabel(evidenceOf(live, SRC), false), 'live 2026-11-15 (collective) · e2e boot only');
  assert.equal(evidenceLabel(evidenceOf(old, SRC), true), 'live 2026-07-20 · code changed since · e2e interaction');
});
