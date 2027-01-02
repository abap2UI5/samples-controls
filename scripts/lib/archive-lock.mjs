/*
 * archive-lock — read side of ui5/archive-lock.json, which
 * scripts/check-upstream-drift.mjs writes: per archived unit, the OpenUI5
 * commit whose tree the archive equals.
 *
 * What a generator wants from it is one thing: the ref to link a sample's
 * upstream source at. `master` shows whatever the sample has become; the
 * locked commit shows the original the port was rebuilt from, which is the
 * one worth reading a port against.
 */

import fs from 'fs';
import path from 'path';
import { execFileSync } from 'child_process';
import { listUnits, unitDigest } from './archive-units.mjs';

/** unit key -> lock entry ({} when the file is absent: every link then falls
 *  back to the moving ref, exactly as before the lock existed). */
export function loadArchiveLock(root) {
  const f = path.join(root, 'ui5', 'archive-lock.json');
  if (!fs.existsSync(f)) return {};
  return JSON.parse(fs.readFileSync(f, 'utf8')).units || {};
}

/** `sap.m.sample.Switch` -> `sap.m/Switch`, the key of the unit that archives it. */
export function unitKeyOfSample(sampleId) {
  const i = String(sampleId || '').indexOf('.sample.');
  return i < 0 ? null : `${sampleId.slice(0, i)}/${sampleId.slice(i + 8)}`;
}

/** The commit a ported sample's source links should be pinned to, or null. */
export function lockedCommit(lock, lib, name) {
  return lock[`${lib}/${name}`]?.commit || null;
}

/**
 * The commit a checkout stands at, { commit, committed }, or null when it has
 * no git metadata of its OWN. git walks up to any repository around a folder,
 * so a source ZIP unpacked inside a working tree would otherwise be dated
 * with that repository's commit - one OpenUI5 does not have.
 */
export function checkoutHead(checkout) {
  const git = (args) => {
    try { return execFileSync('git', ['-C', checkout, ...args], { stdio: ['ignore', 'pipe', 'ignore'] }).toString().trim(); } catch { return null; }
  };
  if (git(['rev-parse', '--show-prefix']) !== '') return null;
  const commit = git(['rev-parse', 'HEAD']);
  return commit && /^[0-9a-f]{40}$/.test(commit) ? { commit, committed: git(['log', '-1', '--format=%cs', 'HEAD']) } : null;
}

/**
 * Lock one unit that was just archived from `checkout` - what scaffold.mjs
 * calls after copying a sample's files, so a new port never sits in the tree
 * with an archive nobody can date. The commit is the checkout's HEAD; a
 * checkout without git metadata still gets an entry (the digest is what the
 * offline gate needs), with the reason in place of the commit.
 */
export function lockUnit(root, unitKey, checkout) {
  const unit = listUnits(root).find((u) => u.key === unitKey);
  if (!unit) throw new Error(`archive-lock: ${unitKey} is not an archived unit`);
  const head = checkoutHead(checkout);
  const f = path.join(root, 'ui5', 'archive-lock.json');
  const lock = fs.existsSync(f) ? JSON.parse(fs.readFileSync(f, 'utf8')) : { units: {} };
  lock.units[unitKey] = head
    ? { ...head, digest: unitDigest(unit) }
    : { commit: null, reason: 'archived from a checkout without git metadata', digest: unitDigest(unit) };
  lock.units = Object.fromEntries(Object.keys(lock.units).sort((a, b) => (a < b ? -1 : a > b ? 1 : 0)).map((k) => [k, lock.units[k]]));
  fs.writeFileSync(f, `${JSON.stringify(lock, null, 1)}\n`);
  return lock.units[unitKey];
}
