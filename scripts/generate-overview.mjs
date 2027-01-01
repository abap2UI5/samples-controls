#!/usr/bin/env node
/*
 * Generates the in-system overview app src/z2ui5_cl_smpc_app_000.clas.*
 * — an abap2UI5 app that lists every ported sample as one row of a table with
 * columns: Module, Control (-> OpenUI5 API), Sample (name -> OpenUI5 repo
 * source, ↗ -> live OpenUI5 fullscreen sample), abap2UI5 (class name ->
 * generated class on GitHub, ↗ -> starts the app) and Note (green check when
 * live-verified; orange 1.71+ badge when the port keeps members newer than
 * UI5 1.71; hint button opens the deviations popup). Every link opens in
 * a NEW browser tab (target="_blank"; the ↗ start link uses ?app_start=).
 * A second, small table lists the src/04 demo apps, which have no sidecar
 * and are read from ui5/demoapps.json instead.
 * Reads everything else from the meta/ sidecars (the source of truth for sample,
 * entity, checked and deviations - the three `"` header lines a port carries,
 * @keywords / @summary / @origin, are themselves generated from the sidecar
 * and the DESCRIPT, so the sidecar stays the one source).
 *
 * Run:  node scripts/generate-overview.mjs
 *       node scripts/generate-overview.mjs --only src/01 --out <dir>
 *         (the overview of ONE category folder, written into <dir> instead
 *          of src/ - what scripts/build-core.mjs puts on the `core` branch;
 *          the demo apps live in src/04 and are left out with it)
 *       node scripts/generate-overview.mjs --update-entities
 *         (rebuilds ui5/openui5-entities.json from the installed @openui5
 *          sources - needs node_modules; see the oracle comment below)
 */

import './lib/blocking-stdio.mjs';
import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';
import { loadUniverseSnapshot, enrichFromProperties } from './lib-universe.mjs';
import { openui5Membership } from './lib/overview-openui5.mjs';
import { buildApps, buildDemoApps } from './lib/overview-model.mjs';
import { emitOverview } from './lib/overview-emit.mjs';
import { formatSource } from './lib/format-chain.mjs';

const ROOT = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const SRC = path.join(ROOT, 'src');
const META = path.join(ROOT, 'meta');
const CLASS = 'z2ui5_cl_smpc_app_000';
const arg = (name) => (process.argv.includes(name) ? process.argv[process.argv.indexOf(name) + 1] : null);
const ONLY = arg('--only');
const OUT_DIR = arg('--out') ? path.resolve(arg('--out')) : SRC;
if (ONLY && !/^src\/\d\d$/.test(ONLY)) { console.error('--only takes a category folder: src/01'); process.exit(2); }
if (ONLY && OUT_DIR === SRC) { console.error('--only needs --out <dir>: src/ always carries the overview of every port'); process.exit(2); }
const OUT_ABAP = path.join(OUT_DIR, `${CLASS}.clas.abap`);
const OUT_XML = path.join(OUT_DIR, `${CLASS}.clas.xml`);

// control availability from the sample-universe snapshot (same source as the
// coverage docs): the release a control appeared in + whether it is deprecated
const uni = loadUniverseSnapshot();
if (!uni) { console.error('ui5/universe.json missing — the overview needs the sample-universe snapshot.'); process.exit(1); }
const uniMap = new Map();
for (const lib of uni.libs) for (const s of lib.samples) uniMap.set(`${lib.lib}|${s.name}`, s);

/* The three seams this file was split along on 2026-08-28. It had grown to
 * 1477 lines mixing the src walk, an OpenUI5 entity probe, version
 * comparison, column-width maths, ABAP statement-size budgeting, text
 * hoisting and the whole emitted class — and AGENTS.md's answer was to tell
 * agents to grep it and never read it whole, which is a workaround for a
 * structural problem rather than a property of the file. What is left here
 * is the pipeline: read the snapshot, ask the oracle, build the model, emit
 * it, format it, write it. Every module carries the code unchanged, so the
 * generated class is byte-identical across the split — which is what the
 * meta_valid diff gate proves on every run. */
const { controls: OPENUI5_CONTROLS, inOpenUI5 } = openui5Membership({
  ROOT,
  META,
  update: process.argv.includes('--update-entities'),
});

// scope fallback (the same lib-universe enrichment generate-coverage uses):
// the universe snapshot carries since:null for most controls, so fill the
// nulls from the control-level @since/@deprecated that the linter's generate-metadata.mjs
// parses out of the OpenUI5 sources — the overview's Since column and the
// deprecation strikethrough then match the authoritative scope verdict.
for (const [k, s] of uniMap) uniMap.set(k, enrichFromProperties(OPENUI5_CONTROLS, s));

const apps = buildApps({ ROOT, META, uniMap, inOpenUI5 }).filter((a) => !ONLY || a.file.startsWith(`${ONLY}/`));
// the src/04 demo apps have no sidecar (AGENTS §3) - their own table, from ui5/demoapps.json
const demos = ONLY ? [] : buildDemoApps({ ROOT });

const { abap, xml } = emitOverview({ apps, demos, CLASS });

/* The view chains above are emitted from template strings at a fixed indent,
 * which cannot know the base column of the statement they land in. Run the
 * result through the same formatter the corpus is checked with, so generated
 * code carries the layout rule instead of quietly reintroducing the drift. */
fs.writeFileSync(OUT_ABAP, formatSource(abap, { skipMethods: ['get_catalog'] }));
fs.writeFileSync(OUT_XML, xml);
console.log(`${CLASS}: ${apps.length} apps across ${new Set(apps.map((a) => a.control)).size} controls, ${demos.length} demo apps`);
