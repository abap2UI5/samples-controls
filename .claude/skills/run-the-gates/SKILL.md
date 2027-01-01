---
name: run-the-gates
description: What every CI gate checks (pattern_lint, check_pins, structural_diff, view_gates - the linter-backed properties/structure/render consolidation, e2e_smoke, data_fidelity, meta_valid), what a failure means, and every legitimate escape hatch (sidecar skips, deviation naming). Use the moment npm run gates, view-gates or a CI check fails, and before declaring any skip or deviation to satisfy a gate.
---

# The gates — semantics, failures, escapes

Run them with `npm run gates` (the offline policy gates, fail-fast, no
node_modules needed) or `npm run gates:full` (adds abaplint + `view-gates
--strict`; needs `npm ci`) — see AGENTS.md §6, which also documents the three
abaplint target builds. `npm run view-gates -- --no-render` runs the static
view gates without the browser; `--only <n>` checks one port.

These deterministic gates run on every PR, **one workflow per gate** — the job
id is the gate name below, the workflow file is its kebab-case spelling
(`structural_diff` runs in `structural-diff.yaml`), so a red badge names the
gate that failed. They shared `checks.yaml` until 2026-08-18. The heavy
`e2e_smoke` lives in `e2e-nightly.yaml` (scheduled + on demand). The three
former view gates (properties, structure, render) are consolidated into
`view_gates`, which runs them from the `@abap2ui5/linter` npm dependency —
`scripts/view-gates.mjs` keeps only the corpus policy (which ports, POST_171
deviations, declared skips, advisories):

