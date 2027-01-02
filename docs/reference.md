# Repository reference — the long form of AGENTS.md

[AGENTS.md](../AGENTS.md) is what every session reads first, and it is held to
a size budget (`scripts/check-agents.mjs`). This page is what it points at:
the sections on scope, layout, the archive, the generated artefacts and the
class-vs-sidecar split **in full**, moved here on 2027-01-01 from AGENTS.md
as it stood at `be8dd517`. Section numbers are AGENTS.md's, so a reference
such as "AGENTS §3" resolves in both files — the rule in short there, the
reasoning and the history here. When the two disagree, fix both in one change.

Read the section you need; do not read the page whole.

### 1. Mission — an automated repository

This repo exists to **clone every official UI5 demo kit sample and independently
rebuild it as an abap2UI5 sample**. Doing that systematically reveals the gaps
between what UI5 ships and what abap2UI5 can already express — and those gaps
become the backlog to close.

**Porting scope**: a sample is in scope when its **control is not
deprecated** in the current release (legacy-free ready) — computed per sample
from `ui5/universe.json` by `generate-coverage.mjs` (`scopeOf`). A control
**newer than UI5 1.71** is in scope too (maintainer decision 2026-10-20 — it
was out of scope before, which left 48 samples of Avatar, IllustratedMessage,
DynamicDateRange, SidePanel, p13n, UploadSetwithTable & co. unported): its
port keeps the control 1:1 and declares it as a **`POST_171` deviation
targeting the control** (`"target": ["api:<control>"]`), which files the port under `src/02` (§3). `generate-coverage.mjs`
fails a port of a post-1.71 control without that deviation, and the scaffolder
writes it for you. Out-of-scope samples stay listed in `api.md` (marked `✗`) but are
**never ported**; `node scripts/generate-coverage.mjs --backlog` prints the
in-scope, unported samples for batch planning.

A sample of the **hold-out set** (`ui5/holdout.json`, §TRAINING.md) is
ordinary backlog and may be ported like any other: `scaffold` writes
`"holdout": true` into its sidecar, which keeps the port out of the prompt
references and the training pairs. The generator is measured by
`node scripts/holdout-probe.mjs` — `prepare` builds a worktree without the
hold-out ports and the restricted inputs for one fresh generator per sample,
`score` runs the gates once over the raw output and writes
`docs/probes/<date>.json`. Probe ports are never merged.

**Second scope rule — the sample must be an app view** (maintainer decision).
A control can be perfectly 1.71-clean while the sample is not a UI at all:
UI5's own **test infrastructure** (`sap.ui.test.*` — OPA5, gherkin, matcher
demos are QUnit pages), **Component routing** across several views/targets
(`sap.ui.core.routing.*` — an abap2UI5 app serves one view per round-trip),
the **view-type / XML-templating / XMLComposite authoring** demos (`View.*`,
`ViewTemplate.*`, `XMLComposite.*` — they demonstrate how a view is produced,
not a UI to rebuild), and `sap.ui.core.mvc.ControllerExtension` (abap2UI5 has
no frontend controller to extend). These families are listed in
`ui5/scope-nonapp.json` with a per-family reason and are **out of scope**:
`scopeOf` returns `nonapp`, `--backlog` never offers them, `api.md` marks them
`✗`, and `scripts/scope-of.mjs --sample <Name>` reports them
`OUT_OF_SCOPE (not an app view — …)`. The two verdicts must stay identical:
`scope-of.mjs` applies `ui5/entity-overrides.json` and evaluates the non-app
family **before** the control has to resolve in the fork checkout
(`ControllerExtension` carries `entity: null` in the universe and would
otherwise report `UNRESOLVED`). Adding a family is a maintainer decision —
write the reason into the file; a ported sample that matches hits the same
hard scope gate as a deprecated one.

> **⚠️ Verify scope from source before porting.** The gate is not blind:
> `ui5/properties.json` carries each control's class-level
> `@since`/`@deprecated` (parsed from the OpenUI5 sources by the **linter's**
> `generate-metadata.mjs`, run from `generate-result`), and `scopeOf` in
> `generate-coverage.mjs` falls
> back to it when `ui5/universe.json` carries null — so out-of-scope samples
> surface offline in coverage/backlog. The check is a **hard gate**:
> `generate-coverage.mjs` exits 1 on any ported out-of-scope sample without a
> maintainer-decided entry in `ui5/scope-exceptions.json`. Each exception
> entry **pins the scope facts the decision was made on** (`decided`: scope
> verdict, control `@since`, deprecation `@since`); stale entries fail, and so
> does an entry whose pinned facts a metadata refresh has changed — the list
> can only shrink honestly, and a decision cannot silently outlive its
> rationale. **Still run `node scripts/scope-of.mjs <entity>` (or
> `--sample <Name>`) before porting** — it is the authoritative per-entity
> pre-check straight from the source JSDoc and also covers controls a stale
> `properties.json` might miss. A neighbour port existing is **not** proof of
> scope (see the UploadSet/SidePanel debt in STATUS.md).


**Batch planning is breadth-first, then idiom-first depth** — one sample per
uncovered control first; depth only once every in-scope control has a port,
picked for a new idiom, never a near-duplicate. The full planning rules
(`--backlog` sorting, HOLDOUT rows, GROUP-nested samples) are in the
`scaffold-a-port` guide — read it before planning or starting a batch.

