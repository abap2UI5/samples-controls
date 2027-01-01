#!/usr/bin/env node
/*
 * validate-meta — referential integrity for the per-port sidecars.
 *
 * meta/<class>.json is the SOURCE OF TRUTH for everything that used to live
 * in the ABAP Doc header (sample, entity, status, checked, deviations, audit)
 * — the port classes carry no header at all (enforced by pattern-lint). This
 * validator keeps the sidecars honest:
 *
 *   - schema: required fields, closed status/deviation-type vocabulary
 *   - referential: file exists in a library package, class matches,
 *     the ui5/ template folder for the sample is archived
 *   - completeness: every port class has exactly one sidecar
 *
 * Run:  node scripts/validate-meta.mjs     (exit 1 on any error)
 */

import './lib/blocking-stdio.mjs';
import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';
import { portPath, catFolder, libFolder, sampleLib, CAT_CTEXT, LIB_CTEXT } from './lib-packages.mjs';
import { walkFiles } from './lib/src-tree.mjs';
import { loadDemoApps } from './lib/demoapps.mjs';
import { TARGET_RE, TARGET_GATES, API_TYPES } from './lib/deviation-targets.mjs';
import { EVIDENCE_KINDS, LIVE_SCOPES, evidenceOf } from './lib/evidence.mjs';
import { cmpVersion, MIN_UI5 } from './lib-universe.mjs';

const ROOT = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const SRC = path.join(ROOT, 'src');
const META = path.join(ROOT, 'meta');
const UI5 = path.join(ROOT, 'ui5');

const evidenceTally = { read: { n: 0, stale: 0 }, live: { n: 0, stale: 0 }, none: 0 };
const DEV_TYPES = ['IMPROVISED', 'POST_171', 'DROPPED_171', 'LIVE_TEST', 'SUBSET_DATA', 'NOTE'];

/* Every key a sidecar may carry. A typo'd escape hatch (`structural_dif`,
 * `render_smok`) used to be silently ignored — the gate then ran as if
 * nothing was declared, which reads as "covered" when it is not. */
const KNOWN_KEYS = new Set([
  'class', 'sample', 'entity', 'file', 'batch', 'audit', 'evidence', 'holdout',
  'deviations', 'render_smoke', 'data_fidelity', 'structural_diff',
  'property_gate', 'e2e_smoke',
]);

/* Every key a deviation may carry - `target` and `since` are what the gates
 * and the folder rule read; `what` is for a reader. */
const DEV_KEYS = new Set(['type', 'since', 'target', 'what']);

/* The prose ratchet. A `what` says what differs from the original and why -
 * two or three sentences. Measured 2027-01-01: 1,919 of 2,688 ran past 300
 * characters (the longest 3,860) and 870 carried a date: a deviation had
 * become the place where a port's history is told ("corrected 2026-08-21",
 * "used to…"), 1.4 MB of it, which every reader of a sidecar - and every
 * training pair built from one - pays for. History belongs in
 * docs/history.md.
 * Rewriting 1,919 texts is not a mechanical job, so the existing ones stay;
 * what is pinned is that neither count GROWS. A new deviation over the limit
 * or with a date fails; shortening old ones prints the lower number to pin. */
const PROSE_LIMIT = 300;
const PROSE_BUDGET = { long: 1919, dated: 870 };
const prose = { long: 0, dated: 0 };
const undatedPost171 = [];

/* Hold-out samples (TRAINING.md): never used as prompt examples, so a fresh
 * generation of one measures the generator. A port of one carries
 * `holdout: true`. */
const HOLDOUT = new Set(
  JSON.parse(fs.readFileSync(path.join(UI5, 'holdout.json'), 'utf8')).samples,
);

/* The balanced ( … ) body starting at src[open] === '(' — string-aware, the
 * same contract as the linter's parenRegion (a paren inside a backtick
 * literal or |…| template never counts). */
function parenBody(src, open) {
  let depth = 0;
  let str = null;
  for (let i = open; i < src.length; i++) {
    const c = src[i];
    if (str === '`') { if (c === '`') str = null; continue; }
    if (str === '|') {
      if (c === '\\') { i++; continue; }
      if (c === '|') str = null;
      continue;
    }
    if (c === '`' || c === '|') { str = c; continue; }
    if (c === '(') depth++;
    else if (c === ')' && --depth === 0) return src.slice(open + 1, i);
  }
  return src.slice(open + 1);
}

