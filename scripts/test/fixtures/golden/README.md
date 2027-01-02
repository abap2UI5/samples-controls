# fixture repo

A minimal corpus for the tooling tests (scripts/test/): two ported samples,
one open backlog row and one reserved hold-out row — so the coverage golden
covers both unported states.

## Coverage

<!-- coverage:start -->

Overall **2 / 4** portable demo kit samples ported (50.0 %).
**In scope**: samples whose control is **not deprecated** (legacy-free ready). 0 of them use a control newer than **UI5 1.71** — their ports need a newer runtime and are filed under `src/02`.
Out of scope: 0 of 4 samples — 0 on deprecated controls, 0 that are not app views (UI5 test infrastructure, Component routing, view-templating demos — see `ui5/scope-nonapp.json`), 0 demo apps without an owning control.
Control metadata from OpenUI5 **1.152.0**.

| Module | Samples | In scope | Ported | Coverage | |
|--------|--------:|---------:|-------:|---------:|---|
| `sap.m` | 4 | 4 | 2 | 50.0 % | █████░░░░░ |
| **Total** | **4** | **4** | **2** | **50.0 %** | █████░░░░░ |

**Hold-out** — 1 of the unported samples belongs to the hold-out set (`ui5/holdout.json`, see [TRAINING.md](TRAINING.md#measuring-progress)), which `scripts/holdout-probe.mjs` regenerates from scratch to measure the generator. It is ordinary backlog: a probe runs in a worktree without the hold-out ports, so nothing has to stay unported for it. A port of a hold-out sample carries `"holdout": true` in its sidecar and is never a prompt reference or a training pair.

<!-- coverage:end -->
