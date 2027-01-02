/*
 * archive-units — what ui5/ archives, as units that each mirror ONE upstream
 * folder or file, and how an archived unit is compared with OpenUI5.
 *
 * Three kinds:
 *
 *   sample   ui5/<lib>/<Name>/             src/<lib>/test/<lib path>/demokit/sample/<Name path>/
 *   demoapp  ui5/demoapps/<lib>/<app>/     src/<lib>/test/<lib path>/demokit/<app>/
 *   mock     ui5/mock/<file>.json          src/sap.ui.documentation/test/sap/ui/documentation/sdk/<file>.json
 *
 * A sample folder is a unit whether or not a port rebuilds it: a few exist
 * only because a ported sample's manifest lists `../<Other>/x.view.xml`
 * (ui5/README.md), and the file a port was rebuilt from is exactly as able to
 * move upstream there.
 *
 * Used by scripts/check-upstream-drift.mjs (the comparison) and by
 * scripts/scaffold.mjs (which stamps the lock of a unit it archives).
 */

import { cosmeticOnly } from './cosmetic-diff.mjs';
import fs from 'fs';
import path from 'path';
import crypto from 'crypto';

const BINARY = /\.(png|jpe?g|gif|svg|ico|pdf|woff2?|ttf|eot|otf|mp3|mp4|webm|zip)$/i;
const SKIP_DIRS = new Set(['node_modules', '.git']);

/** Files that are this repository's, not upstream's. */
const OWN_FILES = new Set(['README.md', 'LICENSE']);

export const isBinary = (rel) => BINARY.test(rel);

function walk(dir, base = dir, out = []) {
  for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
    if (SKIP_DIRS.has(e.name)) continue;
    const p = path.join(dir, e.name);
    if (e.isDirectory()) walk(p, base, out);
    else out.push(path.relative(base, p).split(path.sep).join('/'));
  }
  return out.sort();
}

/** What a file is to a port — decides whether its drift can change behaviour. */
export function fileKind(rel) {
  const f = rel.toLowerCase();
  if (/(^|\/)manifest\.json$/.test(f)) return 'manifest';
  if (/(^|\/)component\.js$/.test(f)) return 'component';
  if (/\.view\.xml$/.test(f)) return 'view';
  if (/\.fragment\.xml$/.test(f)) return 'fragment';
  if (/\.controller\.js$/.test(f)) return 'controller';
  if (/\.properties$/.test(f)) return 'i18n';
  if (/\.css$/.test(f) || /\.less$/.test(f)) return 'css';
  if (/\.json$/.test(f)) return 'data';
  if (/\.js$/.test(f)) return 'js';
  if (/\.(xml|html)$/.test(f)) return 'markup';
  return 'other';
}

/** A manifest or a Component.js describes the sample; it is not what a port
 *  rebuilds. Everything else in a unit can carry behaviour. */
export const isRelevantKind = (kind) => kind !== 'manifest' && kind !== 'component' && kind !== 'other';

/** Does this changed file carry something a port would have to follow? Not
 *  when it only describes the sample, and not when the change is cosmetic. */
export const carriesChange = (f) => f.change !== 'changed' || (isRelevantKind(f.kind) && !f.cosmetic);

/** Text compared modulo what a checkout or an editor changes without anybody
 *  deciding it: BOM, line endings, trailing blanks, the final newline. */
export const normalizeText = (buf) => buf.toString('utf8')
  .replace(/^\uFEFF/, '')
  .replace(/\r\n?/g, '\n')
  .split('\n').map((l) => l.replace(/[ \t]+$/, '')).join('\n')
  .replace(/\n+$/, '');

const canonicalJson = (v) => {
  if (Array.isArray(v)) return v.map(canonicalJson);
  if (v && typeof v === 'object') {
    return Object.fromEntries(Object.keys(v).sort().map((k) => [k, canonicalJson(v[k])]));
  }
  return v;
};

