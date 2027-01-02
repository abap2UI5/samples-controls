#!/usr/bin/env node
/*
 * Port scaffolder — turn an OpenUI5 demo-kit sample into a ready-to-fill port
 * skeleton, so the mechanical boilerplate (template archive, library package,
 * class stub, clas.xml, meta sidecar, next app number, lib→folder) is done for
 * you and only the view rebuild remains.
 *
 *   node scripts/scaffold.mjs <sample> [options]
 *
 *   <sample>   sap.ui.table.sample.RowModes   (full id)
 *              sap.ui.table/RowModes          (lib/name)
 *              RowModes                        (bare name — looked up in universe.json)
 *
 *   --batch <bNN>   stamp an explicit batch into the meta sidecar
 *   --new-batch     open the next batch number for the library
 *   --dry-run       print what would be created, write nothing
 *   --force         scaffold an out-of-scope sample (maintainer decision)
 *
 * Through npm the flags need the separator, or npm keeps them for itself:
 *   npm run scaffold -- <sample> --dry-run
 *
 * Leaves the view as a TODO placeholder: structural_diff will (correctly) fail
 * until you rebuild ui5/<lib>/<Name>/*.view.xml 1:1 in view_display. When the
 * sample loads a JSON mock, the scaffolder prints the json-to-abap command to
 * inline that data.
 */

import './lib/blocking-stdio.mjs';
import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';
import { libFolder, catFolder, CAT_CTEXT, LIB_CTEXT } from './lib-packages.mjs';
import { isSkippedDir } from './lib/src-tree.mjs';
import { clipAtWord } from './lib/clip.mjs';
import { lockUnit } from './lib/archive-lock.mjs';

const ROOT = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const META = path.join(ROOT, 'meta');
const SRC = path.join(ROOT, 'src');
const UI5 = path.join(ROOT, 'ui5');

const argv = process.argv.slice(2);
const flags = { };
const positional = [];
for (let i = 0; i < argv.length; i++) {
  const a = argv[i];
  if (a === '--batch') flags.batch = argv[++i];
  else if (a === '--new-batch') flags.newBatch = true;
  else if (a === '--dry-run') flags.dryRun = true;
  else if (a === '--force') flags.force = true;
  else positional.push(a);
}
// An argument that is silently dropped here WRITES a port somebody only
// wanted to preview, so nothing unread gets past this point.
{
  const refuse = (m) => {
    if (m) console.error(`scaffold: ${m}`);
    console.error('usage: node scripts/scaffold.mjs <sample> [--batch bNN | --new-batch] [--dry-run] [--force]');
    process.exit(2);
  };
  // `npm run scaffold X --dry-run` hands the flag to npm, which passes it on
  // only as an environment variable. Nested processes inherit those, so they
  // count only when this script IS the npm script.
  const swallowed = process.env.npm_lifecycle_event === 'scaffold'
    ? ['dry-run', 'new-batch', 'batch', 'force'].filter((f) => process.env[`npm_config_${f.replace('-', '_')}`] && !argv.includes(`--${f}`))
    : [];
  if (swallowed.length) refuse(`npm swallowed ${swallowed.map((f) => `--${f}`).join(' ')} - write \`npm run scaffold -- <sample> --${swallowed[0]}\``);
  const unknown = positional.filter((a) => a.startsWith('-'));
  if (unknown.length) refuse(`unknown argument ${unknown.join(' ')}`);
  if (positional.length > 1) refuse(`one sample at a time, got ${positional.join(' ')}`);
  if (argv.includes('--batch') && (!flags.batch || flags.batch.startsWith('-'))) refuse('--batch needs a batch id (bNN)');
  if (!positional.length) refuse();
}
const input = positional[0];

