// Whose failure is it? check-upstream-drift --impact lays today's originals
// over a copy of the archive and runs the fidelity gates; this turns "these
// classes fail now" into one verdict per drifted unit.
//
//   fail  a port of the unit (or one that lists a file of it in its manifest)
//         is named by a gate - with the class and the gates
//   pass  none is: the gates read no difference between the two originals
//
// A mock file has no port of its own, so it is laid over in a pass of its
// own and every class failing in THAT pass is charged to it. A demo app and a
// unit that is gone upstream are not judged: the first has its own gate
// (check:apps reads no archive), the second has nothing to lay over.

const collate = (a, b) => (a < b ? -1 : a > b ? 1 : 0);

export const judged = (d) => !d.gone && d.kind !== 'demoapp';

/**
 * @param {object[]} drifted  the entries of drift.json - `impact` is set on each judged one
 * @param {Map<string,string[]>} bySample  lower-case class -> gates failing with the sample units laid over
 * @param {Map<string,string[]>} byMock    the same with the mock units laid over
 * @returns {{fail:number, pass:number, unjudged:number, portsFailing:number}}
 */
export function assignImpact(drifted, bySample, byMock) {
  const counts = { fail: 0, pass: 0, unjudged: 0, portsFailing: 0 };
  const failing = new Set();
  for (const d of drifted) {
    delete d.impact;
    if (!judged(d)) { counts.unjudged++; continue; }
    const from = d.kind === 'mock' ? byMock : bySample;
    const mine = d.kind === 'mock'
      ? [...from.keys()].sort(collate)
      : [...new Set([...(d.ports || []), ...(d.usedBy || [])])].filter((c) => from.has(c.toLowerCase()));
    if (mine.length) {
      d.impact = { gates: 'fail', failing: Object.fromEntries(mine.map((c) => [c, from.get(c.toLowerCase())])) };
      counts.fail++;
      for (const c of mine) failing.add(c.toLowerCase());
    } else {
      d.impact = { gates: 'pass' };
      counts.pass++;
    }
  }
  counts.portsFailing = failing.size;
  return counts;
}

/** Findings the untouched copy already had are not the drift's. */
export function newFindings(before, after) {
  const out = new Map();
  for (const [cls, gates] of after) {
    const left = gates.filter((g) => !(before.get(cls) || []).includes(g));
    if (left.length) out.set(cls, left);
  }
  return out;
}
