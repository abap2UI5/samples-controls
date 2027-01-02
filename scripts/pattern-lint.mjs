#!/usr/bin/env node
/*
 * pattern-lint — deterministic gate against re-learning old mistakes.
 *
 * Every rule here encodes a lesson that already bit us once (AGENTS.md §10 /
 * CAPABILITIES.md): once a mistake is understood, it becomes a rule so it can
 * never be merged again — regardless of whether the generator repeats it.
 *
 * SCOPE (since 2026-08-04): only CORPUS-POLICY rules live here — method
 * order, formatting, sidecar conventions, and lessons no generic linter can
 * know. Everything generic moved into @abap2ui5/linter, where every consumer
 * sees it and view-gates gates it for this corpus: popover-display-val,
 * uncurated-formatter, hardcoded-binding-path, obsolete-binder
 * (obsolete-bind-edit), event-arg-unresolved (event-arg-bare-brace),
 * unescaped/collapsed-brace-in-style, invalid-frontend-action
 * (control-by-id-empty-view-slot), binding-type-mismatch
 * (numeric-bound-as-string), relative-binding-without-context
 * (relative-bind-on-root-field), duplicate-for-iterator, ui5-internal-access
 * (private-mproperties) and commercial-ui5-host.
 *
 * The 2026-08-30 round took three more, and one of them is worth reading twice:
 *   redundant-init-display  -> the linter's rule of the same name, in its
 *                              lifecycle family, where it belongs: the fact it
 *                              rests on (check_on_init implies
 *                              check_on_navigated) is a framework fact, not a
 *                              corpus convention.
 *   redundant-conv-i        -> the linter, scope boundaries and all. abap-check
 *                              had it filed as "the finished rule sitting in
 *                              the wrong repository", which it was.
 *   unguarded-date-formatter-> RETIRED, not promoted. The framework closed the
 *                              defect at the source: Formatter.DateCreateObject
 *                              returns null for a falsy input now, and
 *                              isNoAbapDate rejects anything that is not eight
 *                              digits, so the empty-seed case can no longer
 *                              produce an Invalid Date and a rule for it would
 *                              report correct code. What IS still live is the
 *                              TYPE mismatch — an ABAP `TYPE d` reaches the
 *                              model as `20240101`, which new Date( ) does not
 *                              parse either — and the linter carries that as
 *                              abap-date-formatter-mismatch.
 *
 * The 2026-09-12 round promoted five more into the linter - unbound-public-
 * attribute, default-key-table, abapdoc-html-tag, event-arg-default-index and
 * client-handle-capture (abap2UI5/linter commit 7174bae, unreleased at the
 * time of writing) - and taught event-without-handler the single-branch IF
 * dispatcher form that dead-event-wire existed to know. All six rules STAY
 * here until the linter release carrying them reaches package-lock.json and
 * view_gates gates them; the bump PR deletes them from this file in the same
 * change (one rule set, two enforcement points is the drift this header
 * warns against, and a week of it is the price of not gating on a release).
 * Two of the promoted rules found what the copies here missed: the path
 * regex of unbound-public-attribute matched inside a comment (apps 557/607),
 * and client-handle-capture never saw the plain assignment form.
 *
 * Do NOT re-add a rule here that the linter can express — one rule set, two enforcement
 * points was exactly how the editor and CI drifted apart before.
 *
 * The 2026-09-12 round added five, every one of them corpus policy and none
 * of them a fact about abap2UI5 views:
 *   statement-too-long        -> a statement budget the kernel enforces and
 *                                nobody offline can measure (see the constant)
 *   unrolled-chain-repetition -> the same chain line dozens of times in one
 *                                method: a subtree that wanted a binding
 *   types-layout              -> one of the two TYPES layouts the corpus had
 *                                mixed (140 vs 167 classes), now the two-line one
 *   hungarian-prefix          -> §8's "prefix only t_ and s_", enforced
 *   line-headroom             -> a line within 15 characters of abaplint's 255
 * and promoted the three layout rules (no-blank-before-end, blank-between-ends,
 * param-continuation-align) from warn to error: their 382 findings were cleared
 * the day before, and a warning nobody fails on is how they had accumulated.
 *
 * The 2026-09-13 round added literal-no-separator, a KERNEL rule no offline
 * linter modelled at the time: a literal that ends where the next token begins
 * (`...`s_ctrl = ...), which reached a pulled main in two _event( ) wires -
 * apps 136 and 588, found by a user's Code Inspector run. It came out on
 * 2026-09-16: abaplint/abaplint#4289 closed the lexer gap and 2.120.52 reports
 * all three delimiter forms as a parser_error, which every repository here
 * already runs with parser_error on. The rule was the only thing that saw it
 * for three days; abaplint sees it now, and two checks of the same thing is
 * one to maintain too many.
 *
 * Levels: 'error' rules fail the run (exit 1) unless the exact file is listed
 * in BASELINE (a known, still-open backlog finding — see STATUS.md); 'warn'
 * rules are reported but never fail. When a baselined finding is fixed, its
 * BASELINE entry must be removed in the same change (stale entries are
 * reported).
 *
 * Run:  node scripts/pattern-lint.mjs [--fix] [--rule <id>[,<id>]]
 */

import './lib/blocking-stdio.mjs';
import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';
import { walkFiles } from './lib/src-tree.mjs';
import { statements, methodAt } from './lib/abap-statements.mjs';
import { CANONICAL_PREFIX } from './lib/ns-prefixes.mjs';

const ROOT = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const SRC = path.join(ROOT, 'src');

