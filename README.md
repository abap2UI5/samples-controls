![ABAP NW 7.02 to ABAP Cloud](https://img.shields.io/badge/ABAP-NW%207.02%20%E2%86%92%20Cloud-blue)
[![namespace](https://img.shields.io/badge/namespace-z2ui5__cl__smpc-blue)](abaplint.jsonc)
[![dependency](https://img.shields.io/badge/dependency-abap2UI5-blue)](https://github.com/abap2UI5/abap2UI5)
[![abap2UI5](https://img.shields.io/endpoint?url=https%3A%2F%2Fraw.githubusercontent.com%2Fabap2UI5%2Fsamples-controls%2Fbadges%2Fabap2ui5.json)](#coverage)
[![AI-ready: llms.txt · skills · MCP](https://img.shields.io/badge/AI--ready-llms.txt%20%C2%B7%20skills%20%C2%B7%20MCP-blue)](https://abap2ui5.github.io/docs/get_started/ai.html)
<br>
<br>
[![abap-standard](https://github.com/abap2UI5/samples-controls/actions/workflows/abap-standard.yaml/badge.svg)](https://github.com/abap2UI5/samples-controls/actions/workflows/abap-standard.yaml)
[![abap-cloud](https://github.com/abap2UI5/samples-controls/actions/workflows/abap-cloud.yaml/badge.svg)](https://github.com/abap2UI5/samples-controls/actions/workflows/abap-cloud.yaml)
[![abap-702](https://github.com/abap2UI5/samples-controls/actions/workflows/abap-702.yaml/badge.svg)](https://github.com/abap2UI5/samples-controls/actions/workflows/abap-702.yaml)
<br>
[![check-abap2UI5](https://img.shields.io/endpoint?url=https%3A%2F%2Fraw.githubusercontent.com%2Fabap2UI5%2Fsamples-controls%2Fbadges%2Fcheck-abap2ui5.json)](https://github.com/abap2UI5/samples-controls/actions/workflows/view-gates.yaml)
[![structural-diff](https://github.com/abap2UI5/samples-controls/actions/workflows/structural-diff.yaml/badge.svg)](https://github.com/abap2UI5/samples-controls/actions/workflows/structural-diff.yaml)
[![e2e-nightly](https://github.com/abap2UI5/samples-controls/actions/workflows/e2e-nightly.yaml/badge.svg)](https://github.com/abap2UI5/samples-controls/actions/workflows/e2e-nightly.yaml)

# abap2UI5 — samples-controls

**Learn how to use every UI5 control in ABAP — the UI5 Demo Kit rebuilt with
abap2UI5.**

You know the drill from the [UI5 Demo Kit](https://sdk.openui5.org): pick a
control, open its sample, copy the pattern. This repository brings that
experience to ABAP — the official demo kit samples of ten UI5 libraries
(`sap.m`, `sap.f`, `sap.ui.core`, `sap.ui.layout`, `sap.ui.table`,
`sap.ui.unified`, `sap.uxap`, `sap.tnt`, `sap.ui.codeeditor`,
`sap.ui.integration`), rebuilt 1:1 as ready-to-run abap2UI5 apps. Wondering
how to express a control in ABAP? Its sample is already here — or on its way.

#### Try it in 60 seconds

1. Install [abap2UI5](https://github.com/abap2UI5/abap2UI5).
2. Pull this repository with [abapGit](https://abapgit.org) — one of two
   branches:
   - **`core`** for a quick start: `src/01` only, the ports for OpenUI5
     ≤ 1.71 that every system renders, and an overview app that lists exactly
     those. Rebuilt from `main` on every push; standard ABAP.
   - **`main`** for everything — expect the activation to take a few minutes.

   Both install the same class names, so switch the branch in abapGit rather
   than installing both. What arrives from `main`:
   **one class per sample or app, in four folders** — `src/01` (the ports for
   OpenUI5 ≤ 1.71, what every system renders), `src/02` (the ports that need
   a UI5 runtime newer than 1.71: they install and activate on any release,
   and on an older UI5 the newer control simply does not render), `src/03`
   (the SAPUI5-only collection, which needs a SAPUI5 bootstrap) and `src/04`
   (the demo kit's own [demo apps](https://sdk.openui5.org/demoapps) — whole
   applications, one class each); the live counts are in
   [STATUS.md](STATUS.md). ABAP-wise every
   class is Cloud-ready and runs from NetWeaver 7.02 on, see
   [Compatibility](#compatibility). There are no per-library branches
   (unlike [samples-stack](https://github.com/abap2UI5/samples-stack), which
   ships one branch per package) — `core` is the one smaller cut.
3. Start **`z2ui5_cl_smpc_app_000`** — every sample in one searchable
   table: each row links the original UI5 sample and its ABAP rebuild, and
   one click starts the app right in your system.

No ABAP system at hand? Open the
[sample catalogue](https://abap2ui5.github.io/browser-playground/samples/) — every port
here, every sample of the other two repositories, filtered by control or by the
UI5 release your system runs, each one a click from its source and from running
in the browser playground.

Building with an AI coding agent? The
[AI page](https://abap2ui5.github.io/docs/get_started/ai.html) of the
documentation sets up the skills and the
[MCP server](https://github.com/abap2UI5/mcp-server) — whose sample search
covers every port here. In Claude Code it is two commands:
`/plugin marketplace add abap2UI5/abap2UI5`, then
`/plugin install abap2ui5@abap2ui5`.

#### The learning path

This repository is step 2 of 3 — the control reference of the abap2UI5 sample
family:

|      | Repository | What you learn | Where to start |
|------|------------|----------------|----------------|
| 1️⃣ | [**samples**](https://github.com/abap2UI5/samples) | **the abap2UI5 basics** — bindings, events, popups, navigation, complete apps | run `Z2UI5_CL_SMP_APP_000` |
| 2️⃣ | **samples-controls** — 📍 *you are here* | **how to use every UI5 control** — the UI5 Demo Kit rebuilt with abap2UI5 | run `z2ui5_cl_smpc_app_000` |
| 3️⃣ | [**samples-stack**](https://github.com/abap2UI5/samples-stack) | **how abap2UI5 plays with your stack** — OData, RAP, WebSockets, the Fiori Launchpad and more | pick your technology in its package table |

#### Not only controls — the demo apps

`src/04` answers the question the control samples cannot: **can a whole UI5
application be built with abap2UI5?** The demo kit's own demo apps — Manage
Products, Browse Orders, the Shopping Cart — are rebuilt there, one class per
app, router and all. Each class header names what its rebuild does differently
from the original and why, so the cost of the answer is on the page next to
the answer. The list is in [SAMPLES.md](SAMPLES.md#ui5-demo-apps--src04);
the originals are archived under [`ui5/demoapps/`](ui5/demoapps).

#### Learn by comparing

Every port keeps the structure of its original, so the two read side by side:
the UI5 original (JS/XML) in [`ui5/`](ui5), the ABAP rebuild in [`src/`](src),
and [api.md](api.md) as the full index — one row per demo kit sample, with
links to both. The most effective way to learn a control: open its demo kit
sample and its ABAP class next to each other and compare line by line.

<details>
<summary><b>How this repository is built</b> — the generation pipeline</summary>
<br>

This repository is generated and gated by an AI coding agent: from every
official demo kit sample of the covered libraries whose control is **not
deprecated** (legacy-free ready), it builds an
abap2UI5 app — exposing the **functional gaps** between what UI5 offers and
what abap2UI5 can already express, so they can be closed. Deprecated controls
are listed as out of scope; a control newer than UI5 1.71 is ported into
`src/02`. The pipeline:

1. **Read** — clone [OpenUI5](https://github.com/SAP/openui5) and scan every
   demo kit sample of the covered libraries
   (`src/<library>/test/<library path>/demokit/sample/<Name>/`, second segment
   with dots as slashes, e.g. `src/sap.tnt/test/sap/tnt/…`).
2. **Generate** — rebuild each sample 1:1 as an abap2UI5 app (`z2ui5_if_app`),
   filed under `src/<category>/<library>` (`src/01/01` = OpenUI5 ≤ 1.71, `sap.m`
   — see AGENTS §3); both levels are derived from the port's `meta/` sidecar.
3. **Store templates** — keep the original UI5 JS/XML templates in
   [`ui5/`](ui5), one folder per sample — only ported samples are archived;
   each batch copies its samples over from the OpenUI5 checkout.
4. **Report** — regenerate the [coverage](#coverage) tables and the in-system
   overview app. In api.md, `—` marks an in-scope sample not yet ported (the
   backlog) and `✗` an out-of-scope one (deprecated control, or not an app view).

Nothing graduates out of here. Since 2026-08-12 this repository is the home of
the demo kit rebuilds (AGENTS.md §1) — a port that was run live stays here; it
is not handed off. Only two kinds of control sample live in the
hand-maintained [abap2UI5/samples](https://github.com/abap2UI5/samples)
repository instead: a **1.71-safe variant** of a sample whose port here has to
declare `POST_171` (that repo is downported to 7.02), and a **free-style
control demo** with no single demo kit original.

The **generation prompt** the porting agent is given — the condensed form of
the porting recipe — is `scripts/generation-prompt.txt`. It is the single
source: AGENTS.md §5 says when to change it, the `port-a-sample` guide is its
authoritative long form, and abap2UI5's
[mcp-server](https://github.com/abap2UI5/mcp-server) serves that same file as
its `generation_rules` rulebook.

Ports are filed by **what a system needs to run them**, then by library:
`src/01` (OpenUI5 ≤ 1.71 — the portable half), `src/02` (needs a UI5 runtime
newer than 1.71) and, under each, one package per library (`01` = `sap.m`,
`02` = `sap.ui.*`, `03` = `sap.uxap`, `04` = `sap.f`, `05` = `sap.tnt`).
`src/03` is flat and is not ports at all: it collects hand-written samples for
SAPUI5-only controls, which have no OpenUI5 original to rebuild against. Both
levels are derived from the port's `meta/` sidecar, never chosen — see AGENTS
§3 for the folder tables. The generation/review batch a port came from is
recorded in its `meta/<class>.json`, not in the tree. This repository publishes
no page of its own any more: the searchable catalogue over all three sample
repositories lives in the
[playground](https://abap2ui5.github.io/browser-playground/samples/) and is built from
[`catalogue-derived.json`](catalogue-derived.json); see
[`web/README.md`](web/README.md) for what went where.

#### Repo map

| File | What it is |
|------|------------|
| [`AGENTS.md`](AGENTS.md) | The complete generation rulebook (conventions, skeleton, gates) — [`CLAUDE.md`](CLAUDE.md) points here |
| [`CONTRIBUTING.md`](CONTRIBUTING.md) | How to change a generated repository: what not to hand-edit, and the commands CI runs |
| [`CAPABILITIES.md`](CAPABILITIES.md) | What abap2UI5 can express — each entry backed by a proving port or a source-verified trace |
| [`TRAINING.md`](TRAINING.md) | The improvement loop: batches, evidence, the hold-out probe, reference repositories |
| [`STATUS.md`](STATUS.md) | Generated point-in-time state + the open findings backlog |
| [`E2E.md`](E2E.md) | How to run and debug the Playwright e2e smoke against the real transpiled backend |
| [`SAMPLES.md`](SAMPLES.md) | The catalogue: every port with what it shows, grouped by UI5 library — the same page shape as [samples](https://github.com/abap2UI5/samples/blob/main/SAMPLES.md) and [samples-stack](https://github.com/abap2UI5/samples-stack/blob/main/SAMPLES.md) |
| [`api.md`](api.md) | One row per demo kit sample: ported, backlog, or out of scope |
| [`meta/`](meta) | One sidecar per port — the original it rebuilds, the evidence that somebody read or ran it, typed deviations |
| [`ui5/`](ui5) | The archived original demo kit template of every ported sample — each locked to the OpenUI5 commit it was taken from, with the ones upstream has edited since listed in `ui5/drift.json` — plus the scope/universe snapshots the coverage is computed from |
| [`scripts/`](scripts) | The generators and the gates — one script per CI job, plus `generation-prompt.txt`, the porting agent's prompt |
| [`catalogue.json`](catalogue.json), [`catalogue-derived.json`](catalogue-derived.json) | The machine-readable index: the tree's facts, and what the linter knows about each port (controls built, minimum UI5 release) — joined on `class`, and what the catalogue page is built from |
| [`docs/history.md`](docs/history.md) | The chronological journal — batches, probes, audits, one section per event |
| [`docs/upstream-requests.md`](docs/upstream-requests.md) | The record of what porting asked the framework for — implemented and declined. Open requests live in [`backlog/`](https://github.com/abap2UI5/abap2UI5/tree/main/backlog) in abap2UI5, where the whole ecosystem's upstream backlog is |
| [mcp-server](https://github.com/abap2UI5/mcp-server) | MCP server for AI coding agents — capability queries, view validation, deploy, headless run + screenshot on this repo's infrastructure (separate repository) |
| [abap2UI5-linter](https://github.com/abap2UI5/linter) | The view gates as standalone CLI, library and GitHub Action — extracted from this repo and now used BY it (`scripts/view-gates.mjs`) |

</details>

## Compatibility

Every app is ABAP Cloud ready and downportable to 7.02. In detail, every app:

* uses **no deprecated control** (legacy-free ready) — the few ports outside
  that rule are maintainer decisions, recorded in
  [`ui5/scope-exceptions.json`](ui5/scope-exceptions.json) and listed in
  [STATUS.md](STATUS.md);
* says which **UI5 release** it needs by its folder: `src/01` and `src/04` run
  from **UI5 1.71** (16 Jan 2020) on. A port in `src/02` keeps a control or a
  *member* newer than 1.71 because the original sample uses it — declared per
  port (`POST_171`) with the release it needs;
* runs on **SAPUI5** and **OpenUI5**, including the **legacy-free** runtime —
  except the collection in `src/03`, which is about SAPUI5-only controls;
* runs on **ABAP Cloud** and **ABAP Standard**, and downports to **7.02**.

CI enforces this on every change:

Each check is a workflow of its own, so a red badge names the thing that is
actually broken:

| Workflow | What it does |
|----------|--------------|
| `abap-standard` | `abaplint ./abaplint.jsonc` (syntax `v750`) |
| `abap-cloud` | `abaplint .github/abaplint/abap_cloud.jsonc` (syntax `Cloud`) |
| `abap-702` | `npm run downport` → `abaplint .github/abaplint/abap_702.jsonc` |
| `view-gates` | abap2UI5-linter per port: UI5 metadata, builder structure, headless `XMLView.create` — plus `check:collection` for the SAPUI5-only classes |
| `structural-diff` | port vs. original view incl. binding values; an undeclared deviation fails |
| `data-fidelity` | seeded values vs. the archived sample mocks |
| `pattern-lint` | the corpus-policy rules distilled from review findings |
| `chain-format` | the view-chain layout (`npm run fmt:chains` fixes it) |
| `meta-valid` | sidecar schema + referential integrity, the archived originals held to their lock (`ui5/archive-lock.json`), every generated artefact in sync, and `catalogue.json` keeping its published shape |
| `check-pins` | the abap2UI5 pin policy (`A2UI5_PIN`, the abap2UI5 dependency on the right branch) |
| `check-agents` | `AGENTS.md` stays readable first: at most 45 KB, no new dated (history) paragraphs, every guide it names exists |
| `check-app-rules`, `check-keywords`, `check-summary`, `check-origin`, `check-prose-names` | the shared abaplint app rules, the `@keywords`/`@summary`/`@origin` lines, and every class name written in prose |
| `check-atc` | what the extended program check (SLIN / ATC) would report on an installing system and abaplint does not model: `SELECT` without `WHERE`, `sy-subrc` after a dynamic `ASSIGN`, a text symbol passed to a parameter |
| `check-mcp-contract` | the file paths and shapes abap2UI5/mcp-server reads out of this checkout |
| `tooling-tests` | the gate/generator tooling's own fixture tests |
| `check-rename` | `npm run rename`: the namespace rename (abap2UI5 renamed along, every name fits, no literal names a renamed class) - `build-rename` pushes a renamed branch `rename_<name>` |
| `e2e-pr` | the ports and demo apps a pull request touches, booted as the real app in headless Chromium |
| `e2e-nightly` | every port booted as the real app in headless Chromium (scheduled) |

Every port also carries a machine-readable sidecar `meta/<class>.json`
(sample, evidence, declared deviations) — the source of truth the overview app,
the coverage and the structural diff read from.

## Coverage

Coverage per UI5 library — the share of official demo kit samples that already
have an abap2UI5 port.

<!-- coverage:start -->

Overall **664 / 694** portable demo kit samples ported (95.7 %).
**In scope**: samples whose control is **not deprecated** (legacy-free ready). 57 of them use a control newer than **UI5 1.71** — their ports need a newer runtime and are filed under `src/02`.
Out of scope: 66 of 760 samples — 26 on deprecated controls, 37 that are not app views (UI5 test infrastructure, Component routing, view-templating demos — see `ui5/scope-nonapp.json`), 3 demo apps without an owning control.
Plus **6** ported samples outside that scope — maintainer-decided exceptions (`ui5/scope-exceptions.json`, listed in [STATUS.md](STATUS.md)); they are not counted as coverage of the in-scope backlog.
Control metadata from OpenUI5 **1.156.0**.

| Module | Samples | In scope | Ported | Coverage | |
|--------|--------:|---------:|-------:|---------:|---|
| `sap.tnt` | 17 | 17 | 17 | 100.0 % | ██████████ |
| `sap.ui.codeeditor` | 2 | 2 | 2 | 100.0 % | ██████████ |
| `sap.ui.core` | 63 | 21 | 21 | 100.0 % | ██████████ |
| `sap.ui.integration` | 4 | 4 | 4 | 100.0 % | ██████████ |
| `sap.ui.table` | 21 | 21 | 21 | 100.0 % | ██████████ |
| `sap.ui.layout` | 62 | 62 | 61 | 98.4 % | ██████████ |
| `sap.m` | 468 | 444 | 425 | 95.7 % | ██████████ |
| `sap.f` | 49 | 49 | 46 | 93.9 % | █████████░ |
| `sap.uxap` | 49 | 49 | 45 | 91.8 % | █████████░ |
| `sap.ui.unified` | 25 | 25 | 22 | 88.0 % | █████████░ |
| **Total** | **760** | **694** | **664** | **95.7 %** | ██████████ |

**Hold-out** — 12 of the unported samples belong to the hold-out set (`ui5/holdout.json`, see [TRAINING.md](TRAINING.md#measuring-progress)), which `scripts/holdout-probe.mjs` regenerates from scratch to measure the generator. They are ordinary backlog: a probe runs in a worktree without the hold-out ports, so nothing has to stay unported for it. A port of a hold-out sample carries `"holdout": true` in its sidecar and is never a prompt reference or a training pair.

<!-- coverage:end -->

For the full **control-level** view — one row per sample (Module · Control ·
Since · Deprecated · Sample · ABAP), every link pointing at OpenUI5 — see
**[api.md](api.md)**, or the in-system overview app `z2ui5_cl_smpc_app_000`,
where the **Sample** column links the OpenUI5 source (its ↗ opens the live
sample) and the **abap2UI5** column links the generated class (its ↗ starts the
app in the system).

The coverage summary and `api.md` are generated by the `generate-result`
workflow (`scripts/generate-coverage.mjs`), and the overview app by
`scripts/generate-overview.mjs`, both from the latest OpenUI5 demo kit
samples — do not edit them by hand.

#### Dependencies
* [abap2UI5](https://github.com/abap2UI5/abap2UI5)

#### License

The code of this repository is [MIT](LICENSE). The originals it rebuilds are
not: everything under [`ui5/`](ui5) is copied from
[OpenUI5](https://github.com/UI5/openui5) — © SAP SE or an SAP affiliate
company and OpenUI5 contributors, [Apache License 2.0](ui5/LICENSE) — and
the ports under `src/` are derivative works of those samples, translated to
ABAP (each port's deviations from its original are listed in its `meta/`
sidecar). See [ui5/README.md](ui5/README.md#licence) for the details. This
is a community project and not affiliated with or endorsed by SAP; SAP, UI5,
SAPUI5 and the SAP logo are trademarks of SAP SE.

#### Issues

For bug reports or feature requests, please open an issue in the [abap2UI5 repository.](https://github.com/abap2UI5/abap2UI5/issues)

---

_Last generated: <!-- last-run -->2026-12-28 11:04 UTC<!-- /last-run -->_