// ---------- resolve the sample -> { lib, name, entity } ----------
const universe = JSON.parse(fs.readFileSync(path.join(UI5, 'universe.json'), 'utf8'));
function lookupUniverse(name, lib) {
  // collect ALL matches — a bare name existing in two libs must error as
  // ambiguous, not silently scaffold against whichever lib comes first
  const hits = [];
  for (const l of universe.libs) {
    if (lib && l.lib !== lib) continue;
    const s = l.samples.find((s) => s.name.toLowerCase() === name.toLowerCase());
    if (s) hits.push({ lib: l.lib, name: s.name, entity: s.entity, since: s.since || null, deprecated: s.deprecated || null });
  }
  return hits;
}
function resolveSample(str) {
  let lib, name;
  if (str.includes('.sample.')) { lib = str.slice(0, str.indexOf('.sample.')); name = str.slice(str.indexOf('.sample.') + '.sample.'.length); }
  else if (str.includes('/')) { [lib, name] = str.split('/'); }
  else { name = str; }
  const hits = lookupUniverse(name, lib);
  if (hits.length === 1) return hits[0];
  if (hits.length > 1) { console.error(`ambiguous "${name}" — qualify with a lib:\n  ${hits.map((h) => `${h.lib}/${h.name}`).join('\n  ')}`); process.exit(1); }
  if (lib) return { lib, name, entity: `${lib}.${name}` }; // explicit lib, not in universe
  console.error(`sample "${name}" not found in ui5/universe.json — pass a qualified <lib>/<name>`); process.exit(1);
}
/* ui5/entity-overrides.json supplies the owning entity where the upstream
 * docuindex has a gap (generate-coverage.mjs, generate-status.mjs and
 * scope-of.mjs all apply it). Without it here the sidecar keeps the
 * universe's null, and generate-overview.mjs dies sorting on entity.
 * Found 2026-08-09 on sap.ui.layout.sample.Form480 / SimpleForm480. */
const OVERRIDES = (() => {
  const f = path.join(UI5, 'entity-overrides.json');
  return fs.existsSync(f) ? JSON.parse(fs.readFileSync(f, 'utf8')).overrides || {} : {};
})();
const resolved = resolveSample(input);
if (!resolved.entity || resolved.entity.includes('.sample.')) {
  const override = OVERRIDES[`${resolved.lib}.sample.${resolved.name}`];
  if (override) resolved.entity = override;
}
const { lib, name, entity } = resolved;

// ---------- already ported? ----------
// A second port would also overwrite the archived original the first one was
// rebuilt from and re-lock it at today's upstream, which no gate can tell
// from a deliberate refresh. Not even --force: that is a scope decision.
for (const f of fs.readdirSync(META).filter((n) => n.endsWith('.json'))) {
  let m;
  try { m = JSON.parse(fs.readFileSync(path.join(META, f), 'utf8')); } catch { continue; }
  if (m?.sample !== `${lib}.sample.${name}`) continue;
  console.error(`refusing to scaffold ${m.sample}: already ported as ${m.class} (${m.file}).`);
  console.error(`To hold that port to today's original: node scripts/check-upstream-drift.mjs --openui5 <checkout> --refresh ${lib}/${name}`);
  process.exit(1);
}

// set by the scope pre-check: the control is newer than 1.71 — in scope, but
// the port starts with a POST_171 deviation naming it, which files it in src/02
let post171Since = null;

