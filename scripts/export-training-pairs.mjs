#!/usr/bin/env node
/*
 * export-training-pairs — emit the corpus as supervised fine-tuning pairs.
 *
 * TRAINING.md: "The pair structure (sample files + capability context → ABAP +
 * typed deviations) is exactly the JSONL shape a supervised fine-tune would
 * need." This script materializes that shape so the option stays a command,
 * not a plan: one JSON line per port —
 *
 *   input : the sample's archived original files (ui5/<lib>/<Name>/**) plus
 *           the shared ui5/mock/*.json the sample references
 *   output: the port's ABAP class + its typed deviations (the sidecar)
 *
 * By default only ports with `live` evidence are exported (pairs somebody
 * ran are the only ones worth training on — TRAINING.md "Evidence");
 * --fresh narrows that to ports whose code is still the code that was run,
 * --all exports every port (for counting/inspection). Hold-out ports
 * (`"holdout": true`, ui5/holdout.json) are ALWAYS excluded — they measure
 * the agent and must never train it.
 *
 * Run:  node scripts/export-training-pairs.mjs [--all | --fresh] [--out pairs.jsonl]
 */

import './lib/blocking-stdio.mjs';
import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';
import { walkFiles } from './lib/src-tree.mjs';
import { evidenceOf, statusOf } from './lib/evidence.mjs';

const ROOT = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const META = path.join(ROOT, 'meta');
const UI5 = path.join(ROOT, 'ui5');
const MOCK = path.join(UI5, 'mock');
const ALL = process.argv.includes('--all');
const FRESH = process.argv.includes('--fresh');
const OUT = process.argv.includes('--out')
  ? process.argv[process.argv.indexOf('--out') + 1]
  : 'training-pairs.jsonl';
if (!OUT) {
  console.error('export-training-pairs: --out needs a file path');
  process.exit(2);
}

const TEXT_EXT = ['.json', '.xml', '.js', '.html', '.properties', '.css', '.ts'];

const holdout = fs.existsSync(path.join(UI5, 'holdout.json'))
  ? new Set(JSON.parse(fs.readFileSync(path.join(UI5, 'holdout.json'), 'utf8')).samples)
  : new Set();

const lines = [];
let skippedStatus = 0;
let skippedStale = 0;
let skippedHoldout = 0;
for (const mf of fs.readdirSync(META).sort()) {
  if (!mf.endsWith('.json')) continue;
  const m = JSON.parse(fs.readFileSync(path.join(META, mf), 'utf8'));
  if (m.holdout === true || holdout.has(m.sample)) { skippedHoldout++; continue; }
  const src = fs.readFileSync(path.join(ROOT, m.file), 'utf8');
  const ev = evidenceOf(m, src);
  // default: a port somebody ran. --fresh narrows that to ports whose code is
  // still the code that was run - the only pairs whose output is verified
  // as it stands; --all takes everything (for counting / inspection)
  if (!ALL && !ev.live) { skippedStatus++; continue; }
  if (FRESH && ev.live?.stale) { skippedStale++; continue; }

  const i = m.sample.indexOf('.sample.');
  const lib = m.sample.slice(0, i);
  const name = m.sample.slice(i + '.sample.'.length);
  const sampleDir = path.join(UI5, lib, name);
  if (!fs.existsSync(sampleDir)) continue; // validate-meta reports this

  const input = {};
  for (const f of walkFiles(sampleDir)) {
    if (!TEXT_EXT.includes(path.extname(f).toLowerCase())) continue;
    input[path.relative(UI5, f).split(path.sep).join('/')] = fs.readFileSync(f, 'utf8');
  }
  // shared mocks the sample references by file name (fold sources) — decide
  // against a snapshot of the sample's OWN texts, or a mock added earlier in
  // the loop could transitively pull in a later one by readdir order
  const sampleTexts = Object.values(input);
  if (fs.existsSync(MOCK)) {
    for (const mock of fs.readdirSync(MOCK)) {
      if (!mock.endsWith('.json')) continue;
      if (sampleTexts.some((t) => t.includes(mock))) {
        input[`mock/${mock}`] = fs.readFileSync(path.join(MOCK, mock), 'utf8');
      }
    }
  }

  lines.push(JSON.stringify({
    class: m.class,
    sample: m.sample,
    entity: m.entity,
    status: statusOf(m),
    evidence: ev,
    deviations: m.deviations || [],
    input,
    output: { abap: src },
  }));
}

fs.writeFileSync(OUT, lines.join('\n') + (lines.length ? '\n' : ''));
console.log(`export-training-pairs: ${lines.length} pair(s) -> ${OUT}` +
  ` (${skippedStatus} without a live check skipped${ALL ? '' : ' — pass --all to include'}${FRESH ? `, ${skippedStale} skipped because their code changed after the check` : ''}, ${skippedHoldout} hold-out excluded)`);
