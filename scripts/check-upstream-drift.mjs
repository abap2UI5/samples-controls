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
 *                           edited archive visible offline.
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
 *       `impact`, and STATUS.md says it was not measured.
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
  listUnits, compareUnit, checkoutReaders, isRelevantKind, carriesChange, unitDigest,
} from './lib/archive-units.mjs';
import { loadDemoApps } from './lib/demoapps.mjs';
import { attribute, capture, FIDELITY_GATES } from './lib/probe-attribute.mjs';
import { assignImpact, judged, newFindings } from './lib/drift-impact.mjs';

const ROOT = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const UI5 = path.join(ROOT, 'ui5');
const META = path.join(ROOT, 'meta');
const LOCK = path.join(UI5, 'archive-lock.json');
const DRIFT = path.join(UI5, 'drift.json');
const REPO_URL = 'https://github.com/SAP/openui5';

const argv = process.argv.slice(2);
const flag = (name) => {
  const i = argv.indexOf(name);
  return i < 0 ? null : argv[i + 1];
};
const CHECKOUT = flag('--openui5') || process.env.OPENUI5_DIR || null;
const refreshAt = argv.indexOf('--refresh');
const REFRESH = refreshAt < 0 ? null : argv.slice(refreshAt + 1).filter((a) => !a.startsWith('--'));
const IMPACT = argv.includes('--impact');

const collate = (a, b) => (a < b ? -1 : a > b ? 1 : 0);
const readJson = (f, fallback) => (fs.existsSync(f) ? JSON.parse(fs.readFileSync(f, 'utf8')) : fallback);
const writeJson = (f, v) => fs.writeFileSync(f, `${JSON.stringify(v, null, 1)}\n`);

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
    if (e.digest !== d) {
      errors.push(`ui5/${u.key} no longer matches its lock (digest ${d}, locked ${e.digest}) — the archive is held verbatim (AGENTS §4): revert the edit, or take the files from upstream with \`--refresh ${u.key}\``);
    }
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
    + (drift ? `, ${n} drifted against ${drift.upstream.commit.slice(0, 8)} (${drift.upstream.committed}; advisory)` : ', no drift.json yet')
    + `, ${errors.length} error(s)`);
  process.exit(errors.length ? 1 : 0);
}

