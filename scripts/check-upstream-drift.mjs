#!/usr/bin/env node
/*
 * check-upstream-drift — is the archived original still what OpenUI5 ships?
 *
 * WHY: a port is a 1:1 rebuild of the sample archived under ui5/, and the
 * archive is a snapshot taken on the day the port was written. OpenUI5 keeps
 * editing its samples. Nothing compared the two, so a port could be gate-green
 * against an original that upstream had since rebuilt, and every link that
 * says "compare with the original" led to a sample the port was never built
 * from. Measured on the day this script was written: 201 of 670 ported
 * samples differed from OpenUI5 master, 103 of them in a view, a fragment, a
 * controller or their data.
 *
 * Two committed files, both written here and nowhere else:
 *
 *   ui5/archive-lock.json   per archived unit: the OpenUI5 commit whose tree
 *                           the archive EQUALS, and a digest of the archived
 *                           files. The commit is what api.md and the overview
 *                           app link, so "the original" is the one the port
 *                           was rebuilt from. The digest is what makes an
 *                           edited archive visible offline. `copies` names
 *                           the files a unit's own upstream folder never had,
 *                           with the sibling sample each was copied from.
 *   ui5/drift.json          the units that differ from the upstream commit
 *                           the last run compared against, file by file.
 *                           STATUS.md prints its counts.
 *
 * Usage:
 *   node scripts/check-upstream-drift.mjs
 *       OFFLINE (this is the `npm run gates` step): every archived unit has a
 *       lock entry, every entry has a unit, each digest matches the files on
 *       disk, drift.json names only units that exist. Exit 1 otherwise.
 *
 *   node scripts/check-upstream-drift.mjs --list [fail|pass]
 *       OFFLINE: print drift.json as a worklist - the units whose port no
 *       longer passes its gates first, with the port and the gate.
 *
 *   node scripts/check-upstream-drift.mjs --openui5 <checkout>
 *       compare every unit with the checkout, rewrite ui5/drift.json, and
 *       lock every unit that has no entry yet: at HEAD when it is identical,
 *       otherwise at the newest commit of the checkout's history that it
 *       equals (a shallow checkout has no history - such a unit is locked
 *       without a commit, and says why). Advisory: drift never fails the run.
 *       An archive that was edited after it was locked is NOT re-locked: the
 *       run reports it and exits 1, unless the files equal an upstream commit.
 *
 *   node scripts/check-upstream-drift.mjs --openui5 <checkout> --refresh safe
 *   node scripts/check-upstream-drift.mjs --openui5 <checkout> --refresh <unit> [<unit> …]
 *       copy the upstream files over the archive and relock at HEAD.
 *       `safe` takes the units in which nothing carries a change a port
 *       would have to follow: manifest.json / Component.js (they describe a
 *       sample, no port rebuilds them), and a view, fragment or controller
 *       that differs in comments and unread whitespace only - decided on
 *       tokens, failing closed (lib/cosmetic-diff.mjs).
 *       Naming a unit is a statement that the port has been re-read against
 *       the new original: structural_diff and data_fidelity judge structure
 *       and seeded data, not a changed label text or a controller's logic.
 *       A file copied from a sibling sample follows the sibling's file and is
 *       never deleted (lib/archive-units.mjs, siblingCopies).
 *
 *   node scripts/check-upstream-drift.mjs --openui5 <checkout> --impact
 *       sort the drifted units by what the drift DOES to the port. A copy of
 *       the tree gets today's originals laid over the archive, and the three
 *       gates that hold a port to its original (structural_diff,
 *       data_fidelity, view_gates without rendering) run over it. Per unit,
 *       `impact` in drift.json then says one of two things:
 *         fail  the port no longer matches today's original - a gate names
 *               it. The port has to change, or declare the difference.
 *         pass  the gates cannot tell the two originals apart for this port.
 *               What changed is something they do not read: a controller's
 *               logic, a text, a file no port rebuilds. Re-read, then
 *               `--refresh <unit>`.
 *       Mock data is laid over in a pass of its own, so a port that fails
 *       because products.json moved is not charged to its sample. Nothing
 *       in the working tree is touched. A run without --impact writes no
 *       `impact`, and STATUS.md says it was not measured. A gate that dies
 *       instead of judging ends the run: its silence is not a `pass`.
 *
 * `$OPENUI5_DIR` works in place of --openui5, as it does for
 * generate-coverage.mjs. A unit key is the archive path below ui5/:
 * `sap.m/Switch`, `mock/products.json`, `demoapps/sap.m/cart`.
 */