/* statement-too-long: the budget, in characters of source, for ONE statement.
 *
 * UNMEASURED. ABAP's maximum statement length is enforced by the kernel at
 * activation and is written down nowhere anyone here can read; the linters
 * do not model it, the transpiler does not model it, and a port that crosses
 * it looks fine in every gate until a human pulls it into a system. The two
 * data points the repository has (regenerate-artefacts guide, 2026-08):
 *   ~226,000  a single VALUE #( ) FAILED on a real system - the overview
 *             app's catalogue, since chunked at CHUNK_CHARS 3000 in
 *             scripts/lib/overview-emit.mjs
 *    73,997   app 012's model_init PASSES - status `checked`, live-verified;
 *             app 033's 63,234-character one likewise
 * So the budget sits just above the largest LIVE-VERIFIED statement, and
 * what it fails is exactly what nothing has ever seen activate: a port whose
 * whole view chain is one statement (app 599 at ~182,000 characters, app 592
 * at ~83,000 on 2026-09-12 - the unroll sweep is bringing them down). Raise
 * it only with a new live data point, never to let a port through;
 * scripts/probes/statement-length-probe.mjs lists what an activation test
 * has to cover. */
const STATEMENT_BUDGET = 75000;

/* unrolled-chain-repetition: how often the same BLOCK of chain lines may recur
 * inside ONE method before it reads as an unrolled loop - a bound aggregation
 * with one template, a DO/LOOP over a sub-handle (app 520/599), or a helper
 * per subtree is what a repeated subtree wants. A block is REPEAT_WINDOW
 * consecutive chain lines with attribute VALUES masked and element and
 * attribute NAMES kept: counting single lines (the 2026-09-12 first cut, 40)
 * read a form view with 189 Labels as unrolled, and it is not - 412's blocks
 * differ in content; 599's 359 Buttons were the same four lines each time.
 * Measured on the swept corpus (2026-09-12): the largest static list is the
 * 20 appointment-type core:Items of apps 548/555 (a JS loop upstream, 60
 * lines here, kept as data) at exactly 40 repeats of a window; the seven
 * uxap/toolbar classes the unroll pass deliberately left (412, 402, 530,
 * 401, 261, 595, 620) sit at 22-32; app 599's 359 Buttons sat in the
 * thousands before it was looped. 40 is therefore the ceiling of what the
 * corpus writes out by hand, and above it the rule is an error. */
const REPEAT_WINDOW = 5;
const REPEAT_BUDGET = 40;

/* line-headroom: abaplint holds a line to 255 characters (`line_length`), and
 * a padded VALUE #( ) row that sits within 15 of it breaks on the next field
 * that grows by a word. Code lines only: the generated `" @summary` /
 * `" @origin` header comments are clipped to 255 by their own generators
 * (`clipAtWord`, generate-summary / generate-origin) and nothing grows them. */
const LINE_HEADROOM = 240;

/* hungarian-prefix: the SAP-classic prefixes AGENTS §8 retired ("prefix only
 * tables t_ and structures s_"). `is_` / `es_` are judged on PARAMETERS only:
 * `DATA(is_selected)` is a boolean's English name, not a prefix. */
const HUNGARIAN = '(?:lv|lt|ls|iv|ev|rv|cv|it|et)_\\w+';
const HUNGARIAN_PARAM = '(?:lv|lt|ls|iv|ev|rv|cv|it|et|is|es)_\\w+';

// known, still-open findings (tracked in STATUS.md) — 'rule-id|repo-relative-file'
// empty since 2026-07-28: the six dead-event-wire entries of the review sweep
// (138/143/145/146/148/150) were reworked, so the rule now stands on its own
const BASELINE = new Set([]);

const lineOf = (content, idx) => content.slice(0, idx).split('\n').length;

// the backtick, and the VALUE #( ) row/cell shapes ragged-value-table judges -
// built once here; they used to be rebuilt for every file the rule visited
const BT = String.fromCharCode(96);
const VALUE_ROW = new RegExp('^(\\s*)\\(((?: [a-z_0-9]+ = (?:' + BT + '[^' + BT + ']*' + BT + '|[^\\s()]+))+) \\)(.*)$');
const VALUE_CELL = new RegExp('([a-z_0-9]+) = (' + BT + '[^' + BT + ']*' + BT + '|[^\\s()]+)', 'g');

// chain-value-column: an attribute line whose value sits on the same line,
// and the head of it up to the closing backtick of the name
const ATTR_LINE = /^(\s*\)->a\(\s*n\s*=\s*`[^`]*`)(\s+)[vbt]\s*=\s/;
const STATEMENT_END = /\.\s*("[^`|]*)?$/;

/* The attribute blocks chain-value-column judges and fixes, read once for
 * both so the fixer cannot disagree with the check. A block is every a( )
 * line at one indent between two other chain calls (or the statement end);
 * each entry is an a( ) line whose value starts on that line - `head` up to
 * the closing backtick of the name, `gap` the blanks before v = / b = / t =,
 * `cont` the continuation lines of a value wrapped below it (comments and
 * blank lines stay in the block but belong to no value). `want` is the
 * block's column: one blank after its longest head. */
function valueColumnBlocks(L) {
  const blocks = [];
  let blk = [];
  let indent = null;
  let last = null;
  const flush = () => {
    if (blk.length) blocks.push({ entries: blk, want: Math.max(...blk.map((x) => x.head.length)) + 1 });
    blk = [];
    last = null;
  };
  L.forEach((l, i) => {
    if (/^\s*\)->a\(/.test(l)) {
      const ind = l.length - l.trimStart().length;
      if (blk.length && ind !== indent) flush();
      indent = ind;
      const m = l.match(ATTR_LINE);
      last = m ? { i, head: m[1], gap: m[2], cont: [] } : null;
      if (last) blk.push(last);
      if (STATEMENT_END.test(l)) flush();
      return;
    }
    if (/^\s*\)->/.test(l)) { flush(); return; }
    const comment = /^\s*"/.test(l);
    if (last && l.trim() && !comment) last.cont.push(i);
    if (blk.length && STATEMENT_END.test(l) && !comment) flush();
  });
  flush();
  return blocks;
}
/* The wrapped t_arg lists t-arg-hang judges and fixes (view-chain-layout rule
 * 7), read once for both like valueColumnBlocks. A list starts at
 * `t_arg = VALUE #(` in code (not in a string or a comment) and runs, paren
 * depth counted string- and comment-aware, to the `)` that closes it; one that
 * closes on its own line is not wrapped and is not returned. `col` is the
 * column of the FIRST element's `(`, wherever it sits. Each entry is a line
 * that starts BETWEEN rows (depth 1) after the first element's line - a row
 * `( … )` or a comment - with `cont` the lines that start inside that row
 * (depth >= 2: a row wrapped with &&), which move with it. */
