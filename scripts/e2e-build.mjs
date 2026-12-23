#!/usr/bin/env node
/*
 * e2e-build — assemble the transpiled abap2UI5 backend that serves the PORTS.
 *
 * The view-gates render gate reconstructs a view statically; this build runs the REAL app:
 * the abap2UI5 framework (which includes z2ui5_cl_ui5_view_builder in
 * src/02/) + the ai-demokit ports
 * are transpiled to JS by @abaplint/transpiler and served by the framework's
 * express shim (node/srv/express.mjs -> ZCL_SICF -> z2ui5_cl_ui5_http_handler),
 * i.e. the same open-abap runtime the framework's own e2e uses. An app is then
 * started in a browser via ?app_start=<class> (see e2e-smoke.mjs).
 *
 * The abap2UI5 checkout supplies the transpiler + express + runtime libs;
 * resolved by lib-a2ui5.mjs (A2UI5_HOME override, then the in-repo .abap2UI5
 * clone that `npm run node:setup` writes, then ../abap2UI5, then
 * /home/user/abap2UI5). The
 * framework must have its node_modules installed. The framework SOURCE is never
 * mutated — a COPY is downported in node/downport (its normal build dir), the
 * transpiler writes node/output, and express serves that.
 *
 * The transpiler cannot take the framework's modern ABAP directly (e.g.
 * COND ... LET ...), so the copy is downported to v702 first, exactly like the
 * framework's own `npm run auto_downport` — but on the copy, so the working
 * tree stays clean.
 */
import { execFileSync, execSync } from 'child_process';
import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';
import { resolveA2UI5, checkoutWarnings, IN_REPO_A2UI5 } from './lib-a2ui5.mjs';
import { isSkippedDir } from './lib/src-tree.mjs';
import { parseJsonc } from './lib/jsonc.mjs';
import { buildFilter, numberedPorts, readOnly, readShard } from './lib/e2e-select.mjs';
import { readFrameworkPins, checkoutAtPin } from './lib/framework-pins.mjs';
import { patchFollowUpAction } from '../web/ci/patch_follow_up_action.mjs';
import { patchOpenAbapXml } from '../web/ci/patch_open_abap_xml.mjs';

const AIDEMOKIT = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');

const A2 = resolveA2UI5();
if (!A2) {
  throw new Error('abap2UI5 checkout not found — run `npm run node:setup` (clones it into .abap2UI5) or set A2UI5_HOME to a checkout with node_modules installed');
}
const sh = (cmd, opts = {}) => execSync(cmd, { cwd: A2, stdio: 'inherit', ...opts });
// abaplint --fix exits non-zero while issues remain (expected during iterative
// downport); run it for its side effect and ignore the status
const fix = (cmd) => { try { execSync(cmd, { cwd: A2, stdio: ['ignore', 'ignore', 'ignore'] }); } catch { /* remaining issues are fixed across passes */ } };

// classes that don't transpile (excluded from the served backend, logged so the
// skip is never silent). Add a port here only with a reason if the transpiler
// chokes on it. The overview app IS served — it is the local front door,
// listing every port with a ?app_start= launch link (open
// ?app_start=z2ui5_cl_smpc_app_000). It is not a numbered port, so
// e2e-smoke never picks it up.
const EXCLUDE = new Set([]);

/* `--shard <i>/<n>` and `--only <class>[,...]`, as e2e-smoke takes them: build
 * only what a smoke with the same flags boots. The downport below is nearly
 * all of the build and grows with the classes in it. Without a flag the whole
 * corpus is built. */
const SHARD = readShard(process.argv);
const ONLY = readOnly(process.argv);
for (const value of [SHARD, ONLY]) {
  if (value instanceof Error) {
    console.error(`e2e-build: ${value.message}`);
    process.exit(2);
  }
}

