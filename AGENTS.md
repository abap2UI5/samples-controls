# AGENTS.md — samples-controls

Single source of truth for agents working on **abap2UI5 samples-controls** (formerly ai-demokit).

> These instructions OVERRIDE any default behavior and must be followed exactly.
> This entire project is in **English** — code, comments, commit messages, PRs.

> **Core principle — abap2UI5 is a THIN FRONTEND.** As much logic as possible
> lives in the **ABAP backend**; the frontend only renders and forwards events.
> **Never put business logic in the frontend** — no computation, unit
> conversion, thresholds, classification or validation in a frontend formatter,
> expression binding or custom JS. Compute the result in ABAP and bind the
> finished value. When a UI5 sample does such logic in its `Formatter.js`, the
> faithful abap2UI5 port moves it to `model_init` and declares the difference —
> a *more* correct architecture, not a deviation from intent (apps
> 009/010/022/092).
>
> **The curated formatter module is not the escape hatch.** It exports exactly
> four functions — `DateCreateObject`, `DateAbapDateToDateObject`,
> `DateAbapDateTimeToDateObject`, `expandInlineIcons` — because those are the
> only two things the backend physically cannot produce: a JS `Date` for an
> object-typed property, and an icon-font glyph of the loaded theme. Everything
> else, *including* rounding a number, joining fields into a string and mapping
> a business status to a `ValueState`/icon, is computed in ABAP and bound
> (`state="{WEIGHT_STATE}"`). Those five were shipped once and removed again;
> the linter rule `uncurated-formatter` (moved from pattern-lint 2026-08-04,
> gated here via `view_gates`) fails any binding naming a function outside
> the four, because UI5 resolves an unknown name to nothing and the cell just
> renders blank.

---
## Task guides — read on demand

The step-by-step procedure for each recurring task lives in a guide under
`.claude/skills/` — Claude Code auto-loads them as skills; every other agent
reads the files directly. **Read the matching guide BEFORE starting the task**
— this file keeps only what every session must know up front:

| Task | Guide |
|---|---|
| Write, change or review a port (recipe, binding, events, deviations) | `.claude/skills/port-a-sample/SKILL.md` |
| A construct the recipe doesn't cover 1:1 (named model, typed binding, popup, fragment, …) | `.claude/skills/idiom-lookup/SKILL.md` |
| A gate failed / declare a skip or deviation for a gate | `.claude/skills/run-the-gates/SKILL.md` |
| Plan the next batch / scaffold a new port | `.claude/skills/scaffold-a-port/SKILL.md` |
| Touch a generator, a generated artefact, or the meta/ shape they read | `.claude/skills/regenerate-artefacts/SKILL.md` |
| Run or debug the e2e smoke (Playwright) | `.claude/skills/e2e-debugging/SKILL.md` |
| Settle a claim by MEASURING it, or sweep the corpus for a defect no gate sees | `scripts/probes/README.md` |
| Why a rule in this file is what it is: scope, folders, `src/03`/`src/04`, the `ui5/` archive, the generated artefacts, class vs. sidecar | `docs/reference.md` (same section numbers) |
| Write or reformat ABAP | `docs/conventions.md` |
| Something behaved in a way nobody expected | `docs/gotchas.md` |

**This file has a budget** — 45 KB, held by `scripts/check-agents.mjs`
(`check-agents` in CI). It carries the rules; reasoning, history and examples
live in the guides above. Add a rule here in one or two lines and put the
rest where the table points.

**Large files — grep them, never read them whole:** `api.md` (~376 KB
generated table), `docs/history.md` (~505 KB journal), `CAPABILITIES.md`
(~64 KB — grep for the feature row),
`src/z2ui5_cl_smpc_app_000.clas.abap` (generated). (The e2e
interactions live as one module per port under `meta/interactions/` —
read only the port you work on.)

---

## 1. Mission — an automated repository

This repo exists to **clone every official UI5 demo kit sample and independently
rebuild it as an abap2UI5 sample**. Doing that systematically reveals the gaps
between what UI5 ships and what abap2UI5 can already express — and those gaps
become the backlog to close. Everything here is machine-generated until its
sidecar records evidence that somebody read or ran it (§5).

**Scope rule 1 — the control is not deprecated** in the current release
(`scopeOf` in `generate-coverage.mjs`, from `ui5/universe.json` and
`ui5/properties.json`). A control **newer than UI5 1.71** is in scope: its port
keeps the control 1:1 and declares a **`POST_171` deviation targeting the
control** (`"target": ["api:<control>"]`), which files it under `src/02` (§3);
`generate-coverage.mjs` fails the port without it and `scaffold` writes it.
Out-of-scope samples stay listed in `api.md` (`✗`) and are **never ported**;
`node scripts/generate-coverage.mjs --backlog` prints what is left.