import './lib/blocking-stdio.mjs';
import fs from 'fs';
import os from 'os';
import path from 'path';
import { execFileSync } from 'child_process';
import { fileURLToPath } from 'url';
import {
  listUnits, compareUnit, checkoutReaders, isRelevantKind, carriesChange, unitDigest, siblingCopies,
} from './lib/archive-units.mjs';
import { loadDemoApps } from './lib/demoapps.mjs';
import { checkoutHead } from './lib/archive-lock.mjs';
import { attribute, capture, crashed, FIDELITY_GATES } from './lib/probe-attribute.mjs';
import { assignImpact, judged, newFindings } from './lib/drift-impact.mjs';

const ROOT = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const UI5 = path.join(ROOT, 'ui5');
const META = path.join(ROOT, 'meta');
const LOCK = path.join(UI5, 'archive-lock.json');
const DRIFT = path.join(UI5, 'drift.json');
const REPO_URL = 'https://github.com/SAP/openui5';

const USAGE = `usage: node scripts/check-upstream-drift.mjs
       node scripts/check-upstream-drift.mjs --list [fail|pass]
       node scripts/check-upstream-drift.mjs --openui5 <checkout> [--refresh safe|<unit> …] [--impact]`;
function usage(why) {
  console.error(`check-upstream-drift: ${why}\n${USAGE}`);
  process.exit(1);
}
/* Strict: an argument this does not know must not end as the offline check
 * with exit 0, which reads as "done". */
function parseArgs(argv) {
  const opt = { openui5: null, refresh: null, impact: false, list: false, only: null };
  const rest = [...argv];
  const values = () => { const v = []; while (rest.length && !rest[0].startsWith('--')) v.push(rest.shift()); return v; };
  while (rest.length) {
    const a = rest.shift();
    if (a === '--openui5' || a.startsWith('--openui5=')) {
      const v = a === '--openui5' ? (rest.length && !rest[0].startsWith('--') ? rest.shift() : '') : a.slice('--openui5='.length);
      if (!v) usage('--openui5 needs the folder of a checkout');
      opt.openui5 = v;
    } else if (a === '--refresh') {
      const v = values();
      if (!v.length) usage('--refresh needs `safe` or the units to refresh');
      opt.refresh = [...(opt.refresh || []), ...v];
    } else if (a === '--impact') opt.impact = true;
    else if (a === '--list') {
      opt.list = true;
      const v = values();
      if (v.length > 1 || (v.length && !['fail', 'pass'].includes(v[0]))) usage(`--list takes \`fail\` or \`pass\`, not ${v.join(' ')}`);
      opt.only = v[0] || null;
    } else usage(`unknown argument ${a}`);
  }
  if (opt.list && (opt.openui5 || opt.refresh || opt.impact)) usage('--list only prints the last result, it does not go with another option');
  return opt;
}
const ARGS = parseArgs(process.argv.slice(2));
const CHECKOUT = ARGS.openui5 || process.env.OPENUI5_DIR || null;
const REFRESH = ARGS.refresh;
const IMPACT = ARGS.impact;
if (!CHECKOUT && (REFRESH || IMPACT)) usage(`${REFRESH ? '--refresh' : '--impact'} needs a checkout: --openui5 <checkout>`);