// ---------- scope + hold-out pre-checks ----------
// Both used to be MANUAL steps in the batch-planning prose (AGENTS §1) —
// exactly the kind an agent skips. The scope verdict mirrors
// generate-coverage.mjs scopeOf (universe facts enriched from
// ui5/properties.json, deprecation, non-app families), so
// the scaffolder refuses what the coverage gate would fail later anyway.
// scope-exceptions.json entries — a maintainer decision — pass with a note;
// --force scaffolds regardless, for exactly that kind of decision.
{
  const sampleId = `${lib}.sample.${name}`;
  // A hold-out sample (ui5/holdout.json) is scaffolded like any other - what
  // keeps it out of the prompt references and the training pairs is
  // `"holdout": true` in its sidecar, written below. (This refused until
  // 2027-01: the set was kept unported, and a probe needed --force.)
  const holdout = JSON.parse(fs.readFileSync(path.join(UI5, 'holdout.json'), 'utf8')).samples || [];
  flags.holdout = holdout.includes(sampleId);
  if (flags.holdout) console.error(`note: ${sampleId} is a hold-out sample - its sidecar gets "holdout": true (never a prompt reference, never a training pair).`);

  const sinceLeq171 = (since) => {
    if (!since) return true;
    const m = String(since).match(/^(\d+)\.(\d+)/);
    return m ? (+m[1] < 1 || (+m[1] === 1 && +m[2] <= 71)) : false;
  };
  const propsFile = path.join(UI5, 'properties.json');
  const propsControls = fs.existsSync(propsFile)
    ? JSON.parse(fs.readFileSync(propsFile, 'utf8')).controls || {}
    : {};
  const c = entity && propsControls[entity];
  const since = resolved.since || c?.since || null;
  const deprecated = resolved.deprecated || c?.deprecated || null;
  const nonappFile = path.join(UI5, 'scope-nonapp.json');
  const families = fs.existsSync(nonappFile)
    ? JSON.parse(fs.readFileSync(nonappFile, 'utf8')).families || []
    : [];
  const nonapp = families.find((f) =>
    (!f.lib || f.lib === lib)
    && (!f.entityPrefix || (entity || '').startsWith(f.entityPrefix))
    && (!f.namePrefix || name.startsWith(f.namePrefix))
    && (f.entityPrefix || f.namePrefix)) || null;

  const verdict = !entity || entity.includes('.sample.') ? 'unknown'
    : deprecated ? 'deprecated'
      : nonapp ? 'nonapp' : 'in';
  if (verdict === 'in' && !sinceLeq171(since)) {
    post171Since = since;
    console.log(`note: control ${entity} is @since ${since} — newer than the 1.71 floor: in scope, scaffolded with a POST_171 deviation into src/02 (AGENTS §1)`);
  }

  if (verdict === 'unknown') {
    console.log(`note: no control metadata for ${sampleId} — scope not judged (verify with scripts/scope-of.mjs)`);
  } else if (verdict !== 'in') {
    const facts = verdict === 'deprecated'
      ? `control ${entity} is deprecated (${deprecated?.since || deprecated?.text || deprecated})`
      : `non-app sample family (${nonapp.reason || 'ui5/scope-nonapp.json'})`;
    const excFile = path.join(UI5, 'scope-exceptions.json');
    const exceptions = fs.existsSync(excFile)
      ? JSON.parse(fs.readFileSync(excFile, 'utf8')).exceptions || []
      : [];
    const exc = exceptions.find((e) => e.sample === sampleId);
    if (exc) {
      console.log(`note: ${sampleId} is out of scope (${verdict}) — documented exception: ${exc.reason?.slice(0, 100)}`);
    } else if (flags.force) {
      console.log(`WARNING: scaffolding OUT-OF-SCOPE sample ${sampleId} under --force (${facts}) — the coverage gate will fail until ui5/scope-exceptions.json carries a maintainer decision`);
    } else {
      console.error(`refusing to scaffold ${sampleId}: OUT OF SCOPE — ${facts}.`);
      console.error('The coverage gate (generate-coverage.mjs) fails ported out-of-scope samples without a ui5/scope-exceptions.json entry.');
      console.error('Verify with scripts/scope-of.mjs; --force scaffolds anyway (maintainer decision).');
      process.exit(1);
    }
  }
}

// ---------- entity -> src/<category>/<library> ----------
// The category is derived from the sidecar (AGENTS §3); a fresh scaffold has no
// deviation yet, so it starts in the <= 1.71 half of its flavour — unless its
// control is newer than 1.71, whose POST_171 deviation is written right away.
// Declare a POST_171 deviation later and validate-meta names the folder to
// move it to.
const startDeviations = post171Since
  ? [{ type: 'POST_171', since: post171Since.replace(/^(\d+\.\d+)\.0$/, '$1'), target: [`api:${entity}`], what: `the ${entity} control (since UI5 ${post171Since}) is newer than 1.71 and is the whole point of this sample - kept 1:1, the app needs a UI5 release >= ${post171Since}.` }]
  : [];
