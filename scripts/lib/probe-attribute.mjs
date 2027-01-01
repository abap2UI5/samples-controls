// Whose finding is it? scripts/holdout-probe.mjs runs every gate once over a
// worktree in which only the probe ports are new, and needs the findings PER
// PORT - but no gate prints JSON, and three print a block per port: a header
// line naming the class, indented findings under it that do not. So a line
// belongs to the last class named above it, until an unindented line that
// names none ends the block.
const CLASS_RE = /z2ui5_cl_smpc_app_\d+/i;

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