**Scope rule 2 — the sample is an app view.** UI5 test infrastructure
(`sap.ui.test.*`), Component routing, the view-type / XML-templating /
XMLComposite authoring demos and `ControllerExtension` are not UIs to rebuild.
The families are in `ui5/scope-nonapp.json`, each with its reason; adding one
is a maintainer decision. `scopeOf` and `scripts/scope-of.mjs` must give the
same verdict.

**Verify scope from source before porting**: run
`node scripts/scope-of.mjs <entity>` (or `--sample <Name>`). The coverage gate
is hard — a ported out-of-scope sample needs a maintainer-decided entry in
`ui5/scope-exceptions.json`, which pins the facts it was decided on and fails
when they change. A neighbour port existing is **not** proof of scope.

A sample of the **hold-out set** (`ui5/holdout.json`, TRAINING.md) is ordinary
backlog: `scaffold` writes `"holdout": true` into its sidecar, which keeps the
port out of the prompt references and the training pairs. The generator is
measured by `node scripts/holdout-probe.mjs` (`prepare`, then `score` →
`docs/probes/<date>.json`); probe ports are never merged.

**Batch planning is breadth-first, then idiom-first depth** — one sample per
uncovered control first; depth only for a new idiom, never a near-duplicate
(`scaffold-a-port` guide).

The pipeline: **read** the OpenUI5 sample
(`src/<library>/test/<library path>/demokit/sample/<Name>/`), **generate** the
port (a class implementing `z2ui5_if_app`), **store** the untouched original
under `ui5/`, **report** (coverage, catalogue, overview app).

