// e2e-smoke's selection and overlay check, check-atc's scan, and the port
// behaviour those two cannot see: what a handler does with state left over from
// an earlier event.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { unknownOnly } from '../lib/e2e-select.mjs';
import { fatalOverlay, runInteraction } from '../lib/e2e-overlay.mjs';
import { existing, portsToRun } from '../e2e-changed.mjs';
import { scan } from '../check-atc.mjs';

const REPO = path.join(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const rules = (source) => scan(source).map((f) => `${f.rule}:${f.line}`);

/* ------------------------------------------------------------- e2e-smoke */

test('e2e-select: an --only entry that names no app is reported, a short one is not', () => {
  const classes = ['z2ui5_cl_smpc_app_071', 'z2ui5_cl_smpc_demo_001'];
  assert.deepEqual(unknownOnly(['071', 'z2ui5_cl_smpc_demo_001'], classes), []);
  assert.deepEqual(unknownOnly(['071', 'z2ui5_cl_smpc_app_0071', '999'], classes), ['z2ui5_cl_smpc_app_0071', '999']);
  assert.deepEqual(unknownOnly(null, classes), []);
});

test('e2e-smoke: an unknown --only class exits 2 and is named, before a backend is looked for', () => {
  const r = spawnSync(process.execPath, [path.join(REPO, 'scripts', 'e2e-smoke.mjs'), '--strict', '--only', '001,z2ui5_cl_smpc_app_0071'], { encoding: 'utf8', cwd: REPO });
  assert.equal(r.status, 2, r.stdout + r.stderr);
  assert.match(r.stderr, /z2ui5_cl_smpc_app_0071/);
  assert.doesNotMatch(r.stderr, /\b001\b/);
});

const fakePage = (texts) => {
  const body = { text: texts };
  return {
    body,
    evaluate: async () => { if (body.text === null) throw new Error('Target closed'); return body.text; },
    waitForTimeout: async () => {},
  };
};
const OVERLAY = 'Unexpected Error Occurred\n: boom';

test('e2e-overlay: an app that dies on the event an interaction fires fails', async () => {
  const page = fakePage('Saved');
  assert.deepEqual(await runInteraction(page, async () => {}), []);
  const errs = await runInteraction(page, async () => { page.body.text = `Saved ${OVERLAY}`; });
  assert.equal(errs.length, 1);
  assert.match(errs[0], /fatal overlay after the interaction: Unexpected Error Occurred : boom/);
});

test('e2e-overlay: a timeout caused by the overlay is reported as the overlay, any other failure as itself', async () => {
  const page = fakePage('');
  const died = await runInteraction(page, async () => { page.body.text = OVERLAY; throw new Error('the row: not visible'); });
  assert.match(died[0], /fatal overlay/);
  const plain = await runInteraction(fakePage('fine'), async () => { throw new Error('the row: not visible\nstack'); });
  assert.deepEqual(plain, ['boot: the row: not visible']);
});

test('e2e-overlay: an overlay the boot already reported is not reported twice, a closed page is no overlay', async () => {
  assert.deepEqual(await runInteraction(fakePage(OVERLAY), async () => {}, { booted: 'seen' }), []);
  assert.equal(await fatalOverlay(fakePage(null)), null);
});

/* ----------------------------------------------------------- e2e-changed */

test('e2e-changed: a deleted port is not handed to the smoke, an existing one is', () => {
  assert.deepEqual(existing(['z2ui5_cl_smpc_app_001', 'z2ui5_cl_smpc_app_002'], ['/x/src/01/01/z2ui5_cl_smpc_app_002.clas.abap']), ['z2ui5_cl_smpc_app_002']);
  const r = spawnSync(process.execPath, [path.join(REPO, 'scripts', 'e2e-changed.mjs'),
    'src/01/01/z2ui5_cl_smpc_app_99999.clas.abap', 'meta/z2ui5_cl_smpc_app_001.json'], { encoding: 'utf8', cwd: REPO });
  assert.equal(r.stdout.trim(), 'z2ui5_cl_smpc_app_001');
});

test('e2e-changed: the overlay module reaches every port', () => {
  assert.equal(portsToRun(['scripts/lib/e2e-overlay.mjs']).all, true);
});

/* ------------------------------------------------------------- check-atc */

test('check-atc: a SELECT without WHERE, unless the statement itself carries the pseudo-comment', () => {
  assert.deepEqual(rules('SELECT * FROM t000\n  INTO TABLE @lt.\n'), ['nowhere:1']);
  assert.deepEqual(rules('SELECT * FROM t000 INTO TABLE @lt. "#EC CI_NOWHERE\n'), []);
  assert.deepEqual(rules('SELECT * FROM t000 "#EC CI_NOWHERE\n  INTO TABLE @lt.\n'), []);
  assert.deepEqual(rules('SELECT * FROM t000 INTO TABLE @lt WHERE a = 1.\n'), []);
  assert.deepEqual(rules('SELECT * FROM a INTO TABLE @x. "#EC CI_NOWHERE\n\nSELECT * FROM b INTO TABLE @y.\n'), ['nowhere:3'], 'not inherited from the statement before');
});

test('check-atc: sy-subrc after a plain ASSIGN, never after ASSIGN COMPONENT or a statement that sets it', () => {
  assert.deepEqual(rules('ASSIGN lr->* TO <fs>.\nIF sy-subrc = 0.\nENDIF.\n'), ['subrc_after_assign:2']);
  assert.deepEqual(rules('ASSIGN\n  COMPONENT `A` OF STRUCTURE s TO <fs>.\nIF sy-subrc = 0.\nENDIF.\n'), []);
  assert.deepEqual(rules('ASSIGN lr->* TO <fs>.\nREAD TABLE t INDEX 1 INTO s.\nIF sy-subrc = 0.\nENDIF.\n'), []);
});

test('check-atc: two statements on one line are two', () => {
  assert.deepEqual(rules('ASSIGN lr->* TO <fs>. IF sy-subrc = 0.\nENDIF.\n'), ['subrc_after_assign:1']);
  assert.deepEqual(rules('\nx = 1. SELECT * FROM t000 INTO TABLE @lt.\n'), ['nowhere:2']);
  assert.deepEqual(rules('x = `a. SELECT b`. " SELECT c.\n* SELECT d.\n'), [], 'a literal and a comment hold no statement');
});

test('check-atc: the scratch classes of src/zz_dev are not scanned', () => {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'atc-'));
  try {
    fs.cpSync(path.join(REPO, 'scripts'), path.join(root, 'scripts'), { recursive: true });
    fs.mkdirSync(path.join(root, 'src', 'zz_dev'), { recursive: true });
    fs.mkdirSync(path.join(root, 'src', '01'), { recursive: true });
    const bad = 'SELECT * FROM t000 INTO TABLE @lt.\n';
    fs.writeFileSync(path.join(root, 'src', 'zz_dev', 'zcl_x.clas.abap'), bad);
    const atc = () => spawnSync(process.execPath, [path.join(root, 'scripts', 'check-atc.mjs')], { encoding: 'utf8' });
    assert.equal(atc().status, 0);
    fs.writeFileSync(path.join(root, 'src', '01', 'zcl_y.clas.abap'), bad);
    const r = atc();
    assert.equal(r.status, 1);
    assert.match(r.stderr, /\[nowhere\] src\/01\/zcl_y\.clas\.abap:1/);
    assert.doesNotMatch(r.stderr, /zz_dev/);
  } finally { fs.rmSync(root, { recursive: true, force: true }); }
});