function tArgLists(L) {
  const lists = [];
  const START = /\bt_arg\s*=\s*VALUE\s+#\(/g;
  for (let i = 0; i < L.length; i++) {
    if (/^\s*[*"]/.test(L[i])) continue;
    START.lastIndex = 0;
    let m;
    while ((m = START.exec(L[i]))) {
      if (inStringOrComment(L[i], m.index)) continue;
      let depth = 1;
      let first = null;
      let quote = null;
      let li = i;
      let ci = m.index + m[0].length;
      const entries = [];
      let entry = null;
      scan: for (; li < L.length; li++, ci = 0) {
        const line = L[li];
        if (li > i && quote === null) {
          const lead = line.length - line.trimStart().length;
          if (depth === 1 && first && li > first.li && /^[("]/.test(line.trimStart())) {
            entry = { i: li, col: lead, cont: [] };
            entries.push(entry);
          } else if (depth > 1 && entry && line.trim()) {
            entry.cont.push(li);
          }
        }
        for (; ci < line.length; ci++) {
          const ch = line[ci];
          if (quote) { if (ch === quote) quote = null; continue; }
          if (ch === BT || ch === "'" || ch === '|') { quote = ch; continue; }
          if (ch === '"') break;
          if (ch === '(') { if (depth === 1 && !first) first = { li, col: ci }; depth++; }
          if (ch === ')' && --depth === 0) break scan;
        }
        // a string literal never spans lines in ABAP; a stray quote must not
        // swallow the rest of the file
        quote = null;
      }
      if (li > i && first) lists.push({ col: first.col, entries });
    }
  }
  return lists;
}

// whether position `at` of a line lies inside a string literal or a comment
function inStringOrComment(line, at) {
  let quote = null;
  for (let c = 0; c < at; c++) {
    const ch = line[c];
    if (quote) { if (ch === quote) quote = null; continue; }
    if (ch === BT || ch === "'" || ch === '|') quote = ch;
    else if (ch === '"') return true;
  }
  return quote !== null;
}

// the canonical prefix of each listed namespace, and its inverse
const PREFIX_OWNER = new Map(Object.entries(CANONICAL_PREFIX).map(([ns, p]) => [p, ns]));

const RULES = [
  {
    id: 'event-arg-default-index',
    level: 'error',
    doc: 'get_event_arg( 1 ) spells out the default — simplest notation is get_event_arg( ); only pass an index for position 2+ (AGENTS §8)',
    find: grepLines(/get_event_arg\(\s*1\s*\)/),
  },
  {
    id: 'main-not-first',
    level: 'error',
    doc: 'z2ui5_if_app~main must be the FIRST method in the implementation; the rest follow in call order from main (AGENTS §5)',
    portsOnly: true,
    find(content) {
      const impl = content.split(/^CLASS \w+ IMPLEMENTATION\.$/m)[1] || '';
      const first = impl.match(/^  METHOD (\S+)\./m);
      if (first && first[1] !== 'z2ui5_if_app~main') {
        return [{ line: lineOf(content, content.indexOf(first[0])), text: `first method is ${first[1]}` }];
      }
      return [];
    },
  },
  {
    id: 'model-init-last',
    level: 'error',
    doc: 'model_init holds the mock-data VALUE #( ) block and must be the LAST method in the implementation so it never interrupts the reading flow of the dispatcher/view/event methods above it (AGENTS §5)',
    portsOnly: true,
    find(content) {
      const impl = content.split(/^CLASS \w+ IMPLEMENTATION\.$/m)[1] || '';
      const names = [...impl.matchAll(/^  METHOD (\S+)\./gm)].map((x) => x[1]);
      const mi = names.indexOf('model_init');
      if (mi !== -1 && mi !== names.length - 1) {
        return [{ line: lineOf(content, content.indexOf('  METHOD model_init.')),
                  text: `model_init is followed by ${names.slice(mi + 1).join(', ')}` }];
      }
      return [];
    },
  },
  {
    id: 'abapdoc-html-tag',
    level: 'error',
    doc: 'raw <tag> inside ABAP Doc ("!) — ABAP Doc is parsed as HTML; write it plain — AGENTS §8/§10',
    find: grepLines(/^\s*"!.*<[a-zA-Z][^ >]*>/),
  },
  {
    id: 'header-in-port',
    level: 'error',
    doc: 'port classes carry no ABAP Doc header — sample/entity/status/checked/deviations live in meta/<class>.json (AGENTS §5)',
    portsOnly: true,
    find: grepLines(/^\s*"!/),
  },
  {
    id: 'runtime-global-shadow',
    level: 'error',
    doc: 'a local named `abap` shadows open-abap\'s runtime global for the WHOLE method, so every earlier `abap.` in it hits that binding\'s temporal dead zone: the transpiled method answers HTTP 500 with "Cannot access \'abap\' before initialization" on its first call. Legal ABAP - abaplint, the three syntax builds and every other gate here are green on it - and only a run of the app shows it. The generated overview app carried `DATA(abap) = link-abap_url` from 2026-09-15 to 2026-09-22 and answered 500 on its first event that whole time; it surfaces only when a pull request happens to touch app_000, which is rare. Name it for what it holds (abap_src) instead',
    find: grepLines(/^\s*(?!["*])[^"]*\bDATA\s*(?:\(\s*abap\s*\)|:?\s*abap\s+TYPE\b)/),
  },
  {
    id: 'client-handle-capture',
    level: 'error',
    doc: 'client handle strings (_event, _bind, _event_client, ...) are written inline at each control, never captured in a variable - even when repeated, even in expression bindings (human decision 2026-07-17, apps 005/053/007)',
    find: grepLines(/DATA\(\w+\)\s*=\s*client->_\w+\(/),
  },
  {
    id: 'default-key-table',
    level: 'error',
    doc: 'bare `TYPE TABLE OF` gives an implicit default key — declare it explicitly as `TYPE STANDARD TABLE OF ... WITH EMPTY KEY` (AGENTS §8; slipped the abaplint defaultKey gate, which only catches explicit DEFAULT KEY, in app 034)',
    find: grepLines(/\bTYPE\s+TABLE\s+OF\b/),
  },
  {
    id: 'standalone-class',
    level: 'error',
    doc: 'a class in this repository names no OTHER class of this repository - every sample is one self-contained snippet a reader copies into a system in one piece and it runs (AGENTS §3). Framework classes (z2ui5_cl_ui5_view_builder, z2ui5_cl_util, ...) are the runtime and are fine; a z2ui5_cl_smpc_* other than the file\'s own class is not. A shared mock-data provider was built and reverted on 2026-09-12 for exactly this reason: it deduplicated 15k lines and cost every one of its 58 consumers the property that makes a sample useful',
    find(content, rel) {
      const self = path.basename(rel, '.clas.abap').toLowerCase();
      // the generated overview app is the launcher: naming every port IS its
      // content (§7), and it is not a sample anybody copies
      if (self === 'z2ui5_cl_smpc_app_000') return [];
      const out = [];
      const seen = new Set();
      for (const m of content.matchAll(/\bz2ui5_cl_smpc_\w+/gi)) {
        const name = m[0].toLowerCase();
        if (name === self || seen.has(name)) continue;
        seen.add(name);
        out.push({ line: lineOf(content, m.index), text: `names ${m[0]} - another class of this repository` });
      }
      return out;
    },
  },
  {
    id: 'clear-statement',
    level: 'error',
    portsOnly: true,
    doc: 'reset with `x = VALUE #( ).`, never CLEAR (AGENTS §8) - the sentence stood unenforced while 70 CLEARs in 43 ports accumulated (swept 2026-09-11)',
    find: grepLines(/^\s*CLEAR\b/),
  },
  {
    id: 'unbound-public-attribute',
    level: 'error',
    portsOnly: true,
    doc: 'a PUBLIC DATA that no binding reaches (_bind( ), b = , a {/NAME} path) belongs in PROTECTED: the round-trip model scan walks every public instance attribute and the draft persists it, so a helper/backup kept public only costs (port-a-sample "Class layout"; 38 such attributes in 23 ports were moved 2026-09-11). A linter candidate - the fact it rests on is a framework fact',
    find(content) {
      const [def, impl = ''] = content.split(/^CLASS \w+ IMPLEMENTATION\.$/m);
      const pub = (def.match(/PUBLIC SECTION\.([\s\S]*?)(PROTECTED SECTION\.|PRIVATE SECTION\.|ENDCLASS)/) || [])[1] || '';
      const out = [];
      for (const m of pub.matchAll(/^\s*DATA\s+(\w+)\s/gm)) {
        const n = m[1];
        if (n.toLowerCase() === 'client') continue;
        // the binding forms: an argument of a _bind*( ) call (one level of
        // nested parentheses, for _bind( val = x ... )), a boolean a( b = x ),
        // or the attribute named as a model path anywhere in the class
        const bindCall = new RegExp(`_bind(_\\w+)?\\(([^()]|\\([^()]*\\))*\\b${n}\\b`, 'i');
        const bBool = new RegExp(`\\bb\\s*=\\s*${n}\\b`, 'i');
        const pathStr = new RegExp(`[{/]${n}[}/\\s'\`]|/${n}$`, 'i');
        if (bindCall.test(impl) || bBool.test(impl) || pathStr.test(content)) continue;
        out.push({ line: lineOf(content, content.indexOf(m[0])), text: `${n} is public but never bound` });
      }
      return out;
    },
  },
  {
    id: 'param-continuation-align',
    level: 'error',
    doc: 'a t_arg continuation line must start in the same column as the val parameter above it — human-taught alignment fix, 2026-07-16 (apps 007/008)',
    find(content) {
      const out = [];
      const lines = content.split('\n');
      lines.forEach((l, i) => {
        const m = l.match(/^(\s+)t_arg =/);
        if (!m || i === 0) return;
        const vm = lines[i - 1].match(/^(.*?)\bval\s+=/);
        if (vm && m[1].length !== vm[1].length) {
          out.push({ line: i + 1, text: `t_arg at col ${m[1].length + 1}, val at col ${vm[1].length + 1}` });
        }
      });
      return out;
    },
  },
  {
    id: 'blank-between-ends',
    level: 'error',
    doc: 'blank line between two )->end( lines — §5 formatting: none after an end or between ends (a blank before the next ele/tag sibling block is fine)',
    find(content) {
      const out = [];
      for (const m of content.matchAll(/->end\(\s*\n[ \t]*\n[ \t]*\)->end\(/g)) {
        out.push({ line: lineOf(content, m.index), text: 'blank line separating two ends' });
      }
      return out;
    },
  },
  {
    id: 'no-blank-before-end',
    level: 'error',
    doc: 'a )->end( must be preceded by a blank line (or another end) — §5 formatting: a blank before every end',
    find(content) {
      const out = [];
      const lines = content.split('\n');
      lines.forEach((l, i) => {
        if (!/->end\(\s*\)?\.?\s*$/.test(l)) return;
        const prev = lines[i - 1] ?? '';
        if (prev.trim() !== '' && !/->end\(/.test(prev)) {
          out.push({ line: i + 1, text: `preceded by: ${prev.trim().slice(0, 60)}` });
        }
      });
      return out;
    },
  },
  {
    id: 'dead-event-wire',
    level: 'error',
    doc: 'client->_event( … ) wired in the view but the class has no on_event/check_on_event dispatcher — the event fires a round-trip that no branch handles (dead wire; the 2026-07-27 review sweep found 8 such ports in the b05-b07 stress batches). Either dispatch it or drop the wire for a bindable property.',
    find(content) {
      const out = [];
      if (!/INTERFACES\s+z2ui5_if_app/i.test(content)) return out; // ports only
      if (!/->_event\(/.test(content)) return out;
      if (/on_event/.test(content)) return out; // matches check_on_event too
      /* A class may also dispatch inline, straight off the event name — the
       * samples style, which the src/03 SAPUI5 collection is written in
       * (AGENTS §3). Both shapes are a dispatcher, so the wire is not dead:
       *   CASE client->get_event( ).  WHEN `X`.        two or more events
       *   IF client->get_event( ) = `X`.               exactly one
       * The IF form is not a style choice — abaplint's `short_case` requires
       * it from a single-branch CASE (2026-08-16), so a one-event class can
       * no longer be written with WHEN at all. Ports still have to use
       * on_event, which the method-order rules below enforce for them.
       * `get( )-event` is the pre-2026-08-16 spelling of `get_event( )` and
       * is matched too: the corpus no longer contains it, but a hand-written
       * class or an older branch may. */
      const EVENT_READ = /get_event\(\s*\)|get\(\s*\)-event/;
      if (EVENT_READ.test(content) && /\bWHEN\b/.test(content)) return out;
      if (new RegExp('IF\\s+[^\\n]*(?:' + EVENT_READ.source + ')\\s*=').test(content)) return out;
      const m = content.match(/->_event\(/);
      out.push({ line: lineOf(content, m.index), text: '_event( ) wired but no on_event/check_on_event dispatcher and no CASE or IF on get_event( )' });
      return out;
    },
  },
  {
    // A mock table is read as a table, so its columns have to line up.
    // scripts/json-to-abap.mjs emits the padded form; this catches a
    // hand-written or hand-edited block that drifted. Only tables whose rows
    // carry the SAME field list are judged — where one row has a field the
    // next does not (an optional key, a nested child table) there is no column
    // to align. A block that would break the 255-character limit once padded
    // is wrapped by hand instead and is left alone here.
    id: 'ragged-value-table',
    level: 'error',
    doc: 'VALUE #( ) rows with the same field list are padded into columns, the last cell of a row unpadded (AGENTS §5); node scripts/json-to-abap.mjs emits that form',
    find(content) {
      const parse = (l) => {
        const m = l.match(VALUE_ROW);
        if (!m) return null;
        const cells = [...m[2].matchAll(VALUE_CELL)].map((c) => [c[1], c[2]]);
        return cells.length ? { indent: m[1], cells, suffix: m[3] } : null;
      };
      const L = content.split('\n');
      const out = [];
      let blk = [];
      const flush = () => {
        if (blk.length >= 3) {
          const rows = blk.map((i) => parse(L[i]));
          const keys = rows[0].cells.map((c) => c[0]).join('|');
          if (rows.every((r) => r.cells.map((c) => c[0]).join('|') === keys)) {
            const w = rows[0].cells.map((_, j) =>
              Math.max(...rows.map((r) => (r.cells[j][0] + ' = ' + r.cells[j][1]).length)));
            const built = rows.map((r) => r.indent + '( ' + r.cells
              .map(([k, v], j) => (j === r.cells.length - 1 ? k + ' = ' + v : (k + ' = ' + v).padEnd(w[j])))
              .join(' ') + ' )' + r.suffix);
            if (built.every((b) => b.length <= 255) && built.some((b, i) => b !== L[blk[i]])) {
              out.push({ line: blk[0] + 1, text: `${blk.length} rows of ${rows[0].cells.length} fields are not column-aligned` });
            }
          }
        }
        blk = [];
      };
      for (let i = 0; i < L.length; i++) { if (parse(L[i])) blk.push(i); else flush(); }
      flush();
      return out;
    },
  },
  {
    // Two parameters are not a reason for two lines. Outside the view chain,
    // which has its own layout, a statement that fits the budget is written on
    // one line — popover_display was split in all 35 of its call sites while
    // popup_display, its shorter sibling, was split in none of 43.
    // A wrapped t_arg list is deliberately exempt: it stays wrapped.
    id: 'stacked-short-call',
    level: 'error',
    doc: 'a statement outside the view chain that fits in 120 characters is written on ONE line (AGENTS §5)',
    find(content) {
      const BUDGET = 120;
      const balanced = (s) => {
        let par = 0, bt = 0, pipe = 0;
        for (const ch of s) {
          if (ch === BT) bt++;
          else if (ch === '|') pipe++;
          else if (bt % 2 === 0 && pipe % 2 === 0) { if (ch === '(') par++; else if (ch === ')') par--; }
        }
        return par === 0 && bt % 2 === 0 && pipe % 2 === 0;
      };
      const squeeze = (s) => {
        let o = '', bt = false, pipe = false;
        for (const ch of s) {
          if (ch === BT) bt = !bt; else if (ch === '|') pipe = !pipe;
          if (ch === ' ' && !bt && !pipe && o.endsWith(' ')) continue;
          o += ch;
        }
        return o;
      };
      const forbidden = (l) => {
        const s = l.trim();
        if (!s || s.startsWith('"') || s.startsWith('*')) return true;
        if (l.includes('"')) return true;
        if (l.includes(')->') || l.includes('->a(') || l.includes('->ele(') || l.includes('->tag(')) return true;
        if (l.includes('t_arg')) return true;
        // the SECTIONS of a classic or RAP statement carry meaning stacked
        if (/\b(EXPORTING|IMPORTING|CHANGING|EXCEPTIONS|RECEIVING|TABLES|FAILED|REPORTED|MAPPED|RESPONSE|ENTITIES|ENTITY)\b/.test(l)) return true;
        // a string template split with && is a deliberate break for a long
        // literal - joined, abaplint then demands reduce_string_templates
        if (/&&\s*$/.test(l) || /^\s*&&/.test(l)) return true;
        if (/^\s*\( [a-z_0-9]+ = /.test(l)) return true;
        if (l.includes('VALUE #( (')) return true;
        return false;
      };
      const L = content.split('\n');
      const out = [];
      for (let i = 0; i < L.length; i++) {
        const a = L[i];
        const t = a.trim();
        if (forbidden(a) || t.endsWith('.') || !t.includes('(')) continue;
        for (const span of [2, 3]) {
          if (i + span > L.length) break;
          const block = L.slice(i, i + span);
          if (block.some(forbidden)) continue;
          if (block.slice(0, -1).some((l) => l.trim().endsWith('.'))) continue;
          if (!block[span - 1].trim().endsWith('.')) continue;
          const text = squeeze(block.map((l) => l.trim()).join(' '));
          if (!balanced(text)) continue;
          const line = ' '.repeat(a.length - a.trimStart().length) + text;
          if (line.length > BUDGET) continue;
          out.push({ line: i + 1, text: `${span} lines, ${line.length} characters on one — ${line.trim().slice(0, 70)}` });
          i += span - 1;
          break;
        }
      }
      return out;
    },
  },
  {
    id: 'statement-too-long',
    level: 'error',
    doc: `a single ABAP statement over ${STATEMENT_BUDGET} characters — the kernel's limit is unmeasured, the largest live-verified statement is ~74k (see STATEMENT_BUDGET); split it: a VALUE #( BASE … ) append, a bound aggregation with one template, a helper per subtree`,
    find(content) {
      const out = [];
      for (const s of statements(content)) {
        const text = s.text.trim();
        if (text.length <= STATEMENT_BUDGET) continue;
        const at = s.start + (s.text.length - s.text.trimStart().length);
        out.push({ line: lineOf(content, at),
                   text: `${methodAt(content, at) || 'outside a method'}: ${text.length} characters, ${text.split('\n').length} lines` });
      }
      return out;
    },
  },
  {
    id: 'unrolled-chain-repetition',
    level: 'error',
    doc: `the same block of ${REPEAT_WINDOW} chain lines (values masked, names kept) more than ${REPEAT_BUDGET} times in one method reads as an unrolled loop — bind the repeated subtree to a table with one template, or loop it over a sub-handle (AGENTS §8, app 520/599)`,
    find(content) {
      const out = [];
      let method = null;
      let lines = [];
      let first = 0;
      const flush = () => {
        const counts = new Map();
        for (let i = 0; i + REPEAT_WINDOW <= lines.length; i++) {
          const key = lines.slice(i, i + REPEAT_WINDOW).map((x) => x.key).join('\n');
          const e = counts.get(key) || { n: 0, first: lines[i].line };
          e.n += 1;
          counts.set(key, e);
        }
        let worst = null;
        for (const e of counts.values()) if (e.n > REPEAT_BUDGET && (!worst || e.n > worst.n)) worst = e;
        if (worst) out.push({ line: worst.first, text: `${method}: a ${REPEAT_WINDOW}-line block repeats ${worst.n} x` });
        lines = [];
      };
      content.split('\n').forEach((l, i) => {
        const m = l.match(/^\s*METHOD\s+(\S+?)\s*\.\s*$/);
        if (m) { method = m[1]; return; }
        if (/^\s*ENDMETHOD\s*\./.test(l)) { flush(); method = null; return; }
        if (!method || !l.includes(')->')) return;
        // mask attribute VALUES (v = / t = / b = and |...| templates), keep names
        const key = l.trim()
          .replace(/\b([vtb])\s*=\s*`(?:``|[^`])*`/g, '$1 = `~`')
          .replace(/\b([vtb])\s*=\s*\|(?:[^|]|\\\|)*\|/g, '$1 = |~|');
        lines.push({ key, line: i + 1 });
      });
      return out;
    },
  },
  {
    // The corpus carried both layouts for a structure type - 140 classes with
    // `TYPES:` alone on its line and `BEGIN OF` on the next, 167 with the two
    // on one line, three mixing them (2026-09-12). One layout, the two-line
    // one, which is what the style sweep and the three emitters now write.
    id: 'types-layout',
    level: 'error',
    doc: 'a structure type opens on two lines — `TYPES:` alone, then `BEGIN OF ty_s_x,` on the next (AGENTS §8); `TYPES: BEGIN OF` on one line is the other layout the corpus mixed until 2026-09-12',
    find: grepLines(/^\s*TYPES:?\s+BEGIN OF\b/),
  },
  {
    id: 'hungarian-prefix',
    level: 'error',
    doc: 'locals and parameters carry no Hungarian prefix — only tables are t_ and structures s_ (AGENTS §8); lv_/lt_/ls_/iv_/ev_/rv_/cv_/it_/et_ (and is_/es_ on a parameter) are the SAP-classic prefixes the guide retired',
    find(content) {
      const out = [];
      const seen = new Set();
      const hit = (idx, name) => {
        const key = `${idx}|${name}`;
        if (seen.has(key)) return;
        seen.add(key);
        out.push({ line: lineOf(content, idx), text: name });
      };
      // declarations: DATA(x) / FINAL(x) / DATA x / DATA: x / FOR x IN
      const DECL = new RegExp(`\\b(?:DATA|FINAL)\\(\\s*(${HUNGARIAN})\\s*\\)|^\\s*DATA:?\\s+(${HUNGARIAN})\\b|\\bFOR\\s+(${HUNGARIAN})\\s+IN\\b`, 'gmi');
      for (const m of content.matchAll(DECL)) hit(m.index, m[1] || m[2] || m[3]);
      // parameters: every `name TYPE` / `VALUE(name)` inside a METHODS statement
      const PARAM = new RegExp(`\\b!?(${HUNGARIAN_PARAM})\\s+(?:TYPE|LIKE)\\b|\\bVALUE\\(\\s*(${HUNGARIAN_PARAM})\\s*\\)`, 'gi');
      for (const m of content.matchAll(/^\s*(?:CLASS-)?METHODS\s+[\s\S]*?\.[ \t]*$/gm)) {
        for (const p of m[0].matchAll(PARAM)) hit(m.index + p.index, p[1] || p[2]);
      }
      return out;
    },
  },
  {
    // AGENTS §8: one canonical prefix per XML namespace, corpus-wide. The
    // 2026-09-12 sweep canonicalised the corpus and nothing held it there:
    // a demo app declared sap.ui.layout as `layout` and a port bound `table`
    // (sap.ui.table's prefix) to sap.m.table until 2026-10-08. Judged on the
    // declarations - an `ns = ` that names an undeclared prefix is a view
    // that does not load, which view_gates' render gate already fails.
    id: 'xmlns-prefix',
    level: 'error',
    doc: 'an xmlns declaration departs from the canonical prefix table (AGENTS §8, scripts/lib/ns-prefixes.mjs): a listed namespace is always declared under its own prefix, and a listed prefix never names another namespace. structural-diff resolves prefixes to namespace URIs, so renaming one is safe for the gates',
    find(content) {
      const out = [];
      for (const m of content.matchAll(/n\s*=\s*`xmlns:([\w.-]+)`\s+v\s*=\s*`([^`]*)`/g)) {
        const [, prefix, ns] = m;
        const want = CANONICAL_PREFIX[ns];
        const owner = PREFIX_OWNER.get(prefix);
        if (want !== undefined && want !== prefix) {
          out.push({ line: lineOf(content, m.index), text: `${ns} is declared as \`${prefix}\`, the canonical prefix is \`${want}\`` });
        } else if (owner !== undefined && owner !== ns) {
          out.push({ line: lineOf(content, m.index), text: `\`${prefix}\` is the canonical prefix of ${owner}, not of ${ns}` });
        }
      }
      return out;
    },
  },
  {
    // view-chain-layout rule 5: one attribute per line, the `v =` / `b =` /
    // `t =` column aligned across a control's attribute block. The linter's
    // chain-house-layout checks rules 1-4 only and says so (its chain-layout
    // module lists "the alignment of v = inside a line" as deliberately not
    // judged), so this is corpus policy and lives here. A block is every
    // a( ) line at one indent between two other chain calls; a comment, a
    // blank line and the continuation lines of a wrapped value stay inside
    // it, and an a( ) whose value starts on the next line takes no part in
    // the column. The column is the minimal one: one blank after the longest
    // name, which is how 16,900 of the 16,930 blocks were already written
    // when the rule arrived (2026-10-08).
    id: 'chain-value-column',
    level: 'error',
    doc: 'the v = / b = / t = column of a control\'s attribute block is aligned one blank after its longest name (view-chain-layout rule 5); `npm run fmt:chains` realigns it (pattern-lint --fix --rule chain-value-column), moving the continuation lines of a wrapped value with it',
    find(content) {
      const out = [];
      for (const blk of valueColumnBlocks(content.split('\n'))) {
        const off = blk.entries.find((x) => x.head.length + x.gap.length !== blk.want);
        if (off) out.push({ line: off.i + 1, text: `value at col ${off.head.length + off.gap.length + 1}, the block's column is ${blk.want + 1}` });
      }
      return out;
    },
    // whitespace only: the gap before v = / b = / t = becomes the block's
    // column, and every continuation line of that value moves by the same
    // amount, so a wrapped t_arg keeps hanging under its first element
    // (rule 7) and an && continuation keeps its place under the value
    fix(content) {
      const L = content.split('\n');
      for (const blk of valueColumnBlocks(L)) {
        for (const e of blk.entries) {
          const delta = blk.want - (e.head.length + e.gap.length);
          if (!delta) continue;
          L[e.i] = e.head + ' '.repeat(blk.want - e.head.length) + L[e.i].slice(e.head.length + e.gap.length);
          for (const c of e.cont) {
            if (delta > 0) L[c] = ' '.repeat(delta) + L[c];
            else L[c] = L[c].slice(Math.min(-delta, L[c].length - L[c].trimStart().length));
          }
        }
      }
      return L.join('\n');
    },
  },
  {
    // view-chain-layout rule 7. Runs AFTER chain-value-column, whose fix moves
    // a wrapped value's continuation lines but not the comment lines between
    // them - which is how the corpus drifted: every comment inside a wrapped
    // t_arg list sat 3-8 columns left of the first element (21 of 26 lines,
    // 2026-10-09) and three ports' rows below such a comment followed it
    // (186, 233, 547). Rows and comments are both "continuation lines" in the
    // rule's sense, so both hang under the first element.
    id: 't-arg-hang',
    level: 'error',
    doc: 'a wrapped t_arg list hangs under its FIRST element: every row and comment line between the rows starts in the column of the first ( … ), not under the # of VALUE #( (view-chain-layout rule 7); `npm run fmt:chains` realigns it (pattern-lint --fix --rule t-arg-hang), moving a row\'s own continuation lines with it',
    find(content) {
      const out = [];
      for (const list of tArgLists(content.split('\n'))) {
        for (const e of list.entries) {
          if (e.col !== list.col) out.push({ line: e.i + 1, text: `starts at col ${e.col + 1}, the first element's ( is at col ${list.col + 1}` });
        }
      }
      return out;
    },
    // whitespace only: the entry's indent becomes the list's column, and the
    // lines inside a wrapped row move by the same amount
    fix(content) {
      const L = content.split('\n');
      for (const list of tArgLists(L)) {
        for (const e of list.entries) {
          const delta = list.col - e.col;
          if (!delta) continue;
          for (const k of [e.i, ...e.cont]) {
            if (delta > 0) L[k] = ' '.repeat(delta) + L[k];
            else L[k] = L[k].slice(Math.min(-delta, L[k].length - L[k].trimStart().length));
          }
        }
      }
      return L.join('\n');
    },
  },
  {
    id: 'line-headroom',
    level: 'warn',
    doc: `a line over ${LINE_HEADROOM} characters sits within ${255 - LINE_HEADROOM} of abaplint's 255 hard limit — re-wrap the padded VALUE row at the same field boundary in EVERY row (AGENTS §8; app 571 is the reference)`,
    find(content) {
      const out = [];
      content.split('\n').forEach((l, i) => {
        if (l.length > LINE_HEADROOM && !/^\s*"/.test(l)) out.push({ line: i + 1, text: `${l.length} characters` });
      });
      return out;
    },
  },
];

function grepLines(re) {
  return (content) => {
    const out = [];
    content.split('\n').forEach((l, i) => {
      if (re.test(l)) out.push({ line: i + 1, text: l.trim().slice(0, 90) });
    });
    return out;
  };
}

/* --fix rewrites what a rule with a fix( ) reports (chain-value-column and
 * t-arg-hang, in that order), then lints the result as usual; --rule <id>[,<id>]
 * narrows the run - fixing and reporting - to those rules, which is how
 * `npm run fmt:chains` calls it. A fix must leave the code identical up to whitespace: the run
 * refuses to write a file where it does not, and fails instead. */
const argv = process.argv.slice(2);
const FIX = argv.includes('--fix');
const ONLY = argv.includes('--rule') ? String(argv[argv.indexOf('--rule') + 1] || '').split(',').filter(Boolean) : null;
const unknown = (ONLY || []).filter((id) => !RULES.some((r) => r.id === id));
if (ONLY && (!ONLY.length || unknown.length)) {
  console.log(`pattern-lint: unknown rule ${unknown.join(', ') || '(none given)'}`);
  process.exit(2);
}
const ACTIVE = ONLY ? RULES.filter((r) => ONLY.includes(r.id)) : RULES;
const squash = (t) => t.replace(/\s+/g, ' ');

let errors = 0;
let warns = 0;
let fixed = 0;
const seenBaseline = new Set();

// abapGit XML files MUST start with the UTF-8 BOM — abapGit serializes them
// that way, and BOM-less files break the format on the system pull (four
// crept in via agent-written files; human fix PR #38, 2026-07-27). The
// scaffolder and generate-overview both emit the BOM; this gates hand-written
// ones. Checked bytewise, outside the .clas.abap rule loop.
for (const f of ONLY ? [] : walkFiles(SRC, '.xml')) {
  const rel = path.relative(ROOT, f).split(path.sep).join('/');
  const b = fs.readFileSync(f);
  if (!(b[0] === 0xEF && b[1] === 0xBB && b[2] === 0xBF)) {
    console.log(`ERROR ${rel}:1 [abapgit-xml-bom] file does not start with the UTF-8 BOM`);
    console.log('      abapGit XML must begin with EF BB BF — copy a reference clas.xml byte-exactly (PR #38 lesson, 2026-07-27)');
    errors++;
  }
}

for (const f of walkFiles(SRC, '.clas.abap')) {
  const rel = path.relative(ROOT, f).split(path.sep).join('/');
  const isPort = /^src\/\d+\/\d+\/[^/]+$/.test(rel);
  let content = fs.readFileSync(f, 'utf8');
  if (FIX) {
    let next = content;
    for (const rule of ACTIVE) {
      if (rule.fix && !(rule.portsOnly && !isPort)) next = rule.fix(next, rel);
    }
    if (next !== content) {
      if (squash(next) !== squash(content)) {
        console.log(`ERROR ${rel}:1 [fix] a fix changed more than whitespace - file left untouched`);
        errors++;
      } else {
        fs.writeFileSync(f, next);
        content = next;
        fixed++;
      }
    }
  }
  for (const rule of ACTIVE) {
    if (rule.portsOnly && !isPort) continue;
    const hits = rule.find(content, rel);
    if (!hits.length) continue;
    const key = `${rule.id}|${rel}`;
    if (rule.level === 'error' && BASELINE.has(key)) {
      seenBaseline.add(key);
      console.log(`BASELINE ${rel} [${rule.id}] ${hits.length} known finding(s), tracked in STATUS.md`);
      continue;
    }
    for (const h of hits) {
      console.log(`${rule.level.toUpperCase()} ${rel}:${h.line} [${rule.id}] ${h.text}`);
      console.log(`      ${rule.doc}`);
      if (rule.level === 'error') errors++; else warns++;
    }
  }
}

for (const key of BASELINE) {
  if (!seenBaseline.has(key)) {
    console.log(`STALE baseline entry no longer matches — remove it: ${key}`);
  }
}

// The generation prompt has to speak the builder the corpus is written in.
// It fell a rename behind once: the ports moved from z2ui5_cl_ai_xml to
// z2ui5_cl_ui5_view_builder and its open( )/leaf( )/shut( ) became
// ele( )/tag( )/end( ), but the prompt kept teaching the old three — and it
// is not only read here, mcp-server serves it to agents as `generation_rules`
// (see check-mcp-contract.mjs). Every port generated from it would have been
// written against methods that do not exist, and nothing said so.
const PROMPT = path.join(ROOT, 'scripts', 'generation-prompt.txt');
const RETIRED_VERBS = ['open', 'leaf', 'shut'];
if (!ONLY && fs.existsSync(PROMPT)) {
  const prompt = fs.readFileSync(PROMPT, 'utf8');
  const rel = path.relative(ROOT, PROMPT).split(path.sep).join('/');
  for (const verb of RETIRED_VERBS) {
    // the call shape only — `open the mvc:View` is prose, `open( ` is a claim
    const re = new RegExp(`\\b${verb}\\s*\\(`, 'g');
    for (const m of prompt.matchAll(re)) {
      console.log(`ERROR ${rel}:${lineOf(prompt, m.index)} [prompt-builder-verb] ${verb}( ) is not a method of z2ui5_cl_ui5_view_builder`);
      console.log('      the builder is ele( ) / tag( ) / a( ) / end( ) — the prompt is also served to agents as mcp-server generation_rules');
      errors++;
    }
  }
  for (const verb of ['ele', 'tag', 'end']) {
    if (!new RegExp(`\\b${verb}\\s*\\(`).test(prompt)) {
      console.log(`ERROR ${rel}:1 [prompt-builder-verb] the prompt never mentions ${verb}( )`);
      console.log('      it has to teach the four verbs the corpus is written in');
      errors++;
    }
  }
}

if (FIX) console.log(`\npattern-lint --fix: ${fixed} file(s) rewritten`);
console.log(`\npattern-lint: ${errors} error(s), ${warns} warning(s), ` +
  `${seenBaseline.size}/${BASELINE.size} baseline entries matched.`);
process.exit(errors ? 1 : 0);
