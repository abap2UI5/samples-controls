#!/usr/bin/env node
/*
 * evidence — record that a port was read or run, and see which evidence is old.
 *
 *   node scripts/evidence.mjs                      what is known, in one table
 *   node scripts/evidence.mjs --stale [live|read]  the ports whose code changed
 *                                                  after their evidence, with
 *                                                  the evidence that is old -
 *                                                  either kind, or the one named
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
 * A call is checked as a whole before the first sidecar is written: an option
 * it does not know, a value it lacks or a class without a sidecar stamps
 * nothing. What is recorded must be what the caller said.
 *
 * A class name may be given as its number (`042`) or in full. Stamping is a
 * statement by whoever runs it - nothing here can check that the port was
 * really read - which is why the date and the code are recorded with it.
 */

import './lib/blocking-stdio.mjs';
import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';
import { codeHash, evidenceOf, evidenceLabel, isCalendarDate, isFutureDate, EVIDENCE_KINDS, LIVE_SCOPES } from './lib/evidence.mjs';

const ROOT = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const META = path.join(ROOT, 'meta');
const args = process.argv.slice(2);
const fail = (m) => { console.error(m); process.exit(1); };

const sidecars = fs.readdirSync(META).filter((f) => f.endsWith('.json')).sort()
  .map((f) => ({ f: path.join(META, f), m: JSON.parse(fs.readFileSync(path.join(META, f), 'utf8')) }));
const interaction = (cls) => fs.existsSync(path.join(META, 'interactions', `${cls}.mjs`));
const sourceOf = (m) => fs.readFileSync(path.join(ROOT, m.file), 'utf8');

if (args[0] === 'stamp') {
  // one pass, left to right: an option takes the token after it, so a note
  // that reads `live` is a note and not the kind
  let kind = null;
  const names = [];
  const opts = {};
  for (let i = 1; i < args.length; i++) {
    const a = args[i];
    if (a.startsWith('--')) {
      if (!['--scope', '--note', '--date'].includes(a)) fail(`evidence: unknown option ${a} (--scope, --note and --date, each followed by its value)`);
      if (opts[a] !== undefined) fail(`evidence: ${a} is given twice`);
      const v = args[++i];
      if (!v || v.startsWith('--')) fail(`evidence: ${a} needs a value`);
      opts[a] = v;
    } else if (EVIDENCE_KINDS.includes(a)) {
      if (kind) fail(`evidence: one kind per call - ${kind} and ${a} are two`);
      kind = a;
    } else names.push(a);
  }
  if (!kind) fail('usage: node scripts/evidence.mjs stamp <class…> read|live [--scope port|collective] [--note "…"] [--date YYYY-MM-DD]');
  if (!names.length) fail('evidence: name at least one class');
  if (kind === 'read') for (const o of ['--scope', '--note']) if (opts[o] !== undefined) fail(`evidence: ${o} belongs to live - a read entry holds only the date and the code`);
  const date = opts['--date'] || new Date().toISOString().slice(0, 10);
  if (!isCalendarDate(date)) fail(`evidence: --date ${date} is not a calendar day (YYYY-MM-DD)`);
  if (isFutureDate(date)) fail(`evidence: --date ${date} is in the future`);
  const scope = opts['--scope'] || 'port';
  if (!LIVE_SCOPES.includes(scope)) fail(`evidence: --scope is one of ${LIVE_SCOPES.join(', ')}`);
  const note = opts['--note'];
  if (note && /[\u0000-\u001f]/.test(note)) fail('evidence: --note must be one line');
  const todo = names.map((name) => {
    const cls = /^\d+$/.test(name) ? `z2ui5_cl_smpc_app_${name.padStart(3, '0')}` : name;
    const hit = sidecars.find((s) => s.m.class === cls);
    if (!hit) fail(`evidence: no sidecar for ${cls}`);
    const entry = { date, ...(kind === 'live' ? { scope } : {}), code: codeHash(sourceOf(hit.m)) };
    if (kind === 'live' && note) entry.note = note;
    hit.m.evidence = { ...(hit.m.evidence || {}), [kind]: entry };
    // read before live, whatever order they were stamped in
    hit.m.evidence = Object.fromEntries(['read', 'live'].filter((k) => hit.m.evidence[k]).map((k) => [k, hit.m.evidence[k]]));
    return { cls, hit, entry };
  });
  for (const { cls, hit, entry } of todo) {
    fs.writeFileSync(hit.f, `${JSON.stringify(hit.m, null, 2)}\n`);
    console.log(`${cls}: ${kind} ${date}${kind === 'live' ? ` (${scope})` : ''} on code ${entry.code}`);
  }
  console.log('now regenerate the artefacts that print it: npm run origin && npm run samples:md && npm run catalogue && node scripts/generate-status.mjs && npm run overview');
  process.exit(0);
}

// --stale lists either kind: a port run live on today's code can still have
// been read against the original on an older one. `--stale live` is the list
// for picking references, where only an old run counts against a port.
if (args.length && args[0] !== '--stale') fail(`evidence: unknown argument ${args[0]} (stamp …, --stale [live|read], or nothing)`);
if (args.length > 2 || (args.length === 2 && !EVIDENCE_KINDS.includes(args[1]))) fail(`evidence: --stale takes ${EVIDENCE_KINDS.join(' or ')}, or nothing`);
const listed = !args.length ? [] : args[1] ? [args[1]] : ['live', 'read'];
const tally = { live: 0, liveStale: 0, port: 0, collective: 0, read: 0, readStale: 0, none: 0, driven: 0 };
for (const { m } of sidecars) {
  const ev = evidenceOf(m, sourceOf(m));
  const e2e = interaction(m.class);
  if (ev.live) { tally.live++; tally[ev.live.scope]++; if (ev.live.stale) tally.liveStale++; }
  if (ev.read) { tally.read++; if (ev.read.stale) tally.readStale++; }
  if (!ev.live && !ev.read) tally.none++;
  if (e2e) tally.driven++;
  const old = listed.filter((k) => ev[k]?.stale).map((k) => `${k} ${ev[k].date}`);
  if (old.length) console.log(`${m.class}\t${m.sample}\tstale: ${old.join(', ')}\t${evidenceLabel(ev, e2e)}`);
}
console.log(`evidence: ${sidecars.length} ports — ${tally.live} run live (${tally.port} per port, ${tally.collective} collective; ${tally.liveStale} on code that changed since), `
  + `${tally.read} read against the original (${tally.readStale} changed since), ${tally.none} with none; the nightly e2e drives ${tally.driven} and only boots ${sidecars.length - tally.driven}.`);
