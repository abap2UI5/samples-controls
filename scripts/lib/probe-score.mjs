// What scripts/holdout-probe.mjs `score` has to know before it may call a
// port green: is the sidecar the generator wrote one the gates can read, and
// did each gate reach its own end? A gate that throws halfway has measured
// nothing, and every port it did not get to looks clean.

const isObject = (v) => typeof v === 'object' && v !== null && !Array.isArray(v);

/**
 * Why a generated sidecar cannot go into the worktree, or null when it can.
 * Only the shape the gates iterate over blindly - what it SAYS is theirs to
 * judge.
 */
export function sidecarProblem(text) {
  let side;
  try { side = JSON.parse(text); } catch (e) { return `invalid JSON - ${e.message}`; }
  if (!isObject(side)) return 'not a JSON object';
  if (!Array.isArray(side.deviations)) return '"deviations" is not an array';
  if (!side.deviations.every(isObject)) return '"deviations" holds an entry that is not an object';
  return null;
}

/** The closing line of each gate - printed after the last port, findings or not. */
export const GATE_DONE = {
  abaplint: /^abaplint: \d+ issue/m,
  chains: /^abap2ui5-linter: \d+ files/m,
  pattern_lint: /^pattern-lint: \d+ error/m,
  validate_meta: /^validate-meta: \d+ sidecars/m,
  structural_diff: /^\d+ ports checked, /m,
  data_fidelity: /^data-fidelity: \d+ ports checked/m,
  view_gates: /^view-gates: \d+ ports/m,
};

/* `prepare` takes ported hold-out samples out of the tree, so their numbers
 * are missing in every probe - no port's finding and no news. */
const EXPECTED = { validate_meta: /^ERROR port numbering has a gap at/ };

/** Did a failing gate report an error that is neither expected nor a probe port's? */
export function isUnattributed(id, { status, output }, named) {
  if (status === 0 || named > 0) return false;
  const expected = EXPECTED[id];
  if (!expected) return true;
  const errors = output.split('\n').filter((l) => /^ERROR /.test(l));
  return !errors.length || errors.some((l) => !expected.test(l));
}
