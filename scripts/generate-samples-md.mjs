#!/usr/bin/env node
/*
 * generate-samples-md — SAMPLES.md, the catalogue you can read without an SAP
 * system.
 *
 * This repository had two documents about its ports and neither answered the
 * question somebody arrives with. `api.md` is a COVERAGE table: one row per
 * demo kit sample including the 300 that are not ported, keyed by control and
 * built to show what is missing. The in-system overview app is the catalogue,
 * and reaching it costs an installed framework, an abapGit pull and an HTTP
 * handler. Until then a visitor sees 431 classes called
 * `z2ui5_cl_smpc_app_<number>`, and "is there a port that shows X" has no
 * answer on GitHub.
 *
 * Since the ports carry `" @keywords` and `" @summary`, the catalogue can be
 * written from the classes themselves - which is the point: the same two lines
 * feed this page, the overview app's search box and abap2UI5/mcp-server, so none
 * of the three can say something the class does not.
 *
 * The row shape is deliberately IDENTICAL to abap2UI5/samples and
 * abap2UI5/samples-stack:
 *
 *   | **<title>** — <sub-title>        | [`CLASS`](path) |
 *     <br>the summary sentence
 *     <br><sub>the search terms</sub>
 *
 * One parser reads all three catalogues (mcp-server's `examples` tool), and a
 * reader who has seen one page can read the other two. A change to the shape
 * here is a change to a contract, not to a layout.
 *
 * WHAT THE TITLE IS. The bold half is the CONTROL — the sidecar's `entity`,
 * the one thing an agent asks this catalogue for. It used to be the DESCRIPT's
 * first half, and 241 of the 430 rows carried only their LIBRARY there
 * ("sap.m"), because the scaffolder's DESCRIPT default is
 * `<library> - <truncated demo kit sentence>` — a known gap recorded in
 * abap2UI5/mcp-server's AGENTS.md, whose fix belongs exactly here. After the
 * em dash comes the demo kit's own name for the sample
 * (ui5/descriptions.json, via scripts/lib/sample-names.mjs) whenever it says
 * more than the control already does: `**sap.ui.table.Table** — Basic`,
 * `**sap.m.Wizard** — Wizard Branching`, but plain `**sap.m.Bar**` rather
 * than `sap.m.Bar — Bar`. That is byte-for-byte the `title — sub` form the
 * shared parser has always read on the sibling pages, and the same
 * entity-leads composition mcp-server's catalogue.json adapter produces, so
 * the two surfaces of this corpus finally answer with the same words. The
 * src/03 collection has no sidecar and no demo kit sample; its DESCRIPT
 * `<library> - <control tail>` IS the control name split at the library, so
 * the two halves are joined back (`sap.viz.ui5.controls.VizFrame`) — the same
 * full name each collection class states in its own `@summary`.
 *
 * The one addition this repository makes to that shape is a TRAILING block per
 * row — `<br><sub>✓ live 2026-07-20 · e2e interaction · 2 deviations</sub>` — carrying the sidecar's
 * `evidence`, which used to live only in meta/<class>.json and
 * STATUS.md, invisible to anybody browsing the catalogue. It is safe against
 * the shared parser BY ITS DESIGN, not by luck: mcp-server matches the blocks
 * after a row title as one group and reads the FIRST `<sub>` that does not
 * start `docs:` as the keywords, ignoring blocks it does not know — exactly so
 * that a catalogue can grow a block without breaking the other two. The marker
 * therefore comes AFTER the keywords block and is only emitted when a keywords
 * block exists, or it would be mistaken for one.
 *
 *   node scripts/generate-samples-md.mjs          write it
 *   node scripts/generate-samples-md.mjs --check  fail if it is stale (CI)
 */
import './lib/blocking-stdio.mjs';
import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';
import { readDescript } from './lib/descript.mjs';
import { walkFiles } from './lib/src-tree.mjs';
import { isDemoApp, demoAppOf, loadDemoApps } from './lib/demoapps.mjs';
import { statusOf, evidenceOf, evidenceLabel } from './lib/evidence.mjs';
import { sampleNames } from './lib/sample-names.mjs';
import { libraryOf } from './lib/ui5-libs.mjs';