const collate = (a, b) => (a < b ? -1 : a > b ? 1 : 0);
const readJson = (f, fallback) => (fs.existsSync(f) ? JSON.parse(fs.readFileSync(f, 'utf8')) : fallback);
const writeJson = (f, v) => fs.writeFileSync(f, `${JSON.stringify(v, null, 1)}\n`);

const against = (up) => (up.commit ? `${up.commit.slice(0, 8)} (${up.committed})` : 'a checkout without git metadata');
const stale = (u, d, e) => `ui5/${u.key} no longer matches its lock (digest ${d}, locked ${e.digest}) — the archive is held verbatim (AGENTS §4): revert the edit, or take the files from upstream with \`--openui5 <checkout> --refresh ${u.key}\``;

// --- offline consistency -------------------------------------------------------
function offlineCheck() {
  const errors = [];
  const units = listUnits(ROOT);
  const lock = readJson(LOCK, null);
  if (!lock) {
    console.error('check-upstream-drift: ui5/archive-lock.json is missing — run it once with --openui5 <checkout>');
    process.exit(1);
  }
  const byKey = new Map(units.map((u) => [u.key, u]));
  for (const u of units) {
    const e = lock.units?.[u.key];
    if (!e) {
      errors.push(`ui5/${u.key} is archived but has no entry in ui5/archive-lock.json — lock it with \`node scripts/check-upstream-drift.mjs --openui5 <checkout>\` (scaffold.mjs writes the entry for a sample it archives)`);
      continue;
    }
    if (e.commit !== null && !/^[0-9a-f]{40}$/.test(e.commit || '')) errors.push(`archive-lock.json: ${u.key} carries a commit that is not a 40-hex SHA`);
    if (e.commit === null && !e.reason) errors.push(`archive-lock.json: ${u.key} is locked without a commit and without a reason`);
    const d = unitDigest(u);
    if (e.digest !== d) errors.push(stale(u, d, e));
  }
  for (const key of Object.keys(lock.units || {})) {
    if (!byKey.has(key)) errors.push(`archive-lock.json locks ${key}, which is not archived — drop the entry (a run with --openui5 does)`);
  }
  const drift = readJson(DRIFT, null);
  for (const d of drift?.drifted || []) {
    if (!byKey.has(d.unit)) errors.push(`drift.json names ${d.unit}, which is not archived — regenerate it with --openui5 <checkout>`);
    for (const cls of Object.keys(d.impact?.failing || {})) {
      if (!fs.existsSync(path.join(META, `${cls}.json`))) errors.push(`drift.json: ${d.unit} charges ${cls}, which is not a port — regenerate it with --openui5 <checkout> --impact`);
    }
  }
  for (const e of errors) console.error(`check-upstream-drift: ${e}`);
  const n = drift ? drift.counts.drifted : 0;
  console.log(`check-upstream-drift: ${units.length} archived units, ${Object.values(lock.units).filter((e) => e.commit).length} locked to an OpenUI5 commit`
    + (drift ? `, ${n} drifted against ${against(drift.upstream)}, advisory` : ', no drift.json yet')
    + `, ${errors.length} error(s)`);
  process.exit(errors.length ? 1 : 0);
}

