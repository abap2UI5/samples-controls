// Pre-transpile patch: rewrite the VIEW-WIRED `v = client->follow_up_action( … )`
// calls in the build COPY of the sources to a direct call of the method that
// builds the wire, `NEW z2ui5_cl_ui5_srv_event( )->get_event_client( … )`.
//
// Runs against the copied ABAP tree the e2e backend stands on
// (`<abap2UI5>/node/downport`, scripts/e2e-build.mjs) before `abap_transpile`
// reads it. The committed corpus is never touched: it is correct ABAP and
// needs no fix on a real server. The framework is not patched either - the
// rewrite only calls a public method the framework already has.
//
// Why: `follow_up_action( )` is two calls in one, and it tells them apart by
// whether its own return value is consumed:
//
//     METHOD z2ui5_if_client~follow_up_action.
//       IF result IS SUPPLIED.                      "  v = client->follow_up_action( … )
//         result = mo_srv_event->get_event_client( … ).   "  -> the roundtrip-free wire
//         RETURN.
//       ENDIF.
//       ...                                         "  client->follow_up_action( … ).
//     ENDMETHOD.
//
// On a real ABAP server that is exactly right: for a RETURNING parameter,
// `IS SUPPLIED` is true when the method is called functionally. The
// transpiler does not model that. It compiles the predicate to
//
//     if ((INPUT && INPUT.result)) { … }
//
// and emits the SAME call shape for both forms — `await this.follow_up_action(
// {val: …, t_arg: …})`, with no `result` key in either — so `INPUT.result` is
// undefined and the wired branch is dead code (the framework says the same in
// a comment above that branch: "the NodeJS runtime answers IS SUPPLIED with
// false for a RETURNING parameter"). Verified against the transpiler 2.13.40
// and 2.13.59; both emit it identically.
//
// The effect is that every handler WIRED IN A VIEW comes out as the empty
// string: the control reaches the browser with no handler at all, and the
// press/change/select never fires.
//
// History: until 2026-11-27 this patch rewrote the calls to
// `client->_event_client( )`, the framework's single-purpose twin of the
// wired form. abap2UI5 removed `_event_client` from z2ui5_if_client in
// 52cf99e (#3101), and the e2e build failed to transpile from the pin bump
// on. The replacement calls what the deleted method (and the wired branch
// of follow_up_action) called: z2ui5_cl_ui5_srv_event is a public,
// stateless class - the client holds one built with a bare NEW #( ) - and
// get_event_client( val view t_arg ) has follow_up_action's parameter names
// and defaults, so the argument list is kept verbatim. The wire string is the
// same, byte for byte. The patch fails loudly if the copied framework no
// longer has that method, rather than building a backend with empty wires.
//
// The 129-odd statement calls (`client->follow_up_action( … ).`) are left
// alone; those queue an action and work either way.
//
// When the transpiler passes the returning slot in INPUT: delete this file
// and its call site (scripts/e2e-build.mjs).
import { readFileSync, writeFileSync, existsSync, readdirSync, statSync } from "node:fs";
import { join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

// The consumed form comes in two shapes. On one line: `… v =
// client->follow_up_action( … )`. And as a `&&`-chained continuation, where
// the call starts its own line right after a line ending in `&&` (two client
// actions chained with `; ` — apps 076, 077 and 165). Verified exhaustively
// over the corpus — 430 same-line consumed, 25 chained continuations, 104
// statement calls, and the only other occurrences are prose inside the
// overview app's generated notes, which match neither shape.
const WIRED = /(=[ \t]*)client->follow_up_action\(/g;
const CONTINUED = /^([ \t]*)client->follow_up_action\(/;
// what a consumed call becomes - see the header
export const WIRE_CALL = "NEW z2ui5_cl_ui5_srv_event( )->get_event_client(";
const WIRE_CLASS = "z2ui5_cl_ui5_srv_event.clas.abap";

function* abapFiles(dir) {
  for (const entry of readdirSync(dir)) {
    const p = join(dir, entry);
    if (statSync(p).isDirectory()) yield* abapFiles(p);
    else if (p.endsWith(".abap")) yield p;
  }
}

export function patchFollowUpAction(root) {
  if (!existsSync(root)) {
    throw new Error(`patch_follow_up_action: ${root} not found — is the source copy complete?`);
  }
  // the rewrite target must be public in the copied framework with the wired
  // form's signature - otherwise every wire fails the transpile validate, port
  // by port. A tree without the framework (a ports-only copy) is only warned
  // about: the transpile that follows sees the framework and is the check.
  const wireClass = [...abapFiles(root)].find((f) => f.endsWith(`/${WIRE_CLASS}`));
  if (!wireClass) {
    console.warn(`patch_follow_up_action: no ${WIRE_CLASS} under ${root} — rewriting anyway, the transpile checks the target`);
  } else {
    const publicPart = readFileSync(wireClass, "utf8").split(/PROTECTED SECTION\.|PRIVATE SECTION\./i)[0];
    if (!/METHODS\s+get_event_client\s+IMPORTING\s+val\b[^.]*\bview\b[^.]*\bt_arg\b[^.]*RETURNING/i.test(publicPart)) {
      throw new Error(
        `patch_follow_up_action: ${wireClass} has no public get_event_client( val view t_arg ) — ` +
          "the framework moved the wire builder; point WIRE_CALL at its new home",
      );
    }
  }
  let files = 0;
  let calls = 0;
  let already = 0;
  for (const file of abapFiles(root)) {
    const src = readFileSync(file, "utf8");
    already += src.split(WIRE_CALL).length - 1;
    // comment lines ("! doc, * and " comments) are left as they are: they
    // document the API by its real name
    // a line ending in `&&` continues a concatenation, so a call starting the
    // NEXT line is consumed too — comment lines in between leave the state as
    // it is
    let concatOpen = false;
    const out = src
      .split("\n")
      .map((line) => {
        const trimmed = line.trimStart();
        if (trimmed.startsWith('"') || trimmed.startsWith("*")) return line;
        let patched = line.replace(WIRED, (_m, lhs) => {
          calls++;
          return `${lhs}${WIRE_CALL}`;
        });
        if (concatOpen) {
          patched = patched.replace(CONTINUED, (_m, indent) => {
            calls++;
            return `${indent}${WIRE_CALL}`;
          });
        }
        concatOpen = patched.trimEnd().endsWith("&&");
        return patched;
      })
      .join("\n");
    if (out !== src) {
      writeFileSync(file, out);
      files++;
    }
  }
  if (calls === 0) {
    if (already > 0) {
      // re-run over an already-patched copy (the builds always start from a
      // fresh copy, so this only happens by hand)
      console.log(`patch_follow_up_action: already patched — ${already} wired call(s) in ${root}`);
      return;
    }
    // the corpus stopped wiring follow_up_action in views, or the transpiler
    // learned IS SUPPLIED and this patch should be deleted — both are
    // decisions, not something to pass over in silence
    throw new Error(
      "patch_follow_up_action: no view-wired follow_up_action( ) call found in " +
        `${root} — if that is intended, drop this patch and its call sites`,
    );
  }
  console.log(`patch_follow_up_action: rewired ${calls} view-wired call(s) in ${files} file(s) under ${root}`);
}

// CLI: node patch_follow_up_action.mjs <path-to-copied-abap-tree>
if (process.argv[1] && fileURLToPath(import.meta.url) === resolve(process.argv[1])) {
  if (!process.argv[2]) {
    console.error("usage: node patch_follow_up_action.mjs <path-to-copied-abap-tree> (never the committed src/)");
    process.exit(2);
  }
  patchFollowUpAction(process.argv[2]);
}
