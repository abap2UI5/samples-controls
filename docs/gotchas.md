# Known gotchas (cross-cutting) — the long form of AGENTS §10

Moved here on 2027-01-01 from AGENTS.md as it stood at `be8dd517`;
[AGENTS.md](../AGENTS.md) §10 keeps one line per gotcha. **A new cross-cutting
lesson is written HERE, and gets its line there in the same change.**

Cross-cutting rules only — a task-specific gotcha lives at the end of the
matching guide under `.claude/skills/` (porting gotchas in `port-a-sample`,
e2e gotchas in `e2e-debugging`, generator gotchas in `regenerate-artefacts`).

- **`npm run downport` rewrites the working tree in place** — it runs
  `abaplint --fix` over every `src/**` file *and overwrites `abaplint.jsonc`* with
  the 702 config. Never run it on the tree you intend to commit; run it in a
  throwaway `git worktree` (or copy) and check `abap_702.jsonc` there. If you did
  run it in place, `git checkout -- .` to restore before committing.
  **`scripts/downport-guard.mjs` now makes that mistake impossible to make by
  accident**: the script REFUSES to start when `git status` shows uncommitted
  work under `src/` or in `abaplint.jsonc`, and names the paths. CI runs on a
  fresh checkout, so it never sees the guard. The escape is
  `DOWNPORT_FORCE=1 npm run downport` — an environment variable and not a flag,
  because npm appends `-- <args>` to the END of the script chain, where the
  guard never sees them.
  **A file with a parser error poisons the whole run**: the `--fix` `&&`-chain
  exits non-zero, later steps never run, and the copy is left half-rewritten —
  every file then reports downport errors, including clean ones. Fix (or drop)
  parser-broken classes BEFORE downporting.
- **A boolean attribute written with `b =` is a VALUE, not a binding — and a
  value is decided once, when the view is built.** `)->a( n = `visible` b =
  flag )` writes `true` or `false` into the XML; nothing updates it afterwards,
  so it is only correct for a constant (`headerPinnable`, `editable`). For state
  an event changes, bind it: `v = client->_bind( flag )`, or an expression over
  a bound value for the negated half (`|\{= !${ client->_bind( flag ) } \}|`).
  Six of these were live in the `src/04` demo apps at once (2026-09-14) and the
  pattern is nastier than it reads: the handler that sets the flag usually does
  NOT re-render (it is an event, not `view_display( )`), and when the *other*
  half of the pair IS a live binding the app half-works — the team calendar's
  replacement appeared and the calendar it replaced stayed on screen. The render
  gate cannot see any of it: it reconstructs the view once, and a baked-in value
  renders perfectly. `grep -n "b = " src/**/*.abap | grep -v abap_true | grep -v
  abap_false` is the whole audit.
  **A `pressed`/`selected` that the handler INVERTS must not be two-way bound**
  — the press writes the new value into the model and the handler would flip it
  back. Bind what it is derived FROM instead: the cart buttons of demo_004 take
  `{= ${/LAYOUT}.startsWith('ThreeColumns') }`, which is what the original
  binds, one-way by nature, and correct on both pages at once.
- **`press` on a list ITEM never fires in `SingleSelectMaster` mode.** UI5's
  `ListItemBase.ontap` takes the `isIncludedIntoSelection( )` branch there and
  returns before `firePress( )` — whatever the item's `type` says. So a row
  press is dead in that mode and the navigation has to hang off the LIST's
  `selectionChange`, with the row read from
  `${$parameters>/listItem}.getBindingContext().getProperty('<FIELD>')`. Every
  original that uses the mode does exactly that (and keeps the item press for
  the phone, where the mode is `None`); demo_004 had five such lists and not one
  product could be opened by clicking it (2026-09-14). Nothing static catches
  this — the view renders, the wire is in the XML, the handler is correct.
