#!/usr/bin/env node
/*
 * check-atc — two findings a sample can ship that no gate here could see.
 *
 * Both come from the same place: abaplint models neither, so a sample passes
 * every gate in this repository and the problem surfaces on the system
 * somebody installed it on. That is worse than a missing sample - it is the
 * code they copied because it was published as the way to do the thing.
 *
 * 1. NOWHERE - a `SELECT` with no `WHERE` clause.
 *
 *    The extended program check (SLIN / ATC) runs in those systems and
 *    nowhere here; it wants the pseudo-comment `"#EC CI_NOWHERE` on the
 *    statement. The framework's own z2ui5_cl_ui5_srv_draft=>count_entries_total
 *    is the precedent - it reads the whole draft table on purpose and says so.
 *    No statement here carries it today; the rule is the half of this gate that
 *    has not fired yet, and it is here because the sibling sample
 *    repositories both shipped it.
 *
 * 2. SUBRC_AFTER_ASSIGN - `sy-subrc` read after a plain dynamic `ASSIGN`.
 *
 *    On some releases a SUCCESSFUL assign does not reset `sy-subrc`, so the
 *    test reads FALSE for an assignment that worked and TRUE for one that did
 *    not (abap2UI5 #1937). `IS [NOT] ASSIGNED` is the check that holds on all
 *    of them - and inside a LOOP, `UNASSIGN <fs>.` has to come FIRST, because
 *    a failed assign leaves the previous round's binding in place and
 *    `IS ASSIGNED` would then read TRUE for the failure. Twenty of these
 *    shipped here. One of them built every table row's supplier name from
 *    `COND #( WHEN sy-subrc = 0 … )` inside a LOOP, so a product could be
 *    given the PREVIOUS product's supplier.
 *
 *    `ASSIGN COMPONENT … OF STRUCTURE` is the NEGATIVE and must never be
 *    reported: there `sy-subrc` distinguishes "component not found" and IS
 *    the documented check. Reporting it is how a cleanup turns a
 *    wrong-branch bug into a silently-taken one.
 *
 * 3. TEXT_SYMBOL_ARG - a text symbol (`'text'(001)`) handed to a PARAMETER.
 *
 *    It is a CHARACTER literal, so a formal parameter typed `string` - the
 *    view builder's `v`, for one - answers `'...'(001) is not type-compatible
 *    with formal parameter V`, a SYNTAX_ERROR of the whole class. None here today; the rule travels with its two siblings, because any
 *    port that picks up a text symbol picks up the trap with it.
 *
 *    A PARAMETER binding only: `lv_x = 'y'(001).` is an assignment and a plain
 *    conversion, and a symbol inside a string template sits in a general
 *    expression position. Read it into a variable and pass that.
 *
 * The scan reads ABAP STATEMENTS, not lines - a multi-line `ASSIGN COMPONENT`
 * looks like a plain `ASSIGN` to a line-based scan, which would report the one
 * shape that must not be reported.
 *
 * Run:  npm run check:atc
 */
import './lib/blocking-stdio.mjs';
import { readFileSync } from 'node:fs';
import { join, relative } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { lineAt, statements as splitStatements } from './lib/abap-statements.mjs';
import { walkFiles } from './lib/src-tree.mjs';

const ROOT = fileURLToPath(new URL('..', import.meta.url));

/* The code half of a line: the trailing `"` comment cut off, outside string
 * literals so a `"` in a `'…'`, a `` `…` `` or a `|…|` stays text. The
 * backtick is the literal this corpus writes everywhere, and it was missing
 * here until 2026-09-19: a `"` inside one (`\`"text":\``) cut the line at the
 * quote, the terminator went with it, and the statement merged into the next
 * one - a merged `ASSIGN … sy-subrc` pair reads as ONE statement and is never
 * reported. */