| Job | Command | Fails when |
|-----|---------|------------|
| `pattern_lint` | `node scripts/pattern-lint.mjs` | a known-bad pattern reappears (each rule encodes a distilled §10 lesson; known open findings live in the script's BASELINE (currently empty — a stale entry fails) and in STATUS.md). **Corpus-policy rules only** since 2026-08-04: the generic half (popover-display-val, uncurated-formatter, hardcoded-binding-path, obsolete-bind-edit, event-arg-bare-brace, brace-in-style, empty view slot, numeric-bound-as-string, relative-bind-on-root-field, duplicate-for-iterator, private-mproperties → ui5-internal-access, commercial-ui5-host) moved into the linter and is gated via `view_gates` — do not re-add one here. Two layout rules of 2026-10-08 belong to this corpus, not to the linter: `xmlns-prefix` (AGENTS §8's canonical prefix table, both directions, copy in `scripts/lib/ns-prefixes.mjs`) and `chain-value-column` (`view-chain-layout` rule 5 — the linter's chain-layout module lists `v =` alignment as deliberately not judged, and the linter's `--fix` does not fix it; `npm run fmt:chains` does since 2026-10-08, by running `node scripts/pattern-lint.mjs --fix --rule chain-value-column` after the linter: whitespace only - a fix that changes anything else is refused - and a wrapped value's continuation lines move with it). `t-arg-hang` (2026-10-09) is `view-chain-layout` rule 7 the same way: every row and comment line of a wrapped `t_arg = VALUE #(` list starts in the column of its first `(`; `fmt:chains` fixes it in the same `--rule chain-value-column,t-arg-hang` pass |
| `check_pins` | `node scripts/check-pins.mjs` | the abap2UI5 pin policy is violated: `A2UI5_PIN` is missing or not a single well-formed 40-hex commit SHA (the ancestor-of-main check needs the network and stays with `bump-a2ui5.yaml`), OR an abaplint config's abap2UI5 dependency entry carries a `"branch"` key — only the pin governs the framework version. One allowlisted exception: `.github/abaplint/abap_702.jsonc` needs `"branch": "702"` (the 702 build resolves against the framework's downported branch). Duplicate `"branch"` keys in one entry always fail — JSON parsing takes the last, so a stale key next to the intended one is invisible to every consumer (a deleted-branch leftover sat exactly there, the journal 2026-08-10). A deliberate temporary feature-branch re-point must edit `ALLOWED_BRANCHES` in the script in the same change, so the temporary state shows in the diff and cannot survive a merge unseen |
| `check-agents` | `node scripts/check-agents.mjs` | `AGENTS.md` is over its 45 KB budget, carries more dated paragraphs than pinned, names a guide that does not exist, or lost a numbered section | move the reasoning to the guide the task table names (`docs/reference.md`, `docs/conventions.md`, `docs/gotchas.md`, a skill) and keep the rule in a line or two; state a rule without its date (`--list` names the dated paragraphs); never raise `BUDGET` |
| `structural_diff` | `node scripts/structural-diff.mjs --strict` | a port's rendered view deviates from the original `view.xml` — control multiset, attribute names, simple **binding values** or, per instance, an **enum or boolean literal** on a control both sides carry under the same `id` (`enum value` / `boolean value`, since 2026-10-08, declared as `view:<Control>.<attr>`; a `b = abap_true`/`abap_false` constant counts as the literal `true`/`false`, a `b = <variable>` is state and is not compared), or an **original control id the port lost** — without a declared deviation. **Controls are flagged in BOTH directions**: a control the original has that the port dropped (`control missing`) **and a control the port ADDS that the original lacks** (`control extra` — e.g. an inlined controller-built popup `Dialog`, or the controls of a bound row-template the original built imperatively). Only **attributes** are one-directional: it flags a **missing** attr but **extra attrs the port adds are never flagged**. So "the port only adds, never drops" is **not** a free pass — declare every extra control in a deviation too (`view:<Control>`). It compares controls by **namespace URI + local name** (since 2026-09-12 — each side's prefixes are resolved through its own `xmlns` declarations), so the port writes the canonical prefix of AGENTS §8 and only the LIBRARY has to match: a `List` under `xmlns="sap.uxap"` is still not the original's `m:List`. The original root's **`controllerName` is always dropped, undeclared** — it sits in the diff's `IGNORED_ATTRS`, like all `xmlns:*`. A diff is "declared" when a deviation lists it in its **`target`** array (see *Declaring a finding* below): `view:<Control>` for a control count, `view:<Control>.<attr>` for a missing attribute or a differing binding / literal (`view:<Control>` covers those too), `view:#<id>` for a lost id — the names are the ones the report prints, and an UNDECLARED line ends with the exact `"target"` to write. So when you inline a controller-built popup, declare `view:Dialog`, `view:Button`, … ; when you replace an imperative handler with a binding (dropping `press`/`change`), declare `view:<Control>.press`. A target no difference asks for is **STALE** and fails `--strict` — remove it when the difference is gone. (Until 2027-01 this was a whole-word search of the deviation prose and the CHECKED note.) Exception: **helper-built (`dynamic`) ports skip control-count diffs entirely** (loop/helper-built counts can't match statically), which is one reason a helper-dedup'd view needs a `render_smoke` skip. A sidecar `"structural_diff": { "skip": true, "reason": "…" }` opts a deliberate breadth/capability probe out — and since 2026-08-04 that skip is **re-verified per run exactly like `render_smoke.skip`**: the diff is still computed, and a skip whose port shows no difference any more is STALE and fails (app 114 was the first catch). **Lost ids fail `--strict`** (since 2026-10-08; advisory under `--ids` until the list read 0 after app 065's template SimpleForm got its id back): an original control id that occurs nowhere in the port's source as a whole word and that no deviation declares — restore the id, or declare `view:#<id>`. Ids on a control type the port does not build at all (that is the `control missing` diff already), loop-built (`dynamic`) views and skipped ports are left out. `--ids` still prints the section when it is empty |
| `view_gates` | `node scripts/view-gates.mjs --strict` (`npm run view-gates`) | one of the three view gates fails for a port. They all live in [abap2UI5-linter](https://github.com/abap2UI5/linter) now — this repo keeps only the corpus policy on top of it (which ports, POST_171 deviations, declared skips). **(a) properties:** a control or member the port writes does not exist, carries a value UI5 rejects, is deprecated at 1.71, or was introduced after 1.71 without a `POST_171` deviation whose `target` lists it (`api:<control>.<member>`, `api:<control>` for the control itself and everything on it) — attributes, aggregations, **event parameters** read via `${$parameters>/<name>}` in a `t_arg` (resolved per event), and the **control itself** (which the old member-level gate never saw). **(b) structure:** the builder call tree is malformed — an **aggregation nested directly inside another aggregation** (a missing `)->end(`, e.g. `<footer>` landing inside `<columns>`), a `shut` with no open to close, an attribute written twice on one control (`z2ui5_cl_ui5_view_builder` asserts on that). **(c) render:** the reconstructed view fails a real headless `XMLView.create` against the OpenUI5 runtime (invalid XML, unknown control/property, strict property-type violation, broken expression binding). Helper-method-built views (a captured node handle passed into a builder-returning helper and chained out — app 049) are reconstructed by the handle-aware path. A port the reconstructor cannot rebuild must declare `"render_smoke": { "skip": true, "reason": "…" }` in its sidecar — an **undeclared** non-reconstructable port FAILS. The same declared skip also covers a **reconstructable** port whose view genuinely does not render in the static headless harness (an `sap.ui.integration` Card needs an external manifest). Every skip is **verified against the actual render each run**: honoured only while the view still errors, and the moment it renders clean the declaration is **stale** and FAILS — so the skip set can never drift. Accessibility findings, unhandled events and other hint-severity findings are printed as advisories (`·`) and do not gate per finding — but the **advisory ratchet** (`ADVISORY_BUDGET` in `scripts/view-gates.mjs`, full runs only) pins their per-type counts: a change that ADDS advisory debt fails `--strict`, a change that removes some prints the number the budget can ratchet down to. Since the 2026-08-04 linter bump the gating rule set also includes `popover-display-val`, `uncurated-formatter`, `hardcoded-binding-path`, `missing-view-display-on-navigated`, `separate-lifecycle-ifs`, `duplicate-for-iterator`, `binding-to-nonpublic` (the app-043 BINDING_ERROR class), `ui5-internal-access` and `commercial-ui5-host` (all measured 0 on the ports before shipping), plus `enum-value-too-new` in `VERSION_TYPES` — an enum value newer than 1.71 is excusable by a POST_171 deviation targeting it (`api:<control>.<member>=<value>`, or the member), exactly like a member (app 028's frameType declarations were confirmed by the rule's first run). A full run with the render gate on also writes the two README badges into `.github/badges/` (corpus reach, and the gate verdict as `N rules passed`) — from the gate's own verdict, not the raw findings, so a POST_171-excused finding or a declared skip never reddens a badge over a green gate; `--only` and `--no-render` deliberately do not write them, and `view-gates.yaml` commits them onto the PR branch. **`VERSION_TYPES` also carries `aggregation-too-new` and `icon-too-new`** (live since the move to `@abap2ui5/linter` 0.1.0 from npm): `aggregation-too-new` is the linter's split of `member-too-new` for an aggregation **tag** — an error rather than a warning, because UI5 resolves the unknown lowercase tag as a control class and the 404 kills the whole view instead of dropping one attribute. It is a version finding like any other, so a POST_171 deviation targeting the aggregation (`api:<control>.<aggregation>`) still excuses it; 24 ports depend on that. An **icon** finding carries neither control nor member — only the glyph name in `value` — so its target is `api:sap-icon://<name>`. **`binding-type-too-new`** (a binding's model type newer than the floor, e.g. `sap.ui.model.odata.type.DateTimeWithTimezone` @since 1.99 — app 018) is in `VERSION_TYPES` too, and is matched by the **full type name in `value` only** (dotted or as the `sap/ui/…` module path), never by the control or the bound property: a POST_171 has to spell the type. |
| `e2e_smoke` (heavy, on-demand) | `npm run e2e:build` then `npm run e2e` (`scripts/e2e-build.mjs` + `e2e-smoke.mjs`) | a port fails to run as the **real app**: it starts the transpiled abap2UI5 backend (framework + all ports via `?app_start=<class>`, needs an abap2UI5 checkout — `A2UI5_HOME`), boots each port in headless Chromium (UI5 served from the local `@openui5` packages), and fails if it does not boot+render or if a backend request 4xx/5xx or a JS exception fires. Unlike `render_smoke` (static view reconstruction) this exercises the actual backend roundtrip, Component boot and event wiring. Not in the fast gate set (multi-minute transpile + browser); run before a release or when touching the framework wire/runtime. The per-port interaction modules (`meta/interactions/<class>.mjs`, loaded by the driver; coverage catalogue in that directory's README) add real click→assert checks (e.g. 005 press→client-composed toast) — they are the systematic close path for `LIVE_TEST` deviations: after a green run, `node scripts/close-live-tests.mjs --close <nums>` converts them to `NOTE`s (the deviation text stays verbatim so gate declarations keep matching). A red nightly opens/updates a `e2e nightly is red` issue (`e2e-nightly.yaml`) instead of sitting in the Actions tab |
| `data_fidelity` | `node scripts/data-fidelity.mjs` | **(a) assets:** a port seeds an asset value the sample's own archived files/mocks never mention (basename lookup over `ui5/<lib>/<Name>/` + the `ui5/mock/*.json` the sample references by file name or top-level collection key), a full asset path whose folder differs from every mock occurrence, or an asset on a non-OpenUI5 UI5 host. **(b) table values:** every `VALUE #( … )` block that inlines a mock array (matched to its ONE best array by ≥ 3 shared field names, ≥ 2 rows; sample-local JSON beats the shared mock on a name collision — app 010 carries its own modified products.json) is compared string-field-wise: equal row counts → positional row/field equality (a field the mock row omits is skipped — the port seeds the UI5 default there); fewer rows → per-field set membership, so a legitimate `/Coll/0..n` subset passes but an invented value fails; more rows (a flattened tree, a keyed object turned into rows — since 2026-10-08) → each value must occur under that field anywhere in the sample's mock documents. A field whose every value is ONE UI5 enum member or boolean the array does not hold (the `None`/`Default` a port seeds where the mock omits the property) neither steers the match nor is compared, and a two-key array qualifies when the block holds values of both keys. Values compare modulo the sanctioned `https://sdk.openui5.org/` host-absolutization; numbers are not compared (formatting freedom). This is the deterministic form of the data audit — the wrong-neighbour-copy class (apps 162/142/119) that structural-diff (ignores values) and the render gate (mocks the model) can never see. Escapes: a deviation whose `target` lists `asset:<file name>` (an asset the archive does not hold, or whose path differs) or `data:<field>` (a seeded field that is deliberately not the mock's value — the field as the error prints it); a target nothing needs is stale and fails. Mock arrays are matched at any depth and by which one holds the block's values. Or a sidecar `"data_fidelity": { "skip": true, "reason": "…" }`. `--report` prints per port the mock string values missing from the ABAP source as the residual audit worksheet |
| `meta_valid` | `validate-meta.mjs` + regenerate overview, coverage, status, SAMPLES.md, catalogue.json & catalogue-derived.json, `npm run check:clean` (`git status --porcelain` over the generated paths: modified, deleted AND untracked files fail) | an invalid sidecar, or a change forgot to regenerate (or to commit a newly generated file of) the overview app / coverage docs / STATUS state block / the SAMPLES.md catalogue / the machine-readable catalogue.json |
| `meta_valid` (archive lock) | `node scripts/check-upstream-drift.mjs` (no arguments; `npm run drift`) | an archived unit under `ui5/` has no entry in `ui5/archive-lock.json`, an entry has no unit, or a unit's **digest** no longer matches its files — an archived file was edited by hand (the archive is held verbatim: revert it, or take upstream's files with `--refresh <unit>`), or a sample was archived without `scaffold.mjs`, which writes the entry. Offline. The comparison with OpenUI5 itself (`--openui5 <checkout>`, weekly in `generate-result`) only REPORTS: `ui5/drift.json` is advisory and never fails a run. `--refresh safe` is the one mechanical fix (units where only `manifest.json` / `Component.js` moved); naming a unit to `--refresh` says its port was re-read against the new original, which green `structural_diff` / `data_fidelity` do not prove |
| `chain_format` | `npm run check:chains` (`abap2ui5lint --config abap2ui5lint-chains.jsonc`) | a view chain breaks the layout rules - one call per line, four spaces per tree level, the `end( )` column, the blank lines that carry the structure. `npm run fmt:chains` rewrites what it reports. The rule is the linter's `chain-house-layout`; the retired `scripts/chain-format.mjs` copy is gone from every repository, and the full rule set is in the `view-chain-layout` guide |
| `prose_names` | `node scripts/check-prose-names.mjs` (`npm run check:prose`) | a `z2ui5_cl_*` class named in README/AGENTS/CLAUDE/CONTRIBUTING/TRAINING/STATUS does not exist - here, or in the sibling repository whose prefix it carries (resolved through that repo's generated SAMPLES.md, framework names against an abap2UI5 checkout). A name that is meant to be absent goes into `scripts/prose-absent.json` **with its reason**; a blank reason fails the run. When a sibling is unreachable the run says which names it could not check and passes |
| `check-atc` | `npm run check:atc` (`scripts/check-atc.mjs`) | a port ships what the extended program check (SLIN / ATC) reports on an installing system and abaplint does not model: a `SELECT` without `WHERE` and without `"#EC CI_NOWHERE`, `sy-subrc` read after a plain dynamic `ASSIGN` (use `IS ASSIGNED`, `UNASSIGN` first inside a LOOP; `ASSIGN COMPONENT … OF STRUCTURE` is exempt), or a text symbol passed to a parameter |

## Declaring a finding — `target` and `since`

A deviation's `what` is prose for a reader. What a gate reads is the
deviation's **`target`** array: the list of things it is asked to excuse, each
prefixed with the gate that owns it (`scripts/lib/deviation-targets.mjs`).

| Target | Read by | Excuses |
|---|---|---|
| `api:<control>` | `view_gates` (properties) | every version finding on that control — a post-1.71 control |
| `api:<control>.<member>` | | one property / aggregation / event / event parameter newer than 1.71 |
| `api:<control>.<member>=<value>` | | one enum value newer than 1.71 |
| `api:sap-icon://<name>` · `api:<type>` | | an icon newer than 1.71 · a binding's model type newer than 1.71 |
| `view:<Control>` | `structural_diff` | a control count that differs — and every attribute difference on that control |
| `view:<Control>.<attr>` | | a missing attribute, a differing binding value, a differing enum / boolean literal |
| `view:#<id>` | | an original control id the port does not carry |
| `asset:<file name>` | `data_fidelity` | an asset the archive does not hold, or under another path |
| `data:<field>` | | a seeded field that is deliberately not the mock's value |

```jsonc
{ "type": "POST_171", "since": "1.94",
  "target": ["api:sap.m.Input.showClearIcon"],
  "what": "showClearIcon is kept 1:1 - the sample is about it." }
```

- **Matching is exact.** No substring, no word search, no case folding. A
  failing gate prints the `"target"` to write.
- **A target nothing asks for is stale and fails** in the gate that owns its
  prefix — it excuses something that is no longer there. Remove it with the
  change that removed the difference.
- **`api:` only on a `POST_171` / `DROPPED_171`** (`validate-meta`): the type
  is the claim, and a `POST_171` is what files the class under `src/02`.
- **`since`** is the UI5 release the newest thing the deviation names arrived
  with. Required on a `POST_171` (`null` when no release can be named — the
  count is reported), optional on a `DROPPED_171`, refused elsewhere.
- **Rewriting `what` can no longer un-declare anything** — that was the trap
  of the prose match (apps 176/213/214). What the text must do is stay short:
  `validate-meta` pins how many run past 300 characters and how many carry a
  date, and neither count may grow. History goes to `docs/history.md`.


The other workflows - `check-app-rules`, `check-keywords`, `check-summary`,
`check-origin`, `check-mcp-contract`, `tooling-tests`, `check-rename` and
`e2e-pr` - are listed with what each gates in the AGENTS.md §6 table.

Remember the standing mandate (AGENTS.md §6): **when a distilled lesson is
greppable, add it as a pattern-lint rule in the same change.**

**A `render-error` exclusion covers the whole view, not the one cause its
reason names.** View creation stops at the FIRST module it cannot load, so a
second missing control behind the first is invisible while the exclusion
stands. Before declaring such a waiver spent at a linter bump, lift it and run
the config: demo_004's exclusion was written for `z2ui5/cc/Storage.js`, the
0.8.0 bump mirrored Storage, and the lifted run failed on `Timer.js` instead
(2026-09-27). The same holds for a `render_smoke.skip` on a port.

**Before waiting on the linter's mirror for a `z2ui5.cc` control, check that
the control is not obsolete.** The render harness mirrors the bundled
companion controls, and a waiver "until the mirror carries X" is only worth
keeping for a control the app should be using. Timer was not: abap2UI5 marks
it `// OBSOLETE:` (`app/webapp/cc/Timer.js`, replaced by `cs_event-start_timer`),
so the answer was to port demo_004's carousel onto START_TIMER, and the
exclusion went the same day (2026-09-27). The eight obsolete ones and their
replacements are listed in AGENTS §8.

---

## Reference — CI checks, configs, downport and delivery branches

The long form of AGENTS §6, moved here on 2027-01-01 from AGENTS.md as it
stood at `be8dd517`. AGENTS.md keeps the commands, the pin table and the
rules; this is the reasoning, the per-workflow table and the linter configs.

Three abaplint checks run on every pull request; all must report **0 issues**:

| Build           | Command | abaplint syntax |
|-----------------|---------|-----------------|
| `abap-standard` | `abaplint ./abaplint.jsonc`                     | `v750` |
| `abap-cloud`    | `abaplint .github/abaplint/abap_cloud.jsonc`    | `Cloud` |
| `abap-702`      | `npm run downport` → `abaplint .github/abaplint/abap_702.jsonc` | `v702` |

###### Which framework version is authoritative for which claim

Three different abap2UI5 versions govern this corpus at once, and each answers
exactly one question. Reading a claim against the wrong one is how a sidecar
comes to say a port is blocked when it is not (and the reverse):

| Pin | Where | Answers |
|---|---|---|
| `A2UI5_PIN` is a **commit** on main (its value is the root file; AGENTS §6 cites it) | root file; `node-setup`, `e2e-pr.yaml` and `bump-a2ui5.yaml` read it | **What a port DOES.** The transpiled backend, the e2e smoke and every reproducible build run this framework, so it decides whether a frontend action, an event-arg projection or a `control_by_id` method exists at all. A sidecar sentence about a wire working or not working is a statement about THIS pin, and `check_pins` policy 6 holds those sentences to it. The monthly bump moves this cell with the pin (`node scripts/check-pins.mjs --fix`, called from `bump-deps.yaml` and from a manual dispatch of `bump-a2ui5.yaml`) - it rewrites only present-tense claims in the top-level prose, never a sidecar and never a sentence in the past tense. |
| the **`main` branch** | `"branch"` on the abap2UI5 dependency in `abaplint.jsonc` and `abap_cloud.jsonc` | **Whether the corpus COMPILES against the current framework.** Until 2026-08-31 this was a release tag ("does it compile for a reader") — but that coupled every merge using new framework API to a framework RELEASE, and releases are monthly snapshots that never gate a merge (maintainer decision, the hash_* wave). What a port needs beyond the latest release stays in its sidecar prose ("needs abap2UI5 newer than x.y.z"); `check-pins.mjs` policy 2 enforces the explicit `"branch": "main"`. |
| the **`702` branch** | `"branch"` on the abap2UI5 dependency in `.github/abaplint/abap_702.jsonc` | **Whether the corpus DOWNPORTS.** The framework's own `auto_downport` rebuilds that branch from main, so it is the one moving target in the build set — an allowlisted, reasoned exception in `check-pins.mjs` (policy 2) because `"branch"` feeds `git clone --branch`, which takes a branch or a tag and never a commit. The 702 build is therefore not byte-reproducible, and a 702-only failure that nothing here changed is the first thing to suspect on a branch-head move. |

A fourth version is *not* abap2UI5 at all and is worth naming beside them so it
is not mistaken for one: the **UI5 runtime** (`@openui5/*`, the linter's
control metadata, `ui5/universe.json`) answers what a CONTROL is, and
`check_pins` policy 5 holds its three halves together.

**The rule block below the marker in the root `abaplint.jsonc` is a CHECKED
COPY of the shared app rule set, and its source is
[abap2UI5/abap2UI5](https://github.com/abap2UI5/abap2UI5)
`.github/abaplint/app-rules.json`** — the repository where the rest of "how to
write an abap2UI5 app" already lives (the `build-an-app` and
`view-chain-layout` skills, `docs/agents/building-apps.md`, `abap-check`,
`ui5-check`), because a shared thing needs one owner. **Change it THERE first,
then copy it here**; this repository,
[samples](https://github.com/abap2UI5/samples) and
[samples-stack](https://github.com/abap2UI5/samples-stack) are consumers of
that file, not peers of each other. abaplint has no `extends`, so the checked
copy is the mechanism, and the block carries a header saying so.

**The gate is `scripts/check-app-rules.mjs`** (`npm run check:app-rules`, and
the `check-app-rules` workflow on every pull request and push to `main` — it
is not part of `npm run gates`, which is offline). It compares PARSED SETTINGS
against the source, preferring an `abap2UI5` checkout next to this one and
otherwise fetching it, and it is the one gate here that needs the network: an
unreachable source SAYS SO and passes, rather than turning this repository red
because github.com is. It replaced a three-way peer comparison for three
reasons — three peers have no answer to which of them is right; a repository
without its own copy of the checker turned the *other* repositories' CI red
when it drifted; and the peer checker compared rule NAMES only, so flipping a
rule to `false` to get a pull request through, the exact drift it existed to
catch, read to it as no change at all. abap2UI5 checks the same thing from its
side (`shared-file-gate.mjs`).

Only `global`, `dependencies` and `syntax` are per repository — plus exactly
**one** rule: `object_naming`, which carries the `SMPC` token and is the only
rule `check-app-rules` excludes from the comparison. It sits last in the file
behind a marker that says so; everything above that marker must match the
source. All 245 rules abaplint ships are named: 220 on, 25 off, each with
its reason in a comment. **A rule is never left out of the file** — when an
upgrade adds one, add the key to `app-rules.json` and copy the block into all
three consumers: on if all three corpora pass, off with the reason if they do
not.

The cloud/702 configs stay on the correctness core, because the 702 config
also drives `abaplint --fix` in the downport — they are NOT part of the shared
block. A change to the shared block starts in `app-rules.json`; after copying
it here, run all three builds here *and* the other two repositories' gates —
what is checked is still a joint decision of the three corpora, the source
just says where that decision is written down.

Two things this corpus contributes to the shared decisions, both of which look
like over-permissiveness until you know why:

- **`7bit_ascii` excludes 22 ports.** Their DATA is non-ASCII — product
  descriptions, supplier names, i18n strings — because it is the original demo
  kit sample's data, and `scripts/data-fidelity.mjs` compares it against that
  original. Rewriting it to ASCII would fail that gate. The rule is otherwise
  on, and it found 22 em-dashes and ellipses in *comments*, which are now
  ASCII. **A new port whose data is non-ASCII extends that list, and says so.**
- **`line_only_punc` and `double_space`'s `endParen` are off.** Both read
  deliberate alignment as a defect: a chain and a `VALUE #( )` data table close
  with `).` on its own line (70 of those, in 61 files), and a literal data
  table aligns its rows before the closing paren (676). Same layout question
  the five chain rules already answer — `npm run check:chains` is the gate for
  that shape.

> **Write a configured rule's flags out in full.** abaplint replaces the whole
> options object, so a partial one silently turns every flag it omits *off* —
> `"check_subrc": { "selectTable": false }` disables the rule entirely instead
> of narrowing it.

`short_case` forbids a single-branch `CASE`, so a class that dispatches one
event inline writes `IF client->get_event( ) = \`X\`.` — `pattern-lint`'s
`dead-event-wire` rule knows that shape as a dispatcher alongside the `CASE`
form. Realigning a `TYPE` block in the **generated** overview app belongs in
`scripts/generate-overview.mjs`, not in the generated class, or the next
generator run undoes it.

Every sample must be **ABAP Cloud ready** *and* **downportable to 7.02** — there
is no `src/00` "restricted" area here (unlike abap2UI5/samples); everything must
survive all three builds. The self-contained `auto-downport.yaml` workflow
rebuilds the `702` branch on every push to `main`.

**The downport runs only when the change reaches the ABAP.** `npm run downport`
is the longest thing this repository does by an order of magnitude — half an
hour of `abaplint --fix` iterated to a fixpoint, against every other gate's
minute — and it used to run on every pull request, so a change to the Pages
site, a README or a sidecar waited it out to relint ABAP that is byte for byte
the ABAP on main. `abap-702` and `auto-downport` now ask
`scripts/abap-scope.mjs` first, which answers from the changed files alone:

- it carries **two** lists — what the 702 verdict is computed from (`src/`, the
  abaplint configs, `package*.json`, `A2UI5_PIN`, the two workflows) and what
  provably cannot move it (`web/`, `meta/`, `ui5/`, `scripts/`, prose);
- **a path in neither list runs the downport.** A new folder, a new config, a
  file nobody classified is unknown, and unknown means run — so this goes stale
  as a slow pull request, never as a gate that quietly stopped gating. Adding a
  path to the inert list is a claim that the 702 lint cannot see it; the
  fixture tests hold the shape of both lists;
- the **job always runs and always reports**, only its expensive steps are
  skipped. Branch protection tracks the job name, and a required check that
  never reports blocks the merge — which is why this is a guard inside the job
  rather than a `paths:` filter on the trigger.

**The `core` branch.** `build-core.yaml` pushes `src/01` plus an overview app
that lists only those ports to the branch `core` on every push to main - the
quick way in for somebody who does not want to activate 690 classes. The tree
is `scripts/build-core.mjs` (`node scripts/generate-overview.mjs --only src/01
--out <dir>` for the one generated file); it is linted with main's
`abaplint.jsonc` before the push. It exists because every class stands alone:
a port in `src/01` that starts to need a class outside it breaks this branch,
and the lint step is what says so. Standard ABAP only - no 702, cloud or
namespace variant.

**Namespace rename.** `npm run rename` (`check-rename` on every pull request)
and the manual `build-rename` workflow are abap2UI5's namespace rename for
this corpus - `.github/scripts/rename.mjs`, the same file in every repository
that has one. Every `z2ui5_` object becomes `<name>_...` (a customer name such
as `ZMYUI5`) or `/<ns>/...` (a registered namespace), at most 10 characters,
and so does every reference to abap2UI5, which is renamed along: the branch
`rename_<name>` runs on an abap2UI5 renamed with the same name by its own
`build-rename`. The check renames with the longest name allowed and fails
when a renamed name does not fit its object type (so a class name has at most
25 characters - the longest today has 24) or when a **literal names a renamed
object**: the rename rewrites references, never a literal, so such a literal
would start the ORIGINAL class in a renamed installation. That is why the
overview app writes every class name without its `z2ui5_` prefix and puts the
installation's in front at run time (`own_prefix( )`, from its own name) - a
change to `scripts/lib/overview-emit.mjs` that writes a class name out in full
turns `check-rename` red.

**Workflow files are `lower-kebab-case.yaml`, and the file name and the `name:`
are the same string.** The repository mixed three styles
(`ABAP_702.yaml`, `auto_downport.yaml`, `check-app-rules.yaml`) until
2026-08-18; a badge URL spells the file name, so a second style is a second
thing to get wrong. The **job id** is the file name too — *except* where the
job is a named gate: `structural_diff`, `data_fidelity` and friends are also
`meta/<class>.json` field names and the vocabulary the whole corpus is written
in, so those job ids keep their established snake_case spelling. A required
check tracks the JOB name, which is what makes moving a gate between workflow
files invisible to branch protection and renaming a workflow *not*.

**One concern, one workflow, one badge.** Every gate runs in a workflow of its
own, so a red badge names the thing that is actually broken. Seven of them
shared `checks.yaml` until 2026-08-18, which meant the `check-abap2UI5` badge
went red when `check_pins` failed — a reader could not tell a stale pin from a
broken view. Splitting cost nothing: the jobs never shared a setup step (each
one checks out and installs node for itself, and only `view_gates` runs
`npm ci`), so they were already seven runners in parallel and still are.

The deterministic gates run on every PR, one workflow each. The heavy
`e2e_smoke` runs twice: `e2e-pr.yaml` boots the ports a pull request TOUCHES
(derived from the diff by `scripts/e2e-changed.mjs`, unit-tested; a change
reaching every port — the pin, the harness, the build — says so and leaves the
corpus to the nightly rather than pretending a subset covered it), and
`e2e-nightly.yaml` runs the whole corpus in four shards (scheduled + on
demand). Until 2026-08-28 nothing in the PR set exercised a port in a browser
at all, so a batch merged on static evidence and its first real execution was
up to 24 hours later:

| Workflow | Job | What it gates |
|----------|-----|---------------|
| `pattern-lint.yaml` | `pattern_lint` | the distilled corpus-policy rules — method order, the three layout rules (`error` since 2026-09-12, their 382 findings cleared the day before), `types-layout` (the two-line `TYPES:` / `BEGIN OF` form), `hungarian-prefix` (§8's "prefix only `t_` and `s_`"), `xmlns-prefix` (§8's canonical prefix table), `chain-value-column` (`view-chain-layout` rule 5, the `v =` column of an attribute block — the linter's `chain-house-layout` checks rules 1-4 only; `npm run fmt:chains` fixes it through `pattern-lint.mjs --fix`), `t-arg-hang` (`view-chain-layout` rule 7, every row and comment line of a wrapped `t_arg` list in the column of its first element; fixed the same way), `statement-too-long` (a per-statement budget just above the largest live-verified statement, since the kernel limit is unmeasured — `scripts/probes/statement-length-probe.mjs` is the worksheet), plus two advisories: `unrolled-chain-repetition` (the same chain line more than 40 times in one method) and `line-headroom` (a line within 15 characters of abaplint's 255) |
| `check-pins.yaml` | `check_pins` | the whole pin policy: `A2UI5_PIN` well-formed, no stray/duplicate `"branch"` on the abap2UI5 dependency in any abaplint config, `ui5/properties.json` and `ui5/descriptions.json` not older than `ui5/universe.json`, the `@openui5`/`@sapui5` runtime pinned exactly and to the version `@abap2ui5/linter` judges against, and **prose that cites the pin naming the pin's actual value** |
| `chain-format.yaml` | `chain_format` | the view-chain layout (`npm run fmt:chains` fixes it) |
| `structural-diff.yaml` | `structural_diff` | port vs. archived original, binding values included |
| `data-fidelity.yaml` | `data_fidelity` | seeded values vs. the archived sample mocks |
| `view-gates.yaml` | `view_gates` | properties + structure + headless render — the three former view gates, now run from [abap2UI5-linter](https://github.com/abap2UI5/linter) with only the corpus policy kept here in `scripts/view-gates.mjs`; also `npm run check:collection` for `src/03`, `npm run check:apps` for the `src/04` demo apps (`abap2ui5lint-apps.jsonc`, render ON) and `npm run check:overview` for the generated overview app (`abap2ui5lint-overview.jsonc`), and it publishes the two README badges |
| `meta-valid.yaml` | `meta_valid` | sidecar schema + referential integrity, the archive the sidecars point at (`check-archive`, §4), and that every generated artefact (overview app, `README.md`, `api.md`, `STATUS.md`, `SAMPLES.md`, `catalogue.json`, `catalogue-derived.json`) is in sync |
| `tooling-tests.yaml` | `tooling_tests` | the gate/generator tooling's own fixture tests |
| `check-prose-names.yaml` | `prose_names` | every `z2ui5_cl_*` class named in prose exists, here or in the repository that owns it |
| `check-mcp-contract.yaml` | `check-mcp-contract` | the file paths and shapes abap2UI5/mcp-server reads out of this checkout (§5, the generation prompt) |
| `e2e-pr.yaml` | `e2e_pr` | the ports and demo apps this pull request touches, booted as the real app (transpiled backend + headless Chromium) |
| `check-app-rules.yaml`, `check-keywords.yaml`, `check-summary.yaml`, `check-origin.yaml` | same | the shared abaplint app rules, the `@keywords`, the `@summary` and the `@origin` lines |
| `check-atc.yaml` | `check-atc` | what the extended program check (SLIN / ATC) would report on an installing system and abaplint does not model (`npm run check:atc`): a `SELECT` without `WHERE` and without `"#EC CI_NOWHERE`, `sy-subrc` read after a plain dynamic `ASSIGN` (`IS ASSIGNED` is the check that holds), and a text symbol passed to a parameter |
| `check-rename.yaml` | `check-rename` | the namespace rename (`npm run rename`, see "Namespace rename" below) |

What each gate checks, what a failure means and every legitimate escape hatch
is in **`.claude/skills/run-the-gates/SKILL.md`** — read it the moment a gate
fails, and before declaring any skip or deviation to satisfy one.

**Four linter configs, one per thing that nothing else judges** (three decided
2026-09-12, when the 0.6 bump turned `chain-format` red on the overview app;
the fourth arrived with the demo apps on 2026-09-13):

- `abap2ui5lint-chains.jsonc` — the layout, over the whole tree, property gate
  OFF. `chain-house-layout` is an `error` there now (it was `warning` only
  while the run failed on a rule that was not it). Its `distribution: sapui5`
  is INERT with the property gate off — `sapui5-only-control` is emitted from
  the snapshot walk that flag switches off — and stays `sapui5` because the
  tree it covers includes `src/03`; the value is a description of the tree,
  not a decision that reaches any rule.
- `abap2ui5lint-collection.jsonc` — `src/03`, property gate on, the 1.71
  rules as hints, `distribution: sapui5` because that is what the folder IS.
- `abap2ui5lint-apps.jsonc` — `src/04`, the demo apps: property gate on, the
  1.71 rules as ERRORS (a demo app is an OpenUI5 rebuild and promises the
  `src/01` floor), `distribution: openui5`, and the only config here with
  `render: true` — it runs in `view-gates.yaml`, which installs Chromium
  anyway, and a multi-page app started on initial state is exactly what a
  property gate cannot judge alone.
- `abap2ui5lint-overview.jsonc` — `src/z2ui5_cl_smpc_app_000` alone, property
  gate on, the 1.71 floor as an error, `distribution: openui5` because the
  overview ships with the ports and has to load where they load. It exists
  because the overview was the one class no gate judged for what it BUILDS:
  no sidecar (so `view_gates` cannot see it), not in `src/03`, and the chains
  config is blind to a version by design — its INFO button carried
  `sap-icon://information` (@1.80) into a 1.71 app and nothing said so; the
  emitter writes `sap-icon://message-information` (1.71) now. Run in
  `view-gates.yaml` and `gates:full`, next to `check:collection`.

Two facts behind those decisions: **the ports are OpenUI5 rebuilds** (§3), so
`scripts/view-gates.mjs` passes `distribution: 'openui5'` to the linter and a
SAPUI5-only control in a port is an error rather than the hint it is when
nobody has said which distribution the target ships — measured at zero
findings on the day it was set. And **the overview's catalogue is DATA**:
`get_catalog( )` quotes every sidecar deviation verbatim, and a linter rule
that reads the SOURCE for a call shape (`popover_display( by_id = )`, a
`{/path}` written as text, a `sap-icon://` name) reads that prose as the
class's own code — 24 findings, 23 of them quotes. The emitter wraps the
method in the linter's `" abap2ui5lint-disable … " abap2ui5lint-enable`
block (`scripts/lib/overview-emit.mjs`), which is why no config needs an
exclusion for it and why the overview's real view code stays judged. #189
held the same method out of the chain FORMATTER for the same reason.

The **`ADVISORY_BUDGET` map in `scripts/view-gates.mjs` stays** although
the linter's own configs carry `baseline` and `badge` now: the budget is a
per-TYPE ratchet that decides which advisory debt this corpus has accepted
and why (each raise is a dated sentence), which a per-finding baseline file
cannot say.

**When a distilled lesson is greppable, encode it as a rule in the same
change** — that is what makes a lesson unrepeatable rather than advisory.
Where it lives depends on what it is about (split enforced 2026-08-04):
a lesson about **abap2UI5 views/apps in general** becomes a rule in
[abap2UI5-linter](https://github.com/abap2UI5/linter) (every consumer sees it;
`view_gates` gates it here once a release carrying it reaches
`package-lock.json`); only a **corpus-policy** lesson
(method order, formatting, sidecar conventions) stays a pattern-lint rule.
Never both — one rule set, two enforcement points is how the editor and CI
drifted apart before. `view_gates` also carries the **advisory ratchet**
(`ADVISORY_BUDGET` in `scripts/view-gates.mjs`): advisory findings never gate
per finding, but their per-type count must not grow — a batch that adds one
fails strict, and a linter bump that introduces a new advisory type surfaces
at the bump PR, where the debt decision belongs.

**Run before every commit:**
```bash
npm run gates        # full offline gate set, fail-fast; needs node_modules, no network
```
It needs `npm ci` twice over, and the repository says so in two places: the
chain opens with `check:chains`, which is the `abap2ui5lint` binary, and it
runs `generate-overview.mjs`, whose `scripts/lib/format-chain.mjs` is an
adapter over `@abap2ui5/linter` — that file's own header says it makes the
overview generator, and the pre-commit hook that runs it, need node_modules,
and `meta-valid.yaml` carries the same note next to its `npm ci`. What `gates`
does not need is the **network**: every step reads this checkout and the
installed packages, nothing else.
It chains: chain-format → check-prose-names → pattern-lint → check-pins →
check-agents →
check-archive → validate-meta → structural-diff → data-fidelity →
check-mcp-contract →
regenerate overview/coverage/status/SAMPLES.md/catalogue.json →
`npm run check:clean` (`scripts/check-clean.mjs` over `src README.md api.md
STATUS.md SAMPLES.md catalogue.json catalogue-derived.json` — regenerated
artefacts must leave the tree clean, exactly as the `meta_valid` CI job checks;
it reads `git status`, not `git diff --exit-code`, so a regenerated file that
is untracked fails it too). **Every step here has a CI job with the same name** — the
chain and the workflows are one list, and a step that runs only locally is a
gate nobody enforces (chain-format was exactly that until 2026-08-18).

**Before every PR:**
```bash
npm run check        # every CI job that runs offline, without a browser
```
It is `gates` plus the three that are CI jobs but were in no local command
until 2026-08-18 — `check:app-rules`, `check:keywords`, `check:summary` — plus
`npm test` (the golden-file fixture tests for the gate and generator tooling
in `scripts/test/`, also a CI job). `check` is the ecosystem-wide name for
"what CI will say about this tree", and it means the same thing in every
repository.

It stops short of two CI layers on purpose, because both need more than a
checkout:
```bash
npm ci               # once - installs abaplint, @abap2ui5/linter + the OpenUI5 runtime
npm run gates:full   # gates + `npx abaplint ./abaplint.jsonc` (0 issues)
                     #       + view-gates --strict (properties/structure/headless render)
```
plus `abap-cloud` / `abap-702`, which lint the downported tree against two more
abaplint configs. Run `gates:full` before a PR that touches views or ABAP; the
702 job is a full downport and is left to CI.
