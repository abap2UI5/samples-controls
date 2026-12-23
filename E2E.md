# Running the ports locally (real app in your browser)

The ports are ABAP apps. With the abap2UI5 transpiler they run on a **Node
backend** (open-abap runtime + express), so you can start any port and click
through it in a normal browser — no SAP system needed.


## Never run `e2e:build` alongside anything else in the abap2UI5 checkout

`npm run e2e:build` downports a COPY of the framework into `<abap2UI5>/node/downport`
and transpiles it into `<abap2UI5>/node/output`. `npm run verify` in the framework
does the same thing, into the same two directories, and `abaplint --fix` rewrites
files in place while it runs. Running them concurrently corrupts the working tree:
on 2026-08-06 a parallel `verify` left **86 files under `src/` rewritten to their
downported v702 form** — `RAISE` parser errors and unresolved types everywhere, with
nothing in either command's output saying so.

The build takes ~25 minutes and holds the checkout for all of it. Start it, wait for
`e2e-build: done`, and only then touch the framework again. `git status` in the
abap2UI5 checkout is the check: if `src/` is dirty after a build, restore it with
`git checkout -- src/` and re-run `npm run app2abap` for the generated `src/01/03`.

`e2e:build` checks this itself before it wipes anything, and prints a
`e2e-build: WARNING` line for each of two signals (it warns, it does not stop):

- **uncommitted changes in the checkout** — the backend is then built from a
  working tree, not from a commit, and a dirty tree is also what a framework
  `verify` or `abaplint --fix` leaves while it runs, or what another agent is
  editing in a shared `../abap2UI5`;
- **`e2e-downport.jsonc` or `e2e-transpile.json` at the checkout root** — the
  two files this build writes for its whole length and removes at the end, so
  another `e2e:build` is running against the same checkout, or one crashed.

Either way the way around it is a clone of your own: `npm run node:setup`
clones abap2UI5 into `.abap2UI5` at `A2UI5_PIN`, and `A2UI5_HOME=.abap2UI5 npm
run e2e:build` builds there while the shared checkout is left alone.

## Quick start (two commands)

```sh
npm run node:setup     # once: clone abap2UI5 into .abap2UI5, install everything, build
npm run node:serve     # start the Node backend on http://localhost:3000
```

Then open <http://localhost:3000/?app_start=z2ui5_cl_smpc_app_000>.

`node:setup` clones abap2UI5 into `.abap2UI5` (in-repo, git-ignored), runs
`npm ci` there and here, and builds the backend. Re-run it any time to pull the
latest abap2UI5 and rebuild. After editing ports, rebuild with `npm run
e2e:build` (no re-clone). All Node commands need Node ≥ 22 and, for the clone,
`git` + internet.

<details>
<summary>Manual setup (own abap2UI5 checkout)</summary>

Prefer your own checkout instead of the in-repo clone? Point at it with
`A2UI5_HOME` (it wins over `.abap2UI5`), install its deps and this repo's once,
then build + serve:

```sh
cd ../abap2UI5 && npm ci && cd -   # framework deps
npm ci                             # this repo's deps
A2UI5_HOME=../abap2UI5 npm run e2e:build
A2UI5_HOME=../abap2UI5 npm run node:serve
```

The checkout is resolved in this order: `A2UI5_HOME`, then `.abap2UI5`, then a
sibling `../abap2UI5`.
</details>

## Open the overview (front door — lists every port)

The simplest entry point is the overview app: it lists all ported samples in
one flat table (the only view of the catalog), and every row has a **Start this abap2UI5 app in a new tab**
button that launches the port right there.

```
http://localhost:3000/?app_start=z2ui5_cl_smpc_app_000
```

## Open a single port directly

Start any port via the `?app_start=<class>` query parameter:

```
http://localhost:3000/?app_start=z2ui5_cl_smpc_app_005     # Button
http://localhost:3000/?app_start=z2ui5_cl_smpc_app_060     # Menu
http://localhost:3000/?app_start=z2ui5_cl_smpc_app_092     # TableAutoPopin
```

The class name is `z2ui5_cl_smpc_app_<NNN>` — see `meta/` or the overview app for
the list. UI5 itself loads from the public CDN (`sdk.openui5.org`), so this
needs internet access on your machine (the CI sandbox blocks it, which is why
`npm run e2e` routes UI5 to the local `@openui5` packages instead).

## Automated smoke over every port

```sh
npm run e2e:build            # (re)build the transpiled backend — a port edited
                             # after the last build is not what the browser runs
npm run e2e                  # boots each port headless, asserts boot+render+no-error
```