**This repository is the home of the pure control samples.** Nothing graduates
out of it; [abap2UI5/samples](https://github.com/abap2UI5/samples) keeps only
a 1.71-safe variant of a sample whose port here declares `POST_171`, and
free-style control demos with no single demo kit original.

---

## 2. Layout — two trees in one branch

| Path    | Content |
|---------|---------|
| `src/`  | The generated abap2UI5 ports (`*.clas.abap`) — the abapGit project (§3). The only abapGit / abaplint scope. |
| `ui5/`  | The original UI5 demo kit templates, one folder per ported sample (§4). Reference and generator input. |
| `meta/` | One sidecar per port (§5) and the e2e interaction modules (`meta/interactions/<class>.mjs`). |
| `scripts/` | The generators and gates. `web/ci/` holds two patch scripts `scripts/e2e-build.mjs` and abap2UI5/mcp-server execute. |
| `docs/` | The journal (`history.md`), the long forms of this file, the upstream-request record, probe results (`probes/`). |

There is no `todo/` staging tree. Samples imported from elsewhere are staged
outside `src/` and leave staging by being **rebuilt** as a port from the demo
kit original — never by being moved.

---

## 3. Repository layout — the ABAP ports

abapGit project, `FOLDER_LOGIC=PREFIX`, `STARTING_FOLDER=/src/`. A port's path is

```
src/<category>/<library>/<class>.clas.abap
```

**Level 1 — the category: what a system needs to run the port** (UI5 flavour x
release). This is the level an installer cares about: everything in `src/01`
runs on the oldest supported stack, and each further folder raises exactly one
requirement.

| Folder   | CTEXT (`package.devc.xml`) | Runs on | Status |
|----------|----------------------------|---------|--------|
| `src/01` | `OpenUI5 <= 1.71` | any OpenUI5/SAPUI5 from 1.71 on — the portable half | ports |
| `src/02` | `OpenUI5 > 1.71`  | needs a UI5 runtime newer than 1.71 | ports |
| `src/03` | `SAPUI5-only controls - collection` | needs SAPUI5 (a library OpenUI5 does not ship) | samples, **not** ports — see below |
| `src/04` | `UI5 demo apps - whole applications` | the same stack `src/01` needs — 1.71 on | demo apps, **not** ports — see below |

The per-folder counts are **not** written here: they change with every batch,
and [`STATUS.md`](STATUS.md) carries the generated live ones (`Ports` row) with
the per-library split beside them.

**Level 2 — the library** of the demo kit sample, numbered once and globally: a
library keeps the same number in every category folder, so `src/01/01` and
`src/02/01` are both `sap.m`. It applies to the two **port** folders only;
`src/03` is flat, because a collection has nothing to derive a path from.

| Folder | CTEXT | Library namespace |
|--------|-------|-------------------|
| `01` | `sap.m`     | `sap.m` |
| `02` | `sap.ui`    | `sap.ui.*` (core, layout, unified, table, integration, codeeditor, model.type) |
| `03` | `sap.uxap`  | `sap.uxap` |
| `04` | `sap.f`     | `sap.f` |
| `05` | `sap.tnt`   | `sap.tnt` |
| `06` | `sap.suite` | `sap.suite.*` — SAPUI5 only, unused (the collection is flat) |
| `07` | `sap.viz`   | `sap.viz` — SAPUI5 only, unused |
| `08` | `sap.gantt` | `sap.gantt` — SAPUI5 only, unused |
| `09` | `sap.ndc`   | `sap.ndc` — SAPUI5 only, unused |

The library is the **second-level namespace of the sample**
(`sap.m.sample.ContainerNoPadding` → `sap.m`), not the entity's. New libraries
get the next free number in `scripts/lib-packages.mjs` plus a
`package.devc.xml` with the matching CTEXT.

**Both levels are derived, not chosen.** `scripts/lib-packages.mjs` computes
the path and `validate-meta` fails a file that sits anywhere else, naming the
folder it belongs in. A port needs the newer runtime when it declares a
`POST_171` deviation — for a member it keeps or for its control itself — so
**declaring the first `POST_171` moves a port from `src/01/<lib>/` to
`src/02/<lib>/`**, and dropping the last one moves it back. No rename is
needed (`FOLDER_LOGIC=PREFIX`). There is no level below the library: the batch
is the sidecar's `batch` field, not a package.

### Every class stands alone — one sample, one snippet

**A class in this repository names no OTHER class of this repository.** A
reader copies the single `*.clas.abap` into a system, activates it, and it
runs — that is the point of the corpus, so nothing is factored out into a
shared class, however often it repeats. Framework classes
(`z2ui5_cl_ui5_view_builder` and the rest of abap2UI5) are the runtime; the
`z2ui5_cl_util*` classes ship in abap2UI5-ext and no port may depend on them.
`pattern-lint`'s `standalone-class` gates it; the one exempt class is the
generated overview app `z2ui5_cl_smpc_app_000`. A shared mock-data class was
built and reverted on 2026-09-12: **deduplication is not a goal here. Do not
propose it again.** The `core` branch (§6) depends on this rule.

### SAPUI5 — `src/03` collects, it does not port

**1:1 porting is for OpenUI5 only** — SAPUI5 publishes no demo kit sources, so
there is no original to rebuild against. `src/03` holds hand-written samples
for SAPUI5-only controls that render from a bound ABAP table and nothing else
(a control that needs OData metadata, a CDS view or a launchpad belongs in
[samples-stack](https://github.com/abap2UI5/samples-stack)). It is **flat**
(`src/03/z2ui5_cl_smpc_sapui5_<nnn>`), has **no sidecar, no `ui5/` template
and no coverage row**, and is invisible to the port machinery by construction.
`abaplint`, `pattern-lint` and `npm run check:collection` (property gate, 1.71
rules as hints) still apply. Each class carries an ABAP Doc header naming the
control, why it is collected and its SAPUI5 demo kit link. Nothing from the
SAPUI5 demo kit is ever copied into this repository.

### `src/04` — the demo apps

Whole applications from <https://sdk.openui5.org/demoapps>, **one class per
app**, flat (`src/04/z2ui5_cl_smpc_demo_<nnn>`), sidecar-less: a demo app has
no sample id to key a sidecar on. Instead **`ui5/demoapps.json`** maps each
class to its app and its `evidence` (`ports`) and records why an app is not
rebuilt (`skipped`) — an unmapped class in `src/04` fails the generators — and
the class's **ABAP Doc header** lists every deviation from the original. The
archive is `ui5/demoapps/<library>/<app folder>/`. The 1.71 floor is a hard
error (`npm run check:apps`, the one linter config with the render gate on),
and the e2e harness boots every class the registry names.

---

## 4. The `ui5/` folder — original templates

```
ui5/<library>/<SampleName>/   ← original Component.js, *.view.xml,
                                  manifest.json, controllers, resources
```

The join key between a port and its template is `meta/<class>.json` →
`sample`. Only **ported** samples are archived. Templates are held verbatim —
never edited to fit ABAP.

- **Archive everything** the sample's `manifest.json` lists under `sap.ui5 >
  config > sample > files` (resolving `../<OtherSample>/` references);
  `scripts/check-archive.mjs` gates it. Shared mock data is snapshotted once
  under `ui5/mock/`. **Exception:** the `sap.uxap` `SharedBlocks` templates
  stay unarchived (their manifests over-list; the BlockBase inlining is
  declared in each sidecar).
- **The archive is dated and watched.** `ui5/archive-lock.json` names per
  unit the OpenUI5 commit the archive equals and a digest of the files;
  `ui5/drift.json` lists what OpenUI5 has edited since. Both are written by
  `scripts/check-upstream-drift.mjs` only. Offline (in `npm run gates`) it
  fails a hand-edited or unlocked unit; `--openui5 <dir> --impact` (weekly in
  `generate-result`) rewrites the drift list and sorts it by whether the
  port still passes its gates against today's original (`--list`). **Drift
  is advisory.**
  `--refresh safe` takes upstream's files where only `manifest.json` /
  `Component.js` moved or the rest differs in comments alone; **`--refresh <unit>` is a statement that the port was
  re-read against the new original** — green gates do not say so. `api.md`
  and the overview app link a ported sample's source at the locked commit.
- **`ui5/` is Apache-2.0, not MIT.** `ui5/LICENSE` and the licence sections of
  `ui5/README.md` and the README must stay. Archive only what OpenUI5's
  `REUSE.toml` licenses as Apache-2.0. **SAPUI5 is not open source**: nothing
  from it is copied here.

---

## 5. Generation rules

**Port classes carry no ABAP Doc header** — the class starts directly with
`CLASS ... DEFINITION` (pattern-lint enforces this). Everything that identifies
and annotates a port lives in its sidecar **`meta/<class>.json`**, the single
source of truth:

```jsonc
{
  "class":   "z2ui5_cl_smpc_app_007",
  "sample":  "sap.m.sample.CheckBoxTriState",   // join key to ui5/<lib>/<Name>/
  "entity":  "sap.m.CheckBox",
  "file":    "src/01/01/z2ui5_cl_smpc_app_007.clas.abap",  // DERIVED - see §3
  "batch":   "b02",           // generation/PR bookkeeping - NOT a folder
  "audit":   { "frontend_action": false,        // uses follow_up_action? (note: which)
               "event_t_arg": true },           // passes t_arg in ANY event wire?
                                                // both flags are DERIVED-checked
                                                // against the class by validate-meta
  "evidence": {                                 // {} while nobody has read or run it
    "read": { "date": "2026-08-13", "code": "54b14ee82703" },
    "live": { "date": "2026-07-20", "scope": "port",        // port | collective
              "code": "9a67c36f2917", "note": "..." } },    // note: optional
  "holdout": true,                              // only on a port of a hold-out sample
  "deviations": [ { "type": "POST_171",       // IMPROVISED|POST_171|DROPPED_171|LIVE_TEST|NOTE
                    "since": "1.94",          // POST_171 / DROPPED_171: the release
                    "target": ["api:sap.m.Input.showClearIcon"],
                                              // ^ what a GATE is asked to accept
                    "what": "..." } ]         // prose for a reader - short, no history
}
```

- **A gate reads a deviation's `target`, never its prose.** `api:…` excuses a
  version finding of the property gate (POST_171 / DROPPED_171 only),
  `view:…` a structural difference, `asset:…` / `data:…` a data-fidelity
  finding. Matching is exact; an undeclared finding prints the target to
  write; a target nothing asks for is stale and fails. `since` is required on
  a `POST_171`. The table of targets is in the run-the-gates skill, the
  matching in `scripts/lib/deviation-targets.mjs`.

- The generator writes the sidecar **together with** the class; overview app
  and coverage read only `meta/` (§7). `node scripts/validate-meta.mjs` checks
  schema + referential integrity (file/template exist, file sits in a
  library package) and runs in CI.
- **`evidence` records what somebody did, and on which code** — there is no
  status ladder. `read`: the port was read against the archived original.
  `live`: it was run in a system — `scope: "port"` when this port was opened
  and tried, `"collective"` when it was part of a run recorded as a whole,
  naming no per-port path (the 611 of 2026-11-15). `code` is the hash of the
  class the day the evidence was taken (`scripts/lib/evidence.mjs`: comments,
  indentation and blank lines do not count). Stamp it with the class in hand:
  `node scripts/evidence.mjs stamp <class> read|live`.
- **Everything else is derived, never stored**: *code changed since* (the
  class no longer hashes to `code` — reported by `validate-meta`, printed in
  the `" @origin` line, `SAMPLES.md` and `STATUS.md`; old evidence is old,
  not an error), *e2e interaction* vs *e2e boot only* (a
  `meta/interactions/<class>.mjs` exists), and the three words
  `generated` / `reviewed` / `checked` that `catalogue.json` keeps publishing
  for its consumers (`statusOf`: live → checked, read → reviewed).
- A port of a hold-out sample carries `"holdout": true`, which keeps it out
  of the training pairs; its evidence is recorded like any other port's.
- The abapGit `<DESCRIPT>` follows `<library> - <short description>`, kept
  within ABAP's 60-char limit — the form `scaffold.mjs` emits (e.g.
  `sap.ui.unified - CurrencyInTable`).
  There is **no canonical description string offline** (`universe.json` carries
  none), so the scaffolder's `<library> - <sample name>` default is acceptable
  as-is; only improve the trailing text to a human phrase when you know one
  (e.g. `sap.m.Switch - Some say it is only a switch...`). Do not agonize over
  entity-vs-library — existing ports use both; keep the scaffolder default.
- The **control** must not be deprecated — samples whose control is
  deprecated are **out of scope** (§1) and never enter a batch. A control
  newer than 1.71 is in scope and kept 1:1, declared as a `POST_171`
  deviation targeting the control (§1, §3). **Members (properties/aggregations/associations/events)
  newer than 1.71 ARE kept when the original uses them — 1:1 fidelity wins**
  (policy decision). Every such member must be declared with a `POST_171`
  deviation targeting it — `api:<control>.<member>` (the `property_gate` enforces this via
  `ui5/properties.json`); the app then needs a UI5 release ≥ that member's
  version to render it. `DROPPED_171` remains only for the rare member that
  genuinely cannot be expressed.
  **Gate coverage — the property gate covers ALL ported libraries.**
  The linter's `generate-metadata.mjs` scans every lib's source **recursively**
  (nested controls too — `form/SimpleForm`, `cards/NumericHeader`); the same
  generator fills `ui5/properties.json` for the coverage docs here and the
  linter's own snapshot for the gate — the difference is only the OpenUI5
  version each is run against. Either way each control is resolved via the port's own
  `xmlns` declarations and the parent chain is walked — so a post-1.71
  member in any library is caught automatically (the `generate-result` CI step
  clones the full OpenUI5 repo, so this holds in CI). Two facts about how the
  generator reads `@since` matter when verifying a flag: **(a)** an inherited
  member's `@since` lives in the **parent class file** (the gate walks
  `X.extend(...)` up, e.g. `CalendarDateInterval` → `Calendar.js`); **(b)** a
  member with **no `@since` tag** is base-version (≤ 1.71). Residual limits:
  enum *values* newer than 1.71 (e.g. `ObjectStatus` `Indication06`) are
  invisible at the attribute-name level; a member **relocated to a newer base
  class** reads as that base's version (e.g. `NavigationListItem.expanded`
  shows 1.121 though the property predates 1.71 — declare it with that note);
  a **binding-info parameter** (`boundFilters` @1.146, `templateShareable`, …)
  carries its own `@since` in the `ManagedObject` JSDoc and is **not a control
  member at all**, so no gate can ever see it — declare it `POST_171` by
  policy (apps 264/265); and a member/control **not present in
  `properties.json` at all** is silently passed (`IllustratedMessage` @1.98,
  `Input.autocomplete` @1.108, `sap.ui.core.CommandExecution` — apps 232/233).
  **So the property gate is a backstop, not a guarantee** — when a control
  feels new, still confirm with `node scripts/scope-of.mjs <entity>`
  (control-level) and declare `POST_171` **by policy** even if no gate forces
  it. A green property gate does **not** prove a port is ≤ 1.71-clean — though
  it now does check the **control** itself, not only its members.