- **A `${ _bind( ) }` inside a `follow_up_action` ARGUMENT is resolved by UI5
  only when the action is wired into the VIEW.** There it is an attribute UI5
  parses, so the binding is live; called from an event handler the same call
  is QUEUED and its arguments travel as the literal text `${/S_STORAGE}`. For
  every action but one that text is what the frontend gets. STORE_DATA is the
  exception since abap2UI5 8574816 (2026-09-14, inside the pin): a string
  payload is read as a MODEL PATH and resolved against the view model when
  the action runs, and a string that is no path is logged. Before that it
  destructured the text as `{ TYPE, PREFIX, KEY, VALUE }`, got four undefineds
  and REMOVED the key instead of writing it - demo_004's cart was written
  that way, copied from a sample that does it from a view, and nothing was
  ever stored or said so (an empty VALUE is a legitimate delete). demo_004
  still composes the payload as JSON in ABAP, the form that works on every
  pin: an argument that parses as JSON is embedded as real JSON by the event
  serializer. The failure mode is the reason this is a rule: a wire that works
  in one sample and silently does nothing in another, with no error on either
  side - so for any OTHER action, never put a binding into a queued argument.
- **A default a control picks for itself does not reach the backend.** A
  `SegmentedButton`/`Select` whose bound key is initial selects its first item
  and writes that key into the CLIENT model; the ABAP attribute stays empty
  until some event round-trips. So anything the backend derives from it (in
  demo_004: the branching Wizard's `setNextStep`, which `view_display( )`
  re-issues only when the key is filled) is missing for exactly the user who
  accepts the default — there, the checkout could not leave the payment step at
  all. Seed the default in `model_init( )`, the way the original's own model
  does (`SelectedPayment: "Credit Card"`).
