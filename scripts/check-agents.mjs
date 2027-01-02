#!/usr/bin/env node
/*
 * check-agents — AGENTS.md stays something a session can read first.
 *
 *   node scripts/check-agents.mjs [--list]
 *
 * AGENTS.md is the one file every agent reads before it does anything, and
 * its own section 10 says "never grow this file with step-specific material".
 * Nothing held it to that: on 2027-01-01 it stood at 113 KB, a third of it
 * the reasoning and history behind rules rather than the rules. A file that
 * size is skimmed, and a skimmed rule file is how a rule gets broken.
 *
 * Three checks:
 *
 *  1. SIZE - at most BUDGET bytes. Over it, the answer is never to raise the
 *     number: the rule stays here in a line or two, the reasoning moves to
 *     the guide the task table points at (docs/reference.md,
 *     docs/conventions.md, docs/gotchas.md, a skill under .claude/skills/).
 *  2. DATED PARAGRAPHS - a paragraph that carries a date is usually history
 *     ("until 2026-08-18 this was ..."), and history belongs in
 *     docs/history.md or a long form. The count is pinned and may only fall.
 *  3. POINTERS - every guide this file names exists, the section numbers the
 *     rest of the repository cites ("AGENTS §6") are still headings, and so
 *     are the two headings of the Metadata block, which is shared text that
 *     abap2UI5's `check:shared` compares.
 *
 * Exit 0 clean, 1 on a finding.
 */
import './lib/blocking-stdio.mjs';
import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';

const ROOT = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const FILE = path.join(ROOT, 'AGENTS.md');
/** Bytes. Not a target to fill - the file stood at 38 KB when this was set. */
const BUDGET = 45000;
/** Paragraphs carrying a YYYY-MM-DD date; lower it whenever the count falls. */
const DATED_BUDGET = 6;
const SECTIONS = 10;

const text = fs.readFileSync(FILE, 'utf8');
const errors = [];
const notes = [];

const bytes = Buffer.byteLength(text);
if (bytes > BUDGET) {
  errors.push(`AGENTS.md is ${bytes} bytes, over the ${BUDGET} budget by ${bytes - BUDGET} - keep the rule in a line or two and move the reasoning to the guide the task table names (docs/reference.md, docs/conventions.md, docs/gotchas.md, a skill); do not raise BUDGET`);
}

// a paragraph is a block between blank lines; a table row or a list item
// counts as its own, since one dated row is one piece of history
const paragraphs = text.split(/\n\s*\n/).flatMap((block) => (/^\s*(\||- )/.test(block) ? block.split(/\n(?=\s*(?:\||- ))/) : [block]));
const dated = paragraphs.filter((p) => /\b20\d\d-\d\d-\d\d\b/.test(p));
if (process.argv.includes('--list')) for (const p of dated) console.log(`  dated: ${p.trim().replace(/\s+/g, ' ').slice(0, 140)}`);
if (dated.length > DATED_BUDGET) {
  errors.push(`${dated.length} paragraphs carry a date, over the pinned ${DATED_BUDGET} - a dated paragraph is history: state the rule without its date and put the story in docs/history.md or the long form (--list names them)`);
} else if (dated.length < DATED_BUDGET) {
  notes.push(`${dated.length} dated paragraph(s), below the pinned ${DATED_BUDGET} - lower DATED_BUDGET in scripts/check-agents.mjs in this change`);
}

for (const ref of new Set(text.match(/(?:docs|\.claude\/skills|scripts\/probes)\/[\w./-]+\.md/g) || [])) {
  if (!fs.existsSync(path.join(ROOT, ref))) errors.push(`AGENTS.md names ${ref}, which does not exist`);
}
for (let n = 1; n <= SECTIONS; n++) {
  if (!new RegExp(`^## ${n}\\. `, 'm').test(text)) errors.push(`section ${n} is gone - "AGENTS §${n}" is cited across scripts, skills and sidecars; keep the heading "## ${n}. ..."`);
}

// The Metadata block is shared text: abap2UI5's `check:shared` compares it
// with its own .github/shared/agents-metadata.md, minus the one subsection
// this repository adds. Shortening it here turns a gate red in ANOTHER
// repository (it did, on the day this file was put on its budget).
for (const heading of ['## Metadata: what goes on the class, and what goes beside it', '### In this repository']) {
  if (!text.split('\n').includes(heading)) errors.push(`the heading "${heading}" is gone - the Metadata section is a checked copy of abap2UI5's .github/shared/agents-metadata.md and only "### In this repository" is this repository's to edit`);
}

for (const n of notes) console.log(`note: ${n}`);
for (const e of errors) console.log(`ERROR ${e}`);
console.log(`check-agents: AGENTS.md ${bytes} of ${BUDGET} bytes, ${dated.length} dated paragraph(s) (pinned ${DATED_BUDGET}), ${errors.length} error(s)`);
process.exit(errors.length ? 1 : 0);
