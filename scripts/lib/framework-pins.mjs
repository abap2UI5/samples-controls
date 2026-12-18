/*
 * framework-pins — the commits abap2UI5 pins its transpiler libraries at.
 *
 * abap_transpile.json names open-abap-core and express-icf-shim by URL only,
 * and a URL clones the floating HEAD. The framework does not build against
 * that: node/setup/fetch-deps.mjs holds one SHA per library (its `PINS`
 * array) and materializes it under node/deps/ before every transpile of its
 * own. e2e-build reads the same SHAs from that file, so the backend the
 * ports run on is the runtime the framework was tested with - not whatever
 * open-abap-core merged last night (#1396, 2026-12-14, turned every nightly
 * port red without a commit in either repository).
 */
import { execFileSync } from 'child_process';
import fs from 'fs';
import path from 'path';

/* The PINS entries of a fetch-deps.mjs source: name -> { url, sha }. Read as
 * text, never imported - importing the script would run it. An entry counts
 * only with all three fields and a full 40-character SHA. */
export function parseFrameworkPins(source) {
  const pins = new Map();
  const entry = /\{[^{}]*?\bname:\s*["']([^"']+)["'][^{}]*?\burl:\s*["']([^"']+)["'][^{}]*?\bsha:\s*["']([0-9a-f]{40})["'][^{}]*?\}/g;
  for (const m of source.matchAll(entry)) pins.set(m[1], { url: m[2], sha: m[3] });
  return pins;
}

/* The pins of the checkout at `a2`, or null when it has no fetch-deps.mjs (a
 * framework commit from before the pins). */
export function readFrameworkPins(a2) {
  const file = path.join(a2, 'node/setup/fetch-deps.mjs');
  if (!fs.existsSync(file)) return null;
  return parseFrameworkPins(fs.readFileSync(file, 'utf8'));
}

/* `dir` as a checkout of `url` at exactly `sha`, tracked files restored and
 * untracked ones removed - a reused checkout must not carry a previous
 * build's patch or a different commit. Fetches the one commit only. */
export function checkoutAtPin(dir, url, sha) {
  const git = (args) => execFileSync('git', ['-c', 'core.hooksPath=/dev/null', ...args], { cwd: dir, stdio: ['ignore', 'pipe', 'pipe'] }).toString().trim();
  let head = null;
  if (fs.existsSync(path.join(dir, '.git'))) {
    try { head = git(['rev-parse', 'HEAD']); } catch { head = null; }
  }
  if (head !== sha) {
    fs.rmSync(dir, { recursive: true, force: true });
    fs.mkdirSync(dir, { recursive: true });
    git(['init', '--quiet']);
    git(['fetch', '--quiet', '--depth=1', url, sha]);
    git(['checkout', '--quiet', '--detach', 'FETCH_HEAD']);
  }
  git(['reset', '--quiet', '--hard', sha]);
  git(['clean', '-q', '-f', '-d', '-x']);
}
