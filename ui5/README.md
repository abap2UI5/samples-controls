# ui5/ — original UI5 demo kit templates

The untouched OpenUI5 demo kit samples (JavaScript / XML view / `manifest.json` /
controllers / resources) that the abap2UI5 ports in `../src/` were rebuilt from.

Each folder is **named after the sample** and filed by source library:

```
ui5/<library>/<SampleName>/     e.g. ui5/sap.m/Button/
```

The join key between a port and its template is `meta/<class>.json` →
`sample` (`sap.m.sample.<SampleName>`). Only **ported** samples are archived —
each new generation batch copies its samples over from the OpenUI5 checkout
(everything the sample's `manifest.json` lists under `sap.ui5 > config >
sample > files`, resolving `../<OtherSample>/` references into that sample's
own folder — which is why a few unported folders like `Table/` exist: they are
referenced by a ported sample). Shared demo kit mock data is snapshotted once
in [`mock/`](mock/) (provenance in its README), and [`universe.json`](universe.json)
is the committed snapshot of the full demo kit sample universe (entity, Since,
deprecation per sample) that coverage regenerates from offline (AGENTS §7).

[`descriptions.json`](descriptions.json) is the third snapshot: the sentence the
demo kit prints under each sample title, for all 800 samples, taken from
`src/<lib>/test/**/demokit/docuindex.json` — which is why copying the sample
FILES here never brought it along. It is what `npm run summary` writes onto the
ports as their `" @summary` line; refresh it with
`npm run descriptions -- --openui5 <checkout>`, and its `source` block records
the OpenUI5 commit the text came from. Its `written` block is the handful of
samples the demo kit does not describe, each with a `why` — that block is NOT
touched by a refresh.

These files are held verbatim for reference and to feed the generator and the
structural diff — they are outside the abapGit / abaplint scope (`src/` only)
and are never edited to fit ABAP. `../api.md` links every sample to its
upstream source in the [OpenUI5 repository](https://github.com/SAP/openui5);
the overview app `../src/z2ui5_cl_smpc_app_000.clas.abap` starts each port
in the system.

## Provenance and drift

The archive is a snapshot: each folder here holds a sample as OpenUI5 shipped
it on the day its port was written, and OpenUI5 keeps editing its samples. Two
generated files say where every unit stands — a *unit* being one sample folder,
one `mock/` file or one demo app:

| File | What it says |
|------|--------------|
| [`archive-lock.json`](archive-lock.json) | per unit, the OpenUI5 **commit** whose tree the archive equals, and a **digest** of the archived text files. `differs` lists the files that match no commit (70 samples were archived from a checkout whose `manifest.json` differed from master's; their views and controllers are one upstream state exactly). A `commit: null` carries its reason. `copies` names the files that were copied here from a sibling sample (upstream never had them in this folder); they are compared with the sibling and never deleted by `--refresh` |
| [`drift.json`](drift.json) | the units that differ from the OpenUI5 commit named under `upstream`, file by file, with the ports that rebuild them. `relevant` is false when only `manifest.json` / `Component.js` moved. `impact` (written by `--impact`) says whether the port still passes `structural_diff`, `data_fidelity` and `view_gates` against TODAY's original: `fail` names the port and the gate, `pass` means the gates read no difference and the port wants a re-read |

`node scripts/check-upstream-drift.mjs` (in `npm run gates`) holds the archive
to its lock offline: an archived file edited by hand changes the digest and
fails. `node scripts/check-upstream-drift.mjs --openui5 <checkout>` does the
comparison and rewrites `drift.json`; the weekly `generate-result` workflow
runs it with `--impact`. `--list [fail|pass]` prints the result as a worklist. `--refresh safe` takes upstream's files
where only `manifest.json` / `Component.js` moved or the rest differs in comments alone (`"cosmetic": true` on the file); `--refresh <unit>` takes a whole unit, and is for
after its port has been re-read against the new original.

The **Sample** column of [`../api.md`](../api.md) and the overview app's source
link open a ported sample at its locked commit — the original the port was
rebuilt from, not whatever `master` holds today.

## Licence

Everything under `ui5/` is third-party material from
[UI5/openui5](https://github.com/UI5/openui5) — © SAP SE or an SAP affiliate
company and OpenUI5 contributors, licensed under the **Apache License 2.0**.
The full licence text is [`LICENSE`](LICENSE) in this folder, copied verbatim
from OpenUI5 1.152.0. It covers the sample files, the `mock/` snapshots and
the `demoapps/` sources alike: OpenUI5's `REUSE.toml` licenses the whole
repository (`path = "**"`) under Apache-2.0, and none of its third-party
exceptions (`thirdparty/` folders, the ChartJS sample of `sap.ui.mdc`, the
Card Explorer's JSON schema validator) is among the files archived here —
checked against `REUSE.toml` and `THIRDPARTY.txt` of `@openui5/sap.m` 1.152.0
on 2026-10-08. The repository's own MIT licence (`../LICENSE`) does not apply
to this folder.

The files are unmodified apart from the normalisation `mock/README.md`
describes. The ABAP classes under `../src/` are derivative works of them —
each rebuilds the sample named in its `meta/` sidecar in ABAP; the deviations
listed there are the changes. Apache 2.0 grants no trademark rights (§6): the
SAP logos some samples ship (`SAP_Logo.png`, `sap-logo.svg`, …) are archived
only as part of their sample and remain trademarks of SAP SE.