const libNr = libFolder(lib);
if (!libNr) {
  console.error(`no library package for "${lib}" — extend LIB_FOLDER in scripts/lib-packages.mjs`);
  process.exit(1);
}
const catNr = catFolder({ sample: `${lib}.sample.${name}`, entity, deviations: startDeviations });
const folder = `${catNr}/${libNr}`;

// ---------- locate the OpenUI5 template dir ----------
const libPath = lib.replace(/\./g, '/');
const SRC_ROOTS = [process.env.OPENUI5_SRC, path.join(ROOT, 'openui5'), path.join(ROOT, '..', 'fork-openui5'), path.join(ROOT, '..', 'openui5')].filter(Boolean);
// a GROUP-nested sample is named `<Group>.<Child>` (TreeTable.JSONTreeBinding)
// — its source folder is sample/<Group>/<Child>; the ui5/ archive folder keeps
// the dotted name (ui5/<lib>/<Group>.<Child>/)
const namePath = name.replace(/\./g, '/');
let templateDir = null;
for (const r of SRC_ROOTS) {
  const cand = path.join(r, 'src', lib, 'test', libPath, 'demokit', 'sample', namePath);
  if (fs.existsSync(cand)) { templateDir = cand; break; }
}
if (!templateDir) {
  console.error(`template not found for ${lib}/${name}. Looked under:\n  ${SRC_ROOTS.map((r) => path.join(r, 'src', lib, 'test', libPath, 'demokit', 'sample', namePath)).join('\n  ')}\nSet OPENUI5_SRC to your OpenUI5 checkout.`);
  process.exit(1);
}

// ---------- next app number ----------
let maxNum = 0;
for (const f of fs.readdirSync(META)) { const m = f.match(/app_(\d+)\.json$/); if (m) maxNum = Math.max(maxNum, +m[1]); }
const num = String(maxNum + 1).padStart(3, '0');
const cls = `z2ui5_cl_smpc_app_${num}`;

// ---------- batch ----------
// The batch is generation/PR bookkeeping only — it lives in the meta sidecar,
// not in the tree (the b<nn> subpackages were flattened away: one package per
// library, AGENTS §3). So the batch numbering is read back from the sidecars
// of this library instead of from the folder names.
const libBatches = [...new Set(
  fs.readdirSync(META)
    .filter((f) => f.endsWith('.json'))
    .map((f) => { try { return JSON.parse(fs.readFileSync(path.join(META, f), 'utf8')); } catch { return null; } })
    // a batch is per library, and a library now spans both release halves of
    // its flavour — so match the library level across every category folder
    .filter((m) => m && new RegExp(`^src/\\d+/${libNr}/`).test(m.file || '') && /^b\d+$/.test(m.batch || ''))
    .map((m) => m.batch),
// numerically: the default below takes the LAST entry as the current batch,
// and a string sort puts b100 before b99
)].sort((a, b) => Number(a.slice(1)) - Number(b.slice(1)));
let batch;
if (flags.batch) batch = flags.batch;
else if (flags.newBatch || !libBatches.length) {
  const maxB = libBatches.length ? Math.max(...libBatches.map((b) => +b.slice(1))) : 0;
  batch = `b${String(maxB + 1).padStart(2, '0')}`;
} else batch = libBatches[libBatches.length - 1];
const libDir = path.join(SRC, folder);
const relFile = `src/${folder}/${cls}.clas.abap`;