/* Text order from a FIXED locale: a bare localeCompare( ) collates in the
 * locale of whoever runs the generator (sv_SE puts 'Ä' after 'z'), so the
 * committed output would depend on the machine that wrote it. */
const collate = new Intl.Collator('en').compare;

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const OUT = path.join(ROOT, 'SAMPLES.md');
const CHECK = process.argv.includes('--check');
const nameOf = sampleNames(ROOT);

/* "Action List Item" says nothing that `sap.m.ActionListItem` does not — the
 * demo kit name earns its place after the dash only when it differs from the
 * control in more than spacing and case. */
const token = (s) => String(s || '').toLowerCase().replace(/[^a-z0-9]/g, '');

/* `|` ends a table cell, and `<` opens a tag: the DESCRIPT is read unescaped
 * now (scripts/lib/descript.mjs), so a description containing `<` would reach
 * the page as markup rather than as text. No port's text contains one today —
 * this costs nothing and stops the next one being a rendering bug. */
const cell = (s) => String(s || '')
  .replace(/\|/g, '\\|')
  .replace(/</g, '&lt;')
  .replace(/>/g, '&gt;')
  .trim();

/** Everything the catalogue says about a port, read off the class. */
function scan() {
  const out = [];
  for (const file of walkFiles(path.join(ROOT, 'src'), '.clas.abap')) {
    const cls = path.basename(file, '.clas.abap');
    const source = fs.readFileSync(file, 'utf8');
    if (!/INTERFACES\s+z2ui5_if_app\s*\./i.test(source)) continue;

    const descript = readDescript(file);
    const cut = descript.indexOf(' - ');
    const rel = path.relative(ROOT, file).split(path.sep).join('/');
    const metaPath = path.join(ROOT, 'meta', `${cls}.json`);
    const meta = fs.existsSync(metaPath) ? JSON.parse(fs.readFileSync(metaPath, 'utf8')) : null;

    const header = cut === -1 ? descript : descript.slice(0, cut);
    const tail = cut === -1 ? '' : descript.slice(cut + 3);
    const collection = !meta && cls.includes('_sapui5_');
    const demo = isDemoApp(rel) ? demoAppOf(ROOT, cls) : null;
    const name = meta?.sample ? nameOf(meta.sample) : '';

    out.push({
      cls,
      rel,
      header,
      sub: tail,
      /* The row title — the header comment up top says what and why. */
      title: meta?.entity
        ? meta.entity
        : (demo ? demo.name : (collection && tail ? `${header}.${tail}` : header)),
      variant: meta?.entity && name && token(name) !== token(meta.entity.split('.').pop())
        ? name
        : '',
      summary: (source.match(/^" @summary (.+?)\r?$/m) || [, ''])[1].trim(),
      keywords: (source.match(/^" @keywords (.+?)\r?$/m) || [, ''])[1].trim(),
      sample: meta?.sample || '',
      // the UI5 library this port is about - the section it is filed under.
      // From the sidecar's `entity` where there is one, through the mapping
      // catalogue.json uses: the namespace is not the library, and a section
      // `sap.ui.layout.form` would name a library that does not exist. src/03
      // has no sidecar (those controls ship with SAPUI5, not OpenUI5) and names
      // the library in its DESCRIPT instead.
      lib: meta?.entity
        ? libraryOf(meta.entity)
        : header,
      sapui5: collection,
      demo: Boolean(demo),
      overview: cls === 'z2ui5_cl_smpc_app_000',
      status: meta || demo ? statusOf(meta || demo) : '',
      // what is known about the port, as one phrase (scripts/lib/evidence.mjs)
      evidence: meta || demo
        ? evidenceLabel(evidenceOf(meta || demo, source), fs.existsSync(path.join(ROOT, 'meta', 'interactions', `${cls}.mjs`)))
        : '',
      devCount: (meta?.deviations || []).length,
    });
  }
  return out;
}

/* What the demo kit lists and this repository does NOT rebuild, with the
 * reason - kept in ui5/demoapps.json so the decision sits next to the data
 * rather than in a comment nobody reads. */
const { apps: demokitApps, skipped } = loadDemoApps(ROOT);
const notRebuilt = Object.keys(skipped).length
  ? ['**Not rebuilt, on purpose:**', '', ...Object.entries(skipped).map(
      ([key, why]) => `- **${cell(demokitApps[key]?.name || key)}** — ${cell(why)}`)].join('\n')
  : '';

const all = scan();
const overview = all.find((s) => s.overview);
const ports = all.filter((s) => !s.overview && !s.sapui5 && !s.demo);
const sapui5 = all.filter((s) => s.sapui5);
const demoapps = all.filter((s) => s.demo);

/* The DESCRIPT's second half is NOT rendered here, unlike in the two sibling
 * catalogues, and the difference is a fact about this repository: a port's
 * short text is the demo kit's sentence cut at 60 characters ("An
 * ActionListItem can be used like a"), and the untruncated sentence is the
 * `@summary` directly below it. Printing both would print the same words
 * twice, the first time broken off mid-word. The dash half a row DOES render
 * is the demo kit sample NAME from the snapshot, never the DESCRIPT tail. */
/* The verification marker — the evidence ladder, one symbol each,
 * defined in the legend at the top of the page. The SAPUI5 collection carries
 * none: those classes have no sidecar because they are not ports. */
const MARK = { checked: '✓', reviewed: '◐', generated: '○' };

const row = (s) => {
  /* `**<entity>** — <demo kit sample name>`, the shared `title — sub` row
   * form; the dash half only where the name says more than the control (see
   * the header comment). */
  const head = `**${cell(s.title)}**${s.variant ? ` — ${cell(s.variant)}` : ''}`;
  const summary = s.summary ? `<br>${cell(s.summary)}` : `<br>${cell(s.sub)}`;
  const keywords = s.keywords ? `<br><sub>${cell(s.keywords)}</sub>` : '';
  /* Only ever AFTER a keywords block — the shared parser reads the first
   * <sub> block as the keywords (see the header comment). */
  const mark = keywords && MARK[s.status]
    ? `<br><sub>${MARK[s.status]} ${s.evidence}${s.devCount ? ` · ${s.devCount} deviation${s.devCount === 1 ? '' : 's'}` : ''}</sub>`
    : '';
  return `| ${head}${summary}${keywords}${mark} | [\`${s.cls.toUpperCase()}\`](${s.rel}) |`;
};

const table = (items) => [
  '| Sample | Class |',
  '|---|---|',
  ...items.map(row),
].join('\n');

/* One section per UI5 library, biggest first - somebody looking for a control
 * knows its library (`sap.m.Wizard`), and nothing else about a port groups it
 * as usefully. The class NUMBER groups by porting batch, which is a fact about
 * this repository's history rather than about the ports. */
const byLib = new Map();
for (const s of ports) {
  if (!byLib.has(s.lib)) byLib.set(s.lib, []);
  byLib.get(s.lib).push(s);
}
const libs = [...byLib].sort((a, b) => b[1].length - a[1].length || collate(a[0], b[0]));

const anchor = (t) => t.toLowerCase().replace(/[^\w\- ]/g, '').replace(/ /g, '-');
const jump = libs.map(([lib]) => `[${lib}](#${anchor(lib)})`).join(' · ');

/* A library with more ports than a screen holds is split by CONTROL - the
 * row title, the sidecar's `entity` - under a jump line of its own: sap.m is
 * 377 rows, sixty percent of the repository, and stood under one heading a
 * reader scrolled through to find "sap.m.Table". A small library stays one
 * table; a heading over three rows is noise. The rows themselves do not
 * change shape - the shared parser in abap2UI5/docs reads a row, not a
 * heading - and `####` is below the `##`/`###` levels it takes as sections. */
const SPLIT_ABOVE = 40;
const byControl = (items) => {
  const groups = new Map();
  for (const s of items) {
    if (!groups.has(s.title)) groups.set(s.title, []);
    groups.get(s.title).push(s);
  }
  return [...groups].sort((a, b) => collate(a[0], b[0]));
};
const section = (lib, items) => {
  if (items.length <= SPLIT_ABOVE) return `### ${lib}\n\n${items.length} port(s).\n\n${table(items)}`;
  const groups = byControl(items);
  const controls = groups.map(([control, ports]) => `[${control.slice(lib.length + 1)}](#${anchor(control)})${ports.length > 1 ? ` (${ports.length})` : ''}`).join(' · ');
  const blocks = groups.map(([control, ports]) => `#### ${control}\n\n${table(ports)}`).join('\n\n');
  return `### ${lib}\n\n${items.length} port(s), by control:\n\n${controls}\n\n${blocks}`;
};

const body = libs
  .map(([lib, items]) => section(lib, items))
  .join('\n\n');

const page = `<!-- Generated by scripts/generate-samples-md.mjs. Do not edit by hand:
     run \`npm run samples:md\` and commit the result (AGENTS.md section 7). -->

# The sample catalogue

Every port in this repository — ${ports.length + sapui5.length} of them — with what it shows and a
link to its source. This is the [overview app](${overview ? overview.rel : ''})
as a page you can read here, before installing anything.

**What this repository is:** the UI5 demo kit, rebuilt in ABAP. Each port
answers "how is this control expressed in abap2UI5", and its sentence below is
the demo kit's own description of the sample it was rebuilt from. For the
neighbouring question — *has somebody already built an app that does X* — see
[abap2UI5/samples](https://github.com/abap2UI5/samples/blob/main/SAMPLES.md);
for apps that need something from your stack (OData, RAP, APC, the launchpad),
[abap2UI5/samples-stack](https://github.com/abap2UI5/samples-stack/blob/main/SAMPLES.md).
All three pages have the same shape on purpose.

**To run one:** install [abap2UI5](https://github.com/abap2UI5/abap2UI5), pull
this repository with [abapGit](https://abapgit.org), then open
\`<your endpoint>?app_start=<the class in the right-hand column>\`. Or start
\`${overview ? overview.cls.toUpperCase() : ''}\` and click through them there.

**To read one:** click the class. Every port is a single class, so the link is
the whole sample.

**How far each one is verified** — the small marker closing a row:
✓ \`live\`, run in a real system - this port on its own, or \`(collective)\` as part of a run recorded as a whole ·
◐ \`read\`, read against its original, not yet run ·
○ no evidence, machine-written.
\`code changed since\` means the class is no longer the code that evidence was taken on;
\`e2e interaction\` means the nightly run drives the port, \`e2e boot only\` that it only starts and renders it.
\`· n deviations\` counts the declared, typed differences from the original —
what each one is lives in the port's \`meta/<class>.json\`, and
[STATUS.md](STATUS.md) carries the corpus-wide tallies. The SAPUI5 collection
at the end carries no marker: those are hand-written samples, not ports.

For what is NOT here — which demo kit samples are still unported and why — see
[api.md](api.md), the coverage table.

---

## The ports — by UI5 library

${jump}

${body}

---

## UI5 demo apps — \`src/04\`

${demoapps.length} of the demo kit's own [demo apps](https://sdk.openui5.org/demoapps) —
whole applications rather than single-control samples — each rebuilt as ONE
self-contained abap2UI5 class. They are not 1:1 control ports and carry no
sidecar: what deviates from the original (a router, a browser-side model, an
OData mock server) is named in the class's own ABAP Doc header.

${table(demoapps)}

${notRebuilt}

---

## SAPUI5-only controls — \`src/03\`

${sapui5.length} controls that ship with SAPUI5 and not with OpenUI5, so there is no demo
kit original in this repository's sample universe and no 1:1 port. They are
collected as orientation — how the control is expressed in abap2UI5 — and are
held to a lower bar than the ports above.

${table(sapui5)}

---

_Generated from the classes and their sidecars: the bold title is the control
(\`entity\` in \`meta/<class>.json\`), the name after the dash is the demo
kit's own name for the sample (\`ui5/descriptions.json\`) where it says more
than the control does, the sentence is \`" @summary\`, the small type is
\`" @keywords\` and the verification marker comes from the sidecar's
\`evidence\`. Change one of those and this page moves with it —
\`npm run samples:md\`._
`;

if (CHECK) {
  const current = fs.existsSync(OUT) ? fs.readFileSync(OUT, 'utf8') : '';
  if (current !== page) {
    console.error('SAMPLES.md is stale — run `npm run samples:md` and commit the result.');
    process.exit(1);
  }
  console.log(`SAMPLES.md: current (${ports.length} ports, ${demoapps.length} demo apps, ${sapui5.length} SAPUI5-only)`);
} else {
  fs.writeFileSync(OUT, page);
  console.log(`SAMPLES.md: ${ports.length} ports in ${libs.length} librarie(s), ${demoapps.length} demo app(s), ${sapui5.length} SAPUI5-only`);
}
