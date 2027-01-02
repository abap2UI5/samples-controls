/*
 * data-fidelity: what the table comparison must not let through. Each test
 * seeds one port of the fixture corpus from one mock and changes one thing.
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
const CLS = 'z2ui5_cl_smpc_app_002';

const MOCK = [
  { Name: 'Notebook 15', City: 'Hamburg', Unit: 'KG', Price: 956, Sold: true },
  { Name: 'Notebook 17', City: 'Berlin', Unit: 'KG', Price: 1249.5, Sold: false },
  { Name: 'Notebook 18', City: 'Bremen', Unit: 'G', Price: 0, Sold: true },
  { Name: 'Notebook 19', City: 'Kiel', Unit: 'KG', Price: 1650, Sold: false },
  { Name: 'Vault', City: 'Ulm', Unit: 'G', Price: 299, Sold: false },
];
const ROWS = [
  "( name = `Notebook 15` city = `Hamburg` unit = `KG` price = '956' sold = abap_true )",
  '( name = `Notebook 17` city = `Berlin` unit = `KG` price = `1249.50` )',
  '( name = `Notebook 18` city = `Bremen` unit = `G` sold = abap_true )',
  '( name = `Notebook 19` city = `Kiel` unit = `KG` price = 1650 sold = abap_false )',
  "( name = `Vault` city = `Ulm` unit = `G` price = '299' )",
];
const table = (rows) => `t_prod = VALUE #(\n      ${rows.join('\n      ')} ).`;
const split = (...parts) => parts
  .map((rows, i) => `t_prod = VALUE #( ${i ? 'BASE t_prod' : ''}\n      ${rows.join('\n      ')} ).`).join('\n\n    ');
const edit = (i, from, to) => {
  assert.ok(ROWS[i].includes(from), `row ${i} has ${from}`);
  return ROWS.map((r, n) => (n === i ? r.replace(from, to) : r));
};

/** The findings of the gate for a port whose model_init holds `code`. */
function check(code, { mock = MOCK, deviations = [] } = {}) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'demokit-data-fidelity-'));
  try {
    fs.cpSync(path.join(HERE, 'fixtures', 'repo'), root, { recursive: true });
    fs.cpSync(path.join(REPO, 'scripts', 'lib'), path.join(root, 'scripts', 'lib'), { recursive: true });
    fs.copyFileSync(path.join(REPO, 'scripts', 'data-fidelity.mjs'), path.join(root, 'scripts', 'data-fidelity.mjs'));
    fs.writeFileSync(path.join(root, 'ui5', 'sap.m', 'FixtureBad', 'data.json'), JSON.stringify({ ProductCollection: mock }));
    fs.writeFileSync(path.join(root, 'src', '01', `${CLS}.clas.abap`),
      `CLASS ${CLS} IMPLEMENTATION.\n\n  METHOD model_init.\n\n    ${code}\n\n  ENDMETHOD.\n\nENDCLASS.\n`);
    const metaFile = path.join(root, 'meta', `${CLS}.json`);
    fs.writeFileSync(metaFile, JSON.stringify({ ...JSON.parse(fs.readFileSync(metaFile, 'utf8')), deviations }));
    const r = spawnSync(process.execPath, [path.join(root, 'scripts', 'data-fidelity.mjs')], { encoding: 'utf8' });
    assert.equal(r.stderr, '');
    return r.stdout.split('\n').filter((l) => l.startsWith(`ERROR ${CLS}`)).map((l) => l.slice(`ERROR ${CLS}: `.length));
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
}
const only = (found, re) => {
  assert.equal(found.length, 1, found.join('\n') || 'no finding');
  assert.match(found[0], re);
};

test('a full inline passes, however its numbers and its defaults are written', () => {
  assert.deepEqual(check(table(ROWS)), []);
});

test('a value the mock has and the row drops or empties is a difference', () => {
  only(check(table(edit(1, 'city = `Berlin` ', ''))), /^table row 2 field `city` = nothing but the mock ProductCollection row has "Berlin"/);
  only(check(table(edit(1, '`Berlin`', '``'))), /^table row 2 field `city` = nothing/);
  only(check(table(edit(4, "price = '299' ", ''))), /^table row 5 field `price` = nothing .* has 299 /);
  only(check(table(edit(2, 'sold = abap_true ', ''))), /^table row 3 field `sold` = nothing .* has true /);
  // present, but not readable here: nothing to compare, and not missing
  assert.deepEqual(check(table(edit(1, '`Berlin`', 'city_default( )'))), []);
  // a field no row seeds is one the view does not need
  assert.deepEqual(check(table(ROWS.map((r) => r.replace(/unit = `\w+` /, '')))), []);
});