// ---------- build artifacts ----------
const devc = (ctext) => `﻿<?xml version="1.0" encoding="utf-8"?>
<abapGit version="v1.0.0" serializer="LCL_OBJECT_DEVC" serializer_version="v1.0.0">
 <asx:abap xmlns:asx="http://www.sap.com/abapxml" version="1.0">
  <asx:values>
   <DEVC>
    <CTEXT>${ctext.replace(/</g, '&lt;').replace(/>/g, '&gt;')}</CTEXT>
   </DEVC>
  </asx:values>
 </asx:abap>
</abapGit>
`;
const CAT_DEVC = devc(CAT_CTEXT[catNr]);
const DEVC = devc(LIB_CTEXT[libNr]);
const clasAbap = `CLASS ${cls} DEFINITION PUBLIC.

  PUBLIC SECTION.
    INTERFACES z2ui5_if_app.

  PROTECTED SECTION.
    DATA client TYPE REF TO z2ui5_if_client.

    METHODS view_display.
    METHODS model_init.

  PRIVATE SECTION.
ENDCLASS.


CLASS ${cls} IMPLEMENTATION.

  METHOD z2ui5_if_app~main.

    me->client = client.
    IF client->check_on_init( ).
      model_init( ).
      view_display( ).
    ELSEIF client->check_on_navigated( ).
      view_display( ).
    ENDIF.

  ENDMETHOD.


  METHOD view_display.

    DATA(view) = z2ui5_cl_ui5_view_builder=>factory( ).

    " TODO rebuild ui5/${lib}/${name}/*.view.xml 1:1 here (${entity})
    view->ele( n = \`View\` ns = \`mvc\`
        )->a( n = \`xmlns\`     v = \`sap.m\`
        )->a( n = \`xmlns:mvc\` v = \`sap.ui.core.mvc\`
        )->a( n = \`height\`    v = \`100%\`

        )->ele( \`Page\`
            )->a( n = \`title\` v = \`${name}\`

            )->tag( \`Text\`
                )->a( n = \`text\` v = \`TODO: port ${lib}.sample.${name}\` ).

    client->view_display( view->stringify( ) ).

  ENDMETHOD.


  METHOD model_init.

    " TODO seed the default model (see the sample's controller / JSON mock)

  ENDMETHOD.

ENDCLASS.
`;
/* A GROUP-nested sample (`UploadSetwithTablePlugin.ResponsiveTableFilePreview`)
 * often does not fit the 60 characters, and clipping it at a word left only
 * `sap.m...` - identical for every child of the group, which abaplint's
 * identical_descriptions rejects. The child name is what tells them apart. */
const descript = `${lib} - ${name}`.length > 60 && name.includes('.')
  ? `${lib} - ${name.slice(name.lastIndexOf('.') + 1)}`
  : `${lib} - ${name}`;
const clasXml = `﻿<?xml version="1.0" encoding="utf-8"?>
<abapGit version="v1.0.0" serializer="LCL_OBJECT_CLAS" serializer_version="v1.0.0">
 <asx:abap xmlns:asx="http://www.sap.com/abapxml" version="1.0">
  <asx:values>
   <VSEOCLASS>
    <CLSNAME>${cls.toUpperCase()}</CLSNAME>
    <LANGU>E</LANGU>
    <DESCRIPT>${clipAtWord(descript, 60)}</DESCRIPT>
    <STATE>1</STATE>
    <CLSCCINCL>X</CLSCCINCL>
    <FIXPT>X</FIXPT>
    <UNICODE>X</UNICODE>
   </VSEOCLASS>
  </asx:values>
 </asx:abap>
</abapGit>
`;
const meta = {
  class: cls,
  sample: `${lib}.sample.${name}`,
  entity,
  file: relFile,
  batch,
  audit: { frontend_action: false, event_t_arg: false },
  evidence: {},
  ...(flags.holdout ? { holdout: true } : {}),
  deviations: startDeviations,
};

// ---------- copy template files (recursive) ----------
function collect(dir, base = dir, out = []) {
  for (const n of fs.readdirSync(dir)) {
    const full = path.join(dir, n);
    if (isSkippedDir(n)) continue;
    if (fs.statSync(full).isDirectory()) collect(full, base, out);
    else out.push(path.relative(base, full));
  }
  return out;
}
const templateFiles = collect(templateDir);
const ui5Dest = path.join(UI5, lib, name);