// --- the worklist, offline ------------------------------------------------------
if (ARGS.list) {
  const drift = readJson(DRIFT, null);
  if (!drift) { console.error('check-upstream-drift: no ui5/drift.json yet — run it with --openui5 <checkout> --impact'); process.exit(1); }
  const want = ARGS.only;
  const rank = (d) => (d.impact?.gates === 'fail' ? 0 : d.impact?.gates === 'pass' ? 1 : 2);
  const rows = drift.drifted.filter((d) => !want || d.impact?.gates === want).sort((a, b) => rank(a) - rank(b) || collate(a.unit, b.unit));
  if (!drift.counts.impact) console.log('(impact not measured in the last run — every unit is listed as unjudged; rerun with --openui5 <checkout> --impact)');
  for (const d of rows) {
    const what = d.impact?.gates === 'fail'
      ? `FAIL  ${Object.entries(d.impact.failing).slice(0, 4).map(([c, g]) => `${c.replace('z2ui5_cl_smpc_', '')} ${g.join('+')}`).join(', ')}${Object.keys(d.impact.failing).length > 4 ? ` … (${Object.keys(d.impact.failing).length} ports, all in ui5/drift.json)` : ''}`
      : d.impact?.gates === 'pass' ? `pass  ${(d.ports.length ? d.ports : d.usedBy || []).map((c) => c.replace('z2ui5_cl_smpc_', '')).join(', ')}`
        : `—     ${d.gone ? 'gone upstream' : d.kind}`;
    console.log(`${d.unit.padEnd(46)} ${what}  [${[...new Set(d.files.map((f) => f.kind))].sort().join(', ')}]`);
  }
  console.log(`\n${rows.length} unit(s) against OpenUI5 ${against(drift.upstream)}. FAIL: the port has to change or declare the difference. pass: the gates read no difference — re-read the port, then --refresh <unit>.`);
  process.exit(0);
}

if (!CHECKOUT) offlineCheck();

// --- git over the checkout ------------------------------------------------------
if (!fs.existsSync(path.join(CHECKOUT, 'src'))) {
  console.error(`check-upstream-drift: ${CHECKOUT} does not look like an OpenUI5 checkout (no src/)`);
  process.exit(1);
}
const run = (args, opts = {}) => execFileSync('git', ['-C', CHECKOUT, ...args], { maxBuffer: 256 * 1024 * 1024, stdio: ['ignore', 'pipe', 'ignore'], ...opts });
const tryRun = (args) => { try { return run(args); } catch { return null; } };

const die = (why) => { console.error(`check-upstream-drift: ${why}`); process.exit(1); };

const head = checkoutHead(CHECKOUT);
const HEAD = head?.commit || null;
const headDate = head?.committed || null;

/* Blob ids per (revision, folder), read from the TREE - which a blobless
 * partial clone has for every commit it knows. The content is only fetched
 * for a blob that differs from the one on disk, so walking the history of a
 * sample costs a handful of downloads, not one per file per commit.
 *
 * Such a download can fail. That is never "the file does not exist": git
 * answers an absent folder with an empty list, and a blob is only asked for
 * when the tree names it - read as absent, --refresh would delete the file. */
const treeCache = new Map();
function tree(rev, dir) {
  const k = `${rev}\0${dir}`;
  if (!treeCache.has(k)) {
    const out = tryRun(['ls-tree', '-r', rev, '--', `${dir}/`]);
    const m = new Map();
    if (out === null) die(`cannot read the tree of ${dir} at ${rev} from the checkout — partial clone without network?`);
    for (const line of out.toString('utf8').split('\n')) {
      const t = /^\d+ blob ([0-9a-f]{40})\t(.*)$/.exec(line);
      if (t) m.set(t[2], t[1]);
    }
    treeCache.set(k, m);
  }
  return treeCache.get(k);
}
const blobCache = new Map();
const blob = (sha, p) => {
  if (!blobCache.has(sha)) {
    const content = tryRun(['cat-file', 'blob', sha]);
    if (content === null) die(`cannot read blob ${sha} (${p}) from the checkout — partial clone without network?`);
    blobCache.set(sha, content);
  }
  return blobCache.get(sha);
};
const git = HEAD ? {
  show(rev, p) {
    const dir = path.posix.dirname(p);
    const sha = tree(rev, dir).get(p);
    if (!sha) return null;
    if (rev !== 'HEAD' && tree('HEAD', dir).get(p) === sha) {
      const abs = path.join(CHECKOUT, p);
      if (fs.existsSync(abs)) return fs.readFileSync(abs);
    }
    return blob(sha, p);
  },
  lsTree(rev, dir) {
    const m = tree(rev, dir);
    return m.size ? [...m.keys()].map((p) => p.slice(dir.length + 1)).sort() : null;
  },
} : null;

