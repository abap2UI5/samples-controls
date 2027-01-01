#!/usr/bin/env node
/*
 * evidence — record that a port was read or run, and see which evidence is old.
 *
 *   node scripts/evidence.mjs                      what is known, in one table
 *   node scripts/evidence.mjs --stale              the ports whose code changed
 *                                                  after their evidence
 *   node scripts/evidence.mjs stamp <class…> read
 *   node scripts/evidence.mjs stamp <class…> live [--scope port|collective]
 *                                                 [--note "<one line>"]
 *                                                 [--date YYYY-MM-DD]
 *
 * `stamp` writes { date, code } into the sidecar's `evidence`, `code` being
 * the hash of the class as it is NOW (scripts/lib/evidence.mjs). That is the
 * whole point of the command: evidence is about a piece of code, so it is
 * taken with the code in hand. Stamp a port after reading it against
 * ui5/<lib>/<Sample>/ (`read`), or after opening and trying it in a system
 * (`live`, scope `port` - the default; `collective` is for a run recorded as
 * a whole, which names no per-port path).
 *
 * A class name may be given as its number (`042`) or in full. Stamping is a
 * statement by whoever runs it - nothing here can check that the port was
 * really read - which is why the date and the code are recorded with it.
 */

import './lib/blocking-stdio.mjs';
import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';
import { codeHash, evidenceOf, evidenceLabel, LIVE_SCOPES } from './lib/evidence.mjs';

const ROOT = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const META = path.join(ROOT, 'meta');
const args = process.argv.slice(2);
const flag = (name) => { const i = args.indexOf(name); return i < 0 ? null : args[i + 1]; };
const fail = (m) => { console.error(m); process.exit(1); };

const sidecars = fs.readdirSync(META).filter((f) => f.endsWith('.json')).sort()
  .map((f) => ({ f: path.join(META, f), m: JSON.parse(fs.readFileSync(path.join(META, f), 'utf8')) }));
const interaction = (cls) => fs.existsSync(path.join(META, 'interactions', `${cls}.mjs`));
const sourceOf = (m) => fs.readFileSync(path.join(ROOT, m.file), 'utf8');

if (args[0] === 'stamp') {
  const kind = args.find((a, i) => i > 0 && (a === 'read' || a === 'live'));
  if (!kind) fail('usage: node scripts/evidence.mjs stamp <class…> read|live [--scope port|collective] [--note "…"] [--date YYYY-MM-DD]');
  const valueOf = new Set(['--scope', '--note', '--date'].map((n) => args.indexOf(n) + 1).filter((i) => i > 0));
  const names = args.slice(1).filter((a, i) => a !== kind && !a.startsWith('--') && !valueOf.has(i + 1));
  if (!names.length) fail('evidence: name at least one class');
  const date = flag('--date') || new Date().toISOString().slice(0, 10);
  if (!/^\d{4}-\d{2}-\d{2}$/.test(date)) fail(`evidence: --date ${date} is not YYYY-MM-DD`);
  const scope = flag('--scope') || 'port';
  if (kind === 'live' && !LIVE_SCOPES.includes(scope)) fail(`evidence: --scope is one of ${LIVE_SCOPES.join(', ')}`);
  const note = flag('--note');
  if (note && /[\u0000-\u001f]/.test(note)) fail('evidence: --note must be one line');
  for (const name of names) {
    const cls = /^\d+$/.test(name) ? `z2ui5_cl_smpc_app_${name.padStart(3, '0')}` : name;
    const hit = sidecars.find((s) => s.m.class === cls);
    if (!hit) fail(`evidence: no sidecar for ${cls}`);
    const entry = { date, ...(kind === 'live' ? { scope } : {}), code: codeHash(sourceOf(hit.m)) };
    if (kind === 'live' && note) entry.note = note;
    hit.m.evidence = { ...(hit.m.evidence || {}), [kind]: entry };
    // read before live, whatever order they were stamped in
    hit.m.evidence = Object.fromEntries(['read', 'live'].filter((k) => hit.m.evidence[k]).map((k) => [k, hit.m.evidence[k]]));
    fs.writeFileSync(hit.f, `${JSON.stringify(hit.m, null, 2)}\n`);
    console.log(`${cls}: ${kind} ${date}${kind === 'live' ? ` (${scope})` : ''} on code ${entry.code}`);
  }
  console.log('now regenerate the artefacts that print it: npm run origin && npm run samples:md && npm run catalogue && node scripts/generate-status.mjs && npm run overview');
  process.exit(0);
}

const STALE = args.includes('--stale');
const tally = { live: 0, liveStale: 0, port: 0, collective: 0, read: 0, readStale: 0, none: 0, driven: 0 };
for (const { m } of sidecars) {
  const ev = evidenceOf(m, sourceOf(m));
  const e2e = interaction(m.class);
  if (ev.live) { tally.live++; tally[ev.live.scope]++; if (ev.live.stale) tally.liveStale++; }
  if (ev.read) { tally.read++; if (ev.read.stale) tally.readStale++; }
  if (!ev.live && !ev.read) tally.none++;
  if (e2e) tally.driven++;
  const best = ev.live || ev.read;
  if (STALE && best?.stale) console.log(`${m.class}\t${m.sample}\t${evidenceLabel(ev, e2e)}`);
}
console.log(`evidence: ${sidecars.length} ports — ${tally.live} run live (${tally.port} per port, ${tally.collective} collective; ${tally.liveStale} on code that changed since), `
  + `${tally.read} read against the original (${tally.readStale} changed since), ${tally.none} with none; the nightly e2e drives ${tally.driven} and only boots ${sidecars.length - tally.driven}.`);