// --- the worklist, offline ------------------------------------------------------
if (argv.includes('--list')) {
  const drift = readJson(DRIFT, null);
  if (!drift) { console.error('check-upstream-drift: no ui5/drift.json yet — run it with --openui5 <checkout> --impact'); process.exit(1); }
  const only = flag('--list');
  const want = ['fail', 'pass'].includes(only) ? only : null;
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
  console.log(`\n${rows.length} unit(s) against OpenUI5 ${drift.upstream.commit.slice(0, 8)} (${drift.upstream.committed}). FAIL: the port has to change or declare the difference. pass: the gates read no difference — re-read the port, then --refresh <unit>.`);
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

const HEAD = tryRun(['rev-parse', 'HEAD'])?.toString().trim() || null;
const headDate = HEAD ? run(['log', '-1', '--format=%cs', 'HEAD']).toString().trim() : null;

/* Blob ids per (revision, folder), read from the TREE - which a blobless
 * partial clone has for every commit it knows. The content is only fetched
 * for a blob that differs from the one on disk, so walking the history of a
 * sample costs a handful of downloads, not one per file per commit. */
const treeCache = new Map();
function tree(rev, dir) {
  const k = `${rev}\0${dir}`;
  if (!treeCache.has(k)) {
    const out = tryRun(['ls-tree', '-r', rev, '--', `${dir}/`]);
    const m = new Map();
    for (const line of (out ? out.toString('utf8').split('\n') : [])) {
      const t = /^\d+ blob ([0-9a-f]{40})\t(.*)$/.exec(line);
      if (t) m.set(t[2], t[1]);
    }
    treeCache.set(k, m);
  }
  return treeCache.get(k);
}
const blobCache = new Map();
const blob = (sha) => {
  if (!blobCache.has(sha)) blobCache.set(sha, tryRun(['cat-file', 'blob', sha]));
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
    return blob(sha);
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
    fs.writeFileSync(abs, atHead.read(`${unit.upstream}/${f.file}`));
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

for (const u of units) {
  let cmp = compareUnit(u, atHead);
  if (cmp.missing) {
    missing.push(u.key);
    if (!lock.units[u.key]) { lock.units[u.key] = lockOf(u, null, null, 'the unit has no upstream counterpart any more, so there is no commit to lock it to'); unlocked++; }
    drifted.push({ unit: u.key, kind: u.kind, ports: portsOf.get(u.key) || [], ...(usedBy.has(u.key) ? { usedBy: usedBy.get(u.key) } : {}), relevant: true, gone: true, files: [] });
    continue;
  }
  // safe: nothing in the unit carries a change a port would have to follow -
  // only files that describe the sample moved, or the rest moved in comments
  const safe = cmp.files.length > 0 && !cmp.files.some(carriesChange);
  if (cmp.files.length && (wantUnits.has(u.key) || (wantSafe && safe))) {
    refresh(u, cmp);
    cmp = compareUnit(u, atHead);
    if (cmp.files.length) { console.error(`check-upstream-drift: ${u.key} still differs after the refresh — ${cmp.files.map((f) => f.file).join(', ')}`); process.exit(1); }
    lock.units[u.key] = lockOf(u, HEAD, headDate, 'refreshed from a checkout without git metadata');
    refreshed++;
  }
  if (!cmp.files.length) {
    identical++;
    const e = lock.units[u.key];
    // an identical unit with a stale digest was edited back into line, or was
    // locked before a file of it was archived: the archive equals HEAD, so
    // that is what the lock says
    if (!e || e.digest !== unitDigest(u)) { lock.units[u.key] = lockOf(u, HEAD, headDate, 'compared with a checkout without git metadata'); locked++; }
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
  if (lock.units[u.key] && lock.units[u.key].digest === unitDigest(u)) continue;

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
      const r = compareUnit(u, atRev(c));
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
}

for (const key of Object.keys(lock.units)) {
  if (!units.some((u) => u.key === key)) delete lock.units[key];
}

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
function failing(dir) {
  const out = new Map();       // class -> [gate id]
  for (const g of FIDELITY_GATES) {
    // through a file, never a pipe - a long gate report arrives cut off otherwise
    for (const cls of attribute(capture(g.cmd[0], g.cmd.slice(1), { cwd: dir }).output, g.find).keys()) {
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
  impactCounts = assignImpact(drifted, pass((d) => d.kind !== 'mock'), pass((d) => d.kind === 'mock'));
}

writeJson(LOCK, {
  note: 'Generated by scripts/check-upstream-drift.mjs — do not edit. Per archived unit: the OpenUI5 commit whose tree the archive equals (null with a reason where none is known) and a digest of the archived text files. api.md and the overview app link the commit; the digest fails `npm run gates` when an archived file is edited.',
  repo: REPO_URL,
  units: Object.fromEntries(Object.keys(lock.units).sort(collate).map((k) => [k, lock.units[k]])),
});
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

console.log(`check-upstream-drift: ${units.length} archived units against OpenUI5 ${String(HEAD).slice(0, 8)} (${headDate}) — ${identical} identical, ${drifted.length} drifted (${drifted.filter((d) => d.relevant).length} in a file a port rebuilds)`
  + (missing.length ? `, ${missing.length} gone upstream (${missing.join(', ')})` : '')
  + (refreshed ? `, ${refreshed} refreshed` : '')
  + `; ${locked} newly locked, ${unlocked} without a commit`
  + (impactCounts ? `; impact: ${impactCounts.fail} unit(s) whose port no longer passes its gates against today's original (${impactCounts.portsFailing} port(s)), ${impactCounts.pass} the gates cannot tell apart, ${impactCounts.unjudged} not judged` : ''));