- **Before declaring any sample feature inexpressible, check `CAPABILITIES.md`**
  — the map of what abap2UI5 can express, each entry backed by a port that
  proves it. Never improvise around a feature it marks ✅/🔶 (app 042 replaced a
  Dialog with a toast although app 044 shows Dialogs work 1:1 via
  `popup_display`). When a port proves a new technique or disproves a ❌,
  update `CAPABILITIES.md` in the same change.
- **Every improvement idea for the abap2UI5 framework goes into the stock in
  `abap2UI5/abap2UI5`** — `backlog/items/<id>.md`, self-contained and
  forwardable (motivation with the sample/port that hit it, current behavior
  with source references, proposed change, example, and at least one
  `evidence:` entry). Add it in the same change that discovers the gap. Which
  of the four backlogs it lands in follows from its `target:` — the framework,
  the linter, abaplint, or the open-abap compiler stack — and a request whose
  change is live is **deleted** there rather than marked implemented.
  This used to be a `pr/` folder here; the open requests moved on 2026-08-17
  because a request about the framework belongs in the framework's repository,
  and because the same folder was holding requests for three different
  upstreams with nothing distinguishing them. What was left of it is this
  repository's own record of what was shipped and what was declined — the two
  tables `CAPABILITIES.md` cites by request id (`pr/<id>`). They live in
  **`docs/upstream-requests.md`** since 2026-08-18; the empty directory named
  `pr/` was deleted, because to anyone arriving at the repository root it read
  as "pull requests".
