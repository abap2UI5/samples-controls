---
name: e2e-debugging
description: Running and debugging the Playwright e2e smoke: build freshness and stale servers, zero-size unthemed controls, overflow popovers, viewport-dependent wires, HTTPS-only device APIs, ASSERTION_FAILED runtime causes. Use when running npm run e2e, adding a meta/interactions module, closing a LIVE_TEST deviation, or when an e2e failure looks like a broken port.
---

# E2E smoke — debugging guide

The harness itself (build, serve, run) is documented in `E2E.md`; the
per-port interactions live as one module each under `meta/interactions/`
(coverage catalogue in that directory's README, shared assertions in
`scripts/lib-e2e.mjs`); the `e2e_smoke` gate row is in the `run-the-gates`
guide. This guide
collects the lessons that make e2e failures readable — most "broken port"
verdicts below turned out to be harness effects.

- **An e2e verdict is only as fresh as the transpiled backend** —
  `e2e-smoke.mjs` runs the code in `.abap2UI5/node/output`, so a port edited
  after the last `npm run node:build` is NOT what the browser executes, and a
  leftover `node .abap2UI5/node/srv/express.mjs` from a debug run keeps port
  3000 (the harness' own spawn then fails silently and the browser talks to
  the stale server). The unmistakable symptom for a **brand-new** port is
  `backend HTTP 500` whose body reads *"The app 'Z2UI5_CL_SMPC_APP_nnn' does not
  exist in the system"* — that is a missing rebuild, never a port defect.
  Never run `e2e-smoke` while a build is in flight (`e2e-build` wipes
  `node/output` first, so the run dies with no output). **Never wait on or
  kill a process by grepping for a string your own command line also
  contains** — `pgrep -f e2e-build` matches the waiting shell itself and waits
  forever, and a `grep '[e]2e-build' | xargs kill` whose command line also
  names `e2e-build.mjs` kills your own shell (exit 144, no output). Grep the
  build log for `e2e-build: done`; kill by a PID noted in a SEPARATE, earlier
  command.
