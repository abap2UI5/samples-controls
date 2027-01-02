#!/usr/bin/env node
/*
 * e2e-changed — which ports a change touches.
 *
 * Nothing in the PR gate set ran a port in a BROWSER. The gates are static —
 * structural-diff compares trees, view_gates reconstructs a view and renders
 * it without a backend — so a batch merged on those alone and its first real
 * execution was the nightly, up to 24 hours later, in a run covering 623 apps
 * where one FAIL line is easy to attribute to the wrong change.
 *
 * The whole corpus cannot run per pull request (a ~19-minute transpile plus
 * ~4 s per port), but the ports a pull request actually TOUCHES can, and that
 * is almost always a handful. This maps a changed-file list to the classes
 * worth booting.
 *
 * Three inputs reach a port's live behaviour, and all three count:
 *   src/<cc>/<ll>/<class>.clas.abap   the port itself
 *   meta/<class>.json                 its sidecar (deviations gate nothing at
 *                                     runtime, but a status/skip change is a
 *                                     claim about the live behaviour)
 *   meta/interactions/<class>.mjs     the assertions that run against it
 *
 * The overview app is written by a generator (scripts/generate-overview.mjs
 * and its scripts/lib/overview-*.mjs / format-chain.mjs), and a change to the
 * generator boots it too.
 *
 * The src/04 DEMO APPS are flat and sidecar-less (AGENTS section 3), so the two
 * inputs that reach them are the class under src/04/ and its interaction
 * module; ui5/demoapps.json is their registry, and a change to it reaches all
 * five. They were invisible here until 2026-09-14 — the path pattern wanted two
 * numeric levels — so a pull request touching only a demo app ran no app at
 * all, which is how six baked-in view flags reached main.
 *
 * A change to the FRAMEWORK PIN, the harness or the build reaches every port
 * at once, and there is no useful subset then: the answer is `all`, and the
 * caller decides whether to run the whole corpus or leave it to the nightly.
 * That is the same shape as abap-scope.mjs — unknown means run, never skip —
 * and it is deliberate: a subset that quietly misses the change it should have
 * caught is worse than no PR job at all.
 *
 *   node scripts/e2e-changed.mjs <file> [<file> …]
 *   node scripts/e2e-changed.mjs --from <a file with one path per line>
 *
 * `--from` is what CI uses, and not `xargs`: xargs SPLITS a long list across
 * several invocations, and a verdict computed per chunk is wrong in the one
 * direction that matters — the chunk holding `A2UI5_PIN` would print `all`
 * while the others printed class names, and the caller would take the union
 * as a subset.
 *
 * Prints one class per line, or the single word `all`. Always exits 0 — it
 * answers a question, it does not gate.
 */
import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';
import { walkFiles } from './lib/src-tree.mjs';

const ROOT = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');

const CLASS = /^(z2ui5_cl_smpc_app_\d+)$/;
const DEMO_CLASS = /^(z2ui5_cl_smpc_demo_\d+)$/;
/** the demo-app registry: a change to it reaches every class in src/04 */
const DEMO_APPS = () => Object.keys(
  JSON.parse(fs.readFileSync(path.join(ROOT, 'ui5/demoapps.json'), 'utf8')).ports || {},
);

/* The overview app's GENERATOR. z2ui5_cl_smpc_app_000 is written by these and
 * committed (meta-valid regenerates it and fails on a diff), so a change that
 * alters the class reaches it through the class file anyway - but not every
 * one does: the weekly generate-result run and a generator change whose
 * regenerated class lands in a LATER commit both leave the app's first boot
 * to the nightly. The overview is one app and its module is the corpus's
 * front-door check, so a change to what builds it boots it. */
const OVERVIEW = 'z2ui5_cl_smpc_app_000';
const OVERVIEW_GENERATOR = [
  /^scripts\/generate-overview\.mjs$/,
  /^scripts\/lib\/overview-[a-z0-9-]+\.mjs$/,
  /^scripts\/lib\/format-chain\.mjs$/,
];

/** Paths whose change reaches EVERY port's live behaviour. */
const CORPUS_WIDE = [
  /^A2UI5_PIN$/,
  /^package(-lock)?\.json$/,
  /^scripts\/e2e-build\.mjs$/,
  /^scripts\/e2e-smoke\.mjs$/,
  /^scripts\/lib-e2e\.mjs$/,
  /^scripts\/lib-smoke\.mjs$/,
  /^scripts\/lib-a2ui5\.mjs$/,
  /^scripts\/node-serve\.mjs$/,
  /* the scripts/lib/ modules the harness imports: src-tree's skipped
   * directories and e2e-select decide which classes e2e-build transpiles,
   * e2e-select and demoapps which apps e2e-smoke boots - a change to either moves what
   * every run builds or boots, exactly like a change to the importer */
  /^scripts\/lib\/src-tree\.mjs$/,
  /^scripts\/lib\/demoapps\.mjs$/,
  /^scripts\/lib\/e2e-select\.mjs$/,
  /^scripts\/lib\/e2e-overlay\.mjs$/,
  /^web\/ci\//,
  /^\.github\/workflows\/e2e-/,
];

/**
 * @param {string[]} files repo-relative changed paths
 * @returns {{ all: boolean, classes: string[], reason: string }}
 */
export function portsToRun(files) {
  const list = (files || []).map((f) => String(f).trim().split(path.sep).join('/')).filter(Boolean);

  const wide = list.find((f) => CORPUS_WIDE.some((re) => re.test(f)));
  if (wide) {
    return { all: true, classes: [], reason: `${wide} reaches every port — the subset would be a guess` };
  }

  const classes = new Set();
  for (const f of list) {
    if (/^ui5\/demoapps\.json$/.test(f)) { DEMO_APPS().forEach((c) => classes.add(c)); continue; }
    if (OVERVIEW_GENERATOR.some((re) => re.test(f))) { classes.add(OVERVIEW); continue; }
    let m = /^src\/(?:\d+\/(?:\d+\/)?)?([a-z0-9_]+)\.clas\.(abap|xml)$/.exec(f);
    if (m && (CLASS.test(m[1]) || DEMO_CLASS.test(m[1]))) { classes.add(m[1]); continue; }
    m = /^meta\/([a-z0-9_]+)\.json$/.exec(f);
    if (m && CLASS.test(m[1])) { classes.add(m[1]); continue; }
    m = /^meta\/interactions\/([a-z0-9_]+)\.mjs$/.exec(f);
    if (m && (CLASS.test(m[1]) || DEMO_CLASS.test(m[1]))) { classes.add(m[1]); }
  }

  const sorted = [...classes].sort();
  return {
    all: false,
    classes: sorted,
    reason: sorted.length
      ? `${sorted.length} app(s) touched`
      : 'no port, demo app, sidecar, interaction module or overview generator changed',
  };
}

/** The classes that still exist: a change that deletes a port names its files
 * too, and the smoke refuses a class it cannot boot. */
export const existing = (classes, files = walkFiles(path.join(ROOT, 'src'), '.clas.abap')) => {
  const held = new Set(files.map((f) => path.basename(f, '.clas.abap')));
  return classes.filter((c) => held.has(c));
};

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const i = process.argv.indexOf('--from');
  const files = i === -1
    ? process.argv.slice(2)
    : fs.readFileSync(process.argv[i + 1], 'utf8').split('\n');
  const { all, classes } = portsToRun(files);
  console.log(all ? 'all' : existing(classes).join('\n'));
}
