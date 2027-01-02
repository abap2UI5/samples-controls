#!/usr/bin/env node
/*
 * Structural view diff — compares every port's emitted view structure against
 * the original demo kit view.xml files, and matches each difference against
 * the deviations declared in the port's meta/<class>.json sidecar
 * (the meta/ sidecars are the source of truth — see scripts/validate-meta.mjs).
 *
 *   node scripts/structural-diff.mjs            advisory report
 *   node scripts/structural-diff.mjs --strict   exit 1 on undeclared diffs
 *   node scripts/structural-diff.mjs --ids      print the lost-id section even
 *                                               when it is empty (it is
 *                                               printed, and fails --strict,
 *                                               whenever a port lost an
 *                                               original control id it does
 *                                               not declare)
 *
 * What it compares:
 *  - the multiset of CONTROLS used (UpperCamelCase elements; lowercase
 *    aggregation elements are ignored on both sides, they are optional in XML),
 *    keyed by NAMESPACE URI + local name: each side's prefixes are resolved
 *    through its own xmlns declarations, so the port's canonical prefix
 *    (AGENTS §8) and the original's spelling meet on the library, and an
 *    unprefixed control under a different default namespace still differs
 *  - per control, the set of attribute/property NAMES used
 *  - per control+attribute, simple BINDING VALUES (`{path}`): when the
 *    original attribute is a plain property binding and the port writes a
 *    literal value for the same attribute, the binding tokens must match
 *    (normalized: case-insensitive, underscores stripped, flattened paths
 *    match on their last segment — `{/products/0/name}` ~ `{NAME}`). This is
 *    the {COL}-vs-static-placeholder / lost-binding failure class that
 *    name-level checks cannot see. Port values that are ABAP expressions
 *    (client->_bind, |...| templates) are not statically comparable and
 *    stay with review/live checks.
 *  - per control INSTANCE, ENUM literal values (since 2026-10-08): a control
 *    the original and the port both carry under the same literal `id`
 *    (unique on each side, same namespace + name) must write the same value
 *    on every attribute both sides set as a literal, where
 *    ui5/properties.json types that property as an enum (parent chain
 *    walked). Reported as `enum value`, declared by the target
 *    `view:<Control>.<attr>`. Without an id or the snapshot
 *    nothing is compared — a measured 0 findings on the day it was added,
 *    and it would have caught app 578's backgroundDesign. BOOLEAN-typed
 *    properties take the same pass since the same day (`boolean value`,
 *    case-insensitive; `b = abap_true|abap_false` reads as `true`/`false`):
 *    its first run found 16, all the form family's Edit button starting
 *    enabled, a deliberate deviation whose text did not name Button.enabled.
 * A difference is "declared" when a deviation lists it among its `target`s
 * (scripts/lib/deviation-targets.mjs): `view:<Control>` for a control count,
 * `view:<Control>.<attr>` for a missing attribute or a differing binding or
 * literal (`view:<Control>` covers those too - a declared unroll or
 * flattening covers every binding it resolves), `view:#<id>` for a lost id.
 * The names are exactly the ones this report prints. A target no difference
 * asks for is STALE and fails --strict: it excuses something that is gone.
 *
 * Until 2027-01 the rule was a word search of the deviation PROSE and the
 * CHECKED note. It had to be tightened twice - a substring match let
 * `Button` be declared by "ToggleButton" and hid 19 differences until
 * 2026-10-08 - and was still a search: any sentence using the word "text"
 * declared every missing `text` in the port.
 *
 * Known limits (advisory by design):
 *  - controller-created UI (setTokens, controller-built dialogs) is invisible
 *    to the original view.xml side — those show up as EXTRA in the port
 *  - ports with LOOP/DO-built view parts are flagged "dynamic": counts of a
 *    control created in a loop cannot match statically
 *  - apart from the enum/boolean-by-id pass above, a LITERAL attribute value is
 *    never compared, only a binding one: the value pass bails out where the
 *    original attribute carries no simple `{path}` binding. So a port that spells a static label differently from
 *    the sample passes silently — name-level checks see the attribute, not its
 *    text. Deliberate, and measured before it was written down: comparing
 *    literals too would report 171 differences across 87 of 320 ports, and the
 *    sample is almost entirely CORRECT ports — `&lt;hr&gt;` against the same
 *    `<hr>` unescaped, multi-line complex bindings reformatted onto one line,
 *    an image src that has to become absolute because the sandbox serves no
 *    test-resources path. Tightening this needs a matcher that can tell those
 *    apart first, not a dropped guard.
 */

