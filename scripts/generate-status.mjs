#!/usr/bin/env node
/*
 * Regenerates the "Current state" block in STATUS.md between the
 * <!-- state:start --> / <!-- state:end --> markers — every countable fact
 * comes from meta/ (the source of truth) and ui5/universe.json, so the
 * point-in-time table can never drift from the corpus again (the drift the
 * old hand-maintained "Where the repo stands" table accumulated: it froze at
 * 109 ports / 67 sidecars while the corpus grew to 246).
 *
 * Wired like generate-overview/generate-coverage: the .githooks/pre-commit
 * hook regenerates + stages it on every commit, and the meta_valid CI job
 * fails a PR whose STATUS.md block is stale. The rest of STATUS.md (the open
 * findings backlog) stays hand-maintained; the journal lives in
 * docs/history.md.
 *
 * Run:  node scripts/generate-status.mjs
 */

import './lib/blocking-stdio.mjs';
import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';
import {
  loadUniverseSnapshot, loadPropertiesControls, loadEntityOverrides,
} from './lib-universe.mjs';
import { CAT_CTEXT, LIB_CTEXT } from './lib-packages.mjs';
import { evidenceOf } from './lib/evidence.mjs';

/* Text order from a FIXED locale: a bare localeCompare( ) collates in the
 * locale of whoever runs the generator (sv_SE puts 'Ä' after 'z'), so the
 * committed output would depend on the machine that wrote it. */
const collate = new Intl.Collator('en').compare;

const ROOT = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const META = path.join(ROOT, 'meta');
const STATUS = path.join(ROOT, 'STATUS.md');
const START = '<!-- state:start -->';
const END = '<!-- state:end -->';

// --- collect the sidecars ----------------------------------------------------
const ports = [];
for (const mf of fs.readdirSync(META).sort()) {
  if (!mf.endsWith('.json')) continue;
  ports.push(JSON.parse(fs.readFileSync(path.join(META, mf), 'utf8')));
}

// what is known about the ports (scripts/lib/evidence.mjs) - counted against
// the classes as they are now, so "code changed since" is today's fact
const ev = { live: 0, port: 0, collective: 0, liveStale: 0, read: 0, readStale: 0, none: 0, driven: 0 };
const devCount = {};
const liveTestPorts = new Set();
const catCount = {}; // src/01 -> n  (UI5 flavour x release, AGENTS §3)
const libCount = {}; // sap.m -> n
/* Every escape hatch validate-meta accepts, counted. This block used to count
 * two — structural_diff and render_smoke — and printed "2 structural-diff · 6
 * render-smoke", which read as the complete set. It was not: `property_gate`
 * is the fourth hatch and the NARROWEST of them (it names the finding TYPES it
 * suppresses, never the gate), which is exactly why it is the one whose use is
 * worth seeing — apps 592 (invalid-aggregation-child) and 611 (unknown-
 * property) carry one each and neither appeared in the generated state at all.
 * `data_fidelity` is accepted too and is unused today; it is listed here so
 * that the first port to declare one shows up in the state block rather than
 * in nobody's field of view. The list is the KNOWN_KEYS hatch set, so adding a
 * hatch to validate-meta and forgetting it here is one place to notice. */
