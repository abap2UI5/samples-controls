// check-upstream-drift --impact: one verdict per drifted unit from "these
// classes fail once today's originals are laid over the archive".
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { assignImpact, judged, newFindings } from '../lib/drift-impact.mjs';

const A = 'z2ui5_cl_smpc_app_001';
const B = 'z2ui5_cl_smpc_app_002';
const C = 'z2ui5_cl_smpc_app_003';

test('impact: a unit fails through its own port or one that lists a file of it, and passes otherwise', () => {
  const drifted = [
    { unit: 'sap.m/Switch', kind: 'sample', ports: [A], files: [] },
    { unit: 'sap.m/Table', kind: 'sample', ports: [B], usedBy: [C], files: [] },
    { unit: 'sap.m/Quiet', kind: 'sample', ports: [B], files: [] },
  ];
  const counts = assignImpact(drifted, new Map([[A, ['structural_diff']], [C, ['data_fidelity', 'view_gates']]]), new Map());
  assert.deepEqual(drifted[0].impact, { gates: 'fail', failing: { [A]: ['structural_diff'] } });
  // charged through the port that borrows its file, not through its own
  assert.deepEqual(drifted[1].impact, { gates: 'fail', failing: { [C]: ['data_fidelity', 'view_gates'] } });
  assert.deepEqual(drifted[2].impact, { gates: 'pass' });
  assert.deepEqual(counts, { fail: 2, pass: 1, unjudged: 0, portsFailing: 2 });
});

test('impact: a mock is charged what fails in ITS pass, and a sample is not charged for the mock', () => {
  const drifted = [
    { unit: 'mock/products.json', kind: 'mock', ports: [], files: [] },
    { unit: 'sap.m/List', kind: 'sample', ports: [A], files: [] },
  ];
  const counts = assignImpact(drifted, new Map(), new Map([[A, ['data_fidelity']]]));
  assert.deepEqual(drifted[0].impact, { gates: 'fail', failing: { [A]: ['data_fidelity'] } });
  assert.deepEqual(drifted[1].impact, { gates: 'pass' });
  assert.equal(counts.portsFailing, 1);
});

test('impact: a demo app and a unit gone upstream are not judged, and a stale verdict is dropped', () => {
  const drifted = [
    { unit: 'demoapps/sap.m/cart', kind: 'demoapp', ports: ['z2ui5_cl_smpc_demo_004'], files: [], impact: { gates: 'pass' } },
    { unit: 'sap.m/Gone', kind: 'sample', gone: true, ports: [A], files: [] },
  ];
  assert.equal(judged(drifted[0]), false);
  const counts = assignImpact(drifted, new Map([[A, ['structural_diff']]]), new Map());
  assert.equal(drifted[0].impact, undefined);
  assert.equal(drifted[1].impact, undefined);
  assert.deepEqual(counts, { fail: 0, pass: 0, unjudged: 2, portsFailing: 0 });
});

test('impact: a finding the untouched copy already had is not the drift\'s', () => {
  const before = new Map([[A, ['view_gates']]]);
  const after = new Map([[A, ['view_gates', 'structural_diff']], [B, ['data_fidelity']]]);
  assert.deepEqual([...newFindings(before, after)], [[A, ['structural_diff']], [B, ['data_fidelity']]]);
  assert.equal(newFindings(before, before).size, 0);
});
