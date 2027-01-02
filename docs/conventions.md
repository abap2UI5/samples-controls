# ABAP code conventions — the long form of AGENTS §8

Moved here on 2027-01-01 from AGENTS.md as it stood at `be8dd517`;
[AGENTS.md](../AGENTS.md) §8 keeps the list of rules, this page the reasoning,
the examples and the gates that hold each one. Read it before writing or
reformatting ABAP in this repository.

The two authoritative ABAP style references for this repo are:

- **[SAP Clean ABAP](https://github.com/SAP/styleguides/tree/main/clean-abap)**
  (`clean-abap/CleanABAP.md`) — SAP's official style guide.
- **[DSAG ABAP-Leitfaden](https://github.com/1DSAG/ABAP-Leitfaden)** (1DSAG) —
  the German-community ABAP best-practice guide.

Plus the detailed conventions in the
[abap2UI5/samples AGENTS.md](https://github.com/abap2UI5/samples/blob/main/AGENTS.md)
(§7 code conventions, §9 app lifecycle, §10 view building, §11 app structure) —
the ports share that style. When these disagree, prefer Clean ABAP, then the
DSAG Leitfaden, then the samples style. Essentials:

- **Booleans use `abap_true` / `abap_false`, never the character literals `'X'` /
  `' '`** (Clean ABAP "Use abap_true and abap_false"); build them with
  `xsdbool( )`, feed a bound view attribute through the builder's `a( b = … )`.
  The **one deliberate exception is a positional `t_arg` element** (`t_arg TYPE
  string_table`): those are wire-protocol string tokens, so the descending flag of
  a `binding_call` sort etc. may be written as the plain string `` `X` `` — though
  `( abap_true )` (implicitly `c → string` = `'X'`) is preferred where it reads as
  the boolean it is (the framework defines that arg as "abap_bool as `X`/space").
- **Always the simplest possible notation**: omit parameters that equal the
  default (`get_event_arg( )`, not `get_event_arg( 1 )`), no pass-through
  methods, no explicit forms where the implicit one reads the same.
- **Derive values from the data when the original does** — `selected =
  t_items[ 1 ]-text.` like the sample's `oMData[0].text`, never the resolved
  literal (app 003).
- **`VALUE #( )` alignment is all-or-nothing**: one field per line with every
  `=` in the same column — and after renaming a field, re-align the WHOLE
  block including the TYPES definition (app 033).
- **Inline comments stay minimal**: one line at the exact spot of a deviation;
  multi-line rationale belongs in the sidecar, not the code (app 039).
- **Named view slots go through the `cs_view-*` constants, never a literal.**
  For a `control_by_id` action the view is its own `view` parameter on
  `follow_up_action` (no longer a positional `t_arg` slot):
  it defaults to `cs_view-main` (omit it for a main-view control — the id then
  resolves across all open slots), and for a popup/popover control pass
  `view = client->cs_view-popup` (`-popover` / `-nested` / `-nested2`), not the
  plain string `` `POPUP` `` (apps 004/013). The `t_arg` is now just
  `id, method, params`.
- **Never use an obsolete abap2UI5 custom control** — nor the builder helper
  that emits one (`_z2ui5( )->timer( )`, `->focus( )`, `->info_frontend( )`,
  …). abap2UI5 marks eight of its `z2ui5.cc` controls `// OBSOLETE:` and
  names the replacement; use that instead:

  | Obsolete control | Use |
  |---|---|
  | `Timer` | `cs_event-start_timer` |
  | `Focus` | `cs_event-set_focus` |
  | `Scrolling` | `cs_event-scroll_to` / `scroll_into_view` |
  | `Title` | `cs_event-set_title` |
  | `LPTitle` | `cs_event-set_title_launchpad` |
  | `Favicon` | `cs_event-set_favicon` |
  | `Info` | `client->get( )-s_device` / `-s_ui5` |
  | `History` | `client->hash_set( )` / `app_state_set_active( )` |

  The live companions (`Storage`, `MessageManager`, `MultiInputExt`, …) are
  not on that list. The source is abap2UI5's `bundle/webapp/cc/*.js` headers and
  `docs/removal-plan.md` §3. A replacement is not always a drop-in: the Timer
  ran in the browser, `START_TIMER` is a round-trip that every other
  round-trip cancels, so each response has to re-arm it (demo_004's
  carousel, 2026-09-27).
- Class names **lowercase** in `DEFINITION` and `IMPLEMENTATION`; not `FINAL`;
  `DEFINITION PUBLIC.` (never `CREATE PUBLIC`).
- Always include `PROTECTED SECTION.` and `PRIVATE SECTION.` (keep `PRIVATE`
  empty). Order per section: `TYPES`, then `DATA`, then `METHODS`.
- Backticks for string literals; string templates (`|...{ }...|`) for
  concatenation; `VALUE #( )` to reset, never `CLEAR` (pattern-lint
  `clear-statement` - the sentence stood unenforced while 70 `CLEAR`s
  accumulated, swept 2026-09-11).
- Prefix only tables (`t_`) and structures (`s_`); local types `ty_s_` / `ty_t_`.
  **No Hungarian prefix anywhere else** — `lv_`/`lt_`/`ls_`/`iv_`/`ev_`/`rv_`/
  `cv_`/`it_`/`et_`/`lr_`/`lc_` on a local, a parameter, a constant or an
  attribute are the SAP-classic prefixes this repo retired (pattern-lint
  `hungarian-prefix`; 56 classes carried 700+ of them until 2026-09-12). A
  boolean predicate such as `is_copy` is a name, not a prefix, and a framework
  parameter (`ev_container`) is not ours to rename.
- **A structure type opens on two lines**: `TYPES:` alone on its line,
  `BEGIN OF ty_s_x,` two columns further in, the components two more with
  their `TYPE` column aligned, `END OF ty_s_x.` under the `BEGIN` (pattern-lint
  `types-layout`; `scripts/json-to-abap.mjs` emits the form). `TYPES: BEGIN OF`
  on one line is the other layout the corpus mixed until 2026-09-12.
- **A model field mirrors the original JSON key verbatim** — `SupplierName` →
  `suppliername`, never `supplier_name` (the `port-a-sample` recipe; 71 classes
  still carried underscored mirrors until 2026-09-12). A port-invented helper
  field with no original key (`weight_state`, `start_at`) keeps its own name.
- **METHODS are declared in the order they are implemented** — main first,
  `model_init` last (pattern-lint `main-not-first` / `model-init-last`), and the
  DEFINITION lists them in that same order, so it reads as the table of
  contents of the implementation (51 classes declared them in another order
  until 2026-09-12). The `src/03` collection uses the same lifecycle names
  (`model_init`, `view_display`, `on_event`) and carries the port's `" @origin`
  line below `@summary`, with the status `collection - SAPUI5-only,
  hand-written, not a port`.
- Lifecycle: `check_on_navigated( )` is the DISPLAY branch and
  `check_on_event( )` the event branch, chained with `ELSEIF`. A
  `check_on_init( )` branch comes FIRST and only when something must happen
  once (`model_init( )`, or one or two control-state flags seeded inline) —
  `check_on_init( )` true implies `check_on_navigated( )` true, so an init
  branch that only calls `view_display( )` decides nothing, and
  `IF check_on_init( ) OR check_on_navigated( ).` is the same redundancy in
  another spelling. The abap2UI5 linter's `redundant-init-display` fails both
  (`view_gates`, `check:chains`).
- **A mock table is a table.** In a `VALUE #( )` of three or more rows with the
  same field list, every cell is padded to the width of its column; the LAST
  cell of a row stays unpadded so no spaces pile up before the closing `)`.
  A padded row that would break the 255-character limit is wrapped instead — at
  the same field boundaries in EVERY row (app 571 is the reference: 123 rows,
  all `3+4+4`), and a wrapped row is **not** padded inside its groups: that is
  571's shape, and padding a wrapped block is what carried apps 012/218/358
  past the 75,000-character `statement-too-long` budget on 2026-09-12. The
  headroom rule is `line-headroom`: no code line over 240 characters, 15 short
  of abaplint's hard 255 (478 lines sat in that band until 2026-09-12) — the
  generated `" @summary` / `" @origin` header comments are outside it, their
  generators clip them at 255 themselves and nothing grows them; a
  chain line repeated over 40 times in one method is `unrolled-chain-repetition`
  (all three pattern-lint). Rows with differing field lists (an optional
  field, a nested child table) have no column to align and are left alone.
  `scripts/json-to-abap.mjs` emits the padded form; `pattern-lint`'s
  `ragged-value-table` catches a hand-written one that drifted.
  **No mock table is one statement over 28 KB** (condensed: comments out,
  whitespace outside literals down to one blank): abaplint reports it from
  2.120.128 on at every syntax version ("Statement too long") and leaves it
  unparsed, so the 702 downport cannot split it either. A longer table goes
  on in `<var> = VALUE #( BASE <var> … ).` statements of at most 20,000
  condensed characters - `json-to-abap --var` writes that by itself, and
  the 28 tables that were longer were split so on 2026-12-11.
- **A call that fits on one line goes on one line** (budget 120 characters).
  Stacking parameters is for calls that do not fit, not for calls that happen
  to have two: `client->popover_display( xml = popup->stringify( ) by_id = by_id ).`
  is 71 characters. Outside the view chain only — the chain has its own layout
  (`view-chain-layout`), and a wrapped `t_arg` list stays wrapped, hanging under
  its first element.
- **One canonical prefix per XML namespace, corpus-wide** — the `xmlns:`
  declarations and every `ns = \`…\`` use follow this table, whatever the
  original view declared:

  | Namespace | Prefix | | Namespace | Prefix |
  |-----------|--------|-|-----------|--------|
  | `sap.m` (when not the default) | `m` | | `sap.ui.unified` | `u` |
  | `sap.ui.core` | `core` | | `sap.f` | `f` |
  | `sap.ui.core.mvc` | `mvc` | | `sap.f.cards` | `card` |
  | `sap.ui.layout` | `l` | | `sap.ui.table` | `table` |
  | `sap.ui.layout.form` | `form` | | `sap.ui.table.rowmodes` | `trm` |
  | `sap.ui.layout.cssgrid` | `grid` | | `sap.ui.table.plugins` | `tp` |
  | `sap.ui.integration.widgets` | `w` | | `sap.m.plugins` | `plugins` |
  | `sap.tnt` | `tnt` | | `sap.uxap` | `uxap` |
  | `sap.m.table` | `mt` | | | |

  Majority spelling won each row on 2026-09-12, with two decisions: `f` is
  reserved for `sap.f`, so `sap.ui.layout.form` — which 59 classes had as `f`
  against 47 classes' `sap.f` — is `form`. `sap.m.table` (one port, 574) took
  `mt` on 2026-10-08, because its original's `table` is `sap.ui.table`'s
  prefix here. **pattern-lint's `xmlns-prefix` gates the table in both
  directions** (a listed namespace under another prefix, a listed prefix bound
  to another namespace) over all of `src/`; its copy is
  `scripts/lib/ns-prefixes.mjs`, and a tooling test holds that file to this
  table — change both together. This trades one-to-one fidelity of
  the *prefix* for corpus-wide readability (a maintainer-visible decision,
  revertible per row); it is safe for the gates because `structural-diff`
  resolves every prefix to its namespace URI before comparing — a prefix is
  not a control. Only namespace prefixes are touched: a `core:require`
  value, a `class` or an `id` string is content.
- Build views with `z2ui5_cl_ui5_view_builder` (see the `port-a-sample` guide — the only
  view builder used in this repo; the class itself lives in the **abap2UI5 core
  repo** under *its* `src/02/` — not this repo's `src/02/`, which is the
  `sap.ui` port package); `client->view_display( view->stringify( ) )` as a
  standalone final statement.
- **ABAP Doc (`"!`) is parsed as HTML.** A raw `<…>` is read as an HTML tag, so
  never put a literal UI5 element (`<mvc:View>`) or any other `<tag>` in a `"!`
  comment — write it plain (`mvc:View element`) or escape it as `&lt;tag&gt;`.
  A `<tag>` there is flagged as an unsupported *and* unclosed HTML tag (was a
  warning on `z2ui5_cl_ui5_view_builder`, and again on the headless frontend simulator —
  since moved to [abap2UI5/test](https://github.com/abap2UI5/test) — where a
  placeholder `<class name>` had to become `&lt;class name&gt;`).

**Run `abaplint` after every change — 0 issues before committing.**