const HATCHES = ['structural_diff', 'render_smoke', 'data_fidelity', 'property_gate'];
const skipCount = Object.fromEntries(HATCHES.map((h) => [h, 0]));
for (const p of ports) {
  {
    const e = evidenceOf(p, fs.readFileSync(path.join(ROOT, p.file), 'utf8'));
    if (e.live) { ev.live++; ev[e.live.scope]++; if (e.live.stale) ev.liveStale++; }
    if (e.read) { ev.read++; if (e.read.stale) ev.readStale++; }
    if (!e.live && !e.read) ev.none++;
    if (fs.existsSync(path.join(META, 'interactions', `${p.class}.mjs`))) ev.driven++;
  }
  for (const d of p.deviations || []) {
    devCount[d.type] = (devCount[d.type] || 0) + 1;
    if (d.type === 'LIVE_TEST') liveTestPorts.add(p.class);
  }
  const m = String(p.file || '').match(/^src\/(\d+)\/(\d+)\//);
  if (m) {
    catCount[`src/${m[1]}`] = (catCount[`src/${m[1]}`] || 0) + 1;
    const lib = LIB_CTEXT[m[2]] || `src/../${m[2]}`;
    libCount[lib] = (libCount[lib] || 0) + 1;
  }
  for (const h of HATCHES) if (p[h]?.skip) skipCount[h] += 1;
}

// --- scope verdict per ported sample (same fallback as generate-coverage,
//     via the shared lib-universe loaders) ------------------------------------
const uni = loadUniverseSnapshot();
if (!uni) { console.error('ui5/universe.json missing — the state block needs the sample-universe snapshot.'); process.exit(1); }
const props = loadPropertiesControls();
const overrides = loadEntityOverrides();
const uniMap = new Map();
for (const l of uni.libs) for (const s of l.samples) uniMap.set(`${l.lib}.sample.${s.name}`, s);
const outOfScope = [];
for (const p of ports) {
  const s = uniMap.get(p.sample);
  if (!s) continue;
  const entity = overrides[p.sample] || s.entity;
  const c = entity && props[entity];
  const deprecated = s.deprecated || c?.deprecated || null;
  // a control newer than 1.71 is in scope since 2026-10-20 (POST_171 port)
  if (deprecated) outOfScope.push(`${p.class} (${p.sample} — deprecated)`);
}

// --- the hold-out set: the generator KPI ---------------------------------------
// With the portable backlog nearly closed, the one number that still measures
// the GENERATOR is the hold-out probe (TRAINING.md "Measuring progress"):
// scripts/holdout-probe.mjs regenerates the samples of ui5/holdout.json from
// scratch in a worktree and scores the raw output once. Its results are
// files - docs/probes/<date>.json - so the row below can print the latest
// number instead of pointing at prose. The numbered probes that predate the
// script live as journal sections and are still listed - by their number, so
// that a journal entry ABOUT the probe script is not counted as a probe. A ported
// hold-out sample is an ordinary port whose sidecar says `holdout: true`.
const HOLDOUT = path.join(ROOT, 'ui5', 'holdout.json');
const holdout = fs.existsSync(HOLDOUT) ? (JSON.parse(fs.readFileSync(HOLDOUT, 'utf8')).samples || []) : [];
const spent = ports.filter((p) => holdout.includes(p.sample)).sort((a, b) => collate(a.class, b.class));
const spentUnmarked = spent.filter((p) => p.holdout !== true);
const HISTORY = path.join(ROOT, 'docs', 'history.md');
const probeSections = fs.existsSync(HISTORY)
  ? [...fs.readFileSync(HISTORY, 'utf8').matchAll(/^## (Hold-?out\b.*\bprobe #\d+.*)$/gim)].map((m) => m[1].trim())
  : [];

const PROBES = path.join(ROOT, 'docs', 'probes');
const probeResults = fs.existsSync(PROBES)
  ? fs.readdirSync(PROBES).filter((f) => /^\d{4}-\d{2}-\d{2}.*\.json$/.test(f)).sort()
    .map((f) => ({ f, ...JSON.parse(fs.readFileSync(path.join(PROBES, f), 'utf8')) }))
  : [];

// --- render -------------------------------------------------------------------
const devLine = Object.keys(devCount).sort()
  .map((t) => `${devCount[t]} ${t}`)
  .join(' · ') || 'none';
const catLine = Object.keys(catCount).sort()
  .map((k) => `${k} ${CAT_CTEXT[k.slice(-2)]}: ${catCount[k]}`)
  .join(' · ');
const libLine = Object.keys(libCount).sort()
  .map((k) => `${k}: ${libCount[k]}`)
  .join(' · ');

const lines = [];
lines.push('| Aspect | State |');
lines.push('|---|---|');
lines.push(`| Ports | **${ports.length}** sidecars in \`meta/\` (${catLine}) |`);
lines.push(`| Per library | ${libLine} |`);
lines.push(`| Evidence | **${ev.live}** run live — ${ev.port} per port, ${ev.collective} as part of a collective run · **${ev.read}** read against the original · ${ev.none} with none · code changed since: ${ev.liveStale} of the live, ${ev.readStale} of the read (\`node scripts/evidence.mjs --stale\` lists them) · the nightly e2e drives ${ev.driven} and only boots ${ports.length - ev.driven} |`);
lines.push(`| Deviations | ${devLine} |`);
lines.push(`| Open LIVE_TESTs | **${liveTestPorts.size} ports** carry at least one \`LIVE_TEST\` deviation — the automated close path is the e2e interaction harness (AGENTS §6 \`e2e_smoke\`) |`);
const skipLine = HATCHES.map((h) => `${skipCount[h]} ${h.replace('_', '-')}`).join(' · ');
lines.push(`| Declared gate skips | ${skipLine} (each re-verified per run — a stale skip FAILS) |`);
lines.push(`| Out-of-scope ported samples | ${outOfScope.length === 0 ? 'none' : outOfScope.map((s) => `\`${s}\``).join(' · ')}${outOfScope.length ? ' — all decided KEEP permanently 2026-07-30 (per-app rationale in ui5/scope-exceptions.json, revertible); the source-backed scope gate stays hard for NEW undecided entries' : ''} |`);
const spentLine = spent.length
  ? `**${spent.length}** ported (${spent.map((p) => p.class.replace('z2ui5_cl_smpc_app_', '')).join(', ')})`
  : '**0** ported';
const latest = probeResults[probeResults.length - 1];
const scoredLine = latest
  ? `${probeResults.length} scored probe(s) in [docs/probes/](docs/probes) — latest [${latest.date}](docs/probes/${latest.f}): **${latest.totals.first_try_green} of ${latest.totals.generated}** generated ports green on the first try${latest.totals.generated < latest.totals.samples ? ` (${latest.totals.samples - latest.totals.generated} not generated)` : ''}, ${latest.model || 'model not recorded'}, commit \`${String(latest.commit).slice(0, 8)}\``
  : 'no scored probe in docs/probes/ yet (`node scripts/holdout-probe.mjs prepare`, then `score`)';
const probeLine = probeSections.length
  ? `${probeSections.length} earlier probe section(s) in [docs/history.md](docs/history.md): ${probeSections.map((s) => `"${s}"`).join(' · ')}`
  : 'no probe section in docs/history.md';
lines.push(`| Hold-out set (generator KPI) | **${holdout.length}** samples in \`ui5/holdout.json\` · ${spentLine}${spentUnmarked.length ? ` · **${spentUnmarked.length} without \`holdout: true\`** (${spentUnmarked.map((p) => p.class).join(', ')})` : ''} · ${scoredLine} · ${probeLine} |`);
// --- upstream drift: the archive against OpenUI5 ---------------------------------
// ui5/drift.json is written by scripts/check-upstream-drift.mjs from an OpenUI5
// checkout (weekly, in generate-result); this block only prints what it found.
// A port is gate-green against its ARCHIVED original - this row says how many
// of those originals upstream has edited since. The ports that REBUILD a
// drifted original and the ports that FAIL because of one are different sets:
// a shared mock (mock/products.json) is rebuilt by no port and read by many, so
// the second number can be the larger one and the row says why.
const DRIFT = path.join(ROOT, 'ui5', 'drift.json');
const drift = fs.existsSync(DRIFT) ? JSON.parse(fs.readFileSync(DRIFT, 'utf8')) : null;
const driftLine = drift
  ? `**${drift.counts.drifted}** of ${drift.counts.units} archived originals differ from ${drift.upstream.commit ? `OpenUI5 \`${drift.upstream.commit.slice(0, 8)}\` (${drift.upstream.committed})` : 'an OpenUI5 checkout without git metadata'} · **${drift.counts.portsRelevant}** port(s) rebuild one of them (a changed view, fragment, controller, style or data file, or a file added or removed) · per file in [ui5/drift.json](ui5/drift.json), the commit each archive was taken from in [ui5/archive-lock.json](ui5/archive-lock.json) — advisory: the worklist for re-reading a port against today's original`
    + (drift.counts.impact
      ? ` · against today's original **${drift.counts.impact.fail}** unit(s) no longer pass their gates (${drift.counts.impact.portsFailing} port(s), counting those that only read a drifted shared mock), ${drift.counts.impact.pass} the gates cannot tell apart${drift.counts.impact.unjudged > 0 ? `, ${drift.counts.impact.unjudged} not judged (demo apps, or gone upstream)` : ''} (\`node scripts/check-upstream-drift.mjs --list\`)`
      : ' · impact on the ports not measured in the last run (`--impact`)')
  : 'not measured yet — run `node scripts/check-upstream-drift.mjs --openui5 <checkout>`';
lines.push(`| Upstream drift | ${driftLine} |`);
lines.push('');
lines.push('_Coverage per library (ported / in scope) is generated into the [README](README.md#coverage); one row per sample in [api.md](api.md)._');

let status = fs.readFileSync(STATUS, 'utf8');
if (!status.includes(START) || !status.includes(END)) {
  console.error(`STATUS.md is missing the ${START} / ${END} markers.`);
  process.exit(1);
}
status = status.replace(
  new RegExp(`${START}[\\s\\S]*?${END}`),
  () => `${START}\n\n${lines.join('\n')}\n\n${END}`);
fs.writeFileSync(STATUS, status);
console.log(`STATUS.md state block: ${ports.length} ports, ${liveTestPorts.size} with open LIVE_TESTs, ${outOfScope.length} out-of-scope`);