/** The mock snapshots were taken through a text extraction that normalised
 *  formatting and key order (ui5/mock/README.md), so they compare as DATA. */
function sameJsonData(a, b) {
  try {
    return JSON.stringify(canonicalJson(JSON.parse(a.toString('utf8').replace(/^\uFEFF/, ''))))
      === JSON.stringify(canonicalJson(JSON.parse(b.toString('utf8').replace(/^\uFEFF/, ''))));
  } catch {
    return false;
  }
}

/** Every archived unit, sorted by key.
 *  { key, kind, dir | file, upstream (path relative to the OpenUI5 root) } */
export function listUnits(root) {
  const ui5 = path.join(root, 'ui5');
  const units = [];
  for (const lib of fs.readdirSync(ui5).sort()) {
    const libDir = path.join(ui5, lib);
    if (!fs.statSync(libDir).isDirectory() || !/^sap\./.test(lib)) continue;
    const libPath = lib.replace(/\./g, '/');
    for (const name of fs.readdirSync(libDir).sort()) {
      const dir = path.join(libDir, name);
      if (!fs.statSync(dir).isDirectory()) continue;
      units.push({
        key: `${lib}/${name}`,
        kind: 'sample',
        dir,
        upstream: `src/${lib}/test/${libPath}/demokit/sample/${name.replace(/\./g, '/')}`,
      });
    }
  }
  const mock = path.join(ui5, 'mock');
  if (fs.existsSync(mock)) {
    for (const f of fs.readdirSync(mock).sort()) {
      if (!f.endsWith('.json')) continue;
      units.push({
        key: `mock/${f}`,
        kind: 'mock',
        file: path.join(mock, f),
        upstream: `src/sap.ui.documentation/test/sap/ui/documentation/sdk/${f}`,
      });
    }
  }
  const demo = path.join(ui5, 'demoapps');
  /* Where an app lives upstream is what the demo kit itself links: a tutorial
   * app is archived from ONE step folder (`tutorial/testing/14`), and the
   * only record of which is the `ref` ui5/demoapps.json snapshots. */
  const registry = fs.existsSync(path.join(ui5, 'demoapps.json'))
    ? JSON.parse(fs.readFileSync(path.join(ui5, 'demoapps.json'), 'utf8')).apps || {}
    : {};
  const demoUpstream = (key) => {
    const ref = registry[key]?.ref;
    const lib = registry[key]?.library;
    const m = typeof ref === 'string' ? /^test-resources\/(.+?)\/webapp\// .exec(ref) : null;
    return m && lib ? `src/${lib}/test/${m[1]}` : null;
  };
  if (fs.existsSync(demo)) {
    for (const lib of fs.readdirSync(demo).sort()) {
      const libDir = path.join(demo, lib);
      if (!fs.statSync(libDir).isDirectory()) continue;
      const libPath = lib.replace(/\./g, '/');
      // an app is the folder that holds a webapp/ or a manifest - `tutorial/`
      // is a group of them, one level further down
      const apps = [];
      const find = (dir, rel) => {
        const names = fs.readdirSync(dir);
        if (names.includes('webapp') || names.includes('manifest.json')) { apps.push(rel); return; }
        for (const n of names.sort()) {
          const p = path.join(dir, n);
          if (fs.statSync(p).isDirectory()) find(p, rel ? `${rel}/${n}` : n);
        }
      };
      find(libDir, '');
      for (const app of apps) {
        units.push({
          key: `demoapps/${lib}/${app}`,
          kind: 'demoapp',
          dir: path.join(libDir, app),
          upstream: demoUpstream(`${lib}/${app}`) || `src/${lib}/test/${libPath}/demokit/${app}`,
        });
      }
    }
  }
  return units.sort((a, b) => (a.key < b.key ? -1 : a.key > b.key ? 1 : 0));
}

/** The archived files of a unit that take part in the comparison:
 *  [{ rel, abs }] — binaries and this repository's own files left out. */
