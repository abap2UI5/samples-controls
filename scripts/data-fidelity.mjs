#!/usr/bin/env node
/*
 * data-fidelity — seeded asset values must match the archived sample mocks.
 *
 * WHY: no other gate compares DATA. structural-diff ignores model values,
 * the view-gates render gate mocks the model — so a port that seeds a wrong asset value
 * renders green everywhere and only a human audit catches it. That class of
 * bug happened three times before the 2026-07-24 audit swept it (apps 162,
 * 142, 119: values copied from the nearest NEIGHBOUR port instead of the
 * sample's own mock — e.g. `HT-1000.jpg` seeded where the sample's img.json
 * says `HT-7777-large.jpg`). This gate makes the asset half of that audit
 * deterministic and repeatable:
 *
 *   1. every asset-like literal in a port (…​.jpg/.png/…) must have its
 *      BASENAME somewhere in the port's own mock corpus = the archived
 *      sample folder ui5/<lib>/<Name>/ plus every ui5/mock/*.json that
 *      corpus references — an asset the sample never mentions is exactly
 *      the wrong-neighbour-copy signature;
 *   2. a full-path literal must match a corpus occurrence end-to-end
 *      (host-absolutization via https://sdk.openui5.org tolerated both
 *      ways) — right basename but wrong folder is a typo;
 *   3. no asset may point at a non-OpenUI5 UI5 host (SAPUI5 CDN) — the
 *      AGENTS rule is sdk.openui5.org, never SAPUI5.
 *
 * Escape hatches (same conventions as the other gates): a deviation whose
 * `target` lists `asset:<basename>` declares it; a sidecar
 * "data_fidelity": { "skip": true, "reason": "…" } skips the port.
 *
 * STAGE 2 (2026-07-26) — value-level table fidelity. Every ABAP
 * `VALUE #( … )` block that inlines a mock array (matched by >= 3 shared
 * field names, or both keys of a two-key array; >= 2 rows) is compared
 * against that array:
 *
 *   - equal row counts  -> row-by-row, field-by-field comparison
 *     (positional; a field the mock row omits is skipped — the port seeds
 *     the UI5 default there by rule). A value the mock has and the port's row
 *     leaves out or empty is a difference as long as another row of the block
 *     seeds the field — a field no row seeds is one the view does not need;
 *   - fewer rows        -> every seeded row must be ONE row of the mock, and
 *     the block a contiguous run of it (subsets can be legitimate — the
 *     original may bind /Coll/0..n — but INVENTED values and wrong
 *     neighbours are the 142-class bug this catches);
 *   - more rows         -> per-field membership in the field's values
 *     anywhere in the sample's mock documents (see "Longer blocks" below);
 *   - numbers compare as numbers (6.9 vs `6.90` is formatting), and a
 *     difference is cleared by a deviation whose `target` lists
 *     `data:<field>`, or `data:<array>` for missing rows.
 *
 * `t = VALUE #( BASE t … )` continues the table of the statement before it, so
 * a mock seeded in several statements is ONE block. A block is split only to
 * keep a statement readable, never to shorten the data: one that ends up with
 * fewer rows than its mock has lost one.
 *
 * Matching (since 2026-10-08): arrays are collected at ANY depth of a mock
 * (a tree's child rows are their own `items = VALUE #( … )` block in the
 * port), keyed per document, and a block goes to the array holding values
 * of the most of its fields, then the most shared field names, then the
 * most of its own values, then an equal row count. Before that, child blocks and same-shaped sibling arrays (app 100's
 * four QuickView docs, app 606's two slide tiles) were paired with the wrong
 * array and passed only because a deviation mentioned the values in prose.
 *
 * Seeded defaults and short arrays (since 2026-10-08, later the same day):
 * a field whose every value in the block is ONE UI5 enum member or boolean
 * (`None`, `Default`, `true` - what a port seeds where the mock row omits the
 * property) neither counts toward the overlap nor is compared, unless the
 * candidate array holds that value there; a block is matched on the number of
 * FIELDS whose values the array actually holds before raw field overlap; and
 * an array of exactly two keys qualifies when the block holds values of both
 * (app 100's GenericData elements: label + value). That moved app 407's two
 * group blocks off /fixedNavigation, the one array that HAS ariaHasPopup and
 * design, onto the arrays they inline, and brought ~50 blocks under the
 * check that no array could claim before - all of them clean.
 *
 * Longer blocks (same day): a block with MORE rows than its best array -
 * a flattened tree (566, 167, 600) or a keyed object turned into rows (532's
 * EmployeeData) - was checked by neither branch. Each seeded value must
 * now exist under that field ANYWHERE in the sample's mock documents.
 *
 * Residual value-level review beyond tables (scalar folds): --report prints,
 * per port, the mock string values that never appear in the ABAP source, as
 * a scannable audit worksheet — informational only.
 *
 * Run:  node scripts/data-fidelity.mjs [--report]     (exit 1 on any error)
 */

