// Whose finding is it? scripts/holdout-probe.mjs runs every gate once over a
// worktree in which only the probe ports are new, and needs the findings PER
// PORT - but no gate prints JSON, and three print a block per port: a header
// line naming the class, indented findings under it that do not. So a line
// belongs to the last class named above it, until an unindented line that
// names none ends the block.
import fs from 'fs';
import os from 'os';
import path from 'path';
import { spawnSync } from 'child_process';

const CLASS_RE = /z2ui5_cl_smpc_app_\d+/i;

/**
 * Run a command and return everything it printed.
 *
 * Through a FILE, not a pipe. The gates end with `process.exit( )` right
 * after their last `console.log`, and a write to a pipe is asynchronous on
 * Linux: what has not been flushed when the process exits is lost, so a gate
 * that prints more than the pipe holds (64 KB) arrives cut off at a point
 * that depends on timing. Measured on the day this was written:
 * data-fidelity printing 13,539 error lines for 64 ports reached its caller
 * with 2, 3 or all 64 of them, run to run. A file write is synchronous.
 *
 * @returns {{status: number|null, output: string}} stdout and stderr, interleaved as written
 */
export function capture(cmd, args, opts = {}) {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'gate-out-'));
  const file = path.join(dir, 'out');
  const fd = fs.openSync(file, 'w');
  try {
    const r = spawnSync(cmd, args, { ...opts, stdio: ['ignore', fd, fd] });
    return { status: r.status, output: fs.readFileSync(file, 'utf8') };
  } finally {
    fs.closeSync(fd);
    fs.rmSync(dir, { recursive: true, force: true });
  }
}

/**
 * @param {string} output  a gate's stdout + stderr
 * @param {RegExp} find    what a finding line looks like for that gate
 * @returns {Map<string, number>} finding lines per (lower-case) class
 */
export function attribute(output, find) {
  const n = new Map();
  let current = null;
  for (const line of output.split('\n')) {
    const named = CLASS_RE.exec(line);
    if (named) current = named[0].toLowerCase();
    else if (!/^\s/.test(line)) current = null;
    if (current && find.test(line)) n.set(current, (n.get(current) || 0) + 1);
  }
  return n;
}

/* The three gates that hold a port to its archived original, and what a
 * finding line of each looks like. Two scripts run them over a changed tree
 * and ask whose findings they are: holdout-probe (fresh ports against the
 * archive) and check-upstream-drift --impact (the committed ports against
 * TODAY's original). */
export const FIDELITY_GATES = [
  { id: 'structural_diff', cmd: ['node', 'scripts/structural-diff.mjs', '--strict'], find: /^\s+! UNDECLARED|! STALE|original id\(s\) absent/ },
  { id: 'data_fidelity', cmd: ['node', 'scripts/data-fidelity.mjs'], find: /^ERROR / },
  { id: 'view_gates', cmd: ['node', 'scripts/view-gates.mjs', '--strict', '--no-render'], render: ['node', 'scripts/view-gates.mjs', '--strict'], find: /^FAIL\b/ },
];

/**
 * Did the command DIE rather than judge? A gate that dies names no class, so
 * to attribute( ) it looks like a gate without findings. A plain exit 1 is
 * how a gate reports findings and how Node reports an uncaught exception;
 * only the latter ends with Node's own version line.
 *
 * @param {{status: number|null, output: string}} run  what capture( ) returned
 */
export function crashed({ status, output }) {
  return status === null || status > 1 || (status !== 0 && /^Node\.js v\d+/m.test(output));
}