- **Every view-wired handler empty (a control with no `press`/`change` at
  all, no toast, no client action) is the build, not the corpus.** The
  transpiler answers `IS SUPPLIED` with false for a RETURNING parameter, so
  `v = client->follow_up_action( … )` would hand the view an empty string;
  `e2e-build` rewrites those calls in its COPY to
  `NEW z2ui5_cl_ui5_srv_event( )->get_event_client( … )`
  (`web/ci/patch_follow_up_action.mjs`, E2E.md "Rewired `follow_up_action( )`
  view wires"). Its log line `patch_follow_up_action: rewired N view-wired
  call(s)` must be there; when the framework renames that method the script
  fails the build by name. The previous target, `_event_client( )`, was
  removed in abap2UI5 #3101 and the whole build failed in the transpile
  validate until the script moved off it (2026-11-30).
- **Every port failing at boot with `Refused to evaluate a string as
  JavaScript` is the CSP, not the corpus.** The harness serves UI5 from the
  `@openui5` npm packages: sources, no library-preload bundles, so the
  ui5loader fetches modules synchronously and evals them. abap2UI5#2778
  (2026-09-22) took `'unsafe-eval'` out of the GET page's default CSP, and
  from that commit on every app died on `Failed to execute
  'sap/ui/core/Core.js'`. `e2e-smoke.mjs` adds it back to the served
  document's `script-src` through `allowEvalForSourceUi5( )` in
  `scripts/lib-smoke.mjs` - the harness only, exactly as abap2UI5's own
  `node/tests/e2e/fixtures.js` does for its offline run. A real system loads
  UI5 from the CDN with preload bundles and needs no eval.
- **Every port failing with a bare `boot: page.waitForFunction: Timeout
  60000ms exceeded` is the CSP again - inline script this time.** The same
  source tree's `sap-ui-core.js` is the DEV bootstrap and `document.write()`s
  two inline scripts (`sap.ui.requireSync("sap/ui/core/Core");` and the
  `boot()` call). abap2UI5#2790 (2026-09-25) dropped `'unsafe-inline'` from
  `script-src` and allows only the page's own script, by its SHA-256, so the
  two were refused, the Core never booted, and nothing threw - no pageerror,
  no backend 500, only the 60 s boot wait running out on every app. Every
  nightly from 2026-09-26 showed it as `cancelled` (four shards hit the job
  timeout ~20 ports in, at 60 s a port, so no report step ran), and the
  first e2e-pr to boot a port against a pin from #2790 on (6f283a2, #249)
  failed on both apps it booted. `allowEvalForSourceUi5( )` now also lists
  the two scripts by hash, exactly as the framework's offline fixture does,
  and only when the policy does not already open inline script (a hash next
  to `'unsafe-inline'` would make the browser ignore it on an older pin). The
  tell for this class: the backend answers, the page loads, and EVERY app
  fails identically at exactly the boot timeout - a harness effect, never 623
  broken ports. Confirm in a headed run or with a `console` listener: the
  browser logs `Refused to execute inline script because it violates ...
  script-src`.
- **"Booted" means the PORT's view rendered, never a count of UI5 elements -
  wait with `appRendered` from `scripts/lib-e2e.mjs`.** The smoke's boot wait
  was `[data-sap-ui]` count > 3, one more than the framework's shell
  (ComponentContainer, shell XMLView, sap.m.App). abap2UI5#2913 (2026-10-13)
  added a fourth shell element (`z2ui5.core.RootSlot`), so the wait was met
  before the first roundtrip answered: every port without an interaction
  module passed boot and render on an EMPTY page, and the overview app - the
  largest response, so the last to land - failed on every nightly from
  2026-10-14 with `the control never appeared — tried 0 overflow popover(s)`.
  The tell: zero overflow popovers tried and only App/RootSlot/XMLView in the
  element registry. A view COUNT broke the same way one level up: abap2UI5
  1.151.0 (#3049, 2026-11-25) made the GET page a component of its own with
  a `z2ui5.embed.Container` that runs the frontend's component inside it -
  two shell views - and "a second rendered View" held on the shell alone; the
  overview failed identically on every nightly from 2026-11-28 to 2026-12-20,
  and every port without an interaction module was again checked on an empty
  page. `appRendered` now waits for a rendered `sap.ui.core.mvc.View` that is
  no component's root control (or the error overlay) - shell views are roots,
  a port's view is not, whatever the nesting; an interaction that reloads
  waits the same way.
- **Every port 500ing at its FIRST request with `APP_SERIALIZATION_ERROR` was
  the runtime library, not the framework or the corpus.** The nightly went
  167/167 red per shard from 2026-12-15 with `backend HTTP 500 for /` and no
  commit in abap2UI5 or here to blame: `e2e-build` cloned open-abap-core at its
  floating HEAD, and open-abap-core#1396 (2026-12-14) made `CALL
  TRANSFORMATION id` raise `CX_XSLT_SERIALIZATION_ERROR` for an object without
  `if_serializable_object` - the app's `client` (`Z2UI5_CL_UI5_CLIENT`) - where
  it had written an empty element. The framework pins open-abap-core in
  `node/setup/fetch-deps.mjs` and was unaffected. The build now checks out
  open-abap-core and express-icf-shim at THOSE pins
  (`scripts/lib/framework-pins.mjs`, log line `open-abap-core at the
  framework's pin <sha>`). Rule: **this backend must be built from the same
  library commits the framework tests with - never a URL's HEAD**; when every
  port fails identically, `git log` the libraries too, not only the two
  repositories. To read the whole 500 body (the smoke cuts it), open the port in
  Playwright with a `response` listener; to find the object, log `lv_name` at
  the `CX_XSLT_SERIALIZATION_ERROR` raise in
  `node/output/open-abap-core/kernel_call_transformation.clas.locals.mjs`.
- **The abaplint configs read from abap2UI5 are JSONC - parse them with
  `scripts/lib/jsonc.mjs`, never `JSON.parse`.** abap2UI5#2950 (2026-10-26)
  put a comment into `.github/abaplint/abap_702.jsonc`, and `e2e-build`
  died with `SyntaxError: Expected double-quoted property name` before the
  downport.
- **Read the frontend state through `FRONTEND_STATE`, never through
  `z2ui5/core/AppState`.** The state moved twice in two days: off
  `window.z2ui5` (abap2UI5#2777) and then off the module onto a per-component
  context, `component.ctx.state` (abap2UI5#2780). The old reads did not throw -
  `AppState.state` is just `undefined` - so 11 bookmark-restore legs said
  "no draft id on the response" and, worse, `waitForIdle` took its "older
  frontend" exit and silently stopped waiting: 012, 101, 558, 575, 578, 579,
  584 and demo_001/004 then failed on dropped events that read like dead
  wires. `FRONTEND_STATE` and `draftId( )` in `scripts/lib-e2e.mjs` find the
  component through `Component.registry` and fall back to the older shape.
- **`page.waitForFunction(fn, { timeout })` has no timeout.** The second
  argument is the page function's ARG; the options are the THIRD. Written the
  short way, the object travels into the page and Playwright's 30 s default
  applies - the smoke's own 60 s boot wait was 30 s for months, which is what
  a heavy view's boot (samples' 10 000-row table) runs into. Pass
  `undefined` (or `null`) in between.
- **A green run that names no ports is a hollow gate — read the count.**
  `e2e-smoke` prints `e2e-smoke: <n> port(s)` before the first check and
  `<n> app(s), <f> failing` after the last, and between 2026-08-28 and
  2026-08-29 both read **0** on every run without `--shard`. The sharding slice
  aliased the very list it then cleared — `const sharded = SHARD ? metas.filter(…)
  : metas;` followed by `metas.length = 0; metas.push(...sharded);` — so
  `npm run e2e`, `--only <class>` and the unsharded `--strict` run that
  `bump-a2ui5.yaml` reports as *"the strict e2e smoke over all ports"* each
  exited 0 having checked nothing. The nightly never saw it because it always
  passes `--shard i/4`; the flagless callers carried it alone. The list is
  rebuilt only under `--shard` now, and the lesson outlives the fix: a run you
  are about to trust should print the port count you expect, and a `--only` run
  that reports `0 port(s)` is a harness bug, not a filter that missed.
- **A PRIVATE instance attribute 500s every roundtrip — and the framework
  ships the shim for it, which this build now applies.** The app's state is
  persisted with `CALL TRANSFORMATION id`, and the transpiled runtime's
  re-implementation walks the class's attributes with a dynamic
  `ASSIGN obj->(name)` — which reaches a PROTECTED attribute and **not** a
  PRIVATE one (a private ABAP attribute is a JavaScript `#field` in the
  transpiled class, invisible to a name lookup).
  abap2UI5 solved this upstream in #2707 with
  `node/setup/patch-abaplint-runtime-assign.mjs`, whose second block falls back
  to the transpiler's `FRIENDS_ACCESS_INSTANCE` — and it applies that script
  before every one of its own transpiled runs. `e2e-build.mjs` did not, so this
  backend ran the unpatched runtime and **six FRAMEWORK-side ports died on a
  framework class**: 049, 121, 241, 291, 299 and 308 all bind with
  `omit_initial_paths`, which makes the client hand in `lcl_initial_paths_filter`
  and its private `mt_names`. The nightly reported them for over a week as an
  assert that names nothing, and the weekly pin bump then read as "the framework
  broke six ports" (#181) when the shim had been there since #2707 and this
  build was not running it. It runs it now, guarded — a pin older than #2707 has
  no such script and says so. **So the rule below is about the CORPUS, not a
  law of the runtime**, and a fresh red assert is worth checking against the pin
  first: is the shim there, and did the build apply it? `sy-subrc` is then 4, the serializer asserts, and every
  roundtrip answers `ASSERTION_FAILED` from `lcl_heap.add_object`
  (`kernel_call_transformation`) — with nothing in the message naming the
  attribute. Six ports carried it (604, 607, 617, 618, 619, 623, all a private
  `t_all`/`t_images` master copy) while the 53 ports with a PROTECTED one were
  fine, which is what isolated it (2026-08-22). **Declare app state PUBLIC and
  helpers PROTECTED; never PRIVATE.** To find the attribute when it happens
  again, log `ls_attribute-name` in front of that assert in
  `node/output/kernel_call_transformation.clas.locals.mjs`.
- **The transpiler HOISTS both branches of a `COND` / `SWITCH` and evaluates
  them unconditionally.** `COND string( WHEN … THEN f( x ) ELSE g( ) )` becomes
  `temp1.set(await f(x)); temp2.set(await g()); if (…)` — so a call that ABAP
  would never make on the taken branch runs anyway. App 609 read
  `get_event_arg( 2 )` in the THEN branch of a `COND` shared by two events, and
  the event that carries no arguments at all asserted on the missing row: every
  Create press 500'd while the ABAP was correct (2026-08-22). Write the branch
  as `IF`/`ELSE` whenever either side has a side effect or can fail.
- **The overview app's view chain overflows V8's parser stack.** A view-builder
  chain transpiles to ONE nested expression — `view->ele( )->a( )->end( )`
  becomes `await (await (await (…).get().a(…)).get().a(…))`, one level per
  call — and `z2ui5_cl_smpc_app_000` is 177 calls long in a 5 MB module. Node's
  default stack, already partly spent by the ESM loader walking the 2,340
  transpiled modules, dies inside `compileSourceTextModule` and the backend
  never listens: the smoke reports `backend exited (1) before listening`. The
  harness passes `--stack-size=10000` on argv (NODE_OPTIONS rejects V8 options).
  A real system never parses this, so it is a harness limit, not a corpus one.
- **An internal control of the same type is the most common wrong-assertion
  bug.** Every `sap.m.Input` builds a suggestion-popup `sap.m.Table`, every
  `sap.m.Breadcrumbs` an empty `sap.m.Link`, every `sap.ui.unified.Calendar` a
  `DateTypeRange` of its own — so a registry-wide `filter(byType)` counts one
  too many and a bare `find(byType)` can answer with the wrong control. Ask the
  OWNING control for its aggregation (`getLinks()`, `getSpecialDates()`,
  `getSuggestionItems()`) or address by id. Three ports read as broken on this
  in one sweep (2026-08-22).
- **A matcher this harness does not have fails as `… is not a function`, and
  the assertion never ran.** `expect(locator, label)` offers exactly
  `toBeVisible`, `toBeVisibleEnabled`, `toContainText`, `notToContainText` and
  `toHaveCountBelow` on a locator, `toBeAtLeast`/`toBeAtMost` on a number, and
  `toEqual` (deep), `toBe` and `toBeTruthy` on a plain value read out of the
  page — not Playwright's full set. App 582 called `toContain`
  and app 516 `toBeVisible` (which did not exist until 2026-08-22); both threw
  before proving anything, and 516's assertion turned out to be for a control
  the sample never had. App 523 (#246) used the three value matchers before
  they existed and read as a red port in every nightly until 2026-10-07. The
  value matchers are SYNCHRONOUS so an un-awaited call still fails the run. When
  adding a matcher, re-run every module that used it.
- **A typed binding is not written by `setValue` + `fireChange`.** The model is
  updated by `InputBase.onChange` → `updateModelProperty`, which runs the type
  and its constraints; firing the event directly leaves the CONTROL on the new
  value and the MODEL on the old one, so the roundtrip sends the old value
  (app 622, 2026-08-22). Type into `[id$="<id>-inner"]` and press Enter. And
  while a client-side constraint (`sap.ui.model.type.String` with
  `minLength`/`maxLength`) is violated the framework sends **no roundtrip at
  all** — measured one POST for a whole sequence, none for the Submit press —
  so drive the backend's own paths BEFORE putting a field into that state.
- **A control with no theme CSS has a zero-size box, and playwright will not
  click or focus it** — the e2e harness serves the UI5 *sources*, not the
  themes, so `sapUiIcon` (an Input's value-help icon, app 268) and
  `sapMSliderHandle` (apps 270/271) measure 0×0 and every actionability check
  fails with *"not visible"*, which reads like a broken port — so does a
  growing list's **"More" trigger** (`[id$="-trigger"]`, a CustomListItem with
  a null bounding box in the unthemed harness; `dispatchMouse` fires it,
  app 422). Both have a real
  gesture that still goes through the control's own handling:
  `locator.dispatchEvent('click')` for an icon, and
  `page.evaluate(() => el.focus())` + a key press for anything else — **the
  keyboard is the more general of the two**: focus+`Enter` picks a
  `ColorPalette` swatch (app 008), focus+`F4` opens a value help (app 233),
  focus+`ArrowLeft` moves a slider through its two-way binding. Reach for
  focus+key before giving a control up. Do not "fix" this by setting the
  property through the UI5 API — that bypasses the binding the test exists to
  prove. Same family: assert the *effect* (a bound property, a rendered
  class), not the pixels (apps 207/130).
- **An interaction module never names the port** — `r.url().includes(':3000')`
  matched nothing under `--port 3110`, and apps 351/353/demo_004 failed a
  full run that was perfectly healthy (2026-10-20). Compare origins:
  `new URL(r.url()).origin === new URL(page.url()).origin`.
- **Lessons the post-1.71 control ports paid for (2026-10-20)** — each a port
  defect that only a running app showed:
  - an XML event-handler expression knows `$controller`/`$event` and nothing
    else: `JSON.stringify(…)` in a `t_arg` throws *Unsupported global
    identifier 'JSON'* and the event never leaves the browser (app 650). Pass
    the array/object itself; it arrives as JSON - with its keys **sorted
    alphabetically** by the framework;
  - `DynamicDateRange.toDates( )` returns `UniversalDate`s, which serialize as
    `{oDate, sCalendarType}`: send `.getJSDate()` (apps 639/640/642);
  - a `sap.m.p13n.Popup` declared in a view **leaks its panels** when it is
    never opened (its `exit` destroys only the Dialog `open()` creates), and
    the next-but-one re-render dies on a duplicate panel id - build it as a
    `popup_display` fragment and `popup_destroy` it on close (apps 645/648/649);
  - `sap.m.VariantManagement` with a **bound** `items` template filters its
    own favourites list to nothing on 1.152 (it applies the template's paths to
    its internal `$mVariants` model) - emit static `VariantItem`s (app 651);
  - `translate( )` with a `]` in FROM breaks on the transpiled runtime (the set
    becomes an unescaped regex class) - use `replace( … occ = 0 )` (app 651).
- **A control that sizes itself from its own CSS can loop unthemed** —
  `sap.f.AvatarGroup` measures its unstyled avatars, re-renders with fewer,
  measures again and dies on *"Rendering has been re-started too many times"*
  (app 662). That is the harness, not the port: declare
  `"e2e_smoke": { "theme": true, "reason": "…" }` in the sidecar and the port
  boots with the theme CSS from sdk.openui5.org. It is no skip — the port runs
  the full gate and its interaction themed — and it is re-verified like one:
  the port is booted unthemed as well, and a declaration whose port passes
  that way too FAILS as stale.
- **OverflowToolbar controls ARE drivable headless — open the overflow
  popover first.** In the harness' 1280 px viewport a toolbar folds almost
  everything into its `Additional Options` button, so a direct
  `getByRole('button', …)` for a toolbar control fails with *"not visible"*.
  Clicking `Additional Options` opens the associative popover and the controls
  inside it click normally, round-trip and all (app 174). Two details: an
  **overflowed `SegmentedButton` renders as a `Select`** in that popover
  (app 247), and the binding **template** of an aggregation sits in
  `Element.registry` next to the real rows with no binding context, so filter
  on `getBindingContext()` before asserting a property over "all items"
  (app 207).
- **An interaction may create the state it needs** — app 267's whole
  `breakpointChanged` wire only fires below 720 px, so its interaction calls
  `page.setViewportSize({ width: 400, height: 900 })` and then waits for the
  bound `enabled` flag. A responsive wire is testable; it just needs the
  viewport as an input.
- **An external-protocol hand-off kills input for the WHOLE tab, and every
  later click still reports success.** `sap.m.URLHelper.redirect( )` assigns
  `window.location.href`; for `tel:`, `sms:` or `mailto:` headless Chromium has
  no handler, never commits the navigation, and from that moment delivers no
  further input event to the tab. Measured on app 084 (2026-08-25): after the
  first press, UI5's own event log shows the full
  mousedown/saptouchstart/mouseup/click/tap chain for item 0 and **nothing**
  afterwards, while Playwright — which dispatches through CDP — reports each
  later `.click()` as successful. The leg then dies in its own "the wire did
  not fire" message, indistinguishable from a dead port. The document is NOT
  replaced, so a `framenavigated` or url check does not catch it. Neither
  escape from the zero-size-box rule works here: focus+`Enter` is swallowed the
  same way, and even a `page.goto( )` reload does not bring input back — the
  suppression outlives the document. So a port driving URLHelper gets exactly
  ONE gesture-driven leg per tab; spend it on one and fire the rest through the
  control's own `firePress( )`, guarded on `getType() === 'Active'` and
  `hasListeners('press')` so an unwired item fails naming what it lost instead
  of passing silently.
- **Device APIs need a secure context (HTTPS)** — geolocation and the camera
  (`z2ui5.cc.Geolocation` / `CameraPicture`) silently do nothing over plain
  HTTP; `getCurrentPosition` / `getUserMedia` fail with a secure-origin error.
  Test over HTTPS or `localhost`, not `http://`.
- **`Network error: ASSERTION_FAILED` in a transpiled build ≠ an app defect** —
  an `ASSERT` cannot be caught in the JS runtime, so any assert inside a
  `TRY … CATCH cx_root` that a real system swallows becomes a 500 there. Two
  known sources, both in the *runtime*, not in the port: (a) the 702 downport
  turns a table expression `tab[ … ]` into `RAISE cx_sy_itab_line_not_found`,
  which the build maps to `ASSERT 1 = 0` — that is why a missing
  `get_event_arg( n )` 500s instead of returning initial; (b) open-abap's
  `CALL TRANSFORMATION id … RESULT XML` writes character data **unescaped**, so
  an app whose model carries a `<` saves a draft its own `CL_IXML` cannot parse
  back and **every** later round-trip dies in the parser — patched at build
  time by `web/ci/patch_open_abap_xml.mjs`, applied by `scripts/e2e-build.mjs`
  and by abap2UI5/mcp-server (which is why the script keeps that path even
  though the Pages build it was written for is gone), and forwarded upstream as
  `pr/open-abap-xml-escaping`. Prefer `READ TABLE` over `tab[ … ]` in an app
  that must run there.
- **A `follow_up_action( )` queued on the app's FIRST response can be dropped
  by the frontend, and the port looks broken.** The boot roundtrip is the one
  roundtrip `eB` does not mark busy (`Server.roundtrip` is called straight
  from `onInit`), so a control that fires an event while the initial view
  renders is *not* swallowed by the busy guard: it dispatches request 2, which
  supersedes the response still building the screen. At pins between
  abap2UI5#2705 and its fix, that supersede also threw away the response's
  own `T_CUSTOM`, so an action the backend really did send never ran. Two
  ports, one cause (measured 2026-09-08): **350** lost its `ICON_POOL /
  registerFont` — `IconPool.getIconCollectionNames()` stayed `["undefined"]`
  and the TNT tile had no icon; **534** lost eight `setNextStep` calls — the
  branching Wizard's two branch points came back at `nextStep=null`. Neither
  logs anything. Tell it apart from a port defect in one measurement: wrap
  `Server.responseSuccess` from a `page.addInitScript`, keep the response
  record, and read `_pendingCustomJs` after the boot settles — it is nulled by
  `_runPendingCustomJs`, so a **non-null array is the proof that nothing ran
  it**, and `Server._requestSeq` at that moment says why. Do not paper over it
  in the interaction: the backend's `t_custom` is in the response.
- **Locate by what the DOM actually exposes, not by what the control is
  called.** Four shapes measured 2026-08-21, each of which fails as a plain
  30s locator timeout that reads like a broken port: a **Breadcrumbs link**
  carries `aria-labelledby` pointing at ITSELF plus the current-location text,
  so its accessible name is not its text and `getByRole('link', { name,
  exact })` matches nothing — `getByText` does; a **uxap
  ObjectPageHeaderActionButton** renders icon-only and takes its accessible
  name from the TOOLTIP, so app 408's "toggle title" button answers to
  "synchronize" — `pressHeaderAction` resolves it through the control registry;
  a **QuickView pageLink** has no accessible name at all and its text may
  repeat elsewhere in the popover, so match on `.sapMLnk`; and the uxap header
  **markers** (`-changes`, `-lock`, `-titleArrow`) are internal Buttons with a
  generated id suffix.
- **A dispatched `click` is not always a press.** The header markers DO get a
  layout box (123x22 unthemed), so a real `.click()` fires them while a
  dispatched `click` reaches the DOM node and dies there. Where a control
  genuinely has no box, one event may still not be enough: sap.ui.table's
  pointer extension acts on the mousedown/mouseup PAIR, so its 0-wide tree
  expand icon ignores a lone `click` — `dispatchMouse()` sends the whole
  sequence. Try a real click first; dispatch only what has no box.
- **A popup that is CLOSING still shows its content.** Pressing a control
  inside the overflow closes the popover (`_closeOnInteraction`), and for a
  moment its other controls still read visible - `oPopup.getOpenState()` is
  `CLOSING`. A visibility check in that window passes, nothing gets opened,
  and the next click finds a `display:none` element: `locator.click: Element
  is not visible` (demo_003's legend after its Create press, red on three
  nightlies; it only reproduced after other apps had warmed the browser).
  `revealInOverflow( )` now waits for every popup to leave
  `CLOSING`/`OPENING` before it trusts what it sees; a hand-written visibility
  check next to a popup needs the same wait.
- **Once `revealInOverflow( )` has opened a toolbar's overflow, "the first
  `.sapMPopover`" is that hidden popover, not yours.** The associative popover
  stays in the DOM after it closes, AHEAD of any popover a later round-trip
  opens, so `page.waitForSelector('.sapMPopover')` waits for the hidden one and
  times out while the real popover is open (`isOpen()` true in the registry).
  Locate a popup by what it says - `waitForPopup(page, '<title or text>')` in
  `scripts/lib-e2e.mjs` picks among the popovers and dialogs that are OPEN in
  the registry (title before text, the latest on a tie, a RegExp allowed),
  returns a locator on that node, and names the popups that were open when it
  times out (the overview, 2026-10-09: its Demo apps button moved into the
  subheader's overflow in #259 and the generation-notes leg went red behind
  it; 232, 238, 357 and demo_002 moved to it the same day). It reads the
  registry, not Playwright visibility, so it also finds a popover whose box
  measures empty headless (app 238).
- **Several OverflowToolbars can share one page.** App 357 has one on the table
  and one in the footer, so "the first Additional Options button" opens the
  wrong popover and the control still never shows; app 407's menu button hides
  in the ToolHeader's own overflow. `revealInOverflow(page, locator)` tries them
  in turn until the wanted control is on screen. A round-trip re-renders the
  toolbar and re-decides what overflows, so reveal and press TOGETHER rather
  than holding a locator across a round-trip.
- **A two-way bound live field fights the typist.** Where a `liveChange` wire
  round-trips AND the same field is bound two-way, the response echoes the
  server's value back and OVERWRITES anything typed since — so a fixed
  inter-key delay cannot fix it, only make the loss less likely (app 407: a
  300ms delay swallowed the "a" and the backend filtered on "Sles"). `typeLive()`
  presses one character, waits for the bound value to SETTLE on it, and retries
  the character if a late echo rolled it back.
- **Prove a missing control is the harness, not the port, by driving the UI5
  API directly.** App 359's row actions never render in the smoke; calling
  `setRowActionCount(2)` + `invalidate()` on the table itself — bypassing the
  port entirely — still left every row without a `_rowAction`. That is what
  turns "the port might be broken" into "the harness cannot show this", and it
  belongs in the module as a comment plus a "still open" line in
  `meta/interactions/README.md`, never a silently dropped assertion.
- **Prove an assertion against the DEFECT, not against itself.** Temporarily
  changing the *expected value* and watching the run fail naming what it
  actually found shows the assertion reads *something* — worth doing (apps 084,
  233, 529: *"the `message>` model carries ["Something wrong happened"], not the
  sample's Error message"*), but it is the weaker half. The discriminating check
  is to delete the FIX from the **transpiled backend** —
  `.abap2UI5/node/output/<class>.clas.mjs`, the code the browser actually runs —
  re-run that one port, require the leg to go red **with its own sentence**, and
  restore. App 571: with `this.grouped.set(abap.builtin.abap_false)` deleted from
  the price-ascending branch the leg presses, the run failed with exactly
  `FAIL 571 sorting by price while grouped did not drop the grouper and lead
  with Flyer`; restored, green again. Apps 093/570's round-trip legs were built
  the same way against the old packed binding, so they cannot pass by accident.
  The corollary is worth saying plainly: **a pass is weak evidence on its own**
  — an enum seed only matters when the INSERT actually runs, and a conversion
  guard only matters on input no module types, so a green run over such a change
  establishes that it breaks nothing, not that the defect is provably absent.
- **A binding TEMPLATE answers for no row.** Asserting `getVisible()` on the
  `RowAction` template (app 359) or on any aggregation template reads a state
  with no binding context — the app-207 trap in a different control.
- **An assertion that is already true waits for nothing.** App 362 waited for
  an Accessories row at the head of the model after a category sort, but
  name-ascending already put one there: the wait returned instantly and the
  module raced its next round-trip against the one still in flight. Wait on the
  state that CHANGES.
- **A per-keystroke wire carries both `s_ctrl` flags — then type with NO
  delay.** `check_queue_last` makes the wire keep the last mid-flight event
  instead of dropping it, and `check_no_busy` keeps the busy overlay down, so
  a no-delay `pressSequentially` asserts a value the wire does promise. If a
  module still needs a delay, suspect a MISSING flag on the wire before you
  slow the test down. A wire without `check_no_busy` also breaks
  actionability: the overlay covers the page, and Playwright then waits out
  its full timeout on a button that is visible and unclickable (`locator.click:
  Timeout 30000ms exceeded` — app 101, which is why its module still
  `waitForIdle`s before the first press). Full rule (apps 280, 101) in the
  `port-a-sample` guide's porting gotchas.
- **A predicate that THROWS is not a predicate that is false**, and the
  difference is the whole diagnosis. `waitForFunction` rejects either way, so a
  wrapper that reports its own message for any rejection accuses the port of a
  defect it does not have: app 351's Remove wire read as *"never shrank the
  bound contentAreas aggregation"* for three runs while a direct dump after the
  same press showed three areas — the predicate was calling `getDomRef()` on a
  control the re-render had already destroyed. `waitForUi5` now keeps a
  non-timeout reason, and the rule for the predicate is **test `bIsDestroyed`
  before touching a control at all**.
- **The outgoing control is still in the registry.** Every round-trip rebuilds
  the view, and `Element.registry` holds the previous control while it is torn
  down — so `ui5All().find(…)` can answer with the OLD one and its OLD state,
  and an assertion that the count went 4→3 fails against a 4 that no longer
  exists on screen. Filter on `!c.bIsDestroyed && c.getDomRef()`. (Going 3→4
  may pass by luck, which is what makes this look like a one-sided wire bug.)
- **Ask what index you are counting from, and scope it.** App 351's option-row
  Inputs are preceded by two Inputs with an empty value, so a page-wide
  `.sapMInputBaseInner` counted from zero lands on one of those — and because
  it also reads `"0"`, the locator passes its own starting-value check and
  fails later against a wire that works. Scope to the container id
  (`[id$="mainOptions"] …`). Reaching for the Element registry instead is not
  the fix: it holds the unbound aggregation template, and after a re-render its
  order is not the rows' order either.
- **A round-trip whose result the NEXT step needs, with nothing bound to wait
  on.** App 353 selects a row (`rowSelectionChange` → the backend records the
  index) and then presses Move; no control shows that index, so there is no
  bound value for `waitForUi5`. The round-trip itself is observable —
  `page.waitForResponse(r => r.request().method() === 'POST' && …)` in a
  `Promise.all` with the click. Without it the two raced and the move answered
  "Please select a row!", which reads exactly like a dead wire.
- **A wait helper that keeps state on `window` must reset it per call.**
  `waitForIdle( )` measures sustained quiet from a timestamp on `window`, and
  until 2026-10-07 it never cleared it - so only the FIRST call per page
  waited at all; every later call found "idle since long ago" at its first
  poll and returned before the round-trip it was meant to cover had even
  started. It surfaced as demo_004's security code reading `___` (the
  previous field's answer reset the two-way bound input it was typed into),
  red 3/3 after the other demo apps had run and green alone. The call now
  starts its own clock; a module that needed a fixed delay after a
  `waitForIdle` may have been papering over this.
- **The RESPONSE is not the RE-RENDER.** `waitForResponse` tells you the
  backend answered; abap2UI5 rebuilds the view *after* that, so a locator
  resolved on the next line can point at a node about to be replaced. App
  351's Min-Size keystroke was silently dropped that way while a dump 2.5 s
  after the same keystroke showed it had landed — the module read as a dead
  wire through four debugging rounds. Give the rebuild a moment after every
  round-trip, including one triggered by `Enter` in a bound field.
- **`fill()` does not blur, and a two-way binding writes back on `change`.**
  So `fill('20')` leaves the CONTROL reading 20 and the MODEL holding the old
  value, and the next round-trip sends the old one (app 363: no clamp, no
  toast, and the port looked broken). Commit with `press('Enter')` — then
  remember that the commit is itself a round-trip, so an OverflowToolbar
  popover you opened to reach the field is now closed and the button you press
  next has to be revealed again.
- **`bIsDestroyed` is not enough — check the node is still in the document.**
  Between a round-trip's answer and the old control's teardown it is neither
  destroyed nor null-ref'd, just DETACHED, so `find(…)` keeps handing back the
  previous control with its previous state. App 351 passed in isolation and
  failed in a full run on exactly this. Use
  `!c.bIsDestroyed && c.getDomRef() && document.body.contains(c.getDomRef())`.
- **`getItems()` is answered just as happily by a control that never
  rendered.** `ui5All()` is `Element.registry.all()` with no DOM filter of any
  kind (`scripts/lib-e2e.mjs`), so an aggregation or property read off a
  registry-found control proves the control EXISTS and was bound — not that it
  reached the screen. Where the claim is "this is on screen", put the previous
  bullet's filter in the same predicate, or assert something only a rendered
  control can produce. App 578's three table legs read `getItems().length` off a
  bare `ui5All()`/registry find and would answer identically for a control the
  layout never rendered. There is no `lib-e2e` helper for this yet — the filter
  is spelled out per module, which is exactly how it goes missing.
- **…but a control inside a LAZILY rendered container has no DOM and is still
  correct.** `sap.uxap.ObjectPageLayout` renders its subsections lazily, so
  `body` may not carry a subsection's text yet, or at all, while the control is
  present and right. App 233's final leg scanned the body for an
  `IllustratedMessage` title inside a `uxap:ObjectPageSubSection` and was the one
  red app in the 623-app full-corpus run of 2026-08-26 — every wire check above
  it green, so the port was correct and the assertion was not. Scanning the body
  tested uxap's render SCHEDULING on a 623-app runner, not the port. The rule is
  app 108's, generalised: the filter belongs on the control whose STATE is the
  claim, and a control that legitimately has no DOM must only be required to
  EXIST — read its bound property out of the registry instead. 233's title is an
  expression binding over the same flag the whole no-selection state hangs on, so
  the property is the wire the assertion was always about, and it rides in the
  single registry read the module already does.
- **A predicate passed to `waitForUi5` runs in the PAGE.** It is stringified,
  so it cannot call another function from your module — `() => sideShown() === false`
  fails with `sideShown is not defined`. Inline the whole check. And remember
  `waitForUi5` waits for TRUE: to assert a state is absent *now*, read it with
  `page.evaluate` and compare, or the wait will sit there waiting for the very
  thing you meant to rule out (app 344's first draft did, and its message then
  described a failure the wait could never produce).
- **UI5 hides a grid cell with a CLASS, not inline display.**
  `DynamicSideContent._changeGridState` adds `sapUiHidden`; both cells report
  `style.display === ''` at every breakpoint, so a predicate reading inline
  display answers the same thing before and after a toggle (app 344).
- **An unthemed ShellBar button has no `sapFShellBar…` class.** It renders as a
  plain `<button>` with a generated id and the accessible name from its
  tooltip, so `getByRole('button', { name: 'Menu' })` finds it where a class
  locator finds nothing and dies in a 30 s timeout (app 301).
- **A row selector cell has a layout box and still cannot be clicked.**
  `sapUiTableRowSelectionCell` measures 1264×20 in the unthemed harness (it
  spans the whole row instead of its narrow column) but sits in the absolutely
  positioned row-header layer UNDER the data cells, so every actionability
  check reports the pointer intercepted and `.click()` dies in a 30 s timeout.
  `dispatchMouse()` is the answer — the same one the zero-size-icon rule gives,
  for the opposite reason.
- **A bound aggregation stops at 100 items — that is the JSONModel default
  `sizeLimit`, not a broken binding.** The model holds all 123 mock rows while
  `getSuggestionItems()`/`getItems()` answers 100, so an assertion on the full
  mock row count fails against a perfectly faithful port (app 420). Assert the
  cap (or `>= 100`), and remember the original sample is capped the same way.
- **A BOOLEAN event arg is `X`/space on both runtimes — this divergence is
  CLOSED, and the workaround it produced is no longer needed.** It was real:
  a JSON boolean `t_arg` used to land in the transpiled backend verbatim as
  `'true'`/`'false'`, so `get_event_arg( ) = abap_false` never matched, the
  flag never flipped and the wire read as dead while the port was correct
  (app 421 hit it live in the 2026-08-22 sweep, app 099 carries the latent
  form). The framework now normalizes it at the boundary instead of leaving
  it to the runtime: `request_parse_event_args` has a `node_type-boolean`
  branch that runs `get_boolean( )`, so the argument reaches the app as `X`
  or a space whichever backend it runs on, and `A2UI5_PIN` (9fd5c20) carries
  it. abap2UI5's own suite pins all three cases on the transpiled backend -
  `true` → `X`, `false` → a space, and the JSON STRING `"true"` → the WORD,
  because the normalization is about the node TYPE and a port transporting
  the token deliberately must keep it.
  So: a new port may compare `= abap_true` directly and the smoke may drive
  such a wire. App 421's string tokens (`${$parameters>/isTopPage} ? 'top' :
  'sub'`) are left as they are - they work on both runtimes and rewriting a
  gate-verified port to remove a now-unnecessary workaround buys nothing -
  but do not copy them into anything new.
- **A recurring `START_TIMER` is a round-trip on its own schedule, and a
  click that lands on one is DROPPED.** View1.eB's busy guard drops every
  event fired while a round-trip is in flight, `waitForIdle` cannot know a
  tick is about to fire, and demo_004's welcome carousel ticks every eight
  seconds on the page most of its steps run on - so an interaction module
  over such an app flakes on whichever click a tick happens to overlap. Own
  the delay instead of racing it: `carouselDelay( )` in
  `meta/interactions/z2ui5_cl_smpc_demo_004.mjs` wraps the page's
  `setTimeout` to turn exactly the app's delay (8000 ms) into one the module
  chooses, and re-arms the one START_TIMER slot through the view's own
  `pageChanged` wire (`firePageChanged( )`), which replaces the pending tick.
  1e9 freezes it for the ordinary steps, 1500 ms makes the carousel leg take
  seconds instead of half a minute, and a reload is a fresh page that needs
  the hold again. No ABAP test hook: the class stays the snippet a reader
  copies (2026-09-27).
- **A bare `.sapMPopover` can wait on the WRONG popover.** An
  `OverflowToolbar` whose overflow was opened once (by `revealInOverflow( )` or
  a click) keeps its own closed `sap.m.Popover` in the DOM, and
  `page.waitForSelector('.sapMPopover')` checks the FIRST match - hidden, so it
  times out while the popover under test is open. Address the popover by its
  content (`.filter({ hasText: … })`) or id. Bit the overview app once its Demo
  apps button moved into the subheader's overflow (2026-10-08).
- **Click a MaskInput, then wait for its caret before typing.** Its
  `onfocusin` moves the caret to the first placeholder only in a `setTimeout`
  (`_positionCaret`), while the click leaves it where the mouse landed -
  mid-field. A key that beats the timer lands there and the rest overwrite
  each other from 0: demo_004 read `"1111-1111-___4-1111"` for
  `4111111111111111` on CI runners only (2026-10-08). Wait until
  `document.activeElement.selectionStart` is the first placeholder (0 on an
  empty mask), not a fixed sleep.
- **A frontend action can stop going through the UI5 API a module listens
  on.** abap2UI5#2855 opens a `URLHELPER` `REDIRECT` with `NEW_WINDOW: true`
  through `window.open( …, "noopener,noreferrer" )` instead of
  `URLHelper.redirect( )`, so a listener on URLHelper's `redirect` event heard
  nothing and app 084's Website leg read as a dead wire. Record the browser
  call the action ends in as well (084 wraps `window.open`, 2026-10-08).