function code(line) {
  let quote = null;
  for (let i = 0; i < line.length; i++) {
    const ch = line[i];
    if (quote) {
      if (ch === quote) quote = null;
      continue;
    }
    if (ch === "'" || ch === '`' || ch === '|') quote = ch;
    else if (ch === '"') return line.slice(0, i);
  }
  return line;
}

/* Statements, with the line they start on, their code (comments out, blanks
 * collapsed) and their raw text (the raw half keeps the pseudo-comments rule 1
 * decides on). Cut at the full stop, not at the end of a line, so two
 * statements that share a line are two; a comment behind the full stop belongs
 * to the statement it follows, not to the next one. A colon chain is
 * one statement. */
function statements(source) {
  const found = splitStatements(source);
  return found.map(({ end, text }, n) => {
    const from = end + 1 - text.length;
    const until = found[n + 1]?.end ?? source.length;
    const tail = /^[ \t]*"[^\n]*/.exec(source.slice(end + 1, until))?.[0] ?? '';
    const lines = text.split(/\r?\n/);
    const isCode = (line, k) => code(line).trim() !== '' && !(/^\*/.test(line) && (k > 0 || from === 0));
    const first = Math.max(lines.findIndex(isCode), 0);
    return {
      start: lineAt(source, from) + first,
      raw: lines.slice(first).join('\n') + tail,
      code: lines.filter(isCode).map(code).join(' ').replace(/\s+/g, ' ').trim(),
    };
  });
}

/* Statements that write sy-subrc and so end an ASSIGN's claim on it.
 * Deliberately short and deliberately over-broad: one missing from the list
 * makes the scan report MORE, which a reader catches, rather than less. */
const SETS_SUBRC =
  /^(read\s+table|select|loop\s+at|find|replace|call\s+function|call\s+method|delete|insert|modify|append|split|open\s+dataset|authority-check|import|export|describe|search|get\s+parameter|set\s+parameter)\b/i;

/* A text symbol wherever it stands - three alphanumeric characters, not
 * three digits: 'Save'(A01) is one too. Whether it is a PARAMETER is decided
 * by textSymbolArg( ) from the innermost parenthesis still open where the
 * symbol stands, because the matching `\w+ = '…'(001)` alone had it both
 * ways: `VALUE #( text = 'x'(001) )` is a component assignment and
 * `xsdbool( a = 'x'(001) )` a comparison, neither a parameter, while the
 * positional `meth( 'x'(001) )` is one and was never matched. */
const TEXT_SYMBOL = /'[^']*'\([A-Za-z0-9]{3}\)/g;

/* The parenthesis of a constructor expression or of a built-in that takes a
 * logical expression opens no parameter list. */
const NOT_A_CALL = new Set([
  'VALUE', 'COND', 'SWITCH', 'CONV', 'NEW', 'REF', 'CAST', 'EXACT',
  'CORRESPONDING', 'FILTER', 'REDUCE', 'XSDBOOL', 'BOOLC', 'BOOLX',
]);

/* The position of a text symbol handed to a parameter of a method call in
 * statement `c`, or -1. A functional call attaches its `(` to the name
 * (`meth(`, `obj->meth(`), so a parenthesis that stands free (`IF ( a = b )`)
 * is an expression, not a call; and the symbol is a parameter when it is the
 * FIRST thing inside the call (positional) or follows `name =` (named). In a
 * string template or behind `&&` it sits in an expression position, which
 * the system accepts, and is not reported. */