- Every port must pass all three CI checks (§6).

### The porting recipe — on-demand guides

The complete step-by-step recipe (class layout, dispatcher, `model_init`,
`view_display` with `z2ui5_cl_ui5_view_builder`, formatting rules, data binding & events,
booleans, the 1.71 rule in practice, deviation types, porting gotchas) lives in
**`.claude/skills/port-a-sample/SKILL.md`** — read it in full before writing or
reviewing any port; it is the authoritative long form of the generation rules.

The recurring hard idioms (named models, typed bindings, expression bindings,
`follow_up_action`, popups, fragments, …) and the worked reference ports are in
**`.claude/skills/idiom-lookup/SKILL.md`** — scan it before porting, and
consult it whenever the original does something the recipe does not cover 1:1.

### Generation prompt

A condensed version of the porting recipe, phrased as a porting task, lives in
**`scripts/generation-prompt.txt`** — the single source, and the only place it
is written out. `generate-coverage.mjs` used to splice it into `README.md`
between `<!-- prompt:start/end -->` markers; that block was removed on
2026-08-18, because ~120 lines of agent instructions under a fold is not what
a reader opens a learning repository's README for. The README links the file
instead.

**The file itself must not go away.** abap2UI5/mcp-server serves it verbatim as its
`generation_rules` rulebook (`lib/guide.mjs` reads
`scripts/generation-prompt.txt`, and `scripts/check-mcp-contract.mjs` gates
that it is there), so deleting or renaming it breaks a consumer outside this
repository. When the recipe changes in substance (the `port-a-sample` guide),
update the prompt file in the same change — that guide is the authoritative
long form.