function main() {
  console.log(`e2e-build: abap2UI5 at ${A2}`);
  /* A shared framework checkout is a working tree somebody else may be using:
   * another agent's edits, a framework `npm run verify` writing the same
   * node/downport and node/output this build wipes, or a second e2e-build.
   * Say so up front - the build itself would succeed and serve whatever it
   * found. The in-repo clone (`npm run node:setup`, checked out at
   * A2UI5_PIN) is this repository's own and is the way around all three. */
  const warnings = checkoutWarnings(A2);
  for (const w of warnings) console.log(`e2e-build: WARNING ${w}`);
  if (warnings.length && path.resolve(A2) !== path.resolve(IN_REPO_A2UI5)) {
    console.log('e2e-build: WARNING build in a clone of your own instead: `npm run node:setup` clones abap2UI5 into .abap2UI5 at A2UI5_PIN '
      + 'and builds there; with one in place, `A2UI5_HOME=.abap2UI5 npm run e2e:build` (E2E.md, "Never run e2e:build alongside anything else")');
  }
  const downport = path.join(A2, 'node/downport');
  const output = path.join(A2, 'node/output');
  fs.rmSync(downport, { recursive: true, force: true });
  fs.rmSync(output, { recursive: true, force: true });
  fs.mkdirSync(downport, { recursive: true });

  // 1. framework src (modern copy) + the express shim handler + transpile setup
  //    src/99 is historical only (see the framework's AGENTS.md) - so it is
  //    dropped from the copy, EXCEPT what the served backend still references:
  //    the exit-interface rename (abap2UI5#2647) kept the superseded
  //    z2ui5_if_exit alive as a compatibility member of z2ui5_cl_ui5_user_exit
  //    (and its test double), so dropping it fails the transpile validate for
  //    every port ("Implemented interface Z2UI5_IF_EXIT not found")
  //    Since 2026-11-17 (abap2UI5 1.151.0) there is no src/99 at all: the
  //    frozen package moved to abap2UI5-ext and z2ui5_if_exit was deleted
  //    with the compatibility member that needed it. A pin from before that
  //    still has the folder, so it is handled only where it exists - reading
  //    it unconditionally killed every e2e build against the 1.151.0 pin.
  fs.cpSync(path.join(A2, 'src'), downport, { recursive: true });
  const legacy = path.join(A2, 'src/99');
  if (fs.existsSync(legacy)) {
    for (const keep of fs.readdirSync(legacy)) {
      if (/^z2ui5_if_exit\.intf\./.test(keep)) fs.copyFileSync(path.join(legacy, keep), path.join(downport, keep));
    }
  }
  fs.rmSync(path.join(downport, '99'), { recursive: true, force: true });
  for (const f of fs.readdirSync(path.join(A2, 'node/srv'))) {
    if (f.endsWith('.abap')) fs.copyFileSync(path.join(A2, 'node/srv', f), path.join(downport, f));
  }

  // 2. ai-demokit ports (both .abap and .clas.xml) — z2ui5_cl_ui5_view_builder
  //    ships with the framework src (abap2UI5 src/02/), copied in step 1
  const wanted = buildFilter({ shard: SHARD, only: ONLY, ports: numberedPorts(path.join(AIDEMOKIT, 'meta')) });
  let ports = 0;
  for (const f of walk(path.join(AIDEMOKIT, 'src'))) {
    if (!/\.(abap|xml)$/.test(f)) continue;
    const base = path.basename(f);
    const cls = base.replace(/\.(clas|intf)\..*$/, '');
    if (EXCLUDE.has(cls)) continue;
    if (/^z2ui5_cl_smpc_/.test(cls) && !wanted(cls)) continue;
    /* E2E_ONLY=<regex>: build a backend with only the classes whose file name
     * matches, for DEBUGGING one app in a browser. The full build downports
     * 623 ports + the framework and takes half an hour; five demo apps take
     * four minutes, which is the difference between verifying a fix by
     * clicking it and guessing at it. Never set in CI - the corpus gate wants
     * the whole corpus. */
    if (process.env.E2E_ONLY && !new RegExp(process.env.E2E_ONLY).test(base)) continue;
    fs.copyFileSync(f, path.join(downport, base));
    if (/^z2ui5_cl_smpc_app_\d+\.clas\.abap$/.test(base)) ports++;
  }
  const part = [SHARD && `shard ${SHARD.index}/${SHARD.total}`, ONLY && `only ${ONLY.join(', ')}`].filter(Boolean).join(', ');
  console.log(`e2e-build: copied ${ports} ports${part ? ` (${part})` : ''} + framework into node/downport`);
  if (EXCLUDE.size) console.log(`e2e-build: excluded (not served): ${[...EXCLUDE].join(', ')}`);

  // 2b. rewire the view-wired follow_up_action( ) calls ON THE COPY. The
  //     transpiler does not model `IS SUPPLIED` for a RETURNING parameter, so
  //     the branch that returns the roundtrip-free wire is dead and every
  //     handler written into a view attribute comes out empty. The consumed
  //     calls become `NEW z2ui5_cl_ui5_srv_event( )->get_event_client( … )`,
  //     the public method that branch calls - the framework copy itself is not
  //     patched. web/ci/patch_follow_up_action.mjs is the single source and carries the
  //     full analysis; it sits under web/ because it was written for the Pages
  //     demo, which was removed 2026-08-19 — this is now its only consumer.
  patchFollowUpAction(downport);

  // 3. downport the copy to v702 (in place, on the copy) — abaplint --fix, a few
  //    passes to settle, then the framework's two sed fixups
  // the config's `files` glob is relative to the config file's directory, so
  // the config sits at the abap2UI5 root and points at /node/downport. Use the
  // framework's FULL 702 rule set (check_syntax:true + definitions_top etc.) —
  // downport can only split inline DATA(x) into a top DATA + assignment when it
  // can resolve the type, so a minimal config produces broken JS (undefined
  // vars). Base it on .github/abaplint/abap_702.jsonc, override only `files`.
  // It is a .jsonc and carries comments since abap2UI5#2950 - lib/jsonc.mjs.
  const base = parseJsonc(fs.readFileSync(path.join(A2, '.github/abaplint/abap_702.jsonc'), 'utf8'));
  base.global = { files: '/node/downport/**/*.*' };
  const cfg = path.join(A2, 'e2e-downport.jsonc');
  fs.writeFileSync(cfg, JSON.stringify(base, null, 2));
  // No downport shim any more: abaplint outlines a component-level table
  // expression with `READ TABLE ... ASSIGNING` from 2.120.51 on
  // (abaplint/abaplint#4276), so the row reference that
  // `client->_bind( tab / tab_index )` matches the bound cell by survives the
  // downport of this corpus. It did not before, and every cell-binding port
  // booted into BINDING_ERROR_TAB_CELL_LEVEL here while being correct on a
  // system - which is what abap2UI5's node/setup/patch-abaplint-downport.mjs
  // patched into the installed bundle until that release. This build uses the
  // framework checkout's abaplint install, so it picks the fix up from there.

  // The framework's RUNTIME shim is still needed: this is the
  // install the transpiled backend runs on, and the framework applies this
  // script before every one of its own transpiled runs (auto_transpile, unit,
  // express). Without it a dynamic `ASSIGN obj->( name )` cannot reach a
  // PRIVATE attribute - a private ABAP attribute is a JavaScript `#field` in
  // the transpiled class, which no name lookup sees - and the asXML heap
  // writer of CALL TRANSFORMATION id reaches EVERY attribute of a
  // serializable object that way. sy-subrc is 4, the writer's ASSERT dies,
  // and every roundtrip of an app holding such an object answers HTTP 500
  // with `ASSERTION_FAILED @ lcl_heap.add_object`, naming neither the class
  // nor the attribute. A real system serializes private attributes fine, so
  // nothing else catches it: not ABAP, not abaplint, not the transpiler.
  //
  // Six ports paid for the gap - 049, 121, 241, 291, 299, 308, every one of
  // them binding with `omit_initial_paths`, which makes the client hand in
  // lcl_initial_paths_filter and its private mt_names. The nightly reported
  // them for over a week as an assert that names nothing, and the weekly pin
  // bump then read as "the framework broke six ports" (#181) when the
  // framework had shipped the shim for it in #2707 and this build was simply
  // not running it.
  //
  // The script is ABSENT at two opposite kinds of pin, and saying the same
  // thing at both is how #181 happens again: a pin older than #2707 never had
  // it and really is unpatched, while a pin from #2728 on does not need it -
  // the framework moved @abaplint/runtime 2.13.64 -> 2.13.83 and DELETED the
  // shim, because both of its blocks are upstream there (block 1 as
  // abaplint/transpiler#1822, block 2 as larshp's own 4b2a506 in 2.13.77, the
  // same FRIENDS_ACCESS_INSTANCE fallback down to the caveat in its comment).
  // So the framework's own runtime pin is the discriminator, not the file.
  const runtimeShim = path.join(A2, 'node/setup/patch-abaplint-runtime-assign.mjs');
  if (fs.existsSync(runtimeShim)) {
    // argument array, not a shell string: A2UI5_HOME may contain a space
    execFileSync(process.execPath, [runtimeShim], { stdio: 'inherit' });
  } else {
    const RT_FIXED = [2, 13, 83];   // the release carrying BOTH blocks upstream
    const raw = JSON.parse(fs.readFileSync(path.join(A2, 'package.json'), 'utf8'));
    const spec = { ...raw.dependencies, ...raw.devDependencies }['@abaplint/runtime'] || '';
    const got = (spec.match(/(\d+)\.(\d+)\.(\d+)/) || []).slice(1).map(Number);
    // >= RT_FIXED, first differing field decides; an unreadable spec counts as older
    const upstream = got.length === 3
      && (got[0] !== RT_FIXED[0] ? got[0] > RT_FIXED[0]
        : got[1] !== RT_FIXED[1] ? got[1] > RT_FIXED[1]
        : got[2] >= RT_FIXED[2]);
    if (upstream) {
      console.log(`e2e-build: no runtime ASSIGN shim at this pin, and none needed - @abaplint/runtime ${spec} carries both fixes upstream (framework #2728 deleted the script)`);
    } else {
      console.log(`e2e-build: no patch-abaplint-runtime-assign.mjs at this pin and @abaplint/runtime ${spec || '(unread)'} is older than ${RT_FIXED.join('.')} - a serializable class with a PRIVATE attribute will 500 on its first roundtrip`);
    }
  }
  console.log('e2e-build: downporting the copy to v702 …');
  for (let i = 0; i < 3; i++) fix(`npx abaplint e2e-downport.jsonc --fix`);
  // the framework's two fixups, done in Node so they are portable (BSD/macOS sed
  // differs from GNU sed on -i and \+): the transpiler can't emit
  // `RAISE EXCEPTION TYPE cx_sy_itab_line_not_found`, so map it to `ASSERT 1 = 0`;
  // then strip trailing whitespace the downport may leave behind.
  for (const f of walk(downport)) {
    if (!f.endsWith('.abap')) continue;
    const fixed = fs.readFileSync(f, 'utf8')
      .replace(/ RAISE EXCEPTION TYPE cx_sy_itab_line_not_found/g, ' ASSERT 1 = 0')
      .replace(/[ \t]+$/gm, '');
    fs.writeFileSync(f, fixed);
  }
  fs.rmSync(cfg, { force: true });

  // 4. transpile the downported copy with the framework's own config — but
  //    against a LOCAL, patched open-abap-core: upstream's
  //    `CALL TRANSFORMATION id ... RESULT XML` writes character data
  //    unescaped, so any app whose model carries a `<` (the overview's
  //    generation notes) produces a draft that CL_IXML cannot parse back and
  //    the next roundtrip dies in an uncatchable ASSERT
  //    ("Network error: ASSERTION_FAILED"). web/ci/patch_open_abap_xml.mjs is
  //    the single source; it must keep that path because abap2UI5/mcp-server
  //    executes it by name (scripts/check-mcp-contract.mjs enforces it).
  //
  //    Both libraries are checked out at the commit the FRAMEWORK pins
  //    (node/setup/fetch-deps.mjs, scripts/lib/framework-pins.mjs), never at
  //    the floating HEAD the URL in abap_transpile.json would clone. This
  //    build cloned open-abap-core's HEAD until 2026-12-18, and
  //    open-abap-core#1396 (2026-12-14) made `CALL TRANSFORMATION id` raise
  //    for an object of a class without if_serializable_object instead of
  //    writing it empty - so every app holding `client` 500'd at its first
  //    roundtrip with APP_SERIALIZATION_ERROR / CX_XSLT_SERIALIZATION_ERROR,
  //    while the framework, pinned at an earlier commit, stayed green. A pin
  //    from before fetch-deps.mjs has no SHAs and keeps the old HEAD clone.
  const pins = readFrameworkPins(A2);
  const lib = path.join(A2, 'node/open-abap-core');
  const libPin = pins?.get('open-abap-core');
  if (libPin) {
    console.log(`e2e-build: open-abap-core at the framework's pin ${libPin.sha.slice(0, 7)}`);
    checkoutAtPin(lib, libPin.url, libPin.sha);
  } else {
    console.log('e2e-build: WARNING no open-abap-core pin in this framework checkout (node/setup/fetch-deps.mjs) - transpiling against its floating HEAD');
    if (!fs.existsSync(path.join(lib, 'src'))) {
      fs.rmSync(lib, { recursive: true, force: true });
      execFileSync('git', ['clone', '--quiet', '--depth=1', 'https://github.com/open-abap/open-abap-core', lib], { cwd: A2, stdio: 'inherit' });
    }
  }
  patchOpenAbapXml(lib);

  // the express shim goes where the framework's own config already looks for
  // it (node/deps/, git-ignored there) - at the same pinned commit
  const shimPin = pins?.get('express-icf-shim');
  if (shimPin) {
    console.log(`e2e-build: express-icf-shim at the framework's pin ${shimPin.sha.slice(0, 7)}`);
    checkoutAtPin(path.join(A2, 'node/deps/express-icf-shim'), shimPin.url, shimPin.sha);
  }

  const tcfg = JSON.parse(fs.readFileSync(path.join(A2, 'node/setup/abap_transpile.json'), 'utf8'));
  tcfg.libs = tcfg.libs.map((l) => {
    if (l.url?.includes('open-abap-core')) return { folder: '/node/open-abap-core' };
    if (shimPin && l.url?.includes('express-icf-shim')) return { folder: '/node/deps/express-icf-shim' };
    return l;
  });
  const tcfgPath = path.join(A2, 'e2e-transpile.json');
  fs.writeFileSync(tcfgPath, JSON.stringify(tcfg, null, 2));

  console.log('e2e-build: transpiling → node/output …');
  sh(`npx abap_transpile ./e2e-transpile.json`);
  fs.rmSync(tcfgPath, { force: true });

  // transpiler-cli >= 2.14 writes project classes to output/project/, older pins to output/.
  const isPort = (f) => /^z2ui5_cl_smpc_app_\d+\.clas\.mjs$/.test(f);
  const project = path.join(output, 'project');
  const built = fs.readdirSync(output).filter(isPort).length
    + (fs.existsSync(project) ? fs.readdirSync(project).filter(isPort).length : 0);
  console.log(`e2e-build: done — ${built} ports transpiled into node/output`);
}

function* walk(dir) {
  for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
    const p = path.join(dir, e.name);
    if (isSkippedDir(e.name)) continue;
    if (e.isDirectory()) yield* walk(p);
    else yield p;
  }
}

main();