const atHead = checkoutReaders(CHECKOUT, git);
const atRev = (rev) => ({ read: (p) => git.show(rev, p), list: (p) => git.lsTree(rev, p) });

// --- which port rebuilds which unit ---------------------------------------------
const portsOf = new Map();     // unit key -> [class]
const usedBy = new Map();      // unit key -> [class] of ports whose manifest lists a file in it
const add = (m, k, v) => { if (!m.has(k)) m.set(k, []); if (!m.get(k).includes(v)) m.get(k).push(v); };
for (const f of fs.readdirSync(META).filter((x) => x.endsWith('.json')).sort()) {
  const m = JSON.parse(fs.readFileSync(path.join(META, f), 'utf8'));
  const i = String(m.sample || '').indexOf('.sample.');
  if (i < 0) continue;
  const lib = m.sample.slice(0, i);
  const name = m.sample.slice(i + 8);
  add(portsOf, `${lib}/${name}`, m.class);
  const manifest = path.join(UI5, lib, name, 'manifest.json');
  if (!fs.existsSync(manifest)) continue;
  let files = [];
  try { files = JSON.parse(fs.readFileSync(manifest, 'utf8'))?.['sap.ui5']?.config?.sample?.files || []; } catch { /* check-archive reports it */ }
  for (const rel of files) {
    const t = /^\.\.\/([^/]+)\//.exec(String(rel));
    if (t) add(usedBy, `${lib}/${t[1]}`, m.class);
  }
}
for (const [cls, p] of Object.entries(loadDemoApps(ROOT).ports)) add(portsOf, `demoapps/${p.app}`, cls);

// --- refresh ----------------------------------------------------------------------
const units = listUnits(ROOT);
const lock = readJson(LOCK, { units: {} });
const lockOf = (u, commit, committed, reason) => ({
  commit,
  ...(commit ? { committed } : { reason }),
  digest: unitDigest(u),
});

/* `base` is the tree to write into: this repository, or the copy --impact
 * judges (the unit's paths are absolute, so they are re-rooted). */
function refresh(unit, cmp, base = ROOT) {
  const at = (abs) => path.join(base, path.relative(ROOT, abs));
  for (const f of cmp.files) {
    if (unit.kind === 'mock') {
      // the snapshot keeps its normalised form: rewrite the DATA, 1-space indented
      const up = atHead.read(unit.upstream);
      fs.writeFileSync(at(unit.file), `${JSON.stringify(JSON.parse(up.toString('utf8').replace(/^\uFEFF/, '')), null, 1)}\n`);
      continue;
    }
    const abs = at(path.join(unit.dir, f.file));
    if (f.change === 'removed') { fs.rmSync(abs); continue; }
    fs.mkdirSync(path.dirname(abs), { recursive: true });
    const from = f.copyOf ? units.find((u) => u.key === f.copyOf) : unit;
    fs.writeFileSync(abs, atHead.read(`${from.upstream}/${f.file}`));
  }
}

// --- compare ----------------------------------------------------------------------
const drifted = [];
const missing = [];
let identical = 0;
let refreshed = 0;
let locked = 0;
let unlocked = 0;
const wantSafe = REFRESH?.includes('safe');
const wantUnits = new Set((REFRESH || []).filter((r) => r !== 'safe'));
for (const key of wantUnits) {
  if (!units.some((u) => u.key === key)) { console.error(`check-upstream-drift: --refresh names ${key}, which is not an archived unit`); process.exit(1); }
}

/* Was this file ever in the unit's own upstream folder? false only when both
 * the commit the unit is locked to and the history at hand say no. */