---
## 6. CI checks & downport

Three abaplint checks run on every pull request; all must report **0 issues**.
Every sample must be **ABAP Cloud ready** *and* **downportable to 7.02**:

| Build           | Command | abaplint syntax |
|-----------------|---------|-----------------|
| `abap-standard` | `abaplint ./abaplint.jsonc`                     | `v750` |
| `abap-cloud`    | `abaplint .github/abaplint/abap_cloud.jsonc`    | `Cloud` |
| `abap-702`      | `npm run downport` → `abaplint .github/abaplint/abap_702.jsonc` | `v702` |

**Three framework versions govern the corpus, each for one question:**

| Pin | Where | Answers |
|---|---|---|
| `A2UI5_PIN` is a **commit** on main and reads `f76b6b85` | root file `A2UI5_PIN` | **What a port DOES** — the transpiled backend, the e2e smoke, every reproducible build. A sidecar sentence about a wire working is a statement about this pin (`check_pins` holds it; `node scripts/check-pins.mjs --fix` moves this cell with the bump). |
| the **`main` branch** | `"branch"` in `abaplint.jsonc` / `abap_cloud.jsonc` | **Whether the corpus COMPILES** against the current framework. |
| the **`702` branch** | `"branch"` in `.github/abaplint/abap_702.jsonc` | **Whether the corpus DOWNPORTS** — a moving target; suspect it first on a 702-only failure nothing here caused. |