import './lib/blocking-stdio.mjs';
import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';
import { walkFiles } from './lib/src-tree.mjs';
import { cover, viewKeys, suggest } from './lib/deviation-targets.mjs';

const ROOT = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const META = path.join(ROOT, 'meta');
const UI5 = path.join(ROOT, 'ui5');
const STRICT = process.argv.includes('--strict');
// id coverage: every original control id the port neither carries nor
// declares (`view:#<id>`). Computed on every run and FAILING under --strict since
// 2026-10-08 (it read 0 the day it was promoted); --ids prints the section
// even when it is empty
const IDS = process.argv.includes('--ids');

// attribute names that never carry over 1:1. NOTE: `id` is compared like any
// other attribute (name-level, per control type) since 2026-07-19 — app 047
// had silently dropped two original ids while every other port kept them.
// Ids the port ADDS are fine (extra attrs are never flagged); ids the
// original has and the port lacks must be restored or declared.
const IGNORED_ATTRS = new Set(['controllerName']);
// A control is an UpperCamelCase element; a lowercase element is an aggregation.
// The NAMESPACE PREFIX is irrelevant to that distinction and may itself be
// camelCase (`smartForm:`, `dnd-grid:`, …). The prefix used to be matched as
// `[a-z]+:`, which silently classified every control behind a camelCase prefix
// as an aggregation and made the whole comparison vacuous for those ports
// (found 2026-07-27).
const isControl = (qname) => /^([A-Za-z_][\w.-]*:)?[A-Z]/.test(qname);
const simpleName = (qname) => qname.split(':').pop();
// A prefix is a per-document alias, not a control: `c:HTML` and `core:HTML`
// are the same sap.ui.core.HTML when both prefixes map to that library, and
// `List` under xmlns="sap.uxap" is NOT the original's `m:List`. So both sides
// resolve every qualified name to `<namespace uri>:<local name>` through their
// own xmlns declarations before the counts are compared (since 2026-09-12 —
// the port prefixes were canonicalised corpus-wide, see AGENTS §8, and the
// comparison used to read the prefix as part of the control). A prefix no
// declaration covers keeps its spelling, so an undeclared prefix still
// surfaces as a difference rather than vanishing.
const resolveName = (qname, ns) => {
  const i = qname.indexOf(':');
  const prefix = i < 0 ? '' : qname.slice(0, i);
  const local = i < 0 ? qname : qname.slice(i + 1);
  const uri = ns.get(prefix);
  return uri === undefined ? qname : `${uri}:${local}`;
};