function everHeld(u, rel) {
  if (!git) return null;
  const at = lock.units[u.key]?.commit;
  if (at) {
    if (!tryRun(['rev-parse', '--verify', '-q', `${at}^{commit}`])) return null;
    if (tree(at, u.upstream).has(`${u.upstream}/${rel}`)) return true;
  }
  const log = tryRun(['log', '-1', '--format=%H', 'HEAD', '--', `${u.upstream}/${rel}`]);
  return log === null ? null : log.toString().trim() !== '';
}

// every unit is compared before the first one is refreshed: a checkout that
// cannot be read ends the run while the archive and its lock still agree
const copiesOf = new Map(units.map((u) => [u.key, siblingCopies(u, units, {
  read: atHead.read, everHeld: (rel) => everHeld(u, rel), recorded: lock.units[u.key]?.copies,
})]));
const compared = new Map(units.map((u) => [u.key, compareUnit(u, atHead, copiesOf.get(u.key))]));
/* An archive edited after it was locked stays red: re-locking it would accept
 * the edit and lose the commit its source link points at. */
function keepStale(u) {
  const e = lock.units[u.key];
  console.error(`check-upstream-drift: ${stale(u, unitDigest(u), e)}. If the unit changed on purpose (a file was archived later), delete its entry in ui5/archive-lock.json and run this again with --openui5.`);
  process.exitCode = 1;
}