export function unitFiles(unit) {
  if (unit.kind === 'mock') return [{ rel: '', abs: unit.file }];
  return walk(unit.dir)
    .filter((rel) => !isBinary(rel) && !OWN_FILES.has(rel))
    .map((rel) => ({ rel, abs: path.join(unit.dir, rel) }));
}

/**
 * Compare one unit with an upstream state.
 *
 * `read(upstreamPath)` returns a Buffer, or null when the path does not exist
 * in that state - so the same comparison runs against a checkout on disk and
 * against any commit of its history.
 * `list(upstreamDir)` returns the text files below an upstream folder, or
 * null when the folder does not exist; it is only needed for `added`.
 *
 * `copies` maps an archived file the unit's own folder never had to the
 * sibling unit it is a copy of (siblingCopies): it is compared with the
 * sibling's upstream file, and never counts as removed. When the sibling has
 * lost the file too, the sibling's own entry says so.
 *
 * Returns { missing: true } when the unit's upstream location is gone, else
 * { files: [{ file, kind, change }] } - empty when the unit is identical.
 */
export function compareUnit(unit, { read, list }, copies = new Map()) {
  const files = [];
  if (unit.kind === 'mock') {
    const up = read(unit.upstream);
    if (!up) return { missing: true, files };
    if (!sameJsonData(fs.readFileSync(unit.file), up)) files.push({ file: path.basename(unit.file), kind: 'data', change: 'changed' });
    return { files };
  }
  const mine = unitFiles(unit);
  let any = false;
  for (const { rel, abs } of mine) {
    let up = read(`${unit.upstream}/${rel}`);
    const copyOf = up ? null : copies.get(rel);
    if (copyOf) {
      up = read(`${copyOf.upstream}/${rel}`);
      if (!up) continue;
    } else if (up) any = true;
    else { files.push({ file: rel, kind: fileKind(rel), change: 'removed' }); continue; }
    const here = fs.readFileSync(abs);
    if (normalizeText(here) !== normalizeText(up)) {
      const kind = fileKind(rel);
      // `cosmetic`: the two differ in comments and unread whitespace only
      // (lib/cosmetic-diff.mjs) - the same view, the same controller
      files.push({
        file: rel,
        kind,
        change: 'changed',
        ...(copyOf ? { copyOf: copyOf.key } : {}),
        ...(cosmeticOnly(kind, here.toString('utf8'), up.toString('utf8')) ? { cosmetic: true } : {}),
      });
    }
  }
  if (!any && mine.length) return { missing: true, files: [] };

  // `added`: a file upstream NEWLY DECLARES for this unit. A sample declares
  // its files in the manifest, so only those count - the archive of an early
  // port holds the listed files, not the whole folder, and reporting every
  // other upstream file would bury the real additions. A demo app is archived
  // whole (binaries aside), so there every text file counts.
  const have = new Set(mine.map((f) => f.rel));
  let added = [];
  if (unit.kind === 'sample') {
    const up = read(`${unit.upstream}/manifest.json`);
    if (up) {
      try {
        const listed = JSON.parse(up.toString('utf8').replace(/^\uFEFF/, ''))?.['sap.ui5']?.config?.sample?.files;
        added = (Array.isArray(listed) ? listed : []).filter((f) => typeof f === 'string' && !f.startsWith('..') && !isBinary(f));
      } catch { /* an unparseable upstream manifest shows as `changed` above */ }
    }
  } else if (list) {
    added = (list(unit.upstream) || []).filter((f) => !isBinary(f));
  }
  for (const rel of added) {
    if (have.has(rel) || OWN_FILES.has(rel)) continue;
    if (read(`${unit.upstream}/${rel}`)) files.push({ file: rel, kind: fileKind(rel), change: 'added' });
  }
  files.sort((a, b) => (a.file < b.file ? -1 : a.file > b.file ? 1 : 0));
  return { files };
}