The **UI5 runtime** (`@openui5/*`, the linter's metadata, `ui5/universe.json`)
is a fourth version and answers what a CONTROL is.

**Run before every commit / every PR:**
```bash
npm run gates        # the offline gate set, fail-fast; needs node_modules, no network
npm run check        # gates + check:app-rules/keywords/summary/origin + npm test
npm run gates:full   # gates + abaplint + view-gates --strict (headless render) + check:collection/apps/overview
```

Rules:

- **Every step of `npm run gates` runs in a CI job** (the sidecar, archive and
  generator steps inside `meta-valid`) — a step that runs only locally is a
  gate nobody enforces.
- **One concern, one workflow, one badge.** Workflow files are
  `lower-kebab-case.yaml`, and the file name and `name:` are the same string;
  a named gate's job id keeps its snake_case (`structural_diff`, …) because
  branch protection tracks the JOB name.
- **The rule block in the root `abaplint.jsonc` is a checked copy** of
  abap2UI5's `.github/abaplint/app-rules.json` — change it THERE first, then
  copy it (`npm run check:app-rules`). Only `global`, `dependencies`,
  `syntax` and `object_naming` are this repository's. **Write a configured
  rule's flags out in full** — abaplint replaces the whole options object.
- **A greppable lesson becomes a rule in the same change**: about abap2UI5
  views in general → [abap2UI5-linter](https://github.com/abap2UI5/linter);
  corpus policy (method order, formatting, sidecars) → `pattern-lint`. Never
  both. Advisory findings never gate per finding, but their per-type count
  must not grow (`ADVISORY_BUDGET` in `scripts/view-gates.mjs`).
- **`npm run downport` runs only when a change reaches the ABAP**
  (`scripts/abap-scope.mjs`; a path in neither of its lists runs it) and
  **rewrites the working tree in place** — never run it on the tree you
  intend to commit.
- **Delivery branches are built, never edited**: `702` (`auto-downport`),
  `core` — `src/01` plus an overview of it, linted before the push
  (`build-core`, `scripts/build-core.mjs`), the `/Z2UI5/` variants
  (`build-namespace`) and `rename_<name>` (`build-rename`; `check-rename`
  fails a **literal that names a renamed object**, which is why the overview
  app writes class names without their prefix).

What each gate checks, what a failure means and every escape hatch:
**`.claude/skills/run-the-gates/SKILL.md`** — read it the moment a gate
fails, and before declaring any skip or deviation to satisfy one. The
per-workflow table, the linter configs, the downport and the delivery
branches: [`docs/ci.md`](docs/ci.md).

### Developer tooling — starting a port

`npm run scaffold -- <sample> [flags]` (npm swallows a flag without the `--`)
archives the template, picks the app number/batch and writes the class stub +
sidecar; `npm run json-to-abap` turns a JSON mock
into a typed `VALUE #( )` literal (`scaffold-a-port` guide). `npm run
form-family` rebuilds one sample of the sap.ui.layout Form/SimpleForm family
(apps 312..337) — re-verify its output after any corpus-wide sweep.
`npm run setup-hooks` enables the tracked pre-commit hook that regenerates
the artefacts. Details: `docs/reference.md`.

### abapGit file format (all serialized files)

- Encoding UTF-8 (BOM allowed); line endings **LF only**; **final newline**.
- Indentation 2 spaces. Max **255 characters** per `.abap` line (split long
  literals with `&&`).

---
## 7. Coverage & overview — always (re)generated

Generated, never hand-edited — edit the scripts instead: the `README.md`
coverage block, the `STATUS.md` state block, `api.md`, `SAMPLES.md`,
`catalogue.json`, `catalogue-derived.json`, the overview app
`src/z2ui5_cl_smpc_app_000.clas.*`, and the `" @keywords` / `" @summary` /
`" @origin` lines of every port. The files regenerate in `npm run gates` and
must leave the tree clean (`meta_valid`); the three header lines do **not** —
`npm run keywords && npm run summary && npm run origin` writes them, and
`check:keywords` / `check:summary` / `check:origin` only check. Read
**`.claude/skills/regenerate-artefacts/SKILL.md`** before touching a
generator, a generated file, or the sidecar shape they read.

- `api.md` is COVERAGE (one row per demo kit sample, ported or not);
  `SAMPLES.md` is the CATALOGUE (one row per port). **The `SAMPLES.md` row
  shape is a contract**: `abap2UI5/samples`, `samples-stack` and the
  mcp-server's parser share it. This repository's one extension is the
  trailing evidence block, which always sits AFTER the keywords block.
- `catalogue.json` carries committed facts only and has **exactly the
  declared keys** (`check-catalogue-contract`, shared by three catalogues) —
  its `status` word is derived from the sidecar's evidence.
  `catalogue-derived.json` is what the linter knows (`minUi5`, `controls`),
  keyed by class. Both are committed: the playground fetches them raw.

---

## 8. ABAP code conventions

[SAP Clean ABAP](https://github.com/SAP/styleguides/tree/main/clean-abap) and
the DSAG ABAP-Leitfaden apply. **Run `abaplint` after every change — 0 issues
before committing.** The rules this corpus adds, each with its reasoning,
examples and gate in **`docs/conventions.md`** — read it before writing or
reformatting ABAP:

- Booleans use `abap_true` / `abap_false`, never the character literals `'X'` / `' '`
- Always the simplest possible notation
- Derive values from the data when the original does
- `VALUE #( )` alignment is all-or-nothing
- Inline comments stay minimal
- Named view slots go through the `cs_view-*` constants, never a literal
- Never use an obsolete abap2UI5 custom control
- Class names **lowercase** in `DEFINITION` and `IMPLEMENTATION`; not `FINAL`; `DEFINITION PUBLIC.` (never `CREATE …
- Always include `PROTECTED SECTION.` and `PRIVATE SECTION.` (keep `PRIVATE` empty)
- Backticks for string literals; string templates (`|...{ }...|`) for concatenation; `VALUE #( )` to reset, never …
- Prefix only tables (`t_`) and structures (`s_`); local types `ty_s_` / `ty_t_`
- A structure type opens on two lines
- A model field mirrors the original JSON key verbatim
- METHODS are declared in the order they are implemented
- Lifecycle: `check_on_navigated( )` is the DISPLAY branch (see `docs/conventions.md`)
- A mock table is a table
- A call that fits on one line goes on one line
- One canonical prefix per XML namespace, corpus-wide
- Build views with `z2ui5_cl_ui5_view_builder` (`port-a-sample` guide), one call per line (`view-chain-layout` guide)
- ABAP Doc (`"!`) is parsed as HTML

---

## 9. Dependencies

* [abap2UI5](https://github.com/abap2UI5/abap2UI5) — the framework the ports run on.
* [OpenUI5](https://github.com/SAP/openui5) — the source of the demo kit samples.

---
## 10. Lessons learned — capture them, never repeat them

**This file is the project's memory. Whenever you discover and fix a non-obvious
mistake, write the rule back here in the same change — before you finish.** That
is the only mechanism that stops the next agent (or you, next session) from
making it again: every agent reads this file first, nothing else is guaranteed to
be read. No automation can judge what is worth recording, so this is a manual
discipline, not a background job.

What counts as worth capturing: a CI/linter rule you did not know, a framework
quirk, a wrong assumption you had to unlearn, a tool that behaved destructively.
What does not: a one-off typo, anything already stated above.

How to record it:

- Put the rule where an agent will hit it — a **step-specific** lesson goes in
  that step's guide under `.claude/skills/` (an event-arg rule in
  `port-a-sample` "Data binding & events", an e2e trick in `e2e-debugging`, a
  generator quirk in `regenerate-artefacts`); a **cross-cutting** one goes in
  `docs/gotchas.md` (one line in the list below) or `docs/conventions.md`. **Never grow this file with step-specific material** —
  keeping it lean is what keeps it loadable in every session.
- Write the **rule**, not the war story: one line on what to do / avoid, and a
  short why. Reference the app or class where it bit us, so it can be checked.
  The full story, if worth keeping, goes in the `docs/history.md` journal.
- Keep it deduplicated — extend the existing bullet rather than adding a second.

### Known gotchas (cross-cutting)

One line each; the rule, the why and the app where it bit are in
**`docs/gotchas.md`**. A new cross-cutting lesson is written there and gets
its line here in the same change.

- `npm run downport` rewrites the working tree in place
- A boolean attribute written with `b =` is a VALUE, not a binding — and a value is decided once, when the view is built
- `press` on a list ITEM never fires in `SingleSelectMaster` mode
- A `${ _bind( ) }` inside a `follow_up_action` ARGUMENT is resolved by UI5 only when the action is wired into the VIEW
- A default a control picks for itself does not reach the backend
- A per-keystroke round-trip is serialized and raises the busy overlay — register the wire with BOTH …
- ABAP Doc (`"!`) is HTML
- Literal braces in attribute values are read as a BINDING by the XMLView parser
- A deviation's `target` is the gate escape — its text is not
- A `POST_171` is checked in both directions now
- What `structural-diff` cannot see — do not let a sidecar claim it did
- abapGit pushes from a system can carry stale generated files
- Port classes carry no ABAP Doc header
- abapGit XML files must start with the UTF-8 BOM
- Never reuse a `FOR <n> = …` iterator name within one method
- After a repo rename, grep for the old `owner/name` — a `github.repository` guard fails SILENTLY
- A blocked protocol is not a blocked network
- A code change ages a port's evidence by itself
- A script that prints a report and exits imports `./lib/blocking-stdio.mjs` first — over a pipe the tail is lost otherwise
- Every PUBLIC attribute is persisted app state

---

<!-- The section below is SHARED. Its source is
     abap2UI5/abap2UI5 .github/shared/agents-metadata.md - change it THERE
     first, or the change is drift. abap2UI5's `npm run check:shared`
     compares this section against the source, from the heading down to the
     next `##`; anything above this comment is this repository's own.

     This repository adds one subsection the others do not have,
     `### In this repository`, declared in the gate's METADATA_EXTENSIONS.
     It is cut out before the comparison, so it may say anything - but its
     heading text must stay exactly that, or the gate fails by name. -->

## Metadata: what goes on the class, and what goes beside it

Shared across `abap2UI5/samples`, `abap2UI5/samples-controls` and
`abap2UI5/samples-stack`. Decided once, so nobody has to decide it again per
repository.

**A class says what it IS. A sidecar records what HAPPENED to it.**

| | where | why |
|---|---|---|
| `DESCRIPT` — `Titel - Kurzbeschreibung` | `.clas.xml` | 60 characters, hard. What ADT's object list shows |
| `" @summary` — one sentence | first lines of `.clas.abap` | no limit. The line a catalogue puts under the title |
| `" @keywords` — search terms | first lines of `.clas.abap` | what somebody would type who does not know the sample exists |
| upstream sample, port batch, audit findings, verification date, deviations | a sidecar (`meta/<class>.json`) | not properties of the class; written by machinery; long-form; changes on a different schedule |

### Why the first three are not in a sidecar

**A sidecar does not travel.** abapGit pulls `src/`; a `meta/` folder never
reaches the SAP system. Three places that costs:

1. **In the system it is simply absent** — which is why an overview app that
   needs the data has to have it *baked in* by a generator.
2. **A search engine drops somebody into the `.clas.abap` on GitHub** and the
   code is all they get. This is the same argument `@docs` is a full URL for.
3. **An AI reading the class file gets no metadata** unless its tooling happens
   to know about `meta/`.

A `"` comment costs the ABAP nothing — it is not `"!`, so SLIN/ATC does not
report an unknown tag — and it cannot desync from the class, because it is in
the class.

### Why the rest is not on the class

A deviation note with three paragraphs and a verification date is not a
property of the class; it is a log entry about a process, usually written by a
test run rather than by an author. Putting it in a `"` comment would bloat the
source and would still be worse structured than JSON. That belongs beside the
class, and the sidecar is right for it.

### In this repository

All three header lines are **generated**, and a port carries a fourth:
`" @keywords` (`npm run keywords`, from the sidecar's `entity`, the `DESCRIPT`
and the controls the port builds), `" @summary` (`npm run summary`, from the
`ui5/descriptions.json` snapshot of the demo kit's own sentence) and
`" @origin` (`npm run origin`: the sample, its demo kit page and the
sidecar's evidence, with `; code changed since` when the class moved after
it). Each has a `check:` twin that holds the line to its source; the overview
app writes its own. Long form: `docs/reference.md`.

### The test, when a new field turns up

Ask: *would this still be true if nobody ever ran a check again?* If yes it
describes the sample and belongs on the class. If it only became true because
somebody did something, it belongs in the sidecar.