for (const u of units) {
  let cmp = compared.get(u.key);
  const copies = copiesOf.get(u.key);
  const recorded = Object.fromEntries([...copies].map(([rel, s]) => [rel, s.key]));
  const newCopies = [...copies.keys()].some((rel) => !lock.units[u.key]?.copies?.[rel]);
  if (cmp.missing) {
    missing.push(u.key);
    if (wantUnits.has(u.key)) {
      console.error(`check-upstream-drift: ${u.key} is gone upstream — there is nothing to refresh it from, it was left as it is`);
      process.exitCode = 1;
    }
    if (lock.units[u.key] && lock.units[u.key].digest !== unitDigest(u)) keepStale(u);
    if (!lock.units[u.key]) { lock.units[u.key] = lockOf(u, null, null, 'the unit has no upstream counterpart any more, so there is no commit to lock it to'); unlocked++; }
    drifted.push({ unit: u.key, kind: u.kind, ports: portsOf.get(u.key) || [], ...(usedBy.has(u.key) ? { usedBy: usedBy.get(u.key) } : {}), relevant: true, gone: true, files: [] });
    continue;
  }
  // safe: nothing in the unit carries a change a port would have to follow -
  // only files that describe the sample moved, or the rest moved in comments
  const safe = cmp.files.length > 0 && !cmp.files.some(carriesChange);
  if (cmp.files.length && (wantUnits.has(u.key) || (wantSafe && safe))) {
    refresh(u, cmp);
    cmp = compareUnit(u, atHead, copies);
    if (cmp.files.length) { console.error(`check-upstream-drift: ${u.key} still differs after the refresh — ${cmp.files.map((f) => f.file).join(', ')}`); process.exitCode = 1; }
    lock.units[u.key] = lockOf(u, HEAD, headDate, 'refreshed from a checkout without git metadata');
    if (copies.size) lock.units[u.key].copies = recorded;
    refreshed++;
  }
  if (!cmp.files.length) {
    identical++;
    const e = lock.units[u.key];
    // an identical unit with a stale digest was edited back into line, or was
    // locked before a file of it was archived: the archive equals HEAD, so
    // that is what the lock says - and so for one that had no commit so far
    if (!e || e.digest !== unitDigest(u) || (HEAD && !e.commit)) { lock.units[u.key] = lockOf(u, HEAD, headDate, 'compared with a checkout without git metadata'); locked++; }
    if (copies.size) lock.units[u.key].copies = recorded;
    else delete lock.units[u.key].copies;
    continue;
  }
  drifted.push({
    unit: u.key,
    kind: u.kind,
    ports: portsOf.get(u.key) || [],
    ...(usedBy.has(u.key) ? { usedBy: usedBy.get(u.key) } : {}),
    relevant: cmp.files.some(carriesChange),
    files: cmp.files,
  });
  const entry = lock.units[u.key];
  const edited = entry && entry.digest !== unitDigest(u);
  // a file that turned out to be a sibling's copy may be all that kept the
  // unit from matching a commit, so such a unit is searched again
  if (entry && !edited && (entry.commit || !newCopies)) {
    if (copies.size) entry.copies = recorded;
    continue;
  }

  // not identical and not locked: find the commit the archive was taken from
  let found = null;
  let foundDiffers = null;
  let partial = null;
  let partialDiffers = null;
  if (git) {
    const touching = (tryRun(['log', '--format=%H', 'HEAD', '--', u.upstream])?.toString().trim().split('\n') || []).filter(Boolean);
    const candidates = [...touching];
    const oldest = touching[touching.length - 1];
    const parent = oldest ? tryRun(['rev-parse', '--verify', '-q', `${oldest}^`])?.toString().trim() : null;
    if (parent) candidates.push(parent);
    /* Newest first. An exact match wins; failing that, the newest commit at
     * which every file a port REBUILDS is as archived. The second case is
     * real: 77 samples were archived from a checkout whose manifests differed
     * from master's, so no commit holds their manifest.json - while their
     * views and controllers are one upstream state exactly. */
    for (const c of candidates) {
      if (c === HEAD) continue;
      const r = compareUnit(u, atRev(c), copies);
      if (r.missing) continue;
      // `added` is judged against the manifest of THAT commit, so a unit that
      // was archived whole and is unchanged in what it holds is a match
      const diff = r.files.filter((f) => f.change !== 'added');
      if (!diff.length) { found = c; foundDiffers = null; break; }
      if (!partial && diff.every((f) => f.change === 'changed' && !isRelevantKind(f.kind))) {
        partial = c;
        partialDiffers = diff.map((f) => f.file);
      }
    }
    if (!found && partial) { found = partial; foundDiffers = partialDiffers; }
  }
  if (edited && (!found || foundDiffers)) { keepStale(u); continue; }
  if (found) {
    lock.units[u.key] = lockOf(u, found, run(['log', '-1', '--format=%cs', found]).toString().trim());
    if (foundDiffers) lock.units[u.key].differs = foundDiffers;
    locked++;
  } else {
    const since = git ? tryRun(['log', '--format=%cs', 'HEAD'])?.toString().trim().split('\n').pop() : null;
    lock.units[u.key] = lockOf(u, null, null, git
      ? `no commit of the compared history (back to ${since}) holds these files as archived`
      : 'compared with a checkout without git metadata');
    unlocked++;
  }
  if (copies.size) lock.units[u.key].copies = recorded;
}

for (const key of Object.keys(lock.units)) {
  if (!units.some((u) => u.key === key)) delete lock.units[key];
}

// before the impact pass, which can end the run: a refreshed archive is never
// left without its lock
writeJson(LOCK, {
  note: 'Generated by scripts/check-upstream-drift.mjs — do not edit. Per archived unit: the OpenUI5 commit whose tree the archive equals (null with a reason where none is known) and a digest of the archived text files. `copies` names files that were copied from a sibling sample. api.md and the overview app link the commit; the digest fails `npm run gates` when an archived file is edited.',
  repo: REPO_URL,
  units: Object.fromEntries(Object.keys(lock.units).sort(collate).map((k) => [k, lock.units[k]])),
});

// --- impact: what the drift does to the port ------------------------------------
/* The gates take their root from where the script lies, so they need a tree
 * of their own: `scripts/` and `ui5/` copied (a symlinked script resolves to
 * the real one, and with it to the real archive), everything else linked -
 * the gates only read it. */