/** audit.event_t_arg, derived: does the class pass ARGUMENTS in ANY client
 *  event wire (backend `_event`, frontend `follow_up_action` - its
 *  `_event_client` twin was removed from the framework in abap2UI5 #3101)?
 *  `arg` counts as much as `t_arg`: it is the ONE-VALUE
 *  spelling of the same parameter (`arg = x` is `t_arg = VALUE #( ( x ) )`,
 *  folded into the same table by the framework), so a wire carries an
 *  argument under either spelling. Reading only `t_arg` would have flipped
 *  the flag false on the 274 wires the 2026-08-29 sweep converted, and 47
 *  sidecars would have had to be edited to record a fact that had not
 *  changed.
 *  The stored flags had drifted beyond repair — a 2026-08-04 sweep found 44
 *  sidecars contradicting every plausible reading — so the fact is now
 *  derived-checked like audit.frontend_action. */
function usesEventTArg(src) {
  const re = /client->(?:_event|follow_up_action)\(/g;
  let m;
  while ((m = re.exec(src)) !== null) {
    if (/\b(?:t_arg|arg)\s*=/.test(parenBody(src, m.index + m[0].length - 1))) return true;
  }
  return false;
}

/* the universe's own entity per sample, and the library an entity name sits in
 * — longest known library prefix wins, so sap.ui.model.type.Currency resolves
 * to sap.ui.model and not to sap.ui. */
const UNIVERSE = JSON.parse(fs.readFileSync(path.join(UI5, 'universe.json'), 'utf8'));
const UNIVERSE_ENTITY = new Map(
  UNIVERSE.libs.flatMap((l) => l.samples.map((s) => [`${l.lib}.sample.${s.name}`, s.entity])),
);
const KNOWN_LIBS = [...new Set([...UNIVERSE.libs.map((l) => l.lib), 'sap.ui.model', 'sap.ui.core'])];
const universeEntity = (sample) => UNIVERSE_ENTITY.get(sample) || null;
const entityLib = (e) => {
  let best = '';
  for (const l of KNOWN_LIBS) if ((e === l || e.startsWith(`${l}.`)) && l.length > best.length) best = l;
  return best || e.slice(0, e.lastIndexOf('.'));
};

let errors = 0;
const err = (m) => { console.log(`ERROR ${m}`); errors++; };
const liveTestClasses = [];
/** class -> its parsed sidecar, for the checks that run after the per-file loop. */
const metaByClass = new Map();

// port classes = every class in a library package src/<cc>/<ll>/ (the overview
// app sits directly under src/ and is not a port)
const ports = walkFiles(SRC)
  .filter((f) => f.endsWith('.clas.abap') && /src\/\d+\/\d+\/[^/]+$/.test(f.split(path.sep).join('/')))
  .map((f) => path.basename(f, '.clas.abap'));

// every class this repository owns, ports or not - what a note may name
const ownClasses = new Set(walkFiles(SRC).filter((f) => f.endsWith('.clas.abap')).map((f) => path.basename(f, '.clas.abap').toLowerCase()));

const sidecars = fs.existsSync(META)
  ? fs.readdirSync(META).filter((f) => f.endsWith('.json'))
  : [];

for (const sf of sidecars.sort()) {
  const name = sf.replace(/\.json$/, '');
  let m;
  try { m = JSON.parse(fs.readFileSync(path.join(META, sf), 'utf8')); }
  catch (e) { err(`${sf}: invalid JSON — ${e.message}`); continue; }

  /* `evidence` is REQUIRED, as `{}` while nobody has read or run the port.
   * An absent key and an empty object are the same to a reader who knows the
   * schema and different to everyone else - and `status` / `checked`, which
   * it replaces, are refused by name so an old sidecar says what to do. */
  for (const k of ['class', 'sample', 'entity', 'file', 'batch', 'audit', 'evidence', 'deviations']) {
    if (m[k] === undefined) {
      err(`${sf}: missing field "${k}"`
        + (k === 'evidence' ? ' — write `"evidence": {}` while the port is neither read nor run (AGENTS §5)' : ''));
    }
  }
  for (const k of ['status', 'checked']) {
    if (m[k] !== undefined) err(`${sf}: "${k}" is retired - what is known about a port is recorded as "evidence": { "read": {date, code}, "live": {date, scope, code} } (scripts/lib/evidence.mjs)`);
  }
  /* Every string in a sidecar is ONE LINE. `generate-overview.mjs` bakes this
   * prose into ABAP backtick literals, and an ABAP string literal cannot span
   * lines: a newline in a `what` is emitted RAW, which produces a class that
   * does not parse and desyncs every downstream reader of that file — measured
   * 2026-08-28, when a two-paragraph deviation on app 109 made the linter read
   * a class name inside the broken literal as real code and `check:chains`
   * reported `non-released-api` on the generated overview, 350 lines away from
   * the sidecar that caused it. Zero of the 622 sidecars had one before, so
   * this is an invariant that held by luck until it did not. Paragraphs belong
   * in docs/history.md; a deviation is one sentence-stream. */
  {
    const scan = (v, at) => {
      if (typeof v === 'string') {
        const bad = /[\u0000-\u001f\u007f]/.exec(v);
        if (bad) {
          err(`${sf}: ${at} carries a control character (\\u${bad[0].charCodeAt(0).toString(16).padStart(4, '0')}) `
            + '— sidecar text is one line: it is baked into an ABAP string literal, which cannot span lines');
        }
      } else if (Array.isArray(v)) v.forEach((x, i) => scan(x, `${at}[${i}]`));
      else if (v && typeof v === 'object') for (const [k, x] of Object.entries(v)) scan(x, at ? `${at}.${k}` : k);
    };
    scan(m, '');
  }
  metaByClass.set(name, m);
  for (const k of Object.keys(m)) {
    if (!KNOWN_KEYS.has(k)) err(`${sf}: unknown field "${k}" (known: ${[...KNOWN_KEYS].join(', ')})`);
  }
  // audit is a structured object so its facts stay queryable (like deviations)
  if (m.audit !== undefined) {
    if (typeof m.audit !== 'object' || m.audit === null || Array.isArray(m.audit)) {
      err(`${sf}: audit must be an object { frontend_action, event_t_arg, note? }`);
    } else {
      for (const k of ['frontend_action', 'event_t_arg']) {
        if (typeof m.audit[k] !== 'boolean') err(`${sf}: audit.${k} must be a boolean`);
      }
      for (const k of Object.keys(m.audit)) {
        if (!['frontend_action', 'event_t_arg', 'note'].includes(k)) err(`${sf}: unknown audit field "${k}"`);
      }
      if (m.audit.note !== undefined && typeof m.audit.note !== 'string') {
        err(`${sf}: audit.note must be a string`);
      }
    }
  }
  // optional render_smoke escape hatch: { skip: true, reason: "…" } marks a
  // port the static reconstructor cannot rebuild (helper-method view building)
  if (m.render_smoke !== undefined) {
    const rs = m.render_smoke;
    if (typeof rs !== 'object' || rs === null || Array.isArray(rs)) {
      err(`${sf}: render_smoke must be an object { skip: true, reason }`);
    } else {
      if (rs.skip !== true) err(`${sf}: render_smoke.skip must be true when present (drop the field otherwise)`);
      if (!rs.reason || typeof rs.reason !== 'string') err(`${sf}: render_smoke.reason must be a non-empty string`);
      for (const k of Object.keys(rs)) {
        if (!['skip', 'reason'].includes(k)) err(`${sf}: unknown render_smoke field "${k}"`);
      }
    }
  }
  if (m.class && m.class !== name) err(`${sf}: class "${m.class}" does not match filename`);
  // optional data_fidelity escape hatch — same shape as render_smoke
  if (m.data_fidelity !== undefined) {
    const df = m.data_fidelity;
    if (typeof df !== 'object' || df === null || Array.isArray(df)) {
      err(`${sf}: data_fidelity must be an object { skip: true, reason }`);
    } else {
      if (df.skip !== true) err(`${sf}: data_fidelity.skip must be true when present (drop the field otherwise)`);
      if (!df.reason || typeof df.reason !== 'string') err(`${sf}: data_fidelity.reason must be a non-empty string`);
      for (const k of Object.keys(df)) {
        if (!['skip', 'reason'].includes(k)) err(`${sf}: unknown data_fidelity field "${k}"`);
      }
    }
  }

  // optional structural_diff escape hatch — same shape as render_smoke; its
  // staleness is verified per run by structural-diff.mjs, this only guards
  // the schema so a typo'd skip cannot be silently ignored
  if (m.structural_diff !== undefined) {
    const sd = m.structural_diff;
    if (typeof sd !== 'object' || sd === null || Array.isArray(sd)) {
      err(`${sf}: structural_diff must be an object { skip: true, reason }`);
    } else {
      if (sd.skip !== true) err(`${sf}: structural_diff.skip must be true when present (drop the field otherwise)`);
      if (!sd.reason || typeof sd.reason !== 'string') err(`${sf}: structural_diff.reason must be a non-empty string`);
      for (const k of Object.keys(sd)) {
        if (!['skip', 'reason'].includes(k)) err(`${sf}: unknown structural_diff field "${k}"`);
      }
    }
  }

  // optional e2e_smoke.theme: boot the port with the theme CSS (e2e-smoke.mjs
  // THEMED); its staleness is verified per run there, this guards the schema
  if (m.e2e_smoke !== undefined) {
    const es = m.e2e_smoke;
    if (typeof es !== 'object' || es === null || Array.isArray(es)) {
      err(`${sf}: e2e_smoke must be an object { theme: true, reason }`);
    } else {
      if (es.theme !== true) err(`${sf}: e2e_smoke.theme must be true when present (drop the field otherwise)`);
      if (!es.reason || typeof es.reason !== 'string') err(`${sf}: e2e_smoke.reason must be a non-empty string`);
      for (const k of Object.keys(es)) {
        if (!['theme', 'reason'].includes(k)) err(`${sf}: unknown e2e_smoke field "${k}"`);
      }
    }
  }

  /* optional property_gate escape hatch - NARROWER than the three above,
   * because the property gate is the correctness one: it must name the finding
   * TYPES it covers, and view-gates fails the port if a named type does not
   * actually fire (the same stale-skip discipline). It exists for the case the
   * corpus keeps meeting - the UI5 metadata says one thing and the control's
   * own code does another (batch b47's columnmenu.Menu.items, batch b49's
   * ObjectPageLazyLoader in a blocks aggregation) - where satisfying the rule
   * would mean breaking the port. */
  if (m.property_gate !== undefined) {
    const pg = m.property_gate;
    if (typeof pg !== 'object' || pg === null || Array.isArray(pg)) {
      err(`${sf}: property_gate must be an object { skip: true, reason, types: [...] }`);
    } else {
      if (pg.skip !== true) err(`${sf}: property_gate.skip must be true when present (drop the field otherwise)`);
      if (!pg.reason || typeof pg.reason !== 'string') err(`${sf}: property_gate.reason must be a non-empty string`);
      if (!Array.isArray(pg.types) || !pg.types.length
          || pg.types.some((t) => typeof t !== 'string' || !t)) {
        err(`${sf}: property_gate.types must be a non-empty array of finding types - a blanket skip of the property gate is never allowed`);
      }
      for (const k of Object.keys(pg)) {
        if (!['skip', 'reason', 'types'].includes(k)) err(`${sf}: unknown property_gate field "${k}"`);
      }
    }
  }

  /* evidence: what somebody did, when, and on which code. The shape is held
   * here; whether it still describes the class is computed further down,
   * where the source is read, and is REPORTED, never an error - a port that
   * changed after its check has not become wrong, its check has become old. */
  if (m.evidence !== undefined) {
    if (!m.evidence || typeof m.evidence !== 'object' || Array.isArray(m.evidence)) err(`${sf}: "evidence" must be an object ({} when there is none)`);
    else {
      for (const kind of Object.keys(m.evidence)) {
        if (!EVIDENCE_KINDS.includes(kind)) { err(`${sf}: unknown evidence "${kind}" (known: ${EVIDENCE_KINDS.join(', ')})`); continue; }
        const e = m.evidence[kind];
        if (!e || typeof e !== 'object') { err(`${sf}: evidence.${kind} must be an object`); continue; }
        if (!/^\d{4}-\d{2}-\d{2}$/.test(e.date || '')) err(`${sf}: evidence.${kind}.date must be YYYY-MM-DD`);
        if (!/^[0-9a-f]{12}$/.test(e.code || '')) err(`${sf}: evidence.${kind}.code must be the 12-hex code hash of the class the evidence was taken on (node scripts/evidence.mjs stamp ${m.class || '<class>'} ${kind})`);
        const allowed = kind === 'live' ? ['date', 'code', 'scope', 'note'] : ['date', 'code'];
        for (const k of Object.keys(e)) if (!allowed.includes(k)) err(`${sf}: unknown evidence.${kind} field "${k}"`);
        /* A note cites sibling ports ("same wire as app 042"), and a class
         * it names has to exist. The shared prose gate
         * (scripts/check-prose-names.mjs, owned by abap2UI5) reads
         * `checked.note`, the field this note lived in until 2027-01; until
         * that script learns `evidence.<kind>.note`, the names this
         * repository owns are held here - 42 of the 59 notes carry one. */
        if (typeof e.note === 'string') {
          for (const [name] of e.note.matchAll(/z2ui5_cl_smpc_\w+/gi)) {
            if (!ownClasses.has(name.toLowerCase())) err(`${sf}: evidence.${kind}.note names ${name}, which is not a class of this repository`);
          }
        }
        if (kind === 'live' && !LIVE_SCOPES.includes(e.scope)) err(`${sf}: evidence.live.scope must be one of ${LIVE_SCOPES.join(', ')} - "port" when this port was opened and tried, "collective" when it was part of a run recorded as a whole`);
      }
    }
  }
  /* A hold-out port says so itself. The rule used to be "a hold-out sample
   * must never be `checked`" - which kept 12 ports that HAD been run at
   * `reviewed`, a statement about the generator's yardstick filed as a
   * statement about the port. `holdout: true` keeps the port out of the
   * training pairs (export-training-pairs) and leaves its evidence alone. */
  if (m.holdout !== undefined && m.holdout !== true) err(`${sf}: "holdout" is true or absent`);
  if (m.sample && HOLDOUT.has(m.sample) !== (m.holdout === true)) {
    err(HOLDOUT.has(m.sample)
      ? `${sf}: "${m.sample}" is in ui5/holdout.json - the sidecar must carry "holdout": true (it keeps the port out of the training pairs)`
      : `${sf}: "holdout": true, but "${m.sample}" is not in ui5/holdout.json`);
  }
  // GROUP-nested samples (AGENTS §1, since 2026-07-26) are named
  // <Group>.<Child> after .sample. — the name part may carry dots
  if (m.sample && !/^[\w.]+\.sample\.\w+(\.\w+)*$/.test(m.sample)) {
    err(`${sf}: sample "${m.sample}" is not <lib>.sample.<Name>`);
  }
  for (const d of m.deviations || []) {
    if (!DEV_TYPES.includes(d.type)) err(`${sf}: unknown deviation type "${d.type}"`);
    // SUBSET_DATA retired 2026-07-22: ports must inline the full mock row set
    if (d.type === 'SUBSET_DATA') err(`${sf}: SUBSET_DATA is retired - inline the full mock row set instead`);
    if (!d.what) err(`${sf}: deviation without "what" text`);
    for (const k of Object.keys(d)) if (!DEV_KEYS.has(k)) err(`${sf}: unknown deviation key "${k}" (known: ${[...DEV_KEYS].join(', ')})`);

    /* `target` - what the deviation asks a gate to excuse
     * (scripts/lib/deviation-targets.mjs). The gates match on it exactly, so
     * the shape is held here; whether a target is still NEEDED is the owning
     * gate's question (a stale one fails there). */
    if (d.target !== undefined) {
      if (!Array.isArray(d.target) || !d.target.length) err(`${sf}: deviation "target" must be a non-empty array - drop the key when there is nothing to excuse`);
      else {
        for (const t of d.target) {
          if (typeof t !== 'string' || !TARGET_RE.test(t)) err(`${sf}: deviation target ${JSON.stringify(t)} is not <gate>:<name> with gate one of ${Object.keys(TARGET_GATES).join(', ')}`);
          else if (t.startsWith('api:') && !API_TYPES.has(d.type)) err(`${sf}: target "${t}" sits on a ${d.type} - only a POST_171 or DROPPED_171 may excuse a version finding (that type is the claim, and a POST_171 is what files the class under src/02)`);
        }
        if (new Set(d.target).size !== d.target.length) err(`${sf}: a deviation lists the same target twice`);
      }
    }

    /* `since` - the UI5 release the newest thing the deviation names arrived
     * with. REQUIRED on a POST_171, whose whole claim is "needs more than the
     * floor"; an explicit null says no release can be named (the count is
     * reported below). Optional on a DROPPED_171, which also covers dropping
     * something for a reason other than its age. */
    if (d.since !== undefined && !API_TYPES.has(d.type)) err(`${sf}: "since" on a ${d.type} - it belongs to POST_171 / DROPPED_171 only`);
    if (d.type === 'POST_171' && d.since === undefined) err(`${sf}: POST_171 without "since" - name the release (or null when none can be named)`);
    if (d.since === null) { if (d.type === 'POST_171') undatedPost171.push(m.class); else err(`${sf}: "since": null is for a POST_171 - drop the key`); }
    else if (d.since !== undefined) {
      if (typeof d.since !== 'string' || !/^\d+\.\d+(\.\d+)?$/.test(d.since)) err(`${sf}: "since" ${JSON.stringify(d.since)} is not a release like 1.84`);
      else if (cmpVersion(d.since, MIN_UI5) <= 0) err(`${sf}: ${d.type} "since" ${d.since} is not newer than the ${MIN_UI5} floor - that is not a post-floor deviation`);
    }

    if (typeof d.what === 'string') {
      if (d.what.length > PROSE_LIMIT) prose.long++;
      if (/\b20\d\d-\d\d-\d\d\b/.test(d.what)) prose.dated++;
    }
  }
  if (m.class && (m.deviations || []).some((d) => d.type === 'LIVE_TEST')) liveTestClasses.push(m.class);
  if (m.file) {
    const abs = path.join(ROOT, m.file);
    if (!fs.existsSync(abs)) err(`${sf}: file "${m.file}" does not exist`);
    else if (path.basename(abs, '.clas.abap') !== m.class) err(`${sf}: file does not match class`);
    else if (m.evidence && typeof m.evidence === 'object') {
      const ev = evidenceOf(m, fs.readFileSync(abs, 'utf8'));
      for (const kind of EVIDENCE_KINDS) {
        if (!ev[kind]) continue;
        evidenceTally[kind].n++;
        if (ev[kind].stale) evidenceTally[kind].stale++;
      }
      if (!ev.read && !ev.live) evidenceTally.none++;
    }
    // ports live in src/<category>/<library>/ (AGENTS §3). Both levels are a
    // pure function of the sidecar — the category from entity library +
    // POST_171, the library from the entity's second-level namespace — so the
    // path is not just shape-checked, it is derived and compared. The batch is
    // NOT part of the path (the b<nn> subpackages were flattened away) and is
    // checked for shape only.
    if (!/^src\/\d+\/\d+\/[^/]+\.clas\.abap$/.test(m.file)) {
      err(`${sf}: file "${m.file}" is not in a library package src/<cc>/<ll>/`);
    } else {
      const want = portPath(m);
      if (!want) err(`${sf}: entity "${m.entity}" has no library package (extend LIB_FOLDER in scripts/lib-packages.mjs)`);
      else if (want !== m.file) err(`${sf}: file "${m.file}" must be "${want}" (${CAT_CTEXT[catFolder(m)]}, ${LIB_CTEXT[libFolder(sampleLib(m.sample))]})`);
    }
    if (!/^b\d+$/.test(m.batch || '')) err(`${sf}: batch "${m.batch}" is not a b<nn> batch id`);
    // audit.frontend_action must match the class — a 2026-08-03 sweep found
    // 24 drifted flags (both directions), so the fact is now derived-checked
    if (fs.existsSync(abs)) {
      const src = fs.readFileSync(abs, 'utf8');
      if (typeof m.audit?.frontend_action === 'boolean') {
        const uses = /follow_up_action\(/.test(src);
        if (m.audit.frontend_action !== uses) {
          err(`${sf}: audit.frontend_action is ${m.audit.frontend_action} but the class ${uses ? 'DOES' : 'does NOT'} call follow_up_action`);
        }
      }
      if (typeof m.audit?.event_t_arg === 'boolean') {
        const uses = usesEventTArg(src);
        if (m.audit.event_t_arg !== uses) {
          err(`${sf}: audit.event_t_arg is ${m.audit.event_t_arg} but the class ${uses ? 'DOES' : 'does NOT'} pass t_arg in an event wire`);
        }
      }
    }
  }
  if (m.sample) {
    const lib = m.sample.slice(0, m.sample.indexOf('.sample.'));
    const sname = m.sample.slice(m.sample.indexOf('.sample.') + '.sample.'.length);
    if (!fs.existsSync(path.join(UI5, lib, sname))) {
      err(`${sf}: template ui5/${lib}/${sname}/ is not archived`);
    }
    /* the sidecar entity may be SHARPER than the universe's (the universe says
     * sap.ui.unified.ColorPicker where the sample is really the Popover), but
     * it may not name a different LIBRARY: generate-catalogue derives the
     * catalogue's library column from this field alone, so a foreign library
     * here files the port under a library it is not in, and nothing else
     * notices - app 143 carried "sap.f.DynamicPage" for a sap.tnt.InfoLabel
     * sample until 2026-08-23, listed under sap.f in catalogue.json while
     * api.md (which reads the universe) had it right. */
    const ue = universeEntity(m.sample);
    if (ue && m.entity && entityLib(m.entity) !== entityLib(ue)) {
      err(`${sf}: entity "${m.entity}" is in a different library than the universe's "${ue}" for ${m.sample} — a sharper entity is fine, a foreign library is not (it decides the catalogue's library column)`);
    }
  }
}

// completeness: every port has a sidecar, no orphan sidecars
const sidecarSet = new Set(sidecars.map((f) => f.replace(/\.json$/, '')));
for (const cls of ports) if (!sidecarSet.has(cls)) err(`port ${cls} has no meta/${cls}.json`);
const portSet = new Set(ports);
for (const cls of sidecarSet) if (!portSet.has(cls)) err(`meta/${cls}.json has no port class`);

/* e2e interaction modules — meta/interactions/<class>.mjs (see the README
 * there; loaded by scripts/e2e-smoke.mjs, keyed by filename).
 *   - HARD: every module must belong to a port sidecar, to the overview app or
 *     to a src/04 demo app — an orphan module is a renamed/deleted port's
 *     leftover and would never run again. The demo apps are sidecar-less by
 *     construction (AGENTS section 3), so their keys come from the registry
 *     that does name them, ui5/demoapps.json's `ports` block; e2e-smoke reads
 *     the same list to decide what to boot.
 *   - HARD: every module must be able to FAIL. A module that only reads the
 *     DOM and console.logs it passes whatever the port does, and the whole
 *     coverage bookkeeping then counts the port as verified: the LIVE_TEST gap
 *     below reads 0, the README lists it among the covered classes, and a
 *     green nightly says nothing about it. Three such recon scripts (301, 351,
 *     353) sat in here from the session that used them to learn the DOM and
 *     were never rewritten — found 2026-08-21, and cheap to detect, because a
 *     module that can fail always says so somewhere: `expect(`, a `throw`, a
 *     `waitFor…` (Playwright's own waits reject on timeout), or an import from
 *     lib-e2e, whose helpers all throw.
 *   - ADVISORY: interaction COVERAGE, reported over the port set and split by
 *     the status ladder.
 *     This advisory used to be based on the LIVE_TEST backlog — every port
 *     with an open LIVE_TEST deviation should have a module, that being the
 *     automated close path (STATUS.md). It was right while the backlog had
 *     122 entries and it became structurally DEAD when the backlog reached 0
 *     on 2026-08-26: the source list is empty, so the advisory reports
 *     nothing, forever, no matter how the real debt moves. What it was
 *     standing in for is still there — 289 of 622 ports (46%) have no
 *     meta/interactions/<class>.mjs — and it is worst exactly where a reader
 *     would least expect it, because the ladder and the coverage run in
 *     OPPOSITE directions: 42 of 59 `checked` ports and 192 of 355 `reviewed`
 *     ones have no module, against 55 of 208 `generated`. The rungs that
 *     claim the most verification carry the least automated proof of it, and
 *     a `checked` port is the one whose live check a code change silently
 *     invalidates (AGENTS §10).
 *     Still an ADVISORY, deliberately: 289 gaps cannot become a hard gate
 *     without failing every batch commit until they are closed, and the
 *     directory README is explicit that it is grown port by port. AGENTS does
 *     not argue for more — it asks for the debt to be visible. So the count is
 *     printed, per rung, and the LIVE_TEST view is kept as a second line for
 *     as long as the backlog is non-empty. */
const INTERACTIONS_DIR = path.join(META, 'interactions');
const OVERVIEW_CLASS = 'z2ui5_cl_smpc_app_000';
const DEMO_APP_CLASSES = Object.keys(loadDemoApps(ROOT).ports);
let interactionGaps = [];
{
  /* Not guarded on the directory EXISTING: an absent meta/interactions/ is
   * 100% coverage debt, which is the one state the advisory most has to say
   * out loud. Only the per-module checks below need the files. */
  const mods = fs.existsSync(INTERACTIONS_DIR)
    ? fs.readdirSync(INTERACTIONS_DIR).filter((f) => f.endsWith('.mjs')).map((f) => f.replace(/\.mjs$/, ''))
    : [];
  const validClasses = new Set([...sidecars.map((f) => f.replace(/\.json$/, '')), OVERVIEW_CLASS, ...DEMO_APP_CLASSES]);
  /* An escape hatch keyed on free prose must be UNAMBIGUOUS (STATUS.md, the
   * lesson two prior incidents wrote). `waitFor` was a bare substring test
   * over the module SOURCE, so the comment `// waitFor the popover` satisfied
   * it — a recon script with a sentence about waiting in it read as a test.
   * Dropping it costs nothing and was measured before the change: 0 of the
   * 334 modules rely on that branch, every one of them carries `expect(`, a
   * `throw` or a lib-e2e import. Playwright's own waits do reject on timeout,
   * but they reach this check through `waitForUi5` / `waitForCount`, which are
   * lib-e2e helpers, or through an `expect` — both of which stay listed. */
  const CAN_FAIL = /expect\(|throw\s|lib-e2e/;
  for (const c of mods) {
    if (!validClasses.has(c)) err(`meta/interactions/${c}.mjs matches no port sidecar, the overview app or a demo app mapped in ui5/demoapps.json — orphan interaction module`);
    const src = fs.readFileSync(path.join(INTERACTIONS_DIR, `${c}.mjs`), 'utf8');
    if (!CAN_FAIL.test(src)) {
      err(`meta/interactions/${c}.mjs asserts nothing — it can never fail, so it counts as coverage the nightly does not actually provide. Assert what the port really does: expect(…), a throw, or a lib-e2e helper (waitForUi5 / waitForCount and friends all throw).`);
    }
  }
  const modSet = new Set(mods);
  /* the real debt: ports with no module at all, by what is known about them
   * (the ladder word its evidence amounts to) - which is what makes the
   * split worth printing: see the block comment above. */
  const RUNGS = ['live, per port', 'live, collective', 'read only', 'no evidence'];
  const rungOf = (meta) => (meta?.evidence?.live ? (meta.evidence.live.scope === 'port' ? RUNGS[0] : RUNGS[1]) : meta?.evidence?.read ? RUNGS[2] : RUNGS[3]);
  const byRung = new Map(RUNGS.map((r) => [r, { ports: 0, gaps: 0 }]));
  for (const cls of sidecarSet) {
    const row = byRung.get(rungOf(metaByClass.get(cls)));
    row.ports += 1;
    if (!modSet.has(cls)) { row.gaps += 1; interactionGaps.push(cls); }
  }
  interactionGaps.sort();
  const total = [...byRung.values()].reduce((n, r) => n + r.ports, 0);
  if (interactionGaps.length) {
    const split = RUNGS.filter((r) => byRung.get(r).ports).map((r) => `${byRung.get(r).gaps}/${byRung.get(r).ports} ${r}`).join(' · ');
    console.log(`note: ${interactionGaps.length} of ${total} port(s) (${Math.round((interactionGaps.length / total) * 100)}%) have no meta/interactions/<class>.mjs — ${split}`
      + ' (advisory: the nightly e2e proves nothing about these beyond boot+render - and a collective live check names no path either)');
  }
  /* The LIVE_TEST view this advisory used to BE, kept while it can still say
   * something: a port carrying an open LIVE_TEST with no module has no
   * automated close path at all. The backlog is 0 today, so this line is
   * silent — which is the correct behaviour for a view of an empty list, and
   * the reason it must not be the only one. */
  const liveGaps = liveTestClasses.filter((c) => !modSet.has(c)).sort();
  if (liveGaps.length) {
    console.log(`note: ${liveGaps.length} of them carry an open LIVE_TEST deviation — the e2e close path cannot verify those at all (advisory)`);
  }
}

/* Gap-free numbering (regenerate-artefacts): deleting a port renumbers the
 * tail, so the sequence stays contiguous. KNOWN_GAPS carries the one historic
 * exception — 231 was deleted without renumbering the ~60 ports above it, and
 * renumbering them retroactively (class names, sidecars, e2e INTERACTIONS,
 * STATUS history) is a maintainer decision, not a gate side effect. Any NEW
 * gap fails. */
const KNOWN_GAPS = new Set([231]);
const nums = [...sidecarSet]
  .map((c) => Number(c.match(/app_(\d+)$/)?.[1]))
  .filter((n) => Number.isInteger(n))
  .sort((a, b) => a - b);
const numSet = new Set(nums);
for (let n = 1; n <= (nums[nums.length - 1] ?? 0); n++) {
  if (!numSet.has(n) && !KNOWN_GAPS.has(n)) {
    err(`port numbering has a gap at ${String(n).padStart(3, '0')} — renumber the tail (gap-free numbering, regenerate-artefacts)`);
  }
}

/* the prose ratchet - full runs only see every sidecar, and this script has
 * no subset mode */
for (const k of ['long', 'dated']) {
  const what = k === 'long' ? `deviation text(s) longer than ${PROSE_LIMIT} characters` : 'deviation text(s) carrying a date';
  if (prose[k] > PROSE_BUDGET[k]) {
    err(`${prose[k]} ${what}, budget ${PROSE_BUDGET[k]} - a deviation says what differs and why, in two or three sentences; the history of a port goes to docs/history.md`);
  } else if (prose[k] < PROSE_BUDGET[k]) {
    console.log(`note: ${prose[k]} ${what}, below the pinned ${PROSE_BUDGET[k]} - lower PROSE_BUDGET.${k} in scripts/validate-meta.mjs in this change`);
  }
}
console.log(`note: evidence - ${evidenceTally.live.n} port(s) run live (${evidenceTally.live.stale} on code that has changed since), ${evidenceTally.read.n} read against the original (${evidenceTally.read.stale} changed since), ${evidenceTally.none} with none (advisory: stale evidence is old, not wrong - re-read or re-run the port and stamp it with node scripts/evidence.mjs)`);
if (undatedPost171.length) console.log(`note: ${undatedPost171.length} POST_171 deviation(s) name no release ("since": null) - ${[...new Set(undatedPost171)].join(', ')} (advisory)`);

console.log(`validate-meta: ${sidecars.length} sidecars, ${ports.length} ports, ${errors} error(s)${interactionGaps.length ? ` (${interactionGaps.length} port(s) with no e2e interaction module, advisory)` : ''}.`);
process.exit(errors ? 1 : 0);