test('numbers and flags are compared by value', () => {
  only(check(table(edit(0, "'956'", "'99999'"))), /^table row 1 field `price` = "99999" but .* has 956 /);
  only(check(table(edit(3, '1650', '1560'))), /^table row 4 field `price` = 1560 but/);
  only(check(table(edit(3, 'abap_false', 'abap_true'))), /^table row 4 field `sold` = true but/);
  assert.deepEqual(check(table(edit(0, "'956'", "'99999'")),
    { deviations: [{ type: 'NOTE', target: ['data:price'], what: 'x' }] }), []);
});

test('an assignment between the rows holds for the rows after it', () => {
  const plain = ROWS.map((r) => r.replace(/unit = `\w+` /, ''));
  const mock = MOCK.map((r) => ({ ...r, Unit: 'KG' }));
  assert.deepEqual(check(`t_prod = VALUE #( unit = \`KG\`\n      ${plain.join('\n      ')} ).`, { mock }), []);
  assert.equal(check(`t_prod = VALUE #( unit = \`LB\`\n      ${plain.join('\n      ')} ).`, { mock }).length, 5);
});

test('a table seeded in several statements is compared as one', () => {
  // the last statement carries one row, which alone is no table
  assert.deepEqual(check(split(ROWS.slice(0, 2), ROWS.slice(2, 4), ROWS.slice(4))), []);
  const wrong = edit(2, '`Notebook 18`', '`Notebook 17`');
  only(check(split(wrong.slice(0, 2), wrong.slice(2))), /^table row 3 field `name` = "Notebook 17" but the mock ProductCollection row has "Notebook 18"/);
  only(check(split(ROWS.slice(0, 2), ROWS.slice(3))), /^a table seeds 4 of the 5 rows of the mock ProductCollection — a row is missing/);
  // cut off at the end is a lost row here, too
  only(check(split(ROWS.slice(0, 2), ROWS.slice(2, 4))), /^a table seeds 4 of the 5 rows/);
  assert.deepEqual(check(split(ROWS.slice(0, 2), ROWS.slice(2, 4)),
    { deviations: [{ type: 'NOTE', target: ['data:ProductCollection'], what: 'x' }] }), []);
  // the same target filled anew is another table, not a continuation
  assert.deepEqual(check(`${table(ROWS)}\n    ${table(ROWS)}`), []);
});

test('a subset holds whole rows of the mock, in one run', () => {
  assert.deepEqual(check(table(ROWS.slice(0, 3))), [], 'the first n rows are what a size limit shows');
  // Berlin exists in the mock, in another row
  only(check(table(edit(0, '`Hamburg`', '`Berlin`').slice(0, 3))), /^table row 1 field `city` = "Berlin" but the closest row of the mock ProductCollection has "Hamburg"/);
  only(check(table([ROWS[0], ROWS[2], ROWS[3]])), /^a table seeds 3 of the 5 rows of the mock ProductCollection and they are not a contiguous run of it/);
});

test('a comment neither hides a table nor adds a row', () => {
  const wrong = table(edit(0, '`Notebook 15`', '`Invented 15`'));
  const re = /^table row 1 field `name` = "Invented 15" but the mock/;
  only(check(wrong), re);
  only(check(`" the original guards this with \`if (x\n    ${wrong}`), re);
  const noted = [ROWS[0], '" the next one (Berlin) ( sic )\n     ', ...ROWS.slice(1)];
  assert.deepEqual(check(table(noted)), []);
  only(check(table([ROWS[0], '" ( sic )\n     ', ...edit(1, '`Berlin`', '`Kiel`').slice(1)])), /^table row 2 field `city` = "Kiel" but the mock/);
});

test('an asset on the wrong host is reported although the right host came first', () => {
  const mock = [{ Image: 'test-resources/sap/m/images/a.jpg' }];
  const url = (host) => `\`https://${host}/test-resources/sap/m/images/a.jpg\``;
  assert.deepEqual(check(`x = ${url('sdk.openui5.org')}.`, { mock }), []);
  const bad = url('sapui5.hana.ondemand.com');
  only(check(`x = ${url('sdk.openui5.org')}.\n    y = ${bad}.\n    z = ${bad}.`, { mock }), /^asset on a non-OpenUI5 host \(sapui5\.hana\.ondemand\.com\)/);
});