function impactTree() {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'drift-impact-'));
  for (const name of fs.readdirSync(ROOT)) {
    if (name === '.git') continue;
    const from = path.join(ROOT, name);
    if (name === 'scripts' || name === 'ui5') fs.cpSync(from, path.join(dir, name), { recursive: true });
    else fs.symlinkSync(from, path.join(dir, name), fs.statSync(from).isDirectory() ? 'dir' : 'file');
  }
  return dir;
}
const unattributed = new Set();
function failing(dir) {
  const out = new Map();       // class -> [gate id]
  for (const g of FIDELITY_GATES) {
    // through a file, never a pipe - a long gate report arrives cut off otherwise
    const ran = capture(g.cmd[0], g.cmd.slice(1), { cwd: dir });
    const tail = () => ran.output.trimEnd().split('\n').slice(-12).join('\n');
    if (crashed(ran)) throw new Error(`${g.id} died (exit ${ran.status}) instead of judging the ports:\n${tail()}`);
    const named = attribute(ran.output, g.find);
    if (ran.status !== 0 && !named.size && !unattributed.has(g.id)) {
      unattributed.add(g.id);
      console.error(`check-upstream-drift: warning — ${g.id} failed without naming a port, so the impact it saw is charged to none:\n${tail()}`);
    }
    for (const cls of named.keys()) {
      if (!out.has(cls)) out.set(cls, []);
      out.get(cls).push(g.id);
    }
  }
  return out;
}
let impactCounts = null;
if (IMPACT) {
  const pass = (pick) => {
    const dir = impactTree();
    try {
      const before = failing(dir);
      for (const d of drifted.filter((x) => judged(x) && pick(x))) {
        refresh(units.find((x) => x.key === d.unit), { files: d.files }, dir);
      }
      return newFindings(before, failing(dir));
    } finally { fs.rmSync(dir, { recursive: true, force: true }); }
  };
  try {
    impactCounts = assignImpact(drifted, pass((d) => d.kind !== 'mock'), pass((d) => d.kind === 'mock'));
  } catch (e) { die(`${e.message}\nui5/drift.json was not written`); }
}

writeJson(DRIFT, {
  note: 'Generated by scripts/check-upstream-drift.mjs --openui5 <checkout> (weekly, in generate-result) — do not edit. The archived originals that differ from the OpenUI5 commit named under `upstream`. `relevant` is false when only manifest.json / Component.js moved; `ports` rebuild the unit, `usedBy` list one of its files in their manifest. Advisory: a port is green against its ARCHIVED original, and this is the worklist for re-reading it against the current one.',
  upstream: { repo: REPO_URL, commit: HEAD, committed: headDate },
  counts: {
    units: units.length,
    identical,
    drifted: drifted.length,
    relevant: drifted.filter((d) => d.relevant).length,
    ports: new Set(drifted.flatMap((d) => d.ports)).size,
    portsRelevant: new Set(drifted.filter((d) => d.relevant).flatMap((d) => d.ports)).size,
    ...(impactCounts ? { impact: impactCounts } : {}),
  },
  drifted,
});

console.log(`check-upstream-drift: ${units.length} archived units against OpenUI5 ${against({ commit: HEAD, committed: headDate })} — ${identical} identical, ${drifted.length} drifted (${drifted.filter((d) => d.relevant).length} in a file a port rebuilds)`
  + (missing.length ? `, ${missing.length} gone upstream (${missing.join(', ')})` : '')
  + (refreshed ? `, ${refreshed} refreshed` : '')
  + `; ${locked} newly locked, ${unlocked} without a commit`
  + (impactCounts ? `; impact: ${impactCounts.fail} unit(s) whose port no longer passes its gates against today's original (${impactCounts.portsFailing} port(s)), ${impactCounts.pass} the gates cannot tell apart, ${impactCounts.unjudged} not judged` : ''));