The pipeline (run by a coding agent):

1. **Read** — clone [OpenUI5](https://github.com/SAP/openui5), scan every demo
   kit sample at `src/<library>/test/<library path>/demokit/sample/<Name>/`
   (second segment with dots as slashes, e.g. `src/sap.tnt/test/sap/tnt/…`).
2. **Generate** — rebuild each sample 1:1 as an abap2UI5 app (a class
   implementing `z2ui5_if_app`), filed by library under `src/`.
3. **Store templates** — keep the untouched original UI5 JS/XML templates in the
   `ui5/` folder.
4. **Report** — regenerate the coverage (`README.md` summary + `api.md`) and the
   in-system overview app: every sample marked ✅ ported / ❌ missing, with a
   coverage figure per module.

Everything here is machine-generated and carries the "not yet manually
reviewed" marker (§5).

**This repository is the home of the pure control samples** (maintainer
decision, 2026-08-12). The curated
[abap2UI5/samples](https://github.com/abap2UI5/samples) repo used to keep its
own 1:1 demo kit rebuilds under `src/01/03`; 78 of those were the same
originals this repo covers, and that redundancy was removed by porting the
missing half here (apps 367–402) and dropping all 78 there. So the flow is no
longer "curated samples graduate out of this repo" for demo kit rebuilds —
those stay here, and only two kinds remain in the samples repo: a **1.71-safe
variant** of a sample whose port here declares `POST_171` (that repo is
downported to 702) and a **free-style control demo** with no single demo kit
original. A sample of the hold-out set is ported here like any other. A port that
was run live here is still the reviewed artifact; it just no longer moves.


### 2. Layout — two trees in one branch

Everything lives on the working branch, in separate top-level trees:

| Path    | Content |
|---------|---------|
| `src/`  | The generated abap2UI5 ports (`*.clas.abap`) — the abapGit project (§3). |
| `ui5/`  | The original UI5 demo kit templates (JS/XML/manifest), one folder per ported sample (§4). |

Keep them separate: only `src/` is the abapGit / abaplint scope; `ui5/` is
plain JS/XML held for reference and to feed the generator. Everything else at
the root is documentation or tooling, not a tree the pipeline reads: `meta/`
(one sidecar per port, plus the e2e interaction modules), `scripts/` (the
generators and gates), `web/` (no site any more - the searchable catalogue
moved to the playground 2026-09-03 and this repository feeds it
`catalogue-derived.json` instead; the transpiled in-browser demo went
2026-08-19, and what is left is `web/ci/`, the two patch scripts
`scripts/e2e-build.mjs` and abap2UI5/mcp-server still execute) and `docs/` (the journal and the upstream-request record).

**There is no `todo/` staging tree any more** — deleted 2026-08-12
(`f9afe94`), so `git ls-files` shows nothing under it. It was the staging area
for samples imported from
[abap2UI5/samples](https://github.com/abap2UI5/samples): 53 of them arrived on
2026-08-12 (the `src/00/02` "restricted" set and the `src/01/03` "Control
Library" set) and were all triaged the same day — 1 rebuilt as a port
(`z2ui5_cl_smpc_app_403`), 14 collected in `src/03` (the SAPUI5-only ones), 38
dropped. Its per-sample decision table survives in the **git history**
(`todo/README.md` at commit `37e77b6`); read it there before re-importing, so
the same 53 classes are not re-analysed. The summary of it is in the journal
([docs/history.md](history.md), 2026-08-12). Nothing there was ever a
port: no `meta/` sidecar, no `ui5/` template, and no gate walked it
(`STARTING_FOLDER=/src/`, abaplint globs `/src/**`), so nothing there could
reach a system.

Should samples be imported again, stage them wherever is convenient outside
`src/` and apply the same rules. A file leaves staging by being **rebuilt** as
a `z2ui5_cl_smpc_app_<n>` port under
`src/<category>/<library>/`, never by being moved: the samples are built on the
framework's `z2ui5_cl_xml_view`, ports use `z2ui5_cl_ui5_view_builder` (§5), and a port is
a 1:1 rebuild of the *demo kit original*, not of another repo's interpretation of
it. Delete a file there once its decision is made — ported, or dropped with the
reason recorded in the journal. Three traps that decided rows last time: the
entity in `<DESCRIPT>` is the control the class was *filed under*, not
necessarily the sample it *rebuilds* (read the body of every class whose URL
names only an entity — that is where the one take-over was hiding); a
hold-out sample (`ui5/holdout.json`) is never a prompt reference, ported or
not; and an unported sample that differs from a ported one by a single
attribute is a near-duplicate to skip (§1), not a take-over.


### 3. Repository layout — the ABAP ports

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
and [`STATUS.md`](../STATUS.md) carries the generated live ones (`Ports` row) with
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

The library split key is the **second-level namespace of the sample**
(`sap.m.sample.ContainerNoPadding` → `sap.m`), the same key
`generate-overview.mjs` / `generate-coverage.mjs` group by. It is deliberately
*not* the entity's namespace: that sample documents a `sap.ui.core` CSS-class
entity and still belongs to sap.m. New libraries get the next free number in
`scripts/lib-packages.mjs` plus a `package.devc.xml` with the matching CTEXT;
06–09 are pre-assigned but only created once a port lands in them.

**Both levels are derived, not chosen.** `scripts/lib-packages.mjs` computes the
whole path — the library from the sidecar's `sample`, the flavour from the
libraries the port touches, the release from whether the port needs a runtime
newer than 1.71 — and `validate-meta` fails when a file sits anywhere else,
naming the folder it belongs in. A port needs a newer runtime in two ways, and
both are committed facts, so the verdict is offline and deterministic:

- it **keeps a post-1.71 member** — always a `POST_171` deviation in the sidecar;
- its **control itself is post-1.71** — also a `POST_171` deviation, naming the
  control (§1; `generate-coverage.mjs` fails the port without it). Until
  2026-10-20 such a port could only exist as a `ui5/scope-exceptions.json`
  entry whose pinned `@since` `lib-packages.mjs` read; that path is gone with
  the scope change.

So **declaring the first `POST_171` deviation on a port moves it from
`src/01/<lib>/` to `src/02/<lib>/`** (and dropping the last one moves it back);
`scaffold.mjs` starts every fresh port in the `<= 1.71` half of its flavour,
which is where a port with no deviations belongs — except a port of a
post-1.71 control, which it scaffolds with that `POST_171` deviation straight
into `src/02`.

Below the library there is **no further level**: the former batch subpackages
`src/<NN>/b<nn>/` were flattened away on 2026-08-12, when the corpus stood at
67 packages for 365 ports — 20 of them holding a single class, most carrying
the CTEXT `faithful ports`. Those two numbers are the STATE THAT WAS
FLATTENED, not a current count; the live ones are in
[`STATUS.md`](../STATUS.md). A batch is a property of the generation run, not of the port,
so it stays where it belongs — in the port's `meta/<class>.json` as the `batch`
field. It is **not derivable from the path**; `scaffold.mjs` reads the next
batch number back from the sidecars of the library, across both of that
library's category folders. One batch is still one PR — see TRAINING.md for the
batch process — it is just not one package.

Because `FOLDER_LOGIC=PREFIX`, class names never encode the folder — moving a
class between folders needs no rename.

#### Every class stands alone — one sample, one snippet

**A class in this repository names no OTHER class of this repository.** A
sample is read and used as ONE snippet: a reader copies the single
`*.clas.abap` into a system, activates it, and it runs. That property is the
point of the corpus — not the line count — so nothing may be factored out of
a sample into a shared class, however often it repeats. Repetition across 125
ports is the intended shape.

Framework classes are the runtime and are not "another class":
`z2ui5_cl_ui5_view_builder` and the rest of abap2UI5 are installed before any
sample is. (The `z2ui5_cl_util*` classes are not among them since 2026-11-02:
they ship in abap2UI5-ext, and no port may depend on them.) The rule is about `z2ui5_cl_smpc_*` — the
classes this repository owns.

`pattern-lint`'s `standalone-class` gates it. One class is exempt, and only
one: the generated overview app `z2ui5_cl_smpc_app_000` (§7), whose whole
content is the list of the ports it launches — it is a launcher, not a sample
anybody copies.

> **Measured, once.** A shared mock-data provider (`z2ui5_cl_smpc_mock`,
> `products( )` returning the demo kit's `ProductCollection`) was built on
> 2026-09-12 and reverted the same day. It did what it promised — 15,256
> duplicated lines, 8.8 % of the corpus, collapsed into one class — and it
> cost each of its 58 consumers the only property that makes a sample worth
> shipping: none of the 58 could be copied out and run any more. Deduplication
> is not a goal here. Do not propose it again.

#### SAPUI5 — `src/03` collects, it does not port

**1:1 porting is for OpenUI5 only.** Every port in this repo rebuilds an
OpenUI5 demo kit sample against its archived original, and that is what the two
port folders (`src/01`, `src/02`) hold. A control that ships with SAPUI5 only
(`sap.suite.*`, `sap.viz.*`, `sap.gantt.*`, `sap.ndc`, `sap.ui.comp`,
`sap.ui.vbm`/`.vk`) cannot be ported that way, for one blunt reason: **there is
no original to rebuild against**. SAPUI5 is not on GitHub, and the public
`@sapui5/*` npm packages ship `src/` and nothing else — no `demokit/sample`
tree — so `ui5/<lib>/<Name>/` cannot be filled and `structural_diff` has
nothing to compare. (Trying to close that gap was reverted with this section:
the templates would have to come from the SDK web app, which no offline,
reproducible pipeline can rely on.)

**`src/03` is the answer instead: a collection, not a package of ports.** It
holds hand-written abap2UI5 samples for SAPUI5-only controls — how the control
is expressed with the framework, as orientation.

> **Which repository a SAPUI5-only control belongs in.** Being SAPUI5-only
> puts a control here *or* in
> [samples-stack](https://github.com/abap2UI5/samples-stack), and the question
> that decides it is **what the sample needs besides the runtime**:
>
> - it renders from a **bound ABAP table and nothing else** — a chart, a micro
>   chart, a network graph, a map, a barcode button — so the class is
>   self-contained and installable anywhere → **here, `src/03`**;
> - it needs a **system artefact**: OData metadata, an annotation, a CDS view,
>   a service binding, an RAP object, a launchpad → **samples-stack**, where a
>   sample may assume a backend and ships those artefacts with it.
>
> That is why every `sap.ui.comp` sample lives in `samples-stack/src/02`
> ("Smart Controls") and none here: a SmartTable / SmartFilterBar / SmartField
> reads its columns, its filters and its value help **from the service's
> metadata**, so with no OData service it has nothing to render. A
> `sap.ui.comp` XML namespace declared in a class here (app 012 declares
> `xmlns:fb`) is not a counter-example — a declared prefix is not a used
> control. `abap2ui5lint-collection.jsonc` named `sap.ui.comp` as part of this
> folder's scope until 2026-08-18; it was never true.

A knowledge store, so:

- **flat** (`src/03/<class>.clas.abap`), because there is no path to derive:
  no library level, and no `<= 1.71` / `> 1.71` split — that split is a porting
  concern about which runtime a *rebuild* needs. The `src/04` that was the
  SAPUI5 `> 1.71` port category was deleted with it, and the folder name is
  taken again since 2026-09-13, by the demo apps (next section) — a category
  number in `lib-packages.mjs` and a top-level folder are two different
  things, and only ports are filed by category;
- **no `meta/<class>.json` sidecar, no `ui5/` template, no coverage row.** The
  AI machinery does not touch it and must not: `validate-meta`'s port detector
  matches `src/<cc>/<ll>/` (two numeric levels), and `structural_diff`,
  `data_fidelity`, `view_gates`, the overview app and the coverage tables are
  all sidecar-driven. A class here is invisible to every one of them **by
  construction**, not by an exclusion list that could rot;
- **the VIEW check is not part of that**, and `npm run check:collection` is it
  (`abap2ui5lint-collection.jsonc`, run in `view-gates.yaml` and in `gates:full`).
  Being outside the *port* machinery is a decision about `structural_diff` and
  friends; whether the view a class builds is one UI5 can load is a question
  that applies to every abap2UI5 class in the repository, exactly as `abaplint`
  and `pattern-lint` do. Property gate only — the render gate serves the
  OpenUI5 runtime and these controls ship with SAPUI5 alone, so there is no
  build that could load them. The 1.71 rules run as **hints** here (a
  collection sample is not a port and the §3 split does not apply) and the
  demo-kit hyperlink is exempt from `commercial-ui5-host` for the same reason
  the assets are exempt from `data_fidelity`;
- **classes are `z2ui5_cl_smpc_sapui5_<nnn>`**, in the samples style (dispatch
  inline on `CASE client->get_event( ).`). They were written on the framework's
  own `z2ui5_cl_xml_view` and were **migrated to `z2ui5_cl_ui5_view_builder` on
  2026-08-15**: `z2ui5_cl_xml_view` is legacy that left abap2UI5 for abap2UI5-ext and abap2UI5's
  own removal plan wants gone, these 14 were the last classes anywhere in the
  ecosystem still using it, and — the reason that decided it — *no view check
  can read it*. The linter reconstructs the current builder and answered
  "no checkable app classes under src/03"; the collection was the only ABAP in
  this repository nothing looked at;
- **ABAP hygiene still applies.** `abaplint` and `pattern-lint` walk all of
  `src/`, and the collection is held to them like any other ABAP in this repo:
  no commented-out code, `ty_`/`ty_s_`/`ty_t_` types, explicit `EMPTY KEY`, no
  dead event wires. The samples came in with 52 such findings; they were fixed,
  not suppressed;
- **each class carries an ABAP Doc header** naming the control, why it is
  collected rather than ported, and its SAPUI5 demo kit link. A **deprecated**
  control says so there — it is collected as a record of the control, never as
  a recommendation (`RadialMicroChart` @1.135, both `sap.gantt` @1.64).

Assets are the one place the collection diverges from a repo rule on purpose:
`data_fidelity` forbids a non-OpenUI5 host for a *port*'s assets (§6), and the
SAPUI5 samples legitimately load their images from `ui5.sap.com/test-resources`
— there is no OpenUI5 equivalent. The gate never sees them (no sidecar), which
is the correct outcome, not a loophole.

`scripts/scope-of.mjs` reports a SAPUI5-only control as
`OUT_OF_SCOPE (SAPUI5-only library — no 1:1 port, collect it in src/03 instead)`
plus its release facts, and reads them from the pinned `@sapui5/*` packages
(eight of them, held at the exact version of the `@openui5/*` pins by
`check-pins.mjs`) — so a control's `@since` / `@deprecated` is still
answerable offline and reproducibly, which is what decides whether collecting it
is worth it at all.

#### `src/04` — the demo apps

The demo kit shows two kinds of thing, and the second one has nothing to do
with a control. A **sample** is one control in one view — the 742 this
repository counts coverage over. A **demo app** is a whole application:
Shopping Cart, Manage Products, Browse Orders, Shop Administration Tool,
listed on <https://sdk.openui5.org/demoapps>, eight of them in OpenUI5 (plus
three hosted outside it). They have routers, several views, a model layer and
an OData mock server, and answer a question the ports cannot: **can a whole
UI5 application be built with abap2UI5, and what does it cost.**

`src/04` holds those rebuilds. **One class per app**, flat
(`src/04/z2ui5_cl_smpc_demo_<nnn>.clas.abap`), because an app is one snippet a
reader copies and runs, exactly like every other class here (§3, "Every class
stands alone") — the original's ten controllers are ten methods, not ten
classes.

Sidecar-less, and for a structural reason rather than convenience: `meta/` is
keyed on a demo kit SAMPLE (`sap.m.sample.X`), which is also what
`structural_diff`, `data_fidelity`, `api.md`, the coverage figures and the
overview app's ports table are keyed on. A demo app has no sample id, no
single control and no single original view, so there is nothing for any of
them to compare against or count. `validate-meta`'s port detector matches `src/<cc>/<ll>/`
(two numeric levels), so a flat `src/04` is outside all of it **by
construction**, like `src/03`.

What a sidecar would have carried lives in two places instead:

- **`ui5/demoapps.json`** — the snapshot of what the demo kit says about each
  app (name, description, category, upstream folder), written by
  `npm run demoapps -- --openui5 <checkout>` from the same `docuindex.json`
  files the sample descriptions come from, plus two blocks this repository
  owns: `ports`, mapping each class to the app it rebuilds and its
  `evidence` (the same shape a sidecar carries, §5),
  and `skipped`, recording per app WHY it is deliberately not rebuilt — an
  app in neither is simply not done yet. `generate-summary`,
  `generate-origin`, `generate-samples-md`, `generate-catalogue` and
  `generate-overview` read it — the overview app lists the demo apps in a
  small table of its own, above the ports (`buildDemoApps` in
  `scripts/lib/overview-model.mjs`);
  an unmapped class in `src/04` FAILS them rather than being skipped, and
  SAMPLES.md prints the `skipped` reasons under the demo-app table, so the
  scope of the package is visible where its contents are.
- **the class's own ABAP Doc header** — every deviation from the original,
  named and reasoned, where a port would write a typed `deviations` entry.
  A demo app deviates by design (no router, no browser-side model layer, no
  mock server), so this list is the honest part of the rebuild and belongs
  where a reader in ADT sees it.

The archive is `ui5/demoapps/<library>/<app folder>/` — the original webapp
held verbatim, binaries left out (see its README).

**The 1.71 floor is a hard error here**, not a hint as in `src/03`: these are
OpenUI5 rebuilds that install wherever the `src/01` ports install, so where the
original uses something newer (the `IllustratedMessage` @1.98 four of the demo
apps show as their empty state) the rebuild uses the 1.71 equivalent and the
header says so. The view check is `npm run check:apps`
(`abap2ui5lint-apps.jsonc`, in `view-gates.yaml` and `gates:full`), and it is
the one config here with the **render gate on**: an app builds several pages in
one document, most of them from state that is still initial at startup, and the
first run proved the point — an empty `state` on the object page's
`ObjectNumber`, which an enum-typed property rejects outright, took the whole
view down.

The e2e harness boots them as well, since 2026-09-14. It used to be purely
sidecar-driven — it walks `meta/*.json`, and a demo app has no sidecar — so
nothing ever ran these five in a browser and the render gate stood in for it.
That gate reconstructs a view; it cannot see a value BAKED INTO the XML that no
round-trip ever updates, and six of those had collected across the apps: a team
calendar that stayed on screen beside the member's, a filter info bar that never
appeared, a search-result list that held its rows invisibly, a "Discontinued"
status decided at startup for a product nobody had opened, two cart buttons out
of step with the column they toggle. A seventh only a browser could find: every
`SingleSelectMaster` list in the cart app hung its navigation on the ITEM's
`press`, which `ListItemBase.ontap` never fires in that mode — so no product
could be opened by clicking it.

`scripts/e2e-smoke.mjs` takes the class list from **`ui5/demoapps.json`'s
`ports` block** — the registry that already maps each class to the app it
rebuilds, and which already fails the generators for an unmapped class in
`src/04` — so a new demo app is covered the moment it is mapped. They ride with
shard 1, like the overview app, and take a `meta/interactions/<class>.mjs`
module like every port (`validate-meta` accepts those five keys for the same
reason: the registry names them). `scripts/e2e-changed.mjs` maps a change under
`src/04/`, in one of those modules, or to `ui5/demoapps.json` itself, so the PR
job runs them too.


### 4. The `ui5/` folder — original templates

Every port's source template is collected under `ui5/`. **The template folder is
named after the sample**, filed by source library:

```
ui5/<library>/<SampleName>/   ← original Component.js, *.view.xml,
                                  manifest.json, controllers, resources
```

The join key between a port (`src/`) and its template is `meta/<class>.json` →
`sample`. Only **ported** samples are archived: each generation batch copies
its samples over from the OpenUI5 checkout when the batch is generated — the
full sample universe is not mirrored here. Templates are held verbatim — never
edited to fit ABAP; that is the generator's job. `ui5/` is the generator's
local input store; the `api.md` **Sample** column links to the sample's
source in the upstream
[OpenUI5 repository](https://github.com/SAP/openui5), not to this copy (§7).

**The archive is dated and watched.** `ui5/archive-lock.json` names, per
archived unit (a sample folder, a `mock/` file, a demo app), the OpenUI5
commit whose tree the archive equals and a digest of the archived files;
`ui5/drift.json` lists the units OpenUI5 has edited since. Both are written by
`scripts/check-upstream-drift.mjs` and nothing else:

- **Offline, in `npm run gates`** (no arguments): every unit has a lock entry
  and its digest matches the files on disk — so an archived file that was
  edited by hand fails, and so does a sample archived without a lock
  (`scaffold.mjs` writes the entry from the checkout it copies from).
- **Against a checkout** (`--openui5 <dir>`, weekly in `generate-result`): it
  rewrites `ui5/drift.json`, and the `STATUS.md` state block prints the counts.
  **Drift is advisory** — a port is green against its *archived* original; the
  file is the worklist for re-reading a port against today's. An archive
  edited after it was locked is not re-locked: the run reports it and exits 1,
  unless the files equal an upstream commit.
- **`--impact`** (with `--openui5`) sorts the list by what the drift does to
  the port. A copy of the tree gets today's originals laid over the archive
  and `structural_diff`, `data_fidelity` and `view_gates` (no render) run
  over it; each drifted unit then carries `impact`: **`fail`** with the port
  and the gate - the port no longer matches today's original and has to
  change or declare the difference - or **`pass`**: the gates read no
  difference, so what moved is something they do not read (a controller's
  logic, a text, a comment) and the port needs a re-read, not a fix. A gate
  that crashes ends the run instead of counting as `pass`. Mock
  data is laid over in a pass of its own. `--list [fail|pass]` prints the
  worklist offline.
- **A file copied from a sibling sample** (`copies` in the lock, e.g. the
  `ProductSet.json` of `sap.ui.table/OData`) is compared with the sibling's
  file, and no refresh deletes it.
- **`--refresh safe`** takes upstream's files for the units in which nothing
  carries a change a port would have to follow: `manifest.json` /
  `Component.js` moved (they describe a sample; no port rebuilds them), or a
  view, fragment or controller differs in comments and unread whitespace
  only. The second is decided on tokens, not by eye
  (`scripts/lib/cosmetic-diff.mjs`): attribute values and string, template
  and regex literals are compared exactly, and anything the tokenizer is not
  sure how to read counts as a difference. Such a file is marked
  `"cosmetic": true` in `drift.json`. **`--refresh <unit>` is a statement
  that the port was re-read against the new original** — `structural_diff`
  and `data_fidelity` staying green does not say so: they judge structure and
  seeded data, not a changed label or a controller's logic.
- `api.md` and the overview app link a ported sample's source **at the locked
  commit**, not at `master`: the original to read a port against is the one
  it was rebuilt from.

**`ui5/` is Apache-2.0, not MIT.** The archived files are OpenUI5's, and
Apache 2.0 requires the licence text to travel with them: `ui5/LICENSE`
(verbatim from OpenUI5) and the "Licence" section of `ui5/README.md` must
stay, and so must the README's License section that names the ports as
derivative works. Archive only what OpenUI5's `REUSE.toml` licenses as
Apache-2.0 — a file under one of its third-party annotations (any
`thirdparty/` folder, `sap.ui.mdc`'s ChartJS sample) carries a different
licence and needs its own line in that section before it is copied in. **SAPUI5 is not
open source**: nothing from the SAPUI5 demo kit is ever copied into this
repository — `src/03` stays hand-written and only links to it.

Archive **everything** the sample's `manifest.json` lists under `sap.ui5 >
config > sample > files` (resolving `../<OtherSample>/` references), or fidelity
cannot be verified offline — app 022 was missing its controller and table for a
while. Shared demo kit mock data (`sap/ui/demo/mock/*.json`) is snapshotted once
under `ui5/mock/` (see its README for provenance); upstream it lives in the
[UI5/openui5](https://github.com/UI5/openui5) repository (the SAP/openui5 URLs
redirect) at `src/sap.ui.documentation/test/sap/ui/documentation/sdk/`.

**Exception — the `sap.uxap` `SharedBlocks` templates stay unarchived.** The
uxap manifests **over-list**: they name the whole `../SharedBlocks/` set
regardless of what the view actually instantiates. `structural-diff` resolves
manifest-listed `../<OtherSample>/*.view.xml` paths, so archiving
`ui5/sap.uxap/SharedBlocks/` feeds it block views the sample never renders and
it then demands phantom controls (`layout:Grid`/`GridData`/`VerticalLayout`)
from correct ports. So uxap block templates stay out of `ui5/`, and the
BlockBase inlining is declared in each sidecar instead
(apps 161/187/188/217/258–263). `scripts/check-archive.mjs` gates the rule — reading
all THREE ways a sample declares a file (`sample.files`, `resources.css`, and
the old Component.js `includes`, which exactly one sample still uses and whose
stylesheet was missing because of it) — and knows the exception: a file listed inside the sample's own folder and missing
from disk is an ERROR (with `scripts/archive-absent.json` for the handful that
were never served), while a `../<Shared*>/` reference is counted and reported,
never failed — so the size of this exception stays visible without anyone being
told to backfill it.


### 7. Coverage & overview — always (re)generated

Six artefacts are generated, never hand-edited — edit the scripts instead:
the `README.md` coverage block, the `STATUS.md` state block, `api.md`,
`SAMPLES.md`, `catalogue.json`, and the
in-system overview app `src/z2ui5_cl_smpc_app_000.clas.*`. They regenerate
as part of `npm run gates` (or via the individual `generate-*.mjs` scripts)
and must leave `git diff` clean before every commit — the `meta_valid` CI job
enforces exactly that. The full spec (overview app columns and behaviour, the
`ui5/universe.json` + `ui5/openui5-entities.json` snapshots, api.md link
targets, the weekly `generate-result` workflow, gap-free renumbering) is in
**`.claude/skills/regenerate-artefacts/SKILL.md`** — read it before touching a
generator, a generated file, or the sidecar shape they read.

`api.md` and `SAMPLES.md` answer different questions and both are needed.
`api.md` is COVERAGE — one row per demo kit sample including the ~300 that are
not ported, keyed by control, built to show what is missing. `SAMPLES.md` is
the CATALOGUE — one row per port with the sentence that says what it shows,
grouped by UI5 library, for somebody asking "is there a port for X".

**`catalogue.json`** is the same catalogue for a MACHINE
(`scripts/generate-catalogue.mjs`): one JSON entry per port — class, path,
category, library, demo kit sample id, entity, status, deviation types,
summary, keywords — joined from the sidecars and the class scan, plus a
top-level block saying what this repository is and naming the
`Z2UI5_CL_SMPC_*` vs `Z2UI5_CL_SMP_*` class-name trap for a tool that has
seen abap2UI5/samples. It carries only committed facts — no linter pass, so
it is offline, deterministic and gated by the same regenerate-and-diff as the
other five. Keep it that way: the derived view facts live next door.

**`catalogue-derived.json`** is next door
(`scripts/generate-derived.mjs`): what the LINTER knows about each port,
keyed by `class` so a consumer joins it onto `catalogue.json`. It answers the
two questions the sidecars cannot — *"my system runs 1.84, which of these
render on it"* (`minUi5`, the highest `since` of the linter's `*-too-new` findings and the sidecar's POST_171 deviations, and
`needs` naming what made it that release) and *"which ports use `sap.m.Table`
at all"* (`controls`, every type the port BUILDS, as indices into one
dictionary) — plus the demo kit's description paragraph, which is the prose a
free-text search actually matches on.

Which UI5 library each control ships in is deliberately NOT in there. That is
one taxonomy question, and answering it in three sample repositories would be
three copies of a prefix table that drift; the consumer that needs it — the
playground's catalogue, which has to decide "does this render on the build I
carry" anyway — owns the mapping. `libraryOf` stays here for `catalogue.json`'s
`library`, which is a different question: the one library a port's `entity` is
filed under.

Why two files and not one: everything a port carries that is committed fact is
in `catalogue.json` already, and repeating those eight fields would mean 636
ports written twice, two ~500 KB files diffing on every port PR, and a second
place for them to be wrong. Split, the derived half is 258 KB. Both are
generated from one scan of one tree in one `npm run gates`, so they cannot
disagree about which ports exist.

It IS committed, unlike the `web/search/apps.json` it replaced. That file was
regenerated on every Pages deploy because the site serving it was in this
repository; the catalogue is published from the playground now, over all three
sample repositories, and builds its index by fetching this file from
`raw.githubusercontent.com` — which serves committed files only. The linter
run moved with it, from every deploy to `meta-valid`, where it is seven
seconds on an install that was already paid for.

`SAMPLES.md` is written from the classes and their sidecars — the row title is
`**<entity>** — <demo kit sample name>` (the sidecar's `entity`, then the name
from `ui5/descriptions.json` where it says more than the control does; the
DESCRIPT head is NOT the title, because the scaffolder default puts only the
library there), the sentence is `" @summary`, the small type `" @keywords` —
and its **row shape is a contract, not a layout**:
`abap2UI5/samples` and `abap2UI5/samples-stack` render the identical shape and
one parser reads all three (`abap2UI5/mcp-server`, the `examples` tool). Change it
here and you change it for them. The one extension this repository makes is the
trailing evidence block per row (`<br><sub>✓ live 2026-07-20 · e2e interaction
· n deviations</sub>`, from the sidecar's `evidence`) — safe because that parser
reads the blocks as a group, takes the FIRST `<sub>` as the keywords and
ignores blocks it does not know; the marker therefore always sits AFTER the
keywords block (the generator enforces that ordering — keep it).


### Metadata: what goes on the class, and what goes beside it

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

#### Why the first three are not in a sidecar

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

#### Why the rest is not on the class

A deviation note with three paragraphs and a verification date is not a
property of the class; it is a log entry about a process, usually written by a
test run rather than by an author. Putting it in a `"` comment would bloat the
source and would still be worse structured than JSON. That belongs beside the
class, and the sidecar is right for it.

#### In this repository

`" @keywords` is **generated**, not written: `npm run keywords` derives it from
`meta/<class>.json`'s `entity`, the class `DESCRIPT` and the controls the port
actually builds, and `npm run check:keywords` holds it to those sources.

`" @origin` is this repository's **fourth header line**, on the class rather
than in the sidecar for the three reasons the shared table gives above: where
the port came from and whether a human ever saw it run are the two questions a
reader IN THE SYSTEM asks, and the sidecar that holds the answer never arrives
there. (It is not in the shared table because only a port has an origin —
`samples` and `samples-stack` write no such line.)

It is **generated** from the sidecar alone: `npm run origin` writes
`" @origin <sample> - <demo kit page> (evidence: live <date> - … | read <date> - … | none - …)`
under the summary line of every port — with `; code changed since` when the
class is no longer the code the evidence was taken on — and
`npm run check:origin` holds it to `meta/<class>.json`. The SAPUI5-only collection in `src/03` has no sidecar, so
its `" @origin` line is written by hand (docs/conventions.md) and the generator
neither writes nor checks it; the overview app writes its own header. Until this line existed, 15
of 637 ports named their original anywhere in the source, and none said
whether it had been run - the 208 machine-written ports read exactly like the
59 that had been tried in a system to somebody copying a class out of ADT.

`" @summary` is **fetched**, not written. The sentence the demo kit prints
under a sample title says what the sample demonstrates, and it was never in
this repository: it lives in the OpenUI5 sources in
`src/<lib>/test/**/demokit/docuindex.json`, not in the per-sample
`manifest.json` that [`ui5/`](../ui5/) archives. So:

| | |
|---|---|
| `npm run descriptions -- --openui5 <checkout>` | snapshots all 793 demo kit descriptions into [`ui5/descriptions.json`](../ui5/descriptions.json), with the OpenUI5 commit they came from |
| `npm run summary` | writes them onto the classes — the split is printed by the run itself (`617 from the demo kit, 5 written by hand, 14 derived`, 2026-08-28) rather than retyped here, since it moves with every batch; the derived ones are the SAPUI5-only collection in `src/03`, which has no upstream sample |
| `npm run check:summary` | holds every line to the snapshot |

A snapshot rather than a live read, for the same reason `ui5/` archives the
sample sources: a port batch and a CI run both have to work without a 43k-file
OpenUI5 checkout, and an upstream edit must show up as a diff somebody reads
rather than silently rewrite 400 class files.

A handful of samples the demo kit does not describe — shared "base" pages that
are not samples of their own, and one whose upstream description is empty —
sit in the snapshot's `written` block, each with a `why`. The block only ever
shrinks by itself: app 611's entry said the demo kit did not carry
`CalendarAriaHasPopup` *yet*, and the 2026-08-28 snapshot refresh retired it. A port that matches none of the
sources **fails** `check:summary` instead of being skipped: the point is that a
new undescribed sample gets noticed.

The generated overview app is the exception to both generators: it writes its
own `@keywords` / `@summary` (in `scripts/generate-overview.mjs`), and the two
generators skip it by name — two generators writing one file would fight, and
whichever ran last would turn the other's drift gate red.

#### The test, when a new field turns up

Ask: *would this still be true if nobody ever ran a check again?* If yes it
describes the sample and belongs on the class. If it only became true because
somebody did something, it belongs in the sidecar.

## Developer tooling (from AGENTS §6)

`npm run scaffold -- <sample> [flags]` archives the template, picks the app
number/batch and writes the class stub + sidecar (without the `--` npm keeps
the flags for itself); `npm run json-to-abap` turns a JSON mock
array into a typed ABAP `VALUE #( )` literal. Usage, flags, the `OPENUI5_SRC`
sparse-clone recipe and the type-inference rules are in
**`.claude/skills/scaffold-a-port/SKILL.md`**.

`npm run form-family <dir> <class> <sample> <out>`
(`scripts/form-family-to-abap.mjs`) rebuilds ONE sample of the sap.ui.layout
Form/SimpleForm display-vs-change family (apps 312..337). Those 26 samples
share one `Page.controller.js`, so the port shape is fixed and only the
fragment bodies differ. It is deliberately narrow — it knows that controller,
its supplier fields and its event names, and throws on anything else rather
than guessing; the output is reviewed and its sidecar written by hand, exactly
like a hand-written port. Regenerating 312..337 with it is byte-identical
below the two generated header lines (`npm run keywords` / `npm run summary`
write those) — **re-verify that after any corpus-wide sweep**, because the
emitter does not move with one: between 2026-08-16 and 2026-08-21 it had
silently rotted through four of them and emitted `open( )`/`leaf( )`, builder
methods that no longer exist, so this sentence was pointing at a class that
could not activate.

Artefact regeneration is automated by the tracked **`.githooks/pre-commit`**
hook: on every commit it regenerates the overview app, the coverage docs and
the STATUS.md state block and stages them, so they never drift from `meta/`
(which the `meta_valid` CI job enforces on PRs). It is enabled once per clone
with **`npm run setup-hooks`** (`git config core.hooksPath .githooks`). It is
an explicit step on purpose: `npm ci` / `npm install` no longer rewrite a
contributor's git configuration through a `prepare` script.

## Why `scripts/generate-overview.mjs` is no longer a "grep it, never read it" file

`scripts/generate-overview.mjs` used to be on that list at 1477 lines, and
being on it was the problem rather than the mitigation: it mixed the src walk,
an OpenUI5 entity probe, version comparison, column-width maths, ABAP
statement-size budgeting, text hoisting and the whole emitted class. It is a
82-line pipeline since 2026-08-28 — read it whole — over three modules that
are each about one thing: `scripts/lib/overview-openui5.mjs` (the membership
oracle and its snapshot check), `scripts/lib/overview-model.mjs` (one row per
port, joined from the sidecars, the universe and the port's own ABAP) and
`scripts/lib/overview-emit.mjs` (everything that knows what ABAP looks like).
The emitter is still ~1450 lines and most of that is the emitted class itself;
its code sits at column 0 inside the function on purpose, because re-indenting
a template literal changes the ABAP it emits.