import './lib/blocking-stdio.mjs';
import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';
import { walkFiles } from './lib/src-tree.mjs';
import { cover, suggest } from './lib/deviation-targets.mjs';
import { codeOf } from './lib/evidence.mjs';

const ROOT = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const META = path.join(ROOT, 'meta');
const UI5 = path.join(ROOT, 'ui5');
const MOCK = path.join(UI5, 'mock');
/* The shared demo-kit mocks, read and parsed ONCE: every port asks the same
 * files the same two questions (is it referenced by name, by a top-level
 * key), and reading them inside the 620-port loop was a third of the run. */
const MOCKS = fs.existsSync(MOCK)
  ? fs.readdirSync(MOCK).filter((f) => f.endsWith('.json')).map((name) => {
    const text = fs.readFileSync(path.join(MOCK, name), 'utf8');
    let doc = null;
    try { doc = JSON.parse(text); } catch { /* not JSON */ }
    const keys = doc && typeof doc === 'object' && !Array.isArray(doc)
      ? Object.keys(doc).filter((k) => k.length >= 4) : [];
    return { name, base: path.basename(name, '.json'), text, doc, keys };
  })
  : [];
const REPORT = process.argv.includes('--report');
/* Every UI5 enum member and the two booleans: the values a port SEEDS into a
 * field the mock row omits, because ABAP has no absent state and an empty
 * string is no member of any enum (port-a-sample, "Absent JSON properties").
 * Read from the control metadata snapshot; absent snapshot -> only the two
 * booleans. */
const UI5_DEFAULTISH = (() => {
  const set = new Set(['true', 'false']);
  try {
    const props = JSON.parse(fs.readFileSync(path.join(UI5, 'properties.json'), 'utf8'));
    for (const vals of Object.values(props.enums || {})) for (const v of vals) set.add(String(v));
  } catch { /* no snapshot */ }
  return set;
})();

const ASSET_RE = /([\w./:\-]+\.(?:jpg|jpeg|png|gif|svg|webp|bmp|ico|mp3|mp4|pdf))\b/gi;
const BAD_HOSTS = ['sapui5.hana.ondemand.com', '//ui5.sap.com'];
const TEXT_EXT = ['.json', '.xml', '.js', '.html', '.properties', '.css', '.ts'];

let errors = 0;
const err = (m) => { console.log(`ERROR ${m}`); errors++; };