// ---------- detect the JSON files the controllers load ----------
// every controller: they are named C., Page., List.controller.js as often as
// anything else
const mocks = new Set();
for (const f of templateFiles.filter((n) => /\.controller\.js$/.test(n))) {
  const ctrl = fs.readFileSync(path.join(templateDir, f), 'utf8');
  for (const re of [/toUrl\(\s*["']([^"']*\.json)["']/g, /["']([\w./-]*mock[\w./-]*\.json)["']/gi]) {
    for (const m of ctrl.matchAll(re)) mocks.add(m[1]);
  }
}
/** Where a loaded JSON file is in this repository, as far as that is known. */
const mockPath = (ref) => {
  const base = path.posix.basename(ref);
  if (fs.existsSync(path.join(UI5, 'mock', base))) return `ui5/mock/${base}`;
  const own = templateFiles.map((f) => f.split(path.sep).join('/')).find((f) => path.posix.basename(f) === base);
  return own ? `ui5/${lib}/${name}/${own}` : `<path-to>/${base}`;
};

// ---------- guard against clobbering ----------
const targetAbap = path.join(ROOT, relFile);
if (fs.existsSync(targetAbap)) { console.error(`refusing to overwrite existing ${relFile}`); process.exit(1); }

// ---------- summary ----------
const created = [
  relFile,
  `src/${folder}/${cls}.clas.xml`,
  `meta/${cls}.json`,
  ...(fs.existsSync(path.join(SRC, catNr, 'package.devc.xml')) ? [] : [`src/${catNr}/package.devc.xml`]),
  ...(fs.existsSync(path.join(libDir, 'package.devc.xml')) ? [] : [`src/${folder}/package.devc.xml`]),
  ...templateFiles.map((f) => `ui5/${lib}/${name}/${f}`),
];
console.log(`scaffold ${cls}  (${lib}.sample.${name} — ${entity})`);
console.log(`  package src/${folder}  (${CAT_CTEXT[catNr]} / ${LIB_CTEXT[libNr]})  batch ${batch}${libBatches.includes(batch) ? '' : ' (new)'}`);
console.log(`  template: ${path.relative(ROOT, templateDir)}`);
console.log('  files:');
for (const f of created) console.log(`    + ${f}`);

if (flags.dryRun) { console.log('\n(dry-run — nothing written)'); process.exit(0); }

// ---------- write ----------
fs.mkdirSync(libDir, { recursive: true });
if (!fs.existsSync(path.join(SRC, catNr, 'package.devc.xml'))) fs.writeFileSync(path.join(SRC, catNr, 'package.devc.xml'), CAT_DEVC);
if (!fs.existsSync(path.join(libDir, 'package.devc.xml'))) fs.writeFileSync(path.join(libDir, 'package.devc.xml'), DEVC);
fs.writeFileSync(targetAbap, clasAbap);
fs.writeFileSync(path.join(ROOT, `src/${folder}/${cls}.clas.xml`), clasXml);
fs.writeFileSync(path.join(META, `${cls}.json`), JSON.stringify(meta, null, 2) + '\n');
fs.mkdirSync(ui5Dest, { recursive: true });
for (const rel of templateFiles) {
  const dst = path.join(ui5Dest, rel);
  fs.mkdirSync(path.dirname(dst), { recursive: true });
  fs.copyFileSync(path.join(templateDir, rel), dst);
}
// the archive is dated the moment it is taken: the OpenUI5 commit these files
// came from, and a digest of them (ui5/archive-lock.json, which
// check-upstream-drift gates). templateDir is <checkout>/src/<lib>/test/…
{
  const checkout = templateDir.slice(0, templateDir.lastIndexOf(`${path.sep}src${path.sep}${lib}${path.sep}`));
  const entry = lockUnit(ROOT, `${lib}/${name}`, checkout);
  console.log(`  archive locked at OpenUI5 ${entry.commit ? entry.commit.slice(0, 8) : `(no commit - ${entry.reason})`}`);
}

console.log(`\nnext steps:`);
console.log(`  1. rebuild the view in ${relFile} (view_display) to match ui5/${lib}/${name}/`);
console.log(`  2. seed model_init; then run the fast gates`);
for (const ref of mocks) {
  console.log(`  data: this sample loads ${ref} — inline it with:`);
  console.log(`        node scripts/json-to-abap.mjs ${mockPath(ref)} --path <ArrayKey> --var <field>`);
}