/** The files an archived manifest lists, or null when it cannot be read. */
function listedFiles(unit) {
  try {
    const listed = JSON.parse(fs.readFileSync(path.join(unit.dir, 'manifest.json'), 'utf8').replace(/^\uFEFF/, ''))?.['sap.ui5']?.config?.sample?.files;
    return Array.isArray(listed) ? listed : null;
  } catch { return null; }
}

/**
 * The archived files of a sample that were copied here from a SIBLING sample:
 * a sample may load its data from another sample's folder, and the file is
 * archived beside the port's original so that the port can be checked
 * offline. Upstream never had it here, so "removed upstream" would be wrong
 * and following it would delete the port's data.
 *
 * `recorded` ({ rel: sibling key }, from the unit's lock entry) is taken as
 * it is. A file not recorded is recognised only when everything says so -
 * otherwise it stays what it looks like, a file upstream removed:
 *   - its own upstream folder does not hold it, and `everHeld(rel)` answers
 *     false: nor did it at any commit known for the unit (null is "unknown"),
 *   - the archived manifest does not list it,
 *   - a sibling of the same library holds the very same bytes, and that
 *     sibling's upstream folder has the file,
 *   - a script of the unit names the sibling's folder in a string literal.
 *
 * Returns Map rel -> { key, upstream } of the sibling.
 */
export function siblingCopies(unit, units, { read, everHeld, recorded = {} }) {
  const out = new Map();
  if (unit.kind !== 'sample') return out;
  const lib = unit.key.slice(0, unit.key.indexOf('/') + 1);
  let scripts = null;
  for (const { rel, abs } of unitFiles(unit)) {
    if (read(`${unit.upstream}/${rel}`)) continue;
    const known = units.find((u) => u.key === recorded[rel]);
    if (known) { out.set(rel, known); continue; }
    const listed = listedFiles(unit);
    if (!listed || listed.includes(rel)) continue;
    const bytes = fs.readFileSync(abs);
    const hits = units.filter((u) => {
      if (u === unit || u.kind !== 'sample' || !u.key.startsWith(lib)) return false;
      const theirs = path.join(u.dir, rel);
      if (!fs.existsSync(theirs) || !fs.readFileSync(theirs).equals(bytes) || !read(`${u.upstream}/${rel}`)) return false;
      scripts ??= unitFiles(unit).filter((f) => f.rel.endsWith('.js')).map((f) => fs.readFileSync(f.abs, 'utf8')).join('\n');
      const folder = u.key.slice(lib.length).replace(/\./g, '/').replace(/[^\w/]/g, '\\$&');
      return new RegExp(`["'\`/]${folder}["'\`/]`).test(scripts);
    });
    // two candidates would be a guess
    if (hits.length === 1 && everHeld(rel) === false) out.set(rel, hits[0]);
  }
  return out;
}

/** Readers over an OpenUI5 checkout on disk. A sparse or partial checkout
 *  (the recipe the scaffold guide gives) does not hold every path, so a file
 *  that is not on disk is asked of git before it counts as absent. */
export function checkoutReaders(checkout, git) {
  const read = (p) => {
    const abs = path.join(checkout, p);
    if (fs.existsSync(abs)) return fs.statSync(abs).isFile() ? fs.readFileSync(abs) : null;
    return git ? git.show('HEAD', p) : null;
  };
  const list = (p) => {
    const abs = path.join(checkout, p);
    if (fs.existsSync(abs) && fs.statSync(abs).isDirectory()) return walk(abs);
    return git ? git.lsTree('HEAD', p) : null;
  };
  return { read, list };
}

/** What the archive of a unit holds, as one short hash over its text files -
 *  the part of a lock entry that makes an edited archive visible offline. */
export function unitDigest(unit) {
  const h = crypto.createHash('sha256');
  for (const { rel, abs } of unitFiles(unit)) {
    h.update(rel);
    h.update('\0');
    h.update(normalizeText(fs.readFileSync(abs)));
    h.update('\0');
  }
  return h.digest('hex').slice(0, 16);
}