// a token is checkable when its basename carries a real name before the
// extension (template-composed tails like `}.jpg` reduce to just `.jpg`
// and cannot be verified at this level)
const basenameOf = (t) => t.split('/').pop();
const checkable = (t) => /^[\w\-]+[\w\-.]*\.\w+$/.test(basenameOf(t));
// strip scheme+host and leading ./ so absolute and relative forms compare
const normalize = (t) => t.replace(/^https?:\/\/[^/]+\//, '').replace(/^\.\//, '');

function assetTokens(text) {
  const out = [];
  for (const m of text.matchAll(ASSET_RE)) out.push(m[1]);
  return out;
}

// --- stage 2 helpers: ABAP VALUE-block table parsing -------------------------

// normalize a field/key name for matching: SupplierName == suppliername == supplier_name
const normName = (s) => s.toLowerCase().replace(/_/g, '');

/* The source without its comments. A comment is prose: an unpaired backtick in
 * one (`" guards this with \`if (x`) inverted every literal after it and so
 * switched the table check off for the rest of the class, and parentheses in
 * one counted as a table row. */
const withoutComments = (abap) => abap.split('\n')
  .map((l) => (l.startsWith('*') ? '' : codeOf(l))).join('\n');

// protect string literals so paren scanning/masking never touches text INSIDE
// a literal ("(mono)" in a description is data, not nesting): returns
// { text, lits } with each literal replaced by \x00<n>\x00
function protectLiterals(src) {
  const lits = [];
  const text = src.replace(/`(?:[^`]|``)*`|'(?:[^'\n]|'')*'/g, (lit) => {
    lits.push(lit);
    return `\x00${lits.length - 1}\x00`;
  });
  return { text, lits };
}

/* A cell the gate cannot read - an expression, a constant, a nested table.
 * It is PRESENT, which is all the missing-value check needs to know. */
const OPAQUE = { opaque: true };
const ASSIGN_RE = /(\w+)\s*=\s*((?:\x00\d+\x00(?:\s*&&\s*\x00\d+\x00)*(?!\s*&&))|-?\d+\b|abap_true\b|abap_false\b)?/g;

// `field = value` pairs of one row: a backtick literal is a string, a quoted
// or bare number and abap_true/abap_false stay what they are
function parseCells(rowText, lits) {
  // mask nested paren groups (nested VALUE/structs) - literals are safe
  let masked = rowText;
  let prev;
  do { prev = masked; masked = masked.replace(/\([^()]*\)/g, ' '); } while (masked !== prev);
  const row = {};
  for (const [, field, raw] of masked.matchAll(ASSIGN_RE)) {
    let v = OPAQUE;
    if (raw === 'abap_true' || raw === 'abap_false') v = raw === 'abap_true';
    else if (raw && raw[0] !== '\x00') v = Number(raw);
    else if (raw) {
      const parts = [...raw.matchAll(/\x00(\d+)\x00/g)].map((m) => lits[+m[1]]);
      const text = parts.map((l) => l.slice(1, -1).replaceAll(l[0] + l[0], l[0])).join('');
      // a quoted literal is how a packed or a character field is seeded alike
      v = parts.every((l) => l[0] === '`') ? text : { quoted: text };
    }
    row[normName(field)] = v;
  }
  return row;
}

/* Every VALUE #( … ) block in the source parsed into rows of {field: cell}
 * (rows = the block's depth-1 `( … )` groups). All scanning happens on the
 * comment-free, literal-protected text.
 *
 * `t = VALUE #( BASE t … )` continues the table an earlier statement began: a
 * long mock is seeded in several statements (the 123 products in two to four),
 * and read one by one each of them is a SUBSET of the mock, where a wrong
 * neighbour's value and a deleted row both pass. So the rows are appended to
 * the block they extend, and the whole table is compared. */