- **A per-keystroke round-trip is serialized and raises the busy overlay —
  register the wire with BOTH `check_queue_last` and `check_no_busy`.**
  abap2UI5 runs one round-trip at a time, and an
  ordinary wire DROPS an event fired while one is in flight, so a
  `liveChange`/`liveSearch`/`suggest` wire that round-trips showed the value
  of the last *completed* trip (measured on app 280 — typing `abc` with no
  delay left the bound field at `a` while the TextArea held `abc`). Since
  2026-09-19 every such wire in the corpus carries
  `s_ctrl = VALUE #( check_queue_last = abap_true )` (abap2UI5 PR #2739, in
  the pin): the LAST event fired during a flight is kept and dispatched after
  the response, order kept, so the backend ends on the typed value.
  Intermediate values can still be skipped under fast typing — prefer a
  two-way binding or an expression binding whenever the sample's point allows
  it; when the round-trip is required, set the flags, and an e2e interaction
  may then type with no delay and assert the final value.
  **`check_queue_last` alone is half a wire.** It stops keystrokes being
  lost; it does nothing about the full-screen busy overlay, and that is the
  half a user actually sees. The FIRST trip raises the indicator after the
  usual delay, but every keystroke landing on a trip already in flight raises
  it with NO delay — deliberate, because a dropped *click* needs feedback at
  once, and exactly wrong while typing. So from the second character on the
  overlay sits over the very field being typed into, where the demo kit
  original (a plain client-side handler) shows nothing at all. Since the pin
  bump to `ad0a2dd2` every such wire also carries `check_no_busy` (abap2UI5
  PR #2759): the round-trip and the busy STATE are unchanged, only the
  overlay stays down. Reported from app 101, swept across all 26 wires.
  Note the flag is for wires driven by TYPING only — a one-shot wire that
  uses `check_queue_last` to survive the busy guard during the initial render
  (demo_004's `Storage`/`finished`) keeps its overlay, because there the app
  really is loading.
- **ABAP Doc (`"!`) is HTML** — no raw `<tag>` (e.g. `<mvc:View>`); see §8.
- **Literal braces in attribute values are read as a BINDING by the XMLView
  parser** — CSS/JS braces inside a `core:HTML` `content` (or any literal
  attribute value) must be escaped `\{ … \}` or view creation crashes (app 028;
  the linter rules `unescaped-brace-in-style` / `collapsed-brace-in-style`
  gate the `<style>` case via `view_gates`).
- **A deviation's `target` is the gate escape — its text is not.** Until
  2027-01 `structural-diff`, `data-fidelity` and the property gate searched
  the deviation PROSE for the name of a finding, so rewriting a sentence
  could silently re-open a diff (apps 176/213/214) and an unrelated sentence
  could silently close one (`da` inside "data", app 134; "Text" in a note
  about a Slider, app 269). The three matches were each narrowed after an
  accident and stayed searches. A deviation now lists what it excuses in
  `target`; a target no finding asks for is stale and fails. Rewrite `what`
  freely - and keep it short.
- **A `POST_171` is checked in both directions now.** It always *excused* a
  version finding; since 2026-08-24 `view-gates` also asks whether the claim is
  true, and reports `unfounded-post171` when a deviation says
  `<Control>.<member> is @since <N>` with N above the floor while the metadata
  says the member is at or below it. That matters because the first `POST_171`
  is also what files the class under `src/02/<lib>/` — app 443 declared
  `Text.renderWhitespace` as @since 1.89 (it is @since 1.51; 1.89 belongs to
  `Link.emptyIndicatorMode`) and sat in the wrong folder for two weeks with a
  wrong stated runtime floor. The check is deliberately narrow: **"no version
  finding fired" is not evidence of a false declaration**, because the most
  valuable `POST_171`s are the ones the property gate cannot see at all — an
  aggregation-level dependency (app 079), a `formatOptions` value inside a
  binding string (135), a `core:require` on the view root (139). A first cut
  that assumed otherwise flagged 19 ports, nearly all of them correct.
- **What `structural-diff` cannot see — do not let a sidecar claim it did.**
  The gate is the corpus' primary fidelity check and three of its blind spots
  have each produced a false sidecar sentence:
  1. **There is no `attr extra` kind.** The only kinds emitted are
     `control missing` / `control extra`, `attr missing`, `binding value`,
     `enum value` and `boolean value` — plus the lost-id list (an original
     control id the port neither carries nor declares), which fails
     `--strict` since 2026-10-08.
     The attribute pass iterates the *original's* attribute set and reports
     what the port is **missing**; an attribute the port **adds** is never
     looked at (apps 427 and 377 both claimed otherwise).
  2. **Literal attribute values are compared only when the ORIGINAL's value is
     a simple binding** (`SIMPLE_BIND`, `{path}`) — with one exception since
     2026-10-08: an **enum- or boolean-typed** literal (per
     `ui5/properties.json`) on a control both sides carry under the same
     unique `id` is compared per instance (`enum value` / `boolean value`;
     app 578's `backgroundDesign` was that bug, and the boolean half's first
     run found the form family's Edit `Button.enabled`, deliberate but
     unnamed). A control without a shared id, and every other literal
     (texts, sizes, URIs), is still never compared — so a swapped
     `alignItems="Center"`/`"End"` across id-less sibling instances passes
     green.
  3. **Attribute presence is a union per control TYPE, not per instance.** Nine
     `FlexBox`es that differ only in their literal values collapse into one
     attribute set, so a value moved from one instance to another is invisible.
  A green `structural_diff` therefore proves the control *set* and the *bound*
  attributes match. It is not evidence for literal values, for added
  attributes, or for per-instance placement — those need reading both sides.
- **abapGit pushes from a system can carry stale generated files** — a human
  who pulled before the latest repo change and pushes back from the system
  silently reverts it. After every human push: regenerate the overview
  (`node scripts/generate-overview.mjs`) and diff; the `meta_valid` CI job
  catches it on PRs, direct pushes need the manual regen.
- **Port classes carry no ABAP Doc header** — everything (sample, entity,
  status, checked, deviations, audit) lives in `meta/<class>.json`; edit the
  sidecar, never write `"!` lines into a port (pattern-lint blocks them, and
  `validate-meta.mjs` checks the sidecars).
- **abapGit XML files must start with the UTF-8 BOM** (`EF BB BF` before
  `<?xml …>`). abapGit serializes them that way; BOM-less files break the
  abapGit format on the system pull. The scaffolder and generate-overview emit
  the BOM; when writing a `.clas.xml`/`package.devc.xml` by hand, copy a
  reference byte-exactly — pattern-lint rule `abapgit-xml-bom` gates every
  `src/**/*.xml`.
- **Never reuse a `FOR <n> = …` iterator name within one method** — the 702
  downport materializes each numeric iterator as `DATA <n> TYPE i`, so a
  second `FOR i = …` in the same method makes the downported class (and the
  e2e transpiler) fail with "Variable name already defined". Use distinct
  names (`i`, `j`, `k`) per `VALUE` block (app 234; linter rule
  `duplicate-for-iterator`, gated via `view_gates`).
- **After a repo rename, grep for the old `owner/name` — a
  `github.repository` guard fails SILENTLY.** The rename to `ai-demokit` left
  `abap2UI5/api` in the `auto-downport.yaml` `if:` guard (the workflow was
  *skipped*, not red, so the 702 branch silently stopped rebuilding), in the
  README badge URLs, in `package.json`, and in the repo URLs baked into
  `generate-coverage.mjs`/`generate-overview.mjs`. A skipped workflow shows no
  failure anywhere — only a grep for the old name finds this class.
- **A blocked protocol is not a blocked network** — this environment refuses
  `curl https://raw.githubusercontent.com/…` at the proxy, which reads like "no
  OpenUI5 source reachable". **`git clone https://github.com/SAP/openui5.git`
  works**, and that is the transport the pipeline (`generate-result`,
  `scaffold`, the metadata refresh) uses anyway. Before declaring a task
  blocked on network access, try the transport the tooling itself uses.
- **A code change ages a port's evidence by itself** — evidence carries the
  hash of the code it was taken on, so a reworked port reads `code changed
  since` everywhere without anybody resetting anything (app 003 once showed
  green in the overview while its central interaction path was unverified;
  that was the ladder). After a fresh read or live run, stamp it again:
  `node scripts/evidence.mjs stamp <class> live`. Never copy a `code` value
  by hand, and never stamp a port you did not read or run.
- **A script that prints a report and exits imports
  `./lib/blocking-stdio.mjs` first — over a pipe the tail is lost
  otherwise.** A pipe write is synchronous only while the pipe has room
  (64 KB); Node queues the rest and `process.exit( )` does not wait for it.
  So a gate read through a pipe - a CI step, `| tee`, another script - drops
  the end of a long report, and the end is the verdict line. It bit
  `check-upstream-drift --impact`, which charged one mock file with 2, 3 and
  64 failing ports in three runs of the same tree. The import makes stdout
  and stderr blocking; a test holds every script of this repository that
  calls `process.exit(` to it (the three copies abap2UI5 owns excepted). A
  script that READS a gate still goes through `capture( )`
  (`scripts/lib/probe-attribute.mjs`), which uses a file.
- **Every PUBLIC attribute is persisted app state** — the framework serializes
  it into the draft on every round-trip and parses it back on the next one, and
  the whole model also travels to the browser on every render. So data that
  exists **only** to be handed back as an event argument does not belong in the
  model: pass the row **key** in the `t_arg` and look the payload up
  server-side (the catalog/DB read is cheap, the transport is not). The
  overview app once shipped every row's generation notes + four URLs in the
  model (~578 kB draft, ~30 s clicks in a transpiled runtime) just to fill two
  popovers; now only bound columns are public, the full catalog stays in a
  local (`get_catalog( )` is a METHOD) and `row_of( val )` fetches the pressed
  row (draft 199 kB, clicks ~4 s). This is **not** a licence to subset a
  port's mock data — the porting recipe (`port-a-sample`) still requires the
  full row set; it is about text that is never rendered from the model.

<!-- The section below is SHARED. Its source is
     abap2UI5/abap2UI5 .github/shared/agents-metadata.md - change it THERE
     first, or the change is drift. abap2UI5's `npm run check:shared`
     compares this section against the source, from the heading down to the
     next `##`; anything above this comment is this repository's own.

     This repository adds one subsection the others do not have,
     `### In this repository`, declared in the gate's METADATA_EXTENSIONS.
     It is cut out before the comparison, so it may say anything - but its
     heading text must stay exactly that, or the gate fails by name. -->
