// The hold-out probe's number is "findings per port", read off gate output
// that was written for people. These are the three shapes it has to read.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { attribute, capture } from '../lib/probe-attribute.mjs';

test('attribute: a finding line that names its own file (abaplint)', () => {
  const out = [
    'src/01/01/z2ui5_cl_smpc_app_694.clas.abap[1, 1]    - Expected ENDMETHOD (structure) [E]',
    'src/01/01/z2ui5_cl_smpc_app_694.clas.abap[30, 3]   - Statement does not exist (parser_error) [E]',
    'src/02/01/z2ui5_cl_smpc_app_689.clas.abap[673, 48] - Contains non 7 bit ascii character (7bit_ascii) [E]',
    'abaplint: 3 issue(s) found, 1443 file(s) analyzed',
  ].join('\n');
  const n = attribute(out, /\.clas\.abap\[\d+, \d+\]/);
  assert.deepEqual([...n], [['z2ui5_cl_smpc_app_694', 2], ['z2ui5_cl_smpc_app_689', 1]]);
});

test('attribute: a block per port - the header names the class, the findings do not (structural-diff)', () => {
  const out = [
    'z2ui5_cl_smpc_app_694 (sap.m.sample.ViewSettingsDialog):',
    '  ! UNDECLARED  control extra  ViewSettingsItem: original 38 vs port 41',
    'z2ui5_cl_smpc_app_695 (sap.m.sample.Wizard):',
    '  ! UNDECLARED  control missing  Toolbar: original 4 vs port 0',
    '    declared  binding value  Text.text: original {/a} vs port `b`',
    '  ! UNDECLARED  attr missing  Link.ariaLabelledBy',
    '',
    '682 ports checked, 358 with structural diffs, 3 undeclared differences',
    '  ! UNDECLARED  a line under a summary belongs to nobody',
  ].join('\n');
  const n = attribute(out, /^\s+! UNDECLARED|! STALE|original id\(s\) absent/);
  assert.deepEqual([...n], [['z2ui5_cl_smpc_app_694', 1], ['z2ui5_cl_smpc_app_695', 2]]);
});

test('attribute: advisory lines that name a class are not findings, and 69 is not 694', () => {
  const out = [
    'pass  z2ui5_cl_smpc_app_694  (1 doc(s))',
    '  · src/01/01/z2ui5_cl_smpc_app_694.clas.abap:40 — xmlns:core is declared but unused - a stale declaration',
    'FAIL  z2ui5_cl_smpc_app_69',
    'ERROR port numbering has a gap at 098',
  ].join('\n');
  assert.deepEqual([...attribute(out, /^FAIL\b/)], [['z2ui5_cl_smpc_app_69', 1]]);
  assert.deepEqual([...attribute(out, /^ERROR /)], [], 'an error that names no port is nobody\'s');
});

test('capture: a long report from a process that exits right after printing arrives whole', () => {
  // 400 KB and process.exit( ) - over a pipe this is cut at a point that
  // depends on timing; the gates end exactly like this
  const script = 'for (let i = 0; i < 4000; i++) console.log(String(i).padStart(99, "x")); console.error("last"); process.exit(3);';
  const r = capture(process.execPath, ['-e', script]);
  const lines = r.output.trimEnd().split('\n');
  assert.equal(r.status, 3);
  assert.equal(lines.length, 4001);
  assert.equal(lines[4000], 'last');
});