function parseValueBlocks(abap) {
  const { text, lits } = protectLiterals(withoutComments(abap));
  const blocks = [];
  const openByTarget = new Map();
  for (const m of text.matchAll(/(?:\b(\w+)\)?\s*=\s*)?\bVALUE\s+(?:#|\w+)?\s*\(/g)) {
    const open = m.index + m[0].length - 1;
    // region of this VALUE( … ) on the protected text
    let depth = 0;
    let end = text.length;
    for (let i = open; i < text.length; i++) {
      if (text[i] === '(') depth++;
      else if (text[i] === ')' && --depth === 0) { end = i; break; }
    }
    const body = text.slice(open + 1, end);
    const rows = [];
    // `VALUE #( unit = `KG` ( … ) ( … ) )`: an assignment between the rows
    // holds for every row after it
    const shared = {};
    let d = 0;
    let start = -1;
    let gap = 0;
    for (let i = 0; i < body.length; i++) {
      if (body[i] === '(') {
        if (d === 0) { Object.assign(shared, parseCells(body.slice(gap, i), lits)); start = i; }
        d++;
      } else if (body[i] === ')') {
        d--;
        if (d === 0 && start >= 0) { rows.push({ ...shared, ...parseCells(body.slice(start + 1, i), lits) }); gap = i + 1; }
      }
    }
    const target = m[1]?.toLowerCase();
    const base = body.match(/^\s*BASE\s+(\w+)\s/i)?.[1].toLowerCase();
    if (target && base === target && openByTarget.has(target)) {
      const first = openByTarget.get(target);
      first.push(...rows);
      first.split = true;
      continue;
    }
    if (target) openByTarget.set(target, rows);
    blocks.push(rows);
  }
  return blocks.filter((b) => b.length >= 2 && b.some((r) => Object.values(r).some((v) => typeof v === 'string')));
}

/* One cell against the mock's value: null when they agree or cannot be
 * compared, else how the port's side reads in the message. Equal modulo the
 * sanctioned host-absolutization (`test-resources/…` seeded as
 * `https://sdk.openui5.org/test-resources/…`). Numbers compare as numbers, so
 * `6.90`, '6.9' and 6.9 are one value. A cell the row leaves out is its ABAP
 * initial value, which is verbatim only for `""`, 0 and false. */
function cellDiff(av, mv) {
  if (av === OPAQUE || !['string', 'number', 'boolean'].includes(typeof mv)) return null;
  const text = av?.quoted ?? av;
  if (text === undefined || text === '') return mv ? 'nothing' : null;
  if (typeof text === 'boolean' || typeof mv === 'boolean') return String(text) === String(mv) ? null : String(text);
  if (typeof text === 'number' || typeof mv === 'number') {
    return String(text).trim() !== '' && String(mv).trim() !== '' && Number(text) === Number(mv) ? null : JSON.stringify(text);
  }
  return text === mv || normalize(text) === normalize(mv) ? null : JSON.stringify(text);
}

// arrays of flat objects anywhere in a JSON doc, labelled by their path
// (`ProductCollection`, `pages/0/groups/1/elements`). Nested arrays count
// since 2026-10-08: a port inlines a tree's child rows as their own
// `items = VALUE #( … )` block, and with only the top two levels to choose
// from such a block was paired with a same-shaped top-level SIBLING array
// (app 407's "My Accounts"/"My Orders" against /fixedNavigation) and then
// passed only because a deviation happened to mention the values in prose.
function mockArrays(doc, name) {
  const out = [];
  const isRows = (v) => Array.isArray(v) && v.length >= 2 && v.every((r) => r && typeof r === 'object' && !Array.isArray(r));
  (function walk(label, v, depth) {
    if (depth > 32 || !v || typeof v !== 'object') return;
    if (isRows(v)) out.push({ name: label, rows: v });
    if (Array.isArray(v)) v.forEach((x, i) => walk(`${label}/${i}`, x, depth + 1));
    else for (const [k, x] of Object.entries(v)) walk(depth === 0 ? k : `${label}/${k}`, x, depth + 1);
  })(name, doc, 0);
  return out;
}

let portsChecked = 0;
let skipped = 0;
for (const mf of fs.readdirSync(META).sort()) {
  if (!mf.endsWith('.json')) continue;
  const meta = JSON.parse(fs.readFileSync(path.join(META, mf), 'utf8'));
  const abapFile = path.join(ROOT, meta.file);
  if (!fs.existsSync(abapFile)) continue; // validate-meta reports this
  const abap = fs.readFileSync(abapFile, 'utf8');

  if (meta.data_fidelity?.skip) { skipped++; continue; }

  // --- the port's mock corpus: archived sample folder + referenced ui5/mock/
  const i = meta.sample.indexOf('.sample.');
  const lib = meta.sample.slice(0, i);
  const name = meta.sample.slice(i + '.sample.'.length);
  const sampleDir = path.join(UI5, lib, name);
  const corpusFiles = fs.existsSync(sampleDir) ? walkFiles(sampleDir) : [];
  const corpusTexts = [];
  for (const f of corpusFiles) {
    if (TEXT_EXT.includes(path.extname(f).toLowerCase())) corpusTexts.push(fs.readFileSync(f, 'utf8'));
  }
  // shared demo-kit mocks the sample references — by file name (img.json) or
  // by a top-level collection key (a view binding `/ProductCollection` never
  // names products.json: the demo kit runner injects that default model, so
  // match the mock's own top-level keys against the archived sample texts)
  for (const mock of MOCKS) {
    const referenced = corpusTexts.some((t) => t.includes(mock.name))
      || mock.keys.some((k) => corpusTexts.some((t) => t.includes(k)));
    if (referenced) corpusTexts.push(mock.text);
  }
  const corpusTokens = new Set();
  const corpusBasenames = new Set();
  for (const t of corpusTexts) {
    for (const tok of assetTokens(t)) {
      corpusTokens.add(normalize(tok));
      corpusBasenames.add(basenameOf(tok));
    }
  }
  // archived binary assets count by file name too
  for (const f of corpusFiles) corpusBasenames.add(path.basename(f));

  // an asset the archive does not hold is declared by `asset:<file name>`
  // (scripts/lib/deviation-targets.mjs) - until 2027-01 by the file name
  // occurring anywhere in a deviation's prose, which also switched off the
  // path check for 95 assets whose deviation merely mentioned them
  const targets = cover(meta, 'asset');

  // --- check every asset literal in the port -------------------------------
  portsChecked++;
  const seen = new Set();
  const badHostSeen = new Set();
  for (const tok of assetTokens(abap)) {
    if (!checkable(tok)) continue;
    // before the `seen` test, whose key has no host: the same path on the right
    // host earlier in the class used to hide this one
    for (const h of BAD_HOSTS) {
      if (!tok.includes(h) || badHostSeen.has(tok)) continue;
      badHostSeen.add(tok);
      err(`${meta.class}: asset on a non-OpenUI5 host (${h}) — use https://sdk.openui5.org: \`${tok}\``);
    }
    const base = basenameOf(tok);
    const key = normalize(tok);
    if (seen.has(key)) continue;
    seen.add(key);
    if (!corpusBasenames.has(base)) {
      if (targets.covers([base])) continue; // declared deviation covers it
      err(`${meta.class}: asset \`${base}\` appears nowhere in the sample's archived files/mocks (ui5/${lib}/${name}/) — wrong-neighbour copy? Fix the value or declare it in a deviation: ${suggest('asset', [base])}`);
      continue;
    }
    if (tok.includes('/')) {
      const ok = [...corpusTokens].some((c) =>
        c === key || c.endsWith(`/${key}`) || key.endsWith(`/${c}`));
      if (!ok && !targets.covers([base])) {
        err(`${meta.class}: asset path \`${tok}\` does not match any occurrence of \`${base}\` in the sample's archived files/mocks — path/folder differs (or declare it: ${suggest('asset', [base])})`);
      }
    }
  }
  for (const t of targets.stale()) err(`${meta.class}: a deviation declares "${t}" but the port has no such asset that needs declaring — remove the target`);

  // --- stage 2: VALUE-block tables vs mock arrays ---------------------------
  const corpusDocs = [];
  for (const f of corpusFiles) {
    if (path.extname(f) !== '.json' || f.endsWith('manifest.json')) continue;
    try { corpusDocs.push({ name: path.basename(f, '.json'), doc: JSON.parse(fs.readFileSync(f, 'utf8')) }); } catch { /* not JSON */ }
  }
  // "no own JSON docs" must be decided BEFORE the loop below appends the
  // shared mocks — reading corpusDocs.length inside it made the fallback add
  // exactly one arbitrary mock (whichever came first in readdirSync order)
  const hadOwnDocs = corpusDocs.length > 0;
  for (const mock of MOCKS) {
    if (mock.doc === null) continue;
    if (corpusTexts.some((t) => t.includes(mock.name)) || !hadOwnDocs) {
      corpusDocs.push({ name: mock.base, doc: mock.doc });
    }
  }
  const arrays = [];
  const seenArr = new Set();
  for (const { name: dn, doc } of corpusDocs) {
    // keyed by document AND path: a sample-local products.json still shadows
    // the shared mock of the same name (app 010), but four sibling docs with
    // the same shape (app 100's Company/Employee/Generic*Data.json, all
    // `pages/…`) no longer collapse into whichever was read first
    for (const a of mockArrays(doc, dn)) {
      const key = `${dn}:${a.name}`;
      if (seenArr.has(key)) continue;
      seenArr.add(key);
      // normalized string values per normalized field, for the matcher below
      a.values = new Map();
      for (const r of a.rows) {
        for (const [k, v] of Object.entries(r)) {
          if (typeof v !== 'string') continue;
          const f = normName(k);
          if (!a.values.has(f)) a.values.set(f, new Set());
          a.values.get(f).add(normalize(v));
        }
      }
      arrays.push(a);
    }
  }
  // every string and number under every key, at any depth of any of the port's
  // mock documents - built on first use (only a longer-than-its-array block
  // needs it)
  let poolCache = null;
  const fieldPool = () => {
    if (poolCache) return poolCache;
    poolCache = new Map();
    const walk = (v, depth) => {
      if (depth > 32 || !v || typeof v !== 'object') return;
      if (Array.isArray(v)) { v.forEach((x) => walk(x, depth + 1)); return; }
      for (const [k, x] of Object.entries(v)) {
        if (typeof x === 'string' || typeof x === 'number') {
          const f = normName(k);
          if (!poolCache.has(f)) poolCache.set(f, new Set());
          poolCache.get(f).add(x);
        } else walk(x, depth + 1);
      }
    };
    for (const { doc } of corpusDocs) walk(doc, 0);
    return poolCache;
  };
  const blocks = parseValueBlocks(abap);
  /* A seeded value that differs from the mock is declared by `data:<field>`
   * (the field as the error prints it) - the port's deviation says that this
   * field is not verbatim and why. Until 2027-01 the rule searched the
   * deviation prose for the value or the field name, and was narrowed twice:
   * `text`, `name`, `title` are ordinary English, so any deviation containing
   * one excused every mismatch in that field (app 269 truncated a 1273
   * character text to 212 unnoticed), and a short value hid inside any word
   * (`G` in "Gram", `1` in "1.71"). Missing rows are declared by
   * the array's name instead. */
  const dataTargets = cover(meta, 'data');
  const isDeclared = (field) => dataTargets.covers([field]);
  // each ABAP table block is compared against its ONE best-matching mock
  // array — never against every array that shares field names (a sample may
  // carry its own modified products.json NEXT TO the shared mock, app 010).
  // Score: field overlap first, then how many of the block's string values
  // the array actually holds (in the same field) — which is what tells apart
  // same-shaped siblings such as the child arrays of a tree — then exact
  // row-count match, then source order (sample-local docs come before the
  // shared mocks in `arrays`).
  const pairs = [];
  for (const block of blocks) {
    const fields = new Set(block.flatMap((r) => Object.keys(r).filter((f) => typeof r[f] === 'string')));
    /* A port-SEEDED default is not data from the mock: a field whose every
     * non-empty value in the block is ONE UI5 enum member or boolean (407's
     * ariaHasPopup `None` and design `Default` on every row) says nothing
     * about which array the block inlines. Such a field neither counts
     * toward the overlap nor is compared - unless the candidate array
     * really holds that value in that field, where it is data like any
     * other. Without this, field overlap paired 407's two group blocks with
     * /fixedNavigation, the one array that HAS those keys, and the blocks
     * fell into the unchecked longer-than-the-array case (2026-10-08). */
    const constantOf = new Map();
    for (const f of fields) {
      const vals = new Set(block.map((r) => r[f]).filter((v) => typeof v === 'string' && v !== ''));
      if (vals.size === 1) {
        const [v] = vals;
        if (UI5_DEFAULTISH.has(v)) constantOf.set(f, v);
      }
    }
    const seededDefault = (f, arr) => constantOf.has(f) && !arr.values.get(f)?.has(normalize(constantOf.get(f)));
    let bestArr = null;
    let bestScore = -1;
    arrays.forEach((arr, idx) => {
      const keySet = new Set(arr.rows.flatMap((r) => Object.keys(r)).map(normName));
      const overlap = [...fields].filter((f) => keySet.has(f) && !seededDefault(f, arr));
      let hits = 0;
      const hitFields = new Set();
      for (const row of block) {
        for (const f of overlap) {
          if (typeof row[f] === 'string' && row[f] !== '' && arr.values.get(f)?.has(normalize(row[f]))) { hits++; hitFields.add(f); }
        }
      }
      if (overlap.length < 3 && !(overlap.length === 2 && keySet.size === 2 && hitFields.size === 2)) return;
      const score = hitFields.size * 1e12 + overlap.length * 1e9 + hits * 1e4 + (block.length === arr.rows.length ? 1000 : 0) + (arrays.length - idx);
      if (score > bestScore) { bestScore = score; bestArr = arr; }
    });
    if (bestArr) pairs.push({ block, arr: bestArr, seededDefault });
  }
  for (const { block, arr, seededDefault } of pairs) {
    const keyByNorm = new Map();
    for (const r of arr.rows) for (const k of Object.keys(r)) if (!keyByNorm.has(normName(k))) keyByNorm.set(normName(k), k);

    // every field the port seeds, not only the string fields the matching counted
    const seeded = new Set(block.flatMap((r) => Object.keys(r)));
    const compared = [...keyByNorm.keys()].filter((f) => seeded.has(f) && !seededDefault(f, arr));
    const diffsOf = (row, mockRow) => compared
      .map((f) => ({ f, mv: mockRow[keyByNorm.get(f)], diff: cellDiff(row[f], mockRow[keyByNorm.get(f)]) }))
      .filter((d) => d.diff !== null);

    if (block.length === arr.rows.length) {
      // full inline - row by row, in the mock's order
      block.forEach((row, i) => {
        for (const { f, mv, diff } of diffsOf(row, arr.rows[i])) {
          if (isDeclared(f)) continue;
          err(`${meta.class}: table row ${i + 1} field \`${f}\` = ${diff} but the mock ${arr.name} row has ${JSON.stringify(mv)} — data must stay verbatim (if intentional, declare the field in a deviation: ${suggest('data', [f])})`);
        }
      });
    } else if (block.length > arr.rows.length) {
      // MORE rows than the best array: a port that flattens a tree or
      // concatenates sibling arrays into one table (566's supplier/category/
      // product rows, 167's root items with their children) or turns a
      // keyed object into rows (532's EmployeeData, four records keyed by
      // name). No single array is the original, so every seeded value must
      // exist in that field ANYWHERE in the sample's mock documents - an
      // invented value still fails, a value lifted from another level or
      // another record of the same mock does not
      const pool = fieldPool();
      block.forEach((row, i) => {
        for (const f of compared) {
          const av = row[f]?.quoted ?? row[f];
          const known = pool.get(f);
          if (av === undefined || av === '' || av === 0 || !known) continue;
          if (![...known].some((v) => cellDiff(row[f], v) === null) && !isDeclared(f)) {
            err(`${meta.class}: table row ${i + 1} field \`${f}\` = ${JSON.stringify(av)} appears nowhere in the sample's mocks (block of ${block.length} rows, longer than its best match ${arr.name}) — invented/wrong-neighbour data (if intentional, declare the field in a deviation: ${suggest('data', [f])})`);
          }
        }
      });
    } else {
      // fewer rows - legitimate when the original shows only the first n
      // (setSizeLimit, maxItems, slice) or when a flat array is nested into
      // sibling child tables. Each row must still BE one of the mock's rows:
      // a value that exists elsewhere in its column is a wrong neighbour
      let verbatim = true;
      block.forEach((row, i) => {
        let best = null;
        for (const r of arr.rows) {
          const diffs = diffsOf(row, r);
          if (!best || diffs.length < best.length) best = diffs;
          if (!best.length) return;
        }
        verbatim = false;
        for (const { f, mv, diff } of best) {
          if (isDeclared(f)) continue;
          err(`${meta.class}: table row ${i + 1} field \`${f}\` = ${diff} but the closest row of the mock ${arr.name} has ${JSON.stringify(mv)} — invented/wrong-neighbour data (if intentional, declare the field in a deviation: ${suggest('data', [f])})`);
        }
      });
      // and a table seeded in several statements is meant to be the whole mock,
      // one seeded in a single statement a contiguous run of it. What this
      // cannot see is a row cut off at the END of a single statement: that is
      // what a size limit looks like, too
      const label = arr.name.split('/').pop();
      const siblings = pairs.filter((p) => p.arr === arr).length > 1;
      const isRun = () => arr.rows.some((_, s) => s + block.length <= arr.rows.length
        && block.every((row, i) => !diffsOf(row, arr.rows[s + i]).length));
      if (block.split ? !isDeclared(label) : verbatim && !siblings && !isRun() && !isDeclared(label)) {
        err(`${meta.class}: a table seeds ${block.length} of the ${arr.rows.length} rows of the mock ${arr.name}${block.split ? '' : ' and they are not a contiguous run of it'} — a row is missing (if intentional, declare it in a deviation: ${suggest('data', [label])})`);
      }
    }
  }
  for (const t of dataTargets.stale()) err(`${meta.class}: a deviation declares "${t}" but no seeded value in that field differs from the mock — remove the target`);

  // --- optional value-coverage report (informational) ----------------------
  if (REPORT) {
    const missing = [];
    for (const f of corpusFiles) {
      if (path.extname(f) !== '.json' || f.endsWith('manifest.json')) continue;
      let doc;
      try { doc = JSON.parse(fs.readFileSync(f, 'utf8')); } catch { continue; }
      const vals = new Set();
      (function collect(v) {
        if (Array.isArray(v)) v.forEach(collect);
        else if (v && typeof v === 'object') Object.values(v).forEach(collect);
        else if (typeof v === 'string' && v.length >= 3 && !/[{}<>]/.test(v)) vals.add(v);
      })(doc);
      for (const v of vals) if (!abap.includes(v)) missing.push(v);
    }
    if (missing.length) {
      console.log(`REPORT ${meta.class}: ${missing.length} mock string value(s) not found in the ABAP source (fold/subset or drift — verify): ${missing.slice(0, 8).map((v) => JSON.stringify(v)).join(', ')}${missing.length > 8 ? ', …' : ''}`);
    }
  }
}

console.log(`data-fidelity: ${portsChecked} ports checked, ${skipped} skipped (declared), ${errors} error(s).`);
process.exit(errors ? 1 : 0);
