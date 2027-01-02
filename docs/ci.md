# CI checks, configs, downport and delivery branches

The long form of AGENTS §6, moved out of AGENTS.md on 2027-01-01 as it
stood at `be8dd517` (first into the run-the-gates skill, then here: a skill
loads whole the moment a gate fails, and 30 KB of workflow reference is not
what that moment needs). AGENTS.md keeps the commands, the pin table and the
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
  rather than a `paths:` filter on the trigger;
- `auto-downport` measures the changed files from the commit the `702` branch
  was last built from, not from the previous push, so a run that was replaced,
  failed or timed out is caught up by the next one. `abap-702` measures each
  push to `main` on its own, which is why those runs do not cancel each other.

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
one checked out and installed node for itself, and only `view_gates` ran
`npm ci` then), so they were already seven runners in parallel and still are.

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
| `check-pins.yaml` | `check_pins` | the whole pin policy: `A2UI5_PIN` well-formed, exactly one `"branch"` on the abap2UI5 dependency of every abaplint config and the right one (`main`, or `702` for the 702 build), `ui5/properties.json` and `ui5/descriptions.json` not older than `ui5/universe.json`, the `@openui5`/`@sapui5` runtime pinned exactly and to the version `@abap2ui5/linter` judges against, and **prose that cites the pin naming the pin's actual value** |
| `chain-format.yaml` | `chain_format` | the view-chain layout (`npm run fmt:chains` fixes it) |
| `structural-diff.yaml` | `structural_diff` | port vs. archived original, binding values included |
| `data-fidelity.yaml` | `data_fidelity` | seeded values vs. the archived sample mocks |
| `view-gates.yaml` | `view_gates` | properties + structure + headless render — the three former view gates, now run from [abap2UI5-linter](https://github.com/abap2UI5/linter) with only the corpus policy kept here in `scripts/view-gates.mjs`; also `npm run check:collection` for `src/03`, `npm run check:apps` for the `src/04` demo apps (`abap2ui5lint-apps.jsonc`, render ON) and `npm run check:overview` for the generated overview app (`abap2ui5lint-overview.jsonc`), and it publishes the two README badges |
| `meta-valid.yaml` | `meta_valid` | sidecar schema + referential integrity, the archive the sidecars point at (`check-archive`, §4) held to its lock (`check-upstream-drift`, offline), that every generated artefact (overview app, `README.md`, `api.md`, `STATUS.md`, `SAMPLES.md`, `catalogue.json`, `catalogue-derived.json`) is in sync, and that `catalogue.json` keeps the key set its consumers read (`check-catalogue-contract`) |
| `check-agents.yaml` | `check-agents` | `AGENTS.md` stays readable first: its byte budget, no new dated paragraphs, every guide it names exists, the numbered sections and the Metadata headings are there |
| `tooling-tests.yaml` | `tooling_tests` | the gate/generator tooling's own fixture tests |
| `check-prose-names.yaml` | `prose_names` | every `z2ui5_cl_*` class named in prose exists, here or in the repository that owns it |
| `check-mcp-contract.yaml` | `check-mcp-contract` | the file paths and shapes abap2UI5/mcp-server reads out of this checkout (§5, the generation prompt) |
| `e2e-pr.yaml` | `e2e_pr` | the ports and demo apps this pull request touches, booted as the real app (transpiled backend + headless Chromium) |
| `check-app-rules.yaml`, `check-keywords.yaml`, `check-summary.yaml`, `check-origin.yaml` | same | the shared abaplint app rules, the `@keywords`, the `@summary` and the `@origin` lines |
| `check-atc.yaml` | `check-atc` | what the extended program check (SLIN / ATC) would report on an installing system and abaplint does not model (`npm run check:atc`): a `SELECT` without `WHERE` and without `"#EC CI_NOWHERE`, `sy-subrc` read after a plain dynamic `ASSIGN` (`IS ASSIGNED` is the check that holds), and a text symbol passed to a parameter |
| `check-rename.yaml` | `check-rename` | the namespace rename (`npm run rename`, see "Namespace rename" above) |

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
It chains, in this order: check:chains → check:atc → check-prose-names →
pattern-lint → check-pins → check-agents → check-archive →
check-upstream-drift → validate-meta → structural-diff → data-fidelity →
check-mcp-contract → generate-overview → generate-coverage →
generate-status → generate-samples-md → generate-catalogue →
check-catalogue-contract → generate-derived →
`npm run check:clean` (`scripts/check-clean.mjs` over `src README.md api.md
STATUS.md SAMPLES.md catalogue.json catalogue-derived.json` — regenerated
artefacts must leave the tree clean, exactly as the `meta_valid` CI job checks;
it reads `git status`, not `git diff --exit-code`, so a regenerated file that
is untracked fails it too). **Every step here runs in a CI job** — most in
a workflow named after them, the sidecar, archive, generator and contract steps
inside `meta-valid`. The chain and the workflows are one list, and a step that
runs only locally is a gate nobody enforces (chain-format was exactly that
until 2026-08-18).

**Before every PR:**
```bash
npm run check        # every CI job that runs offline, without a browser
```
It is `gates` plus the four that are CI jobs but no step of it —
`check:app-rules`, `check:keywords`, `check:summary`, `check:origin` — plus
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
