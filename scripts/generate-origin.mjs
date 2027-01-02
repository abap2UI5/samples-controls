#!/usr/bin/env node
/*
 * generate-origin — give every port the one line that says where it came from
 * and how far it is verified.
 *
 * `" @keywords` answers "which words find this port", `" @summary` answers
 * "is this the one I want". What neither says is the third thing a reader IN
 * THE SYSTEM asks of a port: which demo kit sample is this a rebuild of, and
 * has a human ever seen it run. Both facts exist - in meta/<class>.json, the
 * sidecar - and the sidecar is exactly what does not reach the system:
 * abapGit pulls src/, and the class file is all a developer in ADT, a search
 * engine or an agent reading GitHub raw gets (AGENTS.md, "Metadata: what goes
 * on the class"). Only 15 of 637 ports named their original anywhere in the
 * source; 208 of them are machine-written and never run, and the source said
 * nothing about that either.
 *
 * So a third generated line, under the two:
 *
 *   " @origin sap.m.sample.ActionListItem - https://sdk.openui5.org/entity/sap.m.ActionListItem/sample/sap.m.sample.ActionListItem (evidence: live 2026-07-20 - run in a system)
 *
 * the demo kit sample, the URL of its page in the demo kit - the same page
 * api.md links - and the sidecar's evidence, spelled out so the class says
 * what is known about it: `live <date> - run in a system`, `live <date> -
 * part of a collective run`, `read <date> - read against the original, not
 * run`, `none - machine-written, not yet read or run`, each with `; code
 * changed since` when the class no longer is the code the evidence was taken
 * on. A plain `"` comment, like the two above it:
 * not ABAP Doc, so the pattern-lint rule against `"!` in a port is untouched
 * and SLIN/ATC see nothing. Nothing here is invented - every word comes out
 * of the sidecar, and `--check` holds the line to it, so a port whose
 * evidence moves in meta/ - or whose code moves under its evidence - without
 * a regeneration turns this gate red rather than lying in the class.
 *
 * The src/04 demo apps get the same line from the other source this repository
 * keeps: ui5/demoapps.json names the app a class rebuilds and how far it is
 * verified, so an @origin line is writable for them too - it points at the demo
 * apps page rather than at a sample page, because a demo app has no sample page.
 *
 * The SAPUI5-only collection in src/03 has no sidecar, no demo kit original and
 * its own ABAP Doc naming the control: its line is hand-written, and this
 * script neither writes nor checks it. The generated overview app writes its
 * own header (scripts/generate-overview.mjs).
 *
 *   node scripts/generate-origin.mjs          write the lines
 *   node scripts/generate-origin.mjs --check  fail if a line is missing or
 *                                             out of date (CI runs this)
 */
import './lib/blocking-stdio.mjs';
import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';
import { walkFiles } from './lib/src-tree.mjs';
import { isDemoApp, demoAppOf } from './lib/demoapps.mjs';
import { evidenceOf } from './lib/evidence.mjs';

const ROOT = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const CHECK = process.argv.includes('--check');

/* The demo kit page of a sample: the entity's page, opened on that sample -
 * the same address api.md and the overview app send a reader to. */
const DEMOKIT = process.env.DEMOKIT || 'https://sdk.openui5.org';
const pageOf = (entity, sample) => `${DEMOKIT}/entity/${entity}/sample/${sample}`;

/* The generated overview app is owned by generate-overview.mjs, which writes
 * its whole header. */
const GENERATED = 'z2ui5_cl_smpc_app_000';

/* What is known about the port, IN the class: a reader in ADT has no sidecar
 * and no TRAINING.md. Until 2027-01 this was the ladder word (`status:
 * checked - verified in a running system`), which said how far a port got and
 * not on which code - a port rewritten after its check kept the sentence. The
 * line now carries the evidence itself (scripts/lib/evidence.mjs): what was
 * done, when, and whether the class has changed since. The e2e half of the
 * label stays out of the class: it depends on a file under meta/, and a
 * class header that moves when a test is added is churn in 670 files. */
const EXPLAIN = {
  port: 'run in a system',
  collective: 'part of a collective run',
  read: 'read against the original, not run',
  none: 'none - machine-written, not yet read or run',
};
/** The parenthesis, in falling length: explained, bare, and - for the two
 *  sample ids that leave no room at all - without the word `evidence`. */