/* ----------------------------------------------------------------- ports */

const port = (rel) => fs.readFileSync(path.join(REPO, 'src', rel), 'utf8');
const method = (source, name) => new RegExp(`^  METHOD ${name}\\.[^]*?^  ENDMETHOD\\.`, 'm').exec(source)[0];

test('app 362: sort_apply handles every key the SORT event can store', () => {
  const source = port('01/02/z2ui5_cl_smpc_app_362.clas.abap');
  const keys = [...source.matchAll(/`sortProperty`\s+v = `(\w+)`/g)].map((m) => m[1]);
  assert.equal(keys.length, 4);
  const apply = method(source, 'sort_apply');
  for (const key of keys.filter((k) => k !== 'NAME')) assert.match(apply, new RegExp(`WHEN \`${key}\``), key);
});

test('app 574: a product added during a search goes through the query', () => {
  const source = port('02/01/z2ui5_cl_smpc_app_574.clas.abap');
  const add = /WHEN `ADD_ROW`\.[^]*?ENDCASE/.exec(source)[0];
  assert.doesNotMatch(add, /INTO TABLE t_rows/);
  assert.match(add, /rows_filter\( \)/);
});

test('apps 535 and 560: discarding the payment step clears both passed flags', () => {
  for (const rel of ['01/01/z2ui5_cl_smpc_app_535.clas.abap', '01/04/z2ui5_cl_smpc_app_560.clas.abap']) {
    const branch = /IF pending_discard = `PaymentTypeStep`\.[^]*?ELSE\./.exec(port(rel))[0];
    assert.match(branch, /payment_passed\s*= abap_false/, rel);
    assert.match(branch, /billing_passed\s*= abap_false/, rel);
  }
});

test('the DynamicSideContent ports enable the Toggle button at load on breakpoint S', () => {
  for (const n of ['138', '267', '269', '344']) {
    assert.match(port(`01/02/z2ui5_cl_smpc_app_${n}.clas.abap`), /_bind\( toggle_enabled \) \} \\\|\\\| \$\\\{device>\/resize\/width\\\} <= 720/, n);
  }
});