// ---------- original side: parse view.xml ----------
function parseXml(xml) {
  const controls = new Map();          // qname -> count
  const attrs = new Map();             // simple control name -> Set(attr names)
  const values = new Map();            // simple control name -> Map(attr -> Set(values))
  const clean = xml.replace(/<!--[\s\S]*?-->/g, '');
  const ns = new Map();
  for (const d of clean.matchAll(/\bxmlns(?::([\w.-]+))?\s*=\s*(?:"([^"]*)"|'([^']*)')/g)) ns.set(d[1] || '', d[2] ?? d[3]);
  const spelling = new Map();          // resolved name -> qname as written
  const instances = [];                // one per control: { key, attrs: Map(attr -> value) }
  // XML permits BOTH quote styles, so the tag body must skip single-quoted runs
  // too — otherwise a `text='7" Widescreen …'` value opens a double-quote run
  // that swallows the tag boundary and merges the following sibling into this
  // tag, undercounting it (sap.m.sample.InputWrapping read 2 of 3 core:Items).
  const tagRe = /<([A-Za-z_][\w.:-]*)((?:[^>"']|"[^"]*"|'[^']*')*?)\/?>/g;
  // one regex for every tag - matchAll clones it, so no lastIndex to reset
  const attrRe = /([\w.:-]+)\s*=\s*(?:"([^"]*)"|'([^']*)')/g;
  let m;
  while ((m = tagRe.exec(clean)) !== null) {
    const qname = m[1];
    if (!isControl(qname)) continue;
    const key = resolveName(qname, ns);
    if (!spelling.has(key)) spelling.set(key, qname);
    controls.set(key, (controls.get(key) || 0) + 1);
    const set = attrs.get(simpleName(qname)) || new Set();
    const vmap = values.get(simpleName(qname)) || new Map();
    const inst = { key, attrs: new Map() };
    instances.push(inst);
    for (const a of m[2].matchAll(attrRe)) {
      if (a[1].startsWith('xmlns') || IGNORED_ATTRS.has(a[1])) continue;
      inst.attrs.set(a[1], a[2] !== undefined ? a[2] : a[3]);
      set.add(a[1]);
      const vset = vmap.get(a[1]) || new Set();
      vset.add(a[2] !== undefined ? a[2] : a[3]);
      vmap.set(a[1], vset);
    }
    attrs.set(simpleName(qname), set);
    values.set(simpleName(qname), vmap);
  }
  return { controls, attrs, values, spelling, ns, instances };
}

// ---------- port side: parse the builder calls out of the ABAP ----------
function parseAbap(abap, fallbackNs = new Map()) {
  const controls = new Map();
  const attrs = new Map();
  const values = new Map();   // simple control name -> Map(attr -> Set(LITERAL values))
  // one pass over element creations; attributes are associated with the
  // element created last (that is exactly the builder's a() contract)
  const elemRe = /->\s*(ele|tag)\(\s*(?:n\s*=\s*)?`([\w:.-]+)`(?:\s+ns\s*=\s*`(\w+)`)?/g;
  // the class's own xmlns declarations (every chain declares its own root;
  // a prefix is expected to mean the same library in all of them)
  // (each chain's declarations govern the elements that follow them, so a
  // popup chain declaring xmlns="sap.m" after a main view on sap.uxap does not
  // retarget the main view's unprefixed controls)
  const decls = [...abap.matchAll(/->\s*a\(\s*n\s*=\s*`xmlns(?::([\w.-]+))?`\s+v\s*=\s*`([^`]*)`/g)]
    .map((d) => ({ at: d.index, prefix: d[1] || '', uri: d[2] }));
  // a prefix the class never declares means what it means in the original
  // (a port that writes `mvc:View` without xmlns lines — the fixtures — is
  // compared by spelling, exactly as before)
  const nsAt = (at) => {
    const ns = new Map(fallbackNs);
    for (const d of decls) if (d.at < at) ns.set(d.prefix, d.uri);
    return ns;
  };
  const spelling = new Map();
  const instances = [];       // one per control: { key, attrs: Map(attr -> LITERAL value) }
  const marks = [];
  let m;
  while ((m = elemRe.exec(abap)) !== null) {
    const qname = m[3] ? `${m[3]}:${m[2]}` : m[2];
    marks.push({ at: m.index, qname });
  }
  for (let i = 0; i < marks.length; i++) {
    const { qname } = marks[i];
    if (!isControl(qname)) continue;
    // the root's xmlns a( ) calls follow its own ele( ), so a declaration
    // counts for an element when it precedes the NEXT element mark
    const key = resolveName(qname, nsAt(i + 1 < marks.length ? marks[i + 1].at : Infinity));
    if (!spelling.has(key)) spelling.set(key, qname);
    controls.set(key, (controls.get(key) || 0) + 1);
    const slice = abap.slice(marks[i].at, i + 1 < marks.length ? marks[i + 1].at : undefined);
    const set = attrs.get(simpleName(qname)) || new Set();
    const vmap = values.get(simpleName(qname)) || new Map();
    const inst = { key, attrs: new Map() };
    instances.push(inst);
    const addVal = (attr, val) => {
      const vset = vmap.get(attr) || new Set();
      vset.add(val);
      vmap.set(attr, vset);
      inst.attrs.set(attr, val);
    };
    // chained form: )->a( n = `key` v = ... )
    for (const a of slice.matchAll(/->\s*a\(\s*n\s*=\s*`([\w.:-]+)`(?:\s+v\s*=\s*`([^`\n]*)`\s*(?=[\r\n)])|\s+b\s*=\s*(abap_true|abap_false)\s*(?=[\r\n)]))?/g)) {
      if (a[1].startsWith('xmlns') || IGNORED_ATTRS.has(a[1])) continue;
      set.add(a[1]);
      if (a[2] !== undefined) addVal(a[1], a[2]);   // plain backtick literal only
      // a boolean CONSTANT through b = is as literal as `true` through v =;
      // it is kept per instance only (the per-id pass below), never in the
      // type-level value sets the binding-value pass reads
      else if (a[3] !== undefined) inst.attrs.set(a[1], a[3] === 'abap_true' ? 'true' : 'false');
    }
    // up-front table form: a = VALUE #( ( `key=value` ) ... )
    for (const a of slice.matchAll(/\(\s*`([\w.:-]+)=([^`]*)`/g)) {
      if (a[1].startsWith('xmlns') || IGNORED_ATTRS.has(a[1])) continue;
      set.add(a[1]);
      addVal(a[1], a[2]);
    }
    attrs.set(simpleName(qname), set);
    values.set(simpleName(qname), vmap);
  }
  // dynamic only when a loop actually builds view elements — a LOOP in event
  // handling must not exempt the whole app from count checks
  let dynamic = false;
  for (const block of abap.matchAll(/\b(?:LOOP AT|DO\b|WHILE\b)[\s\S]*?\b(?:ENDLOOP|ENDDO|ENDWHILE)\b/g)) {
    if (/->\s*(?:ele|tag)\(/.test(block[0])) { dynamic = true; break; }
  }
  return { controls, attrs, values, dynamic, spelling, instances };
}

// ---------- binding-value comparison helpers ----------
// a simple property binding: {name}, {/path/0/name}, {model>/path}
const SIMPLE_BIND = /^\{[\w.$>/]+\}$/;
// normalized full token: case-insensitive, underscores stripped (ABAP
// upper-cases and snake_cases the JSON keys: {ProductId} ~ {PRODUCT_ID})
const normBind = (t) => t.toLowerCase().replace(/_/g, '');
// last path segment — flattened ports bind the leaf field: {/products/0/name} ~ {NAME}
const lastSeg = (t) => normBind(t).replace(/[{}]/g, '').split(/[/>]/).pop();

// ---------- enum-typed properties (ui5/properties.json) ----------
// The control metadata snapshot (AGENTS §5, written by the linter's
// generate-metadata.mjs) says which property of which control is enum-typed,
// walking the parent chain for inherited ones. Absent snapshot -> no enum
// pass (the fixture corpus runs without one unless a test provides it).
const PROPS = (() => {
  try { return JSON.parse(fs.readFileSync(path.join(UI5, 'properties.json'), 'utf8')); } catch { return null; }
})();
// -> 'enum', 'boolean' or null: the two property kinds whose literal value
// is compared per instance (any other type - texts, sizes, URIs - is not)
const literalKindCache = new Map();
function literalKindOf(cls, prop) {
  const ck = `${cls}#${prop}`;
  if (literalKindCache.has(ck)) return literalKindCache.get(ck);
  let t = null;
  for (let c = cls, guard = 0; c && PROPS?.controls?.[c] && guard < 20; c = PROPS.controls[c].parent, guard++) {
    const type = PROPS.controls[c].properties?.[prop]?.type;
    if (type) { t = PROPS.enums?.[type] ? 'enum' : type === 'boolean' ? 'boolean' : null; break; }
  }
  literalKindCache.set(ck, t);
  return t;
}
// `<uri>:<local>` (the resolved control key) -> the UI5 class name
const classOf = (key) => {
  const i = key.lastIndexOf(':');
  return i < 0 ? key : `${key.slice(0, i)}.${key.slice(i + 1)}`;
};
// controls keyed by a literal `id` that occurs exactly once on its side
function byId(instances) {
  const seen = new Map();
  for (const inst of instances) {
    const id = inst.attrs.get('id');
    if (!id || /[{}]/.test(id)) continue;
    seen.set(id, seen.has(id) ? null : inst);
  }
  return seen;
}

// ---------- per-port original views: everything the manifest lists ----------
// join key: the sample name (ui5/sap.m/<SampleName>/), derived from meta.sample
function originalViews(sample) {
  // sample = "<lib>.sample.<Name>" -> ui5/<lib>/<Name> (the archived template folder)
  const lib = sample.includes('.sample.') ? sample.slice(0, sample.indexOf('.sample.')) : 'sap.m';
  const sampleName = sample.includes('.sample.') ? sample.slice(sample.indexOf('.sample.') + '.sample.'.length) : sample;
  const dir = path.join(UI5, lib, sampleName);
  if (!fs.existsSync(dir)) return [];
  const files = walkFiles(dir).filter((f) => f.endsWith('.view.xml') || f.endsWith('.fragment.xml'));
  const manifest = path.join(dir, 'manifest.json');
  if (fs.existsSync(manifest)) {
    try {
      const listed = JSON.parse(fs.readFileSync(manifest, 'utf8'))['sap.ui5']?.config?.sample?.files || [];
      for (const f of listed) {
        if (!f.endsWith('.view.xml') && !f.endsWith('.fragment.xml')) continue;
        const full = path.normalize(path.join(dir, f));
        if (fs.existsSync(full) && !files.includes(full)) files.push(full);
      }
    } catch { /* unreadable manifest — directory scan already done */ }
  }
  return files;
}

// ---------- run ----------
let apps = 0, appsWithDiffs = 0, undeclaredTotal = 0, skips = 0, staleSkips = 0, staleTargets = 0;
const lines = [];
const idLines = [];
for (const metaFile of fs.readdirSync(META).sort()) {
  if (!metaFile.endsWith('.json')) continue;
  const meta = JSON.parse(fs.readFileSync(path.join(META, metaFile), 'utf8'));
  const abapPath = path.join(ROOT, meta.file);
  if (!fs.existsSync(abapPath)) continue;
  apps++;

  // a port may opt out of structural comparison via its sidecar — for
  // deliberate breadth/capability probes that render a control but are not a
  // faithful 1:1 rebuild of the whole sample. Mirrors the render_smoke skip
  // INCLUDING its expiry: the diff is still computed, and the moment no
  // difference remains the skip is stale and FAILS — a skip can never
  // quietly outlive what it was excusing (the same contract view-gates has
  // enforced for render_smoke.skip all along; this one used to be honoured
  // unconditionally).
  const declaredSkip = meta.structural_diff?.skip === true;

  const views = originalViews(meta.sample);
  if (!views.length) {
    lines.push(`${meta.class} (${meta.sample}): no original view.xml archived — SKIPPED`);
    continue;
  }
  const orig = { controls: new Map(), attrs: new Map(), values: new Map(), spelling: new Map(), ns: new Map(), instances: [] };
  for (const v of views) {
    const p = parseXml(fs.readFileSync(v, 'utf8'));
    for (const [k, uri] of p.ns) if (!orig.ns.has(k)) orig.ns.set(k, uri);
    orig.instances.push(...p.instances);
    for (const [k, n] of p.controls) orig.controls.set(k, (orig.controls.get(k) || 0) + n);
    for (const [k, q] of p.spelling) if (!orig.spelling.has(k)) orig.spelling.set(k, q);
    for (const [k, s] of p.attrs) {
      const set = orig.attrs.get(k) || new Set();
      for (const a of s) set.add(a);
      orig.attrs.set(k, set);
    }
    for (const [k, vmap] of p.values) {
      const dst = orig.values.get(k) || new Map();
      for (const [attr, vset] of vmap) {
        const merged = dst.get(attr) || new Set();
        for (const val of vset) merged.add(val);
        dst.set(attr, merged);
      }
      orig.values.set(k, dst);
    }
  }
  const port = parseAbap(fs.readFileSync(abapPath, 'utf8'), orig.ns);

  const targets = cover(meta, 'view');

  const diffs = [];
  const names = new Set([...orig.controls.keys(), ...port.controls.keys()]);
  for (const key of names) {
    if (key === 'sap.ui.core.mvc:View' || key === 'sap.ui.core:FragmentDefinition') continue;
    const o = orig.controls.get(key) || 0;
    const p = port.controls.get(key) || 0;
    if (o === p) continue;
    if (port.dynamic && p > 0) continue; // loop-built counts cannot match statically
    // reported under the original's spelling (the port's where the original
    // has none); the target is the bare name - `view:Button`
    const shown = orig.spelling.get(key) || port.spelling.get(key);
    diffs.push({ kind: o > p ? 'control missing' : 'control extra', name: simpleName(shown), detail: `${shown}: original ${o} vs port ${p}` });
  }
  for (const [ctrl, oSet] of orig.attrs) {
    const pSet = port.attrs.get(ctrl);
    if (!pSet) continue; // control diff already reported
    for (const a of oSet) if (!pSet.has(a)) diffs.push({ kind: 'attr missing', name: `${ctrl}.${a}`, detail: `${ctrl}.${a}` });
  }
  // binding values: original {path} vs the port's literal value for the same
  // control+attribute — only where both sides are statically comparable
  for (const [ctrl, oVmap] of orig.values) {
    const pVmap = port.values.get(ctrl);
    if (!pVmap) continue;
    for (const [attr, oVset] of oVmap) {
      const oBinds = [...oVset].filter((v) => SIMPLE_BIND.test(v));
      if (!oBinds.length) continue;                    // no plain binding in the original
      const pVset = pVmap.get(attr);
      if (!pVset || !pVset.size) continue;             // port value is an ABAP expression — not comparable
      const pBinds = [...pVset].filter((v) => SIMPLE_BIND.test(v));
      for (const ov of oBinds) {
        const ok = pBinds.some((pv) => normBind(pv) === normBind(ov) || lastSeg(pv) === lastSeg(ov));
        if (!ok) {
          // declared as view:<Control>.<attr>, or by the control itself (a
          // declared static unroll / flattening covers every binding it resolves)
          diffs.push({
            kind: 'binding value', name: `${ctrl}.${attr}`,
            detail: `${ctrl}.${attr}: original ${ov} vs port ${[...pVset].map((v) => `\`${v}\``).join(' ')}`,
          });
        }
      }
    }
  }

  // enum and boolean values, per INSTANCE: a literal on an enum- or
  // boolean-typed property of a
  // control the original and the port both carry under the same `id` must be
  // the same value (since 2026-10-08). This is the per-instance half the
  // type-level passes above cannot see — app 578's background and app 609's
  // CheckBox were both a wrong literal on a matching attribute. Only literal
  // against literal: a port that binds the attribute (the idiomatic
  // scalar -> two-way binding move) or computes it in ABAP is not compared.
  if (PROPS) {
    const oIds = byId(orig.instances);
    const pIds = byId(port.instances);
    for (const [id, oi] of oIds) {
      const pi = pIds.get(id);
      if (!oi || !pi || oi.key !== pi.key) continue;
      const cls = classOf(oi.key);
      for (const [attr, ov] of oi.attrs) {
        if (/[{}]/.test(ov) || !pi.attrs.has(attr)) continue;
        const pv = pi.attrs.get(attr);
        if (/[{}]/.test(pv) || pv === ov) continue;
        const kind = literalKindOf(cls, attr);
        if (!kind) continue;
        // XML reads a boolean case-insensitively ("True" is true)
        if (kind === 'boolean' && pv.toLowerCase() === ov.toLowerCase()) continue;
        diffs.push({
          kind: `${kind} value`, name: `${simpleName(oi.key)}.${attr}`,
          detail: `${simpleName(oi.key)}#${id}.${attr}: original "${ov}" vs port "${pv}"`,
        });
      }
    }
  }

  // id coverage: an original control id that no element of the port SETS and
  // that no deviation declares (`view:#<id>`). Membership in the port's `id`
  // attributes, not a word search of its source: a field of the same name
  // (`country TYPE string`) or the label reference the lost id left dangling
  // would otherwise vouch for it. An id the port computes is declared. An id
  // is how a controller, a test or a CSS rule reaches a control, so a dropped one is
  // either a deliberate simplification to declare or a control the port
  // lost. Advisory (--ids) until the list read 0 (app 065, 2026-10-08), a
  // --strict failure since. A loop-built view (`dynamic`: app 592 writes its 42 section ids as
  // |Section{ n }|) and a declared structural_diff skip (app 120 unions
  // sibling variants into the original side) cannot be judged statically
  // and are left out.
  if (!port.dynamic && !declaredSkip) {
    const portIds = new Set(port.instances.map((i) => i.attrs.get('id')).filter(Boolean));
    // an id on a control TYPE the port does not build at all is already the
    // `control missing` diff above (uxap block inlining, a dropped nested
    // view) — the id goes with the control and is not listed twice
    const lost = [...new Set(orig.instances
      .filter((i) => port.controls.get(i.key))
      .map((i) => i.attrs.get('id')).filter((id) => id && !/[{}]/.test(id)))]
      .filter((id) => !portIds.has(id) && !targets.covers([`#${id}`]));
    if (lost.length) idLines.push(`${meta.class} (${meta.sample}): ${lost.length} original id(s) absent from the port and undeclared: ${lost.join(', ')} — restore the id, or declare it: ${suggest('view', [`#${lost[0]}`])}`);
  }

  if (declaredSkip) {
    if (diffs.length) {
      skips++;
      lines.push(`${meta.class} (${meta.sample}): structural_diff skip — ${meta.structural_diff.reason || 'declared probe'} (${diffs.length} difference(s) still present)`);
    } else {
      staleSkips++;
      lines.push(`${meta.class} (${meta.sample}): ! STALE structural_diff.skip — no structural differences remain; remove the skip`);
    }
    continue;
  }

  if (diffs.length) {
    appsWithDiffs++;
    lines.push(`${meta.class} (${meta.sample})${port.dynamic ? ' [dynamic]' : ''}:`);
    for (const d of diffs) {
      const ok = targets.covers(viewKeys(d.name));
      if (!ok) undeclaredTotal++;
      lines.push(`  ${ok ? '  declared' : '! UNDECLARED'}  ${d.kind}  ${d.detail}${ok ? '' : `  — declare it in a deviation: ${suggest('view', viewKeys(d.name))}`}`);
    }
  }
  // a target nothing asked for excuses a difference that is gone - the same
  // rule as a stale skip. A loop-built view is not judged: its counts are
  // skipped above, so a target there can be real and still go unasked.
  if (!port.dynamic) {
    for (const t of targets.stale()) {
      staleTargets++;
      lines.push(`${meta.class} (${meta.sample}): ! STALE target "${t}" — no structural difference asks for it; remove it from the deviation`);
    }
  }
}

console.log(lines.join('\n'));
if (IDS || idLines.length) {
  console.log(`\noriginal control ids the port lost (${idLines.length} port(s); restore the id or declare it as view:#<id>):`);
  console.log(idLines.length ? idLines.join('\n') : '  (none)');
}
console.log(`\n${apps} ports checked, ${appsWithDiffs} with structural diffs, ${undeclaredTotal} undeclared differences, ${idLines.length} port(s) with lost ids, ${skips} declared skips (re-verified), ${staleSkips} stale skip(s), ${staleTargets} stale target(s).`);
if (STRICT && (undeclaredTotal > 0 || staleSkips > 0 || staleTargets > 0 || idLines.length > 0)) process.exit(1);