The run covers the numbered ports, the overview app and the five `src/04`
**demo apps** (from `ui5/demoapps.json`'s `ports` block). A single app is
quicker to iterate on than the corpus: the build takes the same `--only` and
`--shard` as the smoke and holds only what that run boots. `E2E_ONLY` is the
regular-expression form of it, over the file names.

```bash
npm run e2e:build -- --only demo_003,462           # minutes, not half an hour
node scripts/e2e-smoke.mjs --only demo_003,462 --strict
E2E_ONLY='demo_' npm run e2e:build                 # all five demo apps
```

A backend built for a part of the corpus answers HTTP 500 for every other
port. Run the smoke with the flag the build had, or build without one.

**Kill a backend that a crashed run left behind.** `e2e-smoke` starts its own
server on port 3000 (or `--port`) and kills it when it finishes — but a driver that throws
half-way through leaves it listening, and every later run then talks to the
OLD build while looking perfectly healthy. On 2026-09-14 that cost an hour:
a fix was in `src/`, in the transpiled output and provably correct when the
class was called directly, and the browser kept showing the pre-fix behaviour.
`ps aux | grep express.mjs` is the check.

`npm run e2e` takes two subsetting flags, and CI uses both:

```bash
node scripts/e2e-smoke.mjs --only 462,350   # named ports (debugging, and the PR job)
node scripts/e2e-smoke.mjs --shard 2/4      # the 2nd of 4 round-robin slices
```

Each run starts its own backend on port **3000**; `--port` moves it, and that
is what lets shards run side by side on one machine (the backend keeps its
drafts in an in-memory database, so two runs share nothing but the read-only
transpiled output):

```bash
for i in 1 2 3 4; do
  node scripts/e2e-smoke.mjs --strict --shard $i/4 --port 300$i > /tmp/e2e-$i.log 2>&1 &
done; wait
```

An interaction module never names the port - one that navigates builds its
URL from `new URL(page.url()).origin` (a tooling test holds every module to
that).

The shard is taken round-robin over the SORTED class list, not in contiguous
blocks: the ports are numbered in batch order, so blocks would put a whole
library — and its whole class of failure — in one shard, and a shard that is
always red stops being read. It is deterministic, so a red shard is
reproducible with the same flag. The overview app and the demo apps ride with
shard 1.

`e2e-pr.yaml` builds and runs the ports a pull request touches (`--only`, from
`scripts/e2e-changed.mjs`) and `e2e-nightly.yaml` builds and runs the corpus in
four shards (`--shard i/4`). `scripts/lib/e2e-select.mjs` decides for both
scripts which classes a flag means.

See `scripts/e2e-build.mjs` / `scripts/e2e-smoke.mjs` for details, and AGENTS.md
(`e2e_smoke` gate) for where it fits among the checks.

## Patched `open-abap-core`

`e2e-build` checks [open-abap-core](https://github.com/open-abap/open-abap-core)
out into `<abap2UI5 checkout>/node/open-abap-core` **at the commit the framework
pins** in its `node/setup/fetch-deps.mjs` (and express-icf-shim into
`node/deps/express-icf-shim`, the same way), runs
`web/ci/patch_open_abap_xml.mjs` over it (which lives there because
abap2UI5/mcp-server executes that exact path — see `web/README.md`) and
transpiles against that copy. `CALL TRANSFORMATION id … RESULT XML` used to
write character data unescaped, so any app whose model carries a `<` saved a
draft its own `CL_IXML` could not parse back — every later round-trip then
failed with `Network error: ASSERTION_FAILED`.

**Upstream fixed this**, in
[open-abap-core#1193](https://github.com/open-abap/open-abap-core/pull/1193)
(merged 2026-09-15): the writer escapes `&`, `<` and `>` in every elementary
value and the reader resolves `&amp;` last. On a clone made since, the script
checks both and reports `already correct, nothing to patch`.

It still runs, and is still worth running, because a framework pin older than
#1193 checks out an open-abap-core without the fix, and on one of those the
script applies the two edits exactly as it always did. The checkout is reused
across builds only while it is at the pinned commit; it is reset to that
commit (and cleaned) every build, and re-fetched when the framework's pin
moves.

**Why the pin and not HEAD:** until 2026-12-18 this build cloned open-abap-core
at its floating HEAD. open-abap-core#1396 (2026-12-14) made `CALL TRANSFORMATION
id` raise `CX_XSLT_SERIALIZATION_ERROR` for an object whose class lacks
`if_serializable_object`, instead of writing it empty, and from the next night on
every port that keeps `client` in an attribute answered its first request with
HTTP 500 `APP_SERIALIZATION_ERROR` - in abap2UI5 and in this repository nothing
had changed, and the framework, pinned at an earlier commit, stayed green. A
framework commit without `fetch-deps.mjs` still gets the HEAD clone, and the
build log says so. A checkout with
neither the upstream form nor the old anchor fails the build rather than
transpiling something nobody has checked.

## Rewired `follow_up_action( )` view wires

Before it downports, `e2e-build` runs `web/ci/patch_follow_up_action.mjs`
over the copy in `<abap2UI5 checkout>/node/downport` (never over `src/`, and
never over the framework's own `src/`). `follow_up_action( )` returns the
roundtrip-free wire only when its result is consumed, which it detects with
`IF result IS SUPPLIED` - correct ABAP, but the transpiler passes no
`result` key and the branch is dead, so every handler wired into a view
attribute would arrive as an empty string. The script rewrites each consumed
`… = client->follow_up_action( … )` (and each `&&`-continued one) to
`NEW z2ui5_cl_ui5_srv_event( )->get_event_client( … )` - the public,
stateless method that branch calls, with the same parameter names - so the
wire is built without patching the framework. Statement calls are left alone.

Until 2026-11-30 the rewrite target was `client->_event_client( )`; abap2UI5
removed that method in #3101, and from the pin bump that picked it up every
e2e build failed in the transpile validate. If the framework ever moves
`get_event_client`, the script fails the build up front with a message naming
the method, rather than building a backend whose wires are empty.