function evidenceForms(meta, source) {
  const ev = evidenceOf(meta, source);
  const best = ev.live ? 'live' : ev.read ? 'read' : null;
  if (!best) return [`(evidence: ${EXPLAIN.none})`, '(evidence: none)'];
  const what = best === 'live' ? EXPLAIN[ev.live.scope] : EXPLAIN.read;
  const head = `${best} ${ev[best].date}`;
  const stale = ev[best].stale;
  return [
    `(evidence: ${head} - ${what}${stale ? '; code changed since' : ''})`,
    `(evidence: ${head}${stale ? '; code changed since' : ''})`,
    `(${head}${stale ? ', changed since' : ''})`,
    `(${head}${stale ? ', stale' : ''})`,
  ];
}

const problems = [];
let write = 0;
let already = 0;
let skipped = 0;

for (const file of walkFiles(path.join(ROOT, 'src'), '.clas.abap')) {
  const cls = path.basename(file, '.clas.abap');
  if (cls === GENERATED) continue;
  const source = fs.readFileSync(file, 'utf8');
  if (!/INTERFACES\s+z2ui5_if_app\s*\./i.test(source)) continue;

  const rel = path.relative(ROOT, file);
  let line = '';
  if (isDemoApp(rel)) {
    const app = demoAppOf(ROOT, cls);
    if (!app) {
      problems.push(`${cls}: sits in src/04 but ui5/demoapps.json names no app for it - add it to the \`ports\` block`);
      continue;
    }
    line = `" @origin demo app ${app.name} (${app.key}) - ${DEMOKIT}/demoapps ${evidenceForms(app, source)[0]}`;
  }

  const metaPath = path.join(ROOT, 'meta', `${cls}.json`);
  if (!line && !fs.existsSync(metaPath)) { skipped += 1; continue; }   // the src/03 collection
  const meta = line ? {} : JSON.parse(fs.readFileSync(metaPath, 'utf8'));

  if (!line && (!meta.sample || !meta.entity || !meta.evidence)) {
    problems.push(`${cls}: the sidecar names no sample, no entity or no evidence - nothing to write an @origin line from`);
    continue;
  }
  /* The explained evidence is the line; the shorter forms are the fallback
   * for the sample ids long enough to push it over abaplint's 255
   * (sap.ui.table.sample.TreeTable.HierarchyMaintenanceJSONTreeBinding, app
   * 365, and the p13n samples). The meaning is on every sibling line, and a
   * short line is better than none. */
  const head = line ? '' : `" @origin ${meta.sample} - ${pageOf(meta.entity, meta.sample)}`;
  if (!line) {
    const forms = evidenceForms(meta, source).map((f) => `${head} ${f}`);
    line = forms.find((f) => f.length <= 255) || forms[forms.length - 1];
  }
  if (line.length > 255) {
    problems.push(`${cls}: the @origin line would be ${line.length} characters, over abaplint's 255`);
    continue;
  }
  const have = (source.match(/^" @origin .*$/m) || [null])[0];

  if (have === line) { already += 1; continue; }
  if (CHECK) {
    problems.push(have
      ? `${cls}: the @origin line is out of date — run \`npm run origin\``
      : `${cls}: no \`" @origin\` line — run \`npm run origin\``);
    continue;
  }
  /* Under the summary line, so the three header lines stand in one order in
   * every port: what finds it, what it shows, where it came from. */
  fs.writeFileSync(file, have
    ? source.replace(/^" @origin .*$/m, line)
    : (/^" @summary .*$/m.test(source)
      ? source.replace(/^(" @summary .*)$/m, `$1\n${line}`)
      : (/^" @keywords .*$/m.test(source)
        ? source.replace(/^(" @keywords .*)$/m, `$1\n${line}`)
        : `${line}\n${source}`)));
  write += 1;
}

console.log(CHECK
  ? `origin: ${already} port(s) name their demo kit sample and their evidence; ${skipped} collection class(es) skipped (no sidecar; their line is hand-written)`
  : `origin: ${write} written, ${already} already current, ${skipped} collection class(es) skipped`);

if (problems.length) {
  console.error(`\n${problems.length} problem(s):`);
  for (const p of problems.slice(0, 10)) console.error(`  ${p}`);
  if (problems.length > 10) console.error(`  … and ${problems.length - 10} more`);
  console.error('\nThe line is read off meta/<class>.json - fix the sidecar, then run the generator.');
  process.exit(1);
}