function textSymbolArg(c) {
  TEXT_SYMBOL.lastIndex = 0;
  let m;
  while ((m = TEXT_SYMBOL.exec(c)) !== null) {
    const head = c.slice(0, m.index);
    let depth = 0;
    let open = -1;
    for (let i = head.length - 1; i >= 0; i--) {
      if (head[i] === ')') depth++;
      else if (head[i] === '(') {
        if (depth === 0) { open = i; break; }
        depth--;
      }
    }
    if (open < 0) continue;
    const callee = /([A-Za-z0-9_]+|#)\($/.exec(head.slice(0, open + 1));
    if (!callee) continue;
    const name = callee[1];
    if (name === '#' || NOT_A_CALL.has(name.toUpperCase())) continue;
    const beforeName = head.slice(0, open - name.length).trimEnd();
    const keyword = /([A-Za-z]+)$/.exec(beforeName);
    if (keyword && NOT_A_CALL.has(keyword[1].toUpperCase())) continue; // VALUE ty_t(
    const inner = head.slice(open + 1);
    if (inner.trim() === '' || /(^|\s)\w+\s*=\s*$/.test(inner)) return m.index;
  }
  return -1;
}

/** The findings of one source: `{ rule, line, message }`, in order. */
function scan(source) {
  const findings = [];
  let claim = null;
  for (const st of statements(source)) {
    const { code: c, raw, start } = st;

    if (/^SELECT\b/i.test(c) && !/\bWHERE\b/i.test(c) && !/#EC\s+CI_NOWHERE/i.test(raw)) {
      findings.push({
        rule: 'nowhere',
        line: start,
        message: 'SELECT without a WHERE clause - the extended check wants "#EC CI_NOWHERE on the statement',
      });
    }

    if (textSymbolArg(c) !== -1) {
      findings.push({
        rule: 'text_symbol_arg',
        line: start,
        message: "a text symbol is a CHARACTER literal - a parameter typed `string` answers \"not type-compatible with formal parameter\"; read it into a variable and pass that",
      });
    }

    if (/^ASSIGN\b/i.test(c)) {
      claim = /^ASSIGN\s+COMPONENT\b/i.test(c) ? 'component' : 'plain';
      continue;
    }
    if (/\bsy-subrc\b/i.test(c)) {
      if (claim === 'plain') {
        findings.push({
          rule: 'subrc_after_assign',
          line: start,
          message: `${c.slice(0, 70)} - a successful dynamic ASSIGN does not reset sy-subrc on every release (#1937); use IS [NOT] ASSIGNED`,
        });
      }
      claim = null;
      continue;
    }
    if (SETS_SUBRC.test(c) || /\bEXCEPTIONS\b/i.test(c)) claim = null;
    if (/^(METHOD|ENDMETHOD|FORM|ENDFORM)\b/i.test(c)) claim = null;
  }
  return findings;
}

export { code, textSymbolArg, scan };

/* Only when run as a script, so a test can import the decisions above without
 * scanning the tree. */
if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  main();
}

function main() {
const findings = [];

// the shared walker: src/zz_dev is scratch and no part of this repository
for (const file of walkFiles(join(ROOT, 'src'), '.abap')) {
  const rel = relative(ROOT, file).split('\\').join('/');
  for (const { line, ...f } of scan(readFileSync(file, 'utf8'))) findings.push({ ...f, at: `${rel}:${line}` });
}

if (findings.length > 0) {
  console.error('check-atc: these fire on the system a sample is installed on.\n');
  for (const f of findings) console.error(`  [${f.rule}] ${f.at}\n      ${f.message}`);
  console.error(
    '\nnowhere            - a full read on purpose says so, on the first line of the\n' +
    '                     statement; see any annotated SELECT under src/.\n' +
    'text_symbol_arg    - read the symbol into a variable and pass the variable;\n' +
    '                     an assignment and a string template need nothing.\n' +
    'subrc_after_assign - IS [NOT] ASSIGNED, and `UNASSIGN <fs>.` BEFORE the ASSIGN\n' +
    '                     when it sits in a loop or the symbol was assigned earlier.\n' +
    '                     ASSIGN COMPONENT is not this finding and is never reported.',
  );
  process.exit(1);
}

console.log('check-atc: no SELECT without a WHERE, no sy-subrc after a dynamic ASSIGN,\n            no text symbol passed to a parameter - OK');
}
