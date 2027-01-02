/*
 * overview-emit — the EMITTER: the model rendered as the in-system overview
 * app's ABAP class and its abapGit XML.
 *
 * The third seam out of generate-overview.mjs (2026-08-28). Everything here is
 * about what ABAP looks like — column widths, the 255-character line limit,
 * the statement-size budgets and text hoisting that keep a generated statement
 * inside what the compiler accepts, and the two template strings. Nothing here
 * reads meta/ or the universe.
 */

/*
 * The block below sits at COLUMN 0 inside the function on purpose: it is the
 * code as it stood in generate-overview.mjs, moved and not rewritten, and
 * re-indenting it would change the leading whitespace inside the template
 * literals - which IS the generated ABAP. The split is proven by the generated
 * class being byte-identical, so the diff has to be a pure move.
 */

/**
 * @param {object}   o
 * @param {object[]} o.apps   the rows from overview-model.mjs
 * @param {object[]} o.demos  the src/04 demo-app rows (buildDemoApps)
 * @param {string}   o.CLASS  the generated class name
 * @returns {{ abap: string, xml: string }}
 */
export function emitOverview({ apps, demos: demosIn, CLASS }) {
// Every class name the overview NAMES is written without the z2ui5_ prefix
// and gets the installation's prefix at run time (own_prefix( )): the
// namespace rename (npm run rename) rewrites references, never a literal, so
// a literal z2ui5_cl_smpc_app_001 would start the ORIGINAL class in a renamed
// installation. Written out it is also what .github/scripts/rename.mjs
// refuses.
const unprefixed = (cls) => cls.replace(/^z2ui5_/i, '');
apps = apps.map((a) => ({ ...a, cls: unprefixed(a.cls) }));
const demos = demosIn.map((d) => ({ ...d, cls: unprefixed(d.cls) }));
// aligned VALUE #( ) rows — only the generation-time facts; the URLs are built
// at runtime in view_display (the abap2UI5 start URL needs the system origin)
const w = (k) => Math.max(...apps.map((a) => a[k].length));
const wm = w('module'), wc = w('control'), wn = w('name'), wl = w('cls'), wf = w('file');
// render a string as ABAP backtick literals, splitting long text to stay < 255 cols
const abapParts = (s) => {
  const q = (x) => '`' + x + '`';
  const esc = s.replace(/`/g, '``');
  if (esc.length <= 200) return [q(esc)];
  const parts = [];
  let rest = esc;
  while (rest.length > 200) {
    let cut = rest.lastIndexOf(' ', 200);
    if (cut < 100) cut = 200;
    // never split a doubled backtick escape across two literals: if an odd
    // number of consecutive backticks ends at the cut, shift the cut past the pair
    let bt = 0;
    while (bt < cut && rest[cut - 1 - bt] === '`') bt++;
    if (bt % 2 === 1) cut++;
    parts.push(rest.slice(0, cut));
    rest = rest.slice(cut);
  }
  if (rest) parts.push(rest);
  return parts.map(q);
};
// --- statement-size budgets (see the catalog emission block below) ---
// every emitted statement stays well under ABAP's maximum permitted statement
// length, in characters and in tokens
const CHUNK_CHARS = 3000;   // max source characters per VALUE #( ) statement
const CHUNK_ROWS = 6;       // max catalog rows per VALUE #( ) statement
const HOIST_CHARS = 900;    // a single field value longer than this is hoisted
const ASSIGN_CHARS = 1200;  // max source characters per hoisted-text statement

// a text too long to sit inside its row: assigned to a local variable in one or
// more `textN = [textN &&] `…` && `…`.` statements, each of bounded size
const hoistStatements = (name, parts) => {
  const groups = [];
  for (const p of parts) {
    const last = groups[groups.length - 1];
    if (!last || last.chars + p.length > ASSIGN_CHARS) groups.push({ parts: [p], chars: p.length });
    else { last.parts.push(p); last.chars += p.length; }
  }
  const indent = ' '.repeat(7 + name.length);
  return groups.map((g, i) =>
    `    ${name} = ${i === 0 ? '' : `${name} && `}${g.parts.join(` &&\n${indent}`)}.`);
};

const rows = apps.map((a) => {
  const base =
    `      ( module = \`${a.module}\`${' '.repeat(wm - a.module.length)}` +
    ` control = \`${a.control}\`${' '.repeat(wc - a.control.length)}` +
    ` name = \`${a.name}\`${' '.repeat(wn - a.name.length)}` +
    ` class = \`${a.cls}\`${' '.repeat(wl - a.cls.length)}` +
    ` path = \`${a.file}\`${' '.repeat(wf - a.file.length)}`;
  const extras = [];
  // long texts do not fit into the row's own statement - hoist them into
  // preceding textN assignments and reference the variable in the row
  const prelude = [];
  let hoisted = 0;
  const text = (v) => {
    const parts = abapParts(v);
    const inline = parts.join(' &&\n                 ');
    if (inline.length <= HOIST_CHARS) return inline;
    const name = `text${++hoisted}`;
    prelude.push(...hoistStatements(name, parts));
    return name;
  };
  extras.push(`score = ${a.score}`);
  extras.push(`score_tip = ${text(a.score_tip)}`);
  if (a.src_ref) extras.push(`src_ref = \`${a.src_ref}\``);
  if (a.since) extras.push(`since = \`${a.since}\``);
  if (a.since_post171) extras.push('since_post171 = abap_true');
  if (a.ui5_only) extras.push('ui5_only = abap_true');
  if (a.is_post171) extras.push('is_post171 = abap_true');
  if (a.is_deprecated) extras.push('is_deprecated = abap_true');
  if (a.dep_text) extras.push(`dep_text = ${text(a.dep_text)}`);
  if (a.checked) extras.push(`checked = ${text(a.checked)}`);
  if (a.notes) extras.push(`notes = ${text(a.notes)}`);
  if (a.post171) extras.push(`post171 = ${text(a.post171)}`);
  const row = extras.length ? `${base}\n        ${extras.join('\n        ')} )` : `${base} )`;
  return { row, prelude, hoisted };
});

// --- catalog emission: one VALUE #( ) per size-bounded chunk ---
// A single VALUE #( ) holding every catalog row blows ABAP's maximum permitted
// statement length (the rows carry long notes/score_tip literals, so 246 rows
// are ~400 kB of source). Splitting the rows into a fixed number of parts does
// not hold - the catalog keeps growing and each part grows with it - so chunk
// by the actual emitted size instead: start a new statement as soon as the
// current one would exceed CHUNK_CHARS or CHUNK_ROWS. The first statement
// builds result, every following one appends via VALUE #( BASE result ).
// A row whose texts were hoisted gets a statement of its own, right behind its
// textN assignments - the variables are reused by every later row, so no
// second row may sit in the same statement.
const chunks = [];
let open = null;
for (const r of rows) {
  if (r.prelude.length) {
    open = null;
    chunks.push({ prelude: r.prelude, rows: [r.row] });
    continue;
  }
  if (!open || open.rows.length >= CHUNK_ROWS || open.chars + r.row.length > CHUNK_CHARS) {
    open = { prelude: [], rows: [r.row], chars: r.row.length };
    chunks.push(open);
  } else {
    open.rows.push(r.row);
    open.chars += r.row.length;
  }
}
// The catalogue is wrapped in a ` abap2ui5lint-disable ... abap2ui5lint-enable`
// block (see the get_catalog template below). The linter parses directives
// per LINE, on any comment and on any literal alike, and an -enable closes
// every open block - so a sidecar text that quoted the closing directive
// would re-open the linter on the rest of the catalogue, and the prose-as-code
// findings the block exists for would come back one sidecar at a time. A
// -disable inside the block is harmless (the final -enable closes both), so
// only the closing word is refused, loudly, with the sidecar to fix.
for (const a of apps) {
  for (const k of ['score_tip', 'dep_text', 'checked', 'notes', 'post171']) {
    if (/abap2ui5lint-enable\b/.test(a[k] || '')) {
      throw new Error(`${a.cls}: the sidecar text in '${k}' quotes 'abap2ui5lint-enable', which would close the catalogue's linter block early - rephrase it`);
    }
  }
}
const catalogStatements = chunks
  .map((c, i) =>
    [...c.prelude, `    result = VALUE #(${i === 0 ? '' : ' BASE result'}\n${c.rows.join('\n')} ).`].join('\n'))
  .join('\n\n');
// the hoist variables, declared once at the top of get_catalog (definitions_top)
const maxHoist = Math.max(0, ...rows.map((r) => r.hoisted));
const catalogDecl = Array.from({ length: maxHoist }, (_, i) => `    DATA text${i + 1} TYPE string.`).join('\n');

// --- client-side (roundtrip-free) filter & sort, both via cs_event-binding_call
// wired through follow_up_action (see abap2UI5 z2ui5_if_client / FrontendAction.js):
// the value/direction is resolved on the frontend, the model stays untouched. ---
const ID_TABLE = 'idOverviewTable';
// the shared overview header's navigation event - the class to jump to travels
// as its event argument (see render_header / on_event)
const EV_NAV = 'NAV_APP';
const EV_INSTALL = 'INSTALL';
// a Contains filter on the FILTER blob column; valExpr is a client-resolved
// $-expression (the search field's newValue/query). Empty value clears it.
const filterCall = (valExpr) =>
  'client->follow_up_action( val = client->cs_event-binding_call' +
  ` t_arg = VALUE #( ( \`${ID_TABLE}\` ) ( \`items\` ) ( \`filter\` ) ( \`FILTER\` ) ( \`Contains\` ) ( \`${valExpr}\` ) ) )`;
// a Sorter on one column path; descending passes the string `X` (the framework
// reads this positional t_arg element as an abap_bool - X/space), ascending omits
// it. t_arg is a STRING_TABLE, so the element must be a string literal, not the
// char-typed abap_true (`abap_true` and a string row are incompatible under the
// strict ABAP syntax check).
const sortCall = (path, desc) =>
  'client->follow_up_action( val = client->cs_event-binding_call' +
  ` t_arg = VALUE #( ( \`${ID_TABLE}\` ) ( \`items\` ) ( \`sort\` ) ( \`${path}\` )${desc ? ' ( `X` )' : ''} ) )`;

// a sortable column: header label + ascending/descending sort icons (client-side)
const sortableColumn = (label, path) => `                        )->ele( \`Column\`
                            )->ele( \`HBox\`
                                )->a( n = \`alignItems\` v = \`Center\`

                                )->tag( \`Text\`
                                    )->a( n = \`text\` v = \`${label}\`
                                )->tag( \`core:Icon\`
                                    )->a( n = \`src\`     v = \`sap-icon://sort-ascending\`
                                    )->a( n = \`tooltip\` v = \`Sort by ${label} ascending\`
                                    )->a( n = \`class\`   v = \`sapUiTinyMarginBegin\`
                                    )->a( n = \`press\`   v = ${sortCall(path, false)}
                                )->tag( \`core:Icon\`
                                    )->a( n = \`src\`     v = \`sap-icon://sort-descending\`
                                    )->a( n = \`tooltip\` v = \`Sort by ${label} descending\`
                                    )->a( n = \`press\`   v = ${sortCall(path, true)}

                            )->end(
                        )->end(`;
// a plain (non-sortable) column: header label only, plus optional Column attrs
const plainColumn = (label, attrs = []) => {
  // the v = column aligned across the block (view-chain-layout rule 5,
  // pattern-lint chain-value-column)
  const w = Math.max(0, ...attrs.map(([n]) => n.length));
  const attrLines = attrs.map(([n, v]) => `                            )->a( n = \`${n}\`${' '.repeat(w - n.length)} v = \`${v}\``).join('\n');
  const head = attrs.length
    ? `                        )->ele( \`Column\`\n${attrLines}\n\n                            )->tag( \`Text\``
    : `                        )->ele( \`Column\`\n                            )->tag( \`Text\``;
  return `${head}\n                                )->a( n = \`text\` v = \`${label}\`\n\n                        )->end(`;
};
// column order (mirrored 1:1 by the cells below): Since sits after Control,
// Version + Open are the trailing non-sortable columns
const columnsBlock = [
  sortableColumn('Module', 'MODULE'),
  sortableColumn('Control', 'CTRL_NAME'),
  sortableColumn('Since', 'SINCE_SORT'),
  sortableColumn('Sample', 'NAME'),
  sortableColumn('abap2UI5', 'CLASS'),
  sortableColumn('Rating', 'SCORE'),
  plainColumn('Open', [['width', '9rem'], ['hAlign', 'Center']]),
].join('\n');
// the demo-app table (src/04): a whole application per row, so none of the
// port columns apply - five rows, so no sort icons either; Open mirrors the
// ports table's start button
const demoColumnsBlock = [
  plainColumn('App'),
  plainColumn('Category'),
  plainColumn('Description'),
  plainColumn('abap2UI5'),
  plainColumn('Open', [['width', '9rem'], ['hAlign', 'Center']]),
].join('\n');
// get_demo_apps( ): one aligned VALUE #( ) - a handful of short rows, far
// below the statement budget the port catalog is chunked against
const dw = (k) => Math.max(0, ...demos.map((d) => abapParts(d[k])[0].length));
const dwn = dw('name'), dwc = dw('category'), dwl = dw('cls');
const demoRows = demos.map((d) => {
  const lit = (k, wd) => { const v = abapParts(d[k])[0]; return v + ' '.repeat(wd - v.length); };
  return `      ( name = ${lit('name', dwn)} category = ${lit('category', dwc)} class = ${lit('cls', dwl)}` +
    ` descr = ${abapParts(d.descr).join(' &&\n              ')} )`;
});
const demoStatement = demoRows.length
  ? `    result = VALUE #(\n${demoRows.join('\n')} ).`
  : '    result = VALUE #( ).';

/* The two search lines every app in the sample repositories carries (AGENTS,
 * "Metadata: what goes on the class"). They are written HERE rather than by
 * generate-summary.mjs / generate-keywords.mjs because this file is generated:
 * those two skip this class by name, and if they did not, whichever generator
 * ran last would win and the other's drift gate would go red.
 *
 * Unlike a port's, they are not derived from anything - this app has no
 * upstream sample and no meta sidecar. It is one class, so it is written. */
const abap = `" @keywords overview catalogue index all samples search sort filter start ports demo apps
" @summary Every ported demo kit sample in one searchable, sortable table - control, sample, class and rating - linking to the OpenUI5 original and starting the port in the system, plus the rebuilt demo apps behind a button of their own.
"! Generated overview app - lists every abap2UI5 api sample app in a table.
"! The search field filters the table on the client (binding_call Contains, no
"! round-trip); its query is two-way bound (search_query), so it survives a
"! round-trip or an app state restore (draft) and view_display re-applies the
"! filter via follow_up_action.
"! The title carries the ported-app count in parentheses. The sortable Since
"! column (next to Control) shows the UI5 release the CONTROL appeared in (from
"! ui5/universe.json; blank when older than tracking / since forever). It is
"! coloured orange (ObjectStatus Warning) when newer than UI5 1.71; a deprecated
"! control's name is struck through (FormattedText htmlText, so the strikethrough
"! can vary per row). There is no per-SAMPLE Since column - whether a sample needs
"! a release newer than 1.71 is carried by the Hide-newer-than-1.71 filter and
"! spelled out in the Open column's info popover.
"! The page has no header of its own: render_header( ) puts a Bar into its
"! customHeader, with the back button and the title on the left and the SHARED
"! OVERVIEW HEADER of the abap2UI5 family on the right - one core:Icon per
"! sample repository, then, set apart by a wider margin (NOT a separator
"! control - a block-level child breaks the row on UI5 1.71, see
"! render_header( )), the documentation and this
"! repository, each explaining itself in its tooltip. Every repository is
"! installed on its own, so each icon decides for itself - class_installed( )
"! instantiates the target class, an installed overview app is entered with
"! nav_app_call( ) (the back button returns), and a missing one opens a popover
"! saying it has to be installed first, with the link to its repository. There
"! are two states and no more: active, and the ONE inactive icon - this
"! repository's own entry, greyed out with no press, so the row reads the same
"! in all three overviews. Keep it in sync with the copies in abap2UI5/samples
"! and abap2UI5/samples-stack.
"! Three header checkboxes (default all on) filter the table
"! entirely on the client via each row's visible expression: Hide non-OpenUI5,
"! Hide newer than 1.71 (2020), Hide deprecated (the ui5_only flag behind the
"! first one has no column of its own - the badge column was dropped 2026-07-29).
"! A Shell switch toggles the
"! sap.m.Shell letterboxing (appWidthLimited), client-side. Navigation lives in
"! the trailing Open column, which carries three buttons, each anchored to its
"! own runtime id. The chain-link one opens the LINKS popover: four full-width
"! Transparent Buttons - Control API Reference, Sample Link, Sample Source Code,
"! abap2UI5 Source Code, each opening its target in a new tab through the
"! URLHELPER REDIRECT frontend action (a Button carries no href, and open_new_tab
"! is same-origin only). The second starts
"! this abap2UI5 app directly in a new tab (open_new_tab; the start URL is
"! same-origin, so it passes isValidRedirectURL) - the overview stays open in its
"! own tab. The trailing information one opens the INFO popover with the
"! port's generation notes - live-check status, the members that need a release
"! newer than 1.71, and the deviation list as a bullet list; it renders only on a
"! row that carries at least one of the three.
"! The Rating column is a 1-5 "by feel" score of
"! how much attention a port deserves (not coloured): app complexity, how heavily
"! it was reworked/corrected (IMPROVISED/DROPPED_171/SUBSET_DATA/NOTE), whether it
"! was reviewed/discussed (it carries a checked block), and how important a live
"! re-test is (pending LIVE_TESTs, roundtrip-free wiring, popups, needs-newer-UI5);
"! 1 = simple faithful 1:1, 5 = complex/reworked/worth a close look. Sort it
"! descending to surface the samples worth a closer manual look.
"! Both popovers are backend round-trips, but the row's press carries only its
"! CLASS: the generation notes, the live-check text and the four reference URLs
"! are looked up from the catalog in on_event, so they never enter the bound
"! model. Only bound columns are public state, which keeps the persisted draft
"! (and the model JSON of every render) small - a transpiled runtime such as
"! the playground re-parses that draft on every round-trip.
"! A button in the subheader opens the src/04 demo apps in a dialog - whole
"! applications, which have no meta sidecar and come from ui5/demoapps.json.
"! Its small table carries only what is true for a whole app (name, category,
"! description, class) and the Open column's start button; no control, no
"! rating, no deviation flags, and neither the search nor the header filters
"! touch it.
"! The search field above the table filters all rows by a
"! substring over the text columns (module, control, since, sample,
"! class) only, and each sortable column header carries ascending/
"! descending sort icons - both run entirely on the frontend
"! (cs_event-binding_call via follow_up_action, no server round-trip). Do not edit
"! by hand - regenerate with scripts/generate-overview.mjs
CLASS ${CLASS} DEFINITION PUBLIC.

  PUBLIC SECTION.
    INTERFACES z2ui5_if_app.

    " the BOUND row - only what the table renders, sorts or filters on. Every
    " public attribute is part of the app state the framework persists as a
    " draft and re-parses on the next round-trip, so the heavy per-port text
    " (generation notes, live-check note, the four reference URLs) is
    " deliberately NOT here: it is looked up server-side from the catalog when
    " a popover asks for it (see on_event). Keeping it in the model made the
    " draft ~578 kB and every round-trip of a transpiled runtime took
    " ~30 s in the XML parse (which is quadratic there); the split brings the
    " draft to ~199 kB and the round-trip to ~3-4 s on the same machine.
    TYPES:
      BEGIN OF ty_s_row,
        module        TYPE string,
        ctrl_name     TYPE string,
        name          TYPE string,
        class         TYPE string,
        start_url     TYPE string,
        has_check     TYPE abap_bool,
        has_notes     TYPE abap_bool,
        has_p171      TYPE abap_bool,
        since         TYPE string,
        since_sort    TYPE string,
        since_post171 TYPE abap_bool,
        ui5_only      TYPE abap_bool,
        is_post171    TYPE abap_bool,
        is_deprecated TYPE abap_bool,
        dep_text      TYPE string,
        ctrl_html     TYPE string,
        score         TYPE i,
        score_tip     TYPE string,
        filter        TYPE string,
      END OF ty_s_row.
    TYPES ty_t_row TYPE STANDARD TABLE OF ty_s_row WITH EMPTY KEY.
    " a demo app (src/04) - a whole application, so none of the port columns
    " above apply; a handful of short rows, bound as they are generated
    TYPES:
      BEGIN OF ty_s_demo,
        name      TYPE string,
        category  TYPE string,
        descr     TYPE string,
        class     TYPE string,
        start_url TYPE string,
      END OF ty_s_demo.
    TYPES ty_t_demo TYPE STANDARD TABLE OF ty_s_demo WITH EMPTY KEY.

    DATA t_app TYPE ty_t_row.
    DATA t_demo TYPE ty_t_demo.
    " the search field's text (two-way, so it survives a round-trip and the
    " draft): the filter itself runs on the client, but only a value that is
    " part of the MODEL comes back when the app is restored. view_display
    " re-applies the filter for a non-initial query via follow_up_action.
    DATA search_query TYPE string.
    " sap.m.Shell letterboxing toggle (two-way, drives Shell appWidthLimited)
    DATA shell_on  TYPE abap_bool.
    " header filter checkboxes (two-way; each row's visible expression binding
    " hides it when the matching flag is set and the row carries that trait)
    DATA hide_non_ui5   TYPE abap_bool.
    DATA hide_post171   TYPE abap_bool.
    DATA hide_deprecated TYPE abap_bool.

  PROTECTED SECTION.
    " the full catalog row - the generated facts plus everything derived from
    " them. It lives only in local variables (get_catalog is a METHOD, never an
    " attribute), so none of it reaches the persisted app state.
    TYPES:
      BEGIN OF ty_s_app,
        module        TYPE string,
        control       TYPE string,
        ctrl_name     TYPE string,
        name          TYPE string,
        class         TYPE string,
        path          TYPE string,
        src_ref       TYPE string,
        api_url       TYPE string,
        js_url        TYPE string,
        ui5_url       TYPE string,
        abap_url      TYPE string,
        start_url     TYPE string,
        checked       TYPE string,
        has_check     TYPE abap_bool,
        notes         TYPE string,
        has_notes     TYPE abap_bool,
        post171       TYPE string,
        has_p171      TYPE abap_bool,
        since         TYPE string,
        since_sort    TYPE string,
        since_post171 TYPE abap_bool,
        ui5_only      TYPE abap_bool,
        is_post171    TYPE abap_bool,
        is_deprecated TYPE abap_bool,
        dep_text      TYPE string,
        ctrl_html     TYPE string,
        score         TYPE i,
        score_tip     TYPE string,
        filter        TYPE string,
      END OF ty_s_app.
    TYPES ty_t_app TYPE STANDARD TABLE OF ty_s_app WITH EMPTY KEY.

    DATA client TYPE REF TO z2ui5_if_client.

    " the overview apps of the abap2UI5 family, in the order the shared header
    " renders them - each repository is installed on its own, so the header
    " asks per entry whether its overview app is on THIS system
    " sap.ui.core.IconColor knows no blue - Positive, Critical, Negative and
    " Neutral are the semantic four - so the interactive icons of the header
    " carry the accent of the sap_horizon theme as a plain CSS colour, and the
    " one that leads nowhere keeps the semantic grey
    CONSTANTS:
      BEGIN OF cs_color,
        active   TYPE string VALUE \`#0064D9\`,
        inactive TYPE string VALUE \`Neutral\`,
      END OF cs_color.

    " the overview apps of the three sample repositories, without the
    " installation's prefix - header_button( ) puts it in front (own_prefix)
    CONSTANTS:
      BEGIN OF cs_overview,
        samples      TYPE string VALUE \`cl_smp_app_000\`,
        samples_old  TYPE string VALUE \`cl_demo_app_g00\`,
        controls     TYPE string VALUE \`cl_smpc_app_000\`,
        " this overview app before its 2026-08 rename to the three-digit
        " number scheme - an installation that predates it still answers to
        " this name (the dmo-era name is older still and no longer tried)
        controls_old TYPE string VALUE \`cl_smpc_app_overview\`,
        stack        TYPE string VALUE \`cl_smps_app_000\`,
        " the overview app of samples-stack before its 2026-08 rename to
        " three-digit app numbers - an installation that predates it still
        " answers to this name
        stack_old    TYPE string VALUE \`cl_smps_app_00\`,
      END OF cs_overview.

    CONSTANTS:
      BEGIN OF cs_url,
        docs     TYPE string VALUE \`https://abap2UI5.org\`,
        samples  TYPE string VALUE \`https://github.com/abap2UI5/samples\`,
        controls TYPE string VALUE \`https://github.com/abap2UI5/samples-controls\`,
        stack    TYPE string VALUE \`https://github.com/abap2UI5/samples-stack\`,
      END OF cs_url.

    METHODS on_event.
    METHODS row_of
      IMPORTING
        val           TYPE string
      RETURNING
        VALUE(result) TYPE ty_s_app.
    METHODS view_display.
    METHODS derive
      CHANGING
        app TYPE ty_s_app.
    METHODS get_catalog
      RETURNING
        VALUE(result) TYPE ty_t_app.
    METHODS get_demo_apps
      RETURNING
        VALUE(result) TYPE ty_t_demo.
    " the URL that starts an app of this system in a new tab - one formula for
    " the port rows (derive) and the demo-app rows (view_display)
    METHODS start_url_of
      IMPORTING
        class         TYPE string
      RETURNING
        VALUE(result) TYPE string.
    " The header every abap2UI5 overview app shares - see the class
    " documentation. Keep it in sync with the copies in abap2UI5/samples and
    " abap2UI5/samples-stack.
    METHODS render_header
      IMPORTING
        page  TYPE REF TO z2ui5_cl_ui5_view_builder
        title TYPE string.
    " A repository that is not on this system stays clickable and says what is
    " missing - a popover on the icon that was pressed, with the GitHub link to
    " install it from.
    " The src/04 demo apps in a dialog, opened from the subheader button.
    METHODS demo_display.
    METHODS install_display
      IMPORTING
        anchor TYPE string
        href   TYPE string
        name   TYPE string.
    METHODS header_button
      IMPORTING
        toolbar     TYPE REF TO z2ui5_cl_ui5_view_builder
        icon        TYPE string
        " the entry's name - the tooltip opens with it and the popover of an
        " uninstalled repository is titled after it
        name        TYPE string
        descr       TYPE string
        href        TYPE string
        class       TYPE string OPTIONAL
        " the overview app's PREVIOUS name, tried when CLASS is not on the
        " system: a repository that renamed its overview app is installed under
        " both names in the wild for a while
        class_old   TYPE string OPTIONAL
        here        TYPE abap_bool DEFAULT abap_false
        " this entry opens a new group of the header row, so it carries the
        " wider margin that sets the groups apart - see render_header( )
        group_start TYPE abap_bool DEFAULT abap_false.
    METHODS class_installed
      IMPORTING
        val           TYPE string
      RETURNING
        VALUE(result) TYPE abap_bool.
    " the prefix this installation's classes carry - see the method
    METHODS own_prefix
      RETURNING
        VALUE(result) TYPE string.
    METHODS link_press
      IMPORTING
        url           TYPE string
      RETURNING
        VALUE(result) TYPE string.

  PRIVATE SECTION.
ENDCLASS.


CLASS ${CLASS} IMPLEMENTATION.

  METHOD z2ui5_if_app~main.

    me->client = client.
    IF client->check_on_init( ).
      " default filtering (all on) + Shell on, set once so later round-trips keep
      " whatever the user toggled (the flags are two-way bound)
      shell_on        = abap_true.
      hide_non_ui5    = abap_true.
      hide_post171    = abap_true.
      hide_deprecated = abap_true.
      view_display( ).
    ELSEIF client->check_on_navigated( ).
      view_display( ).
    ELSEIF client->check_on_event( ).
      on_event( ).
    ENDIF.

  ENDMETHOD.


  METHOD on_event.

    " the app the shared header navigates to (WHEN \`${EV_NAV}\` below) - declared
    " here because abaplint wants every definition at the top of the routine
    DATA li_app TYPE REF TO z2ui5_if_app.

    CASE client->get_event( ).

      WHEN \`LINKS\`.
        " the four link buttons for the pressed row, opened in a popover
        " anchored to the button (arg 2). Only the row KEY travels through the
        " client (arg 1, \`\${CLASS}\`) - the URLs are rebuilt here from the
        " catalog, so they never sit in the bound model and never bloat the draft.
        DATA(link) = row_of( client->get_event_arg( ) ).
        DATA(api)  = link-api_url.
        DATA(js)   = link-js_url.
        DATA(ui5)  = link-ui5_url.
        " NOT DATA(abap): the transpiler emits \`let abap\` for it, which shadows
        " open-abap's runtime global \`abap\` for the WHOLE method - so every
        " earlier \`abap.\` in on_event( ) hits that binding's temporal dead zone
        " and the first roundtrip answers HTTP 500 with \"Cannot access 'abap'
        " before initialization\". Legal ABAP, green in abaplint and in every
        " gate here, and it took down the overview app for a week.
        DATA(abap_src) = link-abap_url.

        DATA(links) = z2ui5_cl_ui5_view_builder=>factory( ).
        DATA(box) = links->ele( n = \`FragmentDefinition\` ns = \`core\`
            )->a( n = \`xmlns\`      v = \`sap.m\`
            )->a( n = \`xmlns:core\` v = \`sap.ui.core\`

            )->ele( \`Popover\`
                )->a( n = \`title\`        v = \`Links\`
                )->a( n = \`placement\`    v = \`Auto\`
                )->a( n = \`contentWidth\` v = \`26rem\`

                )->ele( \`VBox\`
                    )->a( n = \`class\` v = \`sapUiContentPadding\` ).

        " One full-width Transparent Button per target, stacked in the VBox. A
        " Button cannot carry an href, and cs_event-open_new_tab is same-origin
        " only (isValidRedirectURL), so the press goes through the URLHELPER
        " REDIRECT frontend action with { URL, NEW_WINDOW: true } - the same
        " new-tab behaviour a Link target="_blank" had, client-side and with no
        " round-trip. The URL is also the tooltip, so it stays readable/copyable.
        " The three OpenUI5 targets are empty for a ui5_only row (the control is
        " not in the OpenUI5 checkout), so each renders only when it resolves.
        IF api IS NOT INITIAL.
          box->tag( \`Button\`
              )->a( n = \`text\`    v = \`Control API Reference\`
              )->a( n = \`icon\`    v = \`sap-icon://document-text\`
              )->a( n = \`type\`    v = \`Transparent\`
              )->a( n = \`width\`   v = \`100%\`
              )->a( n = \`tooltip\` t = api
              )->a( n = \`class\`   v = \`sapUiTinyMarginBottom\`
              )->a( n = \`press\`   v = link_press( api ) ).
        ENDIF.
        IF ui5 IS NOT INITIAL.
          box->tag( \`Button\`
              )->a( n = \`text\`    v = \`Sample Link\`
              )->a( n = \`icon\`    v = \`sap-icon://sys-monitor\`
              )->a( n = \`type\`    v = \`Transparent\`
              )->a( n = \`width\`   v = \`100%\`
              )->a( n = \`tooltip\` t = ui5
              )->a( n = \`class\`   v = \`sapUiTinyMarginBottom\`
              )->a( n = \`press\`   v = link_press( ui5 ) ).
        ENDIF.
        IF js IS NOT INITIAL.
          box->tag( \`Button\`
              )->a( n = \`text\`    v = \`Sample Source Code\`
              )->a( n = \`icon\`    v = \`sap-icon://source-code\`
              )->a( n = \`type\`    v = \`Transparent\`
              )->a( n = \`width\`   v = \`100%\`
              )->a( n = \`tooltip\` t = js
              )->a( n = \`class\`   v = \`sapUiTinyMarginBottom\`
              )->a( n = \`press\`   v = link_press( js ) ).
        ENDIF.
        box->tag( \`Button\`
            )->a( n = \`text\`    v = \`abap2UI5 Source Code\`
            )->a( n = \`icon\`    v = \`sap-icon://syntax\`
            )->a( n = \`type\`    v = \`Transparent\`
            )->a( n = \`width\`   v = \`100%\`
            )->a( n = \`tooltip\` t = abap_src
            )->a( n = \`press\`   v = link_press( abap_src ) ).

        " say why the reference links are missing rather than leaving a gap
        IF api IS INITIAL.
          box->tag( \`MessageStrip\`
              )->a( n = \`text\`     v = \`This control is in no OpenUI5 checkout, so this sample has no Control API Reference, Sample Link or Sample Source Code.\`
              )->a( n = \`type\`     v = \`Information\`
              )->a( n = \`showIcon\` v = \`true\`
              )->a( n = \`class\`    v = \`sapUiSmallMarginTop\` ).
        ENDIF.

        client->popover_display( xml = links->stringify( ) by_id = client->get_event_arg( 2 ) ).

      WHEN \`INFO\`.
        " everything the generator knows ABOUT the port (as opposed to where it
        " points): the live-check status, the members that need a UI5 release
        " newer than 1.71, and the deviation notes. Own popover behind the info
        " button, anchored to it (arg 2); the button only renders on a row that
        " carries at least one of the three. Like LINKS, only the row key
        " travels (arg 1) - the texts are read from the catalog here.
        DATA(row)     = row_of( client->get_event_arg( ) ).
        DATA(checked) = row-checked.
        DATA(post171) = row-post171.
        DATA(notes)   = row-notes.

        DATA(info) = z2ui5_cl_ui5_view_builder=>factory( ).
        DATA(ibox) = info->ele( n = \`FragmentDefinition\` ns = \`core\`
            )->a( n = \`xmlns\`      v = \`sap.m\`
            )->a( n = \`xmlns:core\` v = \`sap.ui.core\`

            )->ele( \`Popover\`
                )->a( n = \`title\`        v = \`Generation notes\`
                )->a( n = \`placement\`    v = \`Auto\`
                )->a( n = \`contentWidth\` v = \`30rem\`

                )->ele( \`VBox\`
                    )->a( n = \`class\` v = \`sapUiContentPadding\` ).

        IF checked IS NOT INITIAL.
          ibox->tag( \`ObjectStatus\`
              )->a( n = \`text\`  t = checked
              )->a( n = \`state\` v = \`Success\` ).
        ENDIF.

        IF post171 IS NOT INITIAL.
          ibox->tag( \`ObjectStatus\`
              )->a( n = \`text\`  t = |Needs a UI5 release newer than 1.71: { post171 }|
              )->a( n = \`state\` v = \`Warning\`
              )->a( n = \`class\` v = \`sapUiTinyMarginTop\` ).
        ENDIF.

        IF notes IS NOT INITIAL.
          " render the notes as an HTML bullet list (FormattedText): each
          " \` // \`-separated bullet becomes one <li> with its leading LABEL
          " (NOTE / IMPROVISED / POST-1.71 / ...) in bold. The note text is
          " HTML-escaped first (it can contain <, >, & - e.g. id="x", a<b, or a
          " literal <strong> mention); the builder's xml_escape escapes it a
          " second time and UI5 un-escapes once, so FormattedText shows it verbatim.
          SPLIT notes AT \` // \` INTO TABLE DATA(t_line).
          DATA(html) = \`<ul>\`.
          LOOP AT t_line INTO DATA(line).
            DATA(esc) = replace( val = line sub = \`&\` with = \`&amp;\` occ = 0 ).
            esc = replace( val = esc sub = \`<\` with = \`&lt;\` occ = 0 ).
            esc = replace( val = esc sub = \`>\` with = \`&gt;\` occ = 0 ).
            DATA(col) = find( val = esc sub = \`:\` ).
            IF col > 0.
              html = |{ html }<li><strong>{ substring( val = esc len = col + 1 ) }</strong>{ substring( val = esc off = col + 1 ) }</li>|.
            ELSE.
              html = |{ html }<li>{ esc }</li>|.
            ENDIF.
          ENDLOOP.
          html = |{ html }</ul>|.
          ibox->tag( \`FormattedText\`
              )->a( n = \`htmlText\` t = html ).
        ENDIF.

        client->popover_display( xml = info->stringify( ) by_id = client->get_event_arg( 2 ) ).

      WHEN \`DEMO_APPS\`.
        demo_display( ).

      WHEN \`${EV_INSTALL}\`.
        " a header icon whose repository is not on this system - anchor class,
        " GitHub URL and repository name travel as the event arguments
        install_display( anchor = client->get_event_arg( )
                         href   = client->get_event_arg( 2 )
                         name   = client->get_event_arg( 3 ) ).

      WHEN \`${EV_NAV}\`.
        " a button of the shared header whose target overview app is on this
        " system - the class travels as the event argument and is resolved
        " here, so a repository that is NOT installed cannot break this one
        DATA(nav) = to_upper( client->get_event_arg( ) ).
        TRY.
            CREATE OBJECT li_app TYPE (nav).
            client->nav_app_call( li_app ).

          CATCH cx_root INTO DATA(lx_nav) ##CATCH_ALL.
            " a press that does nothing at all is the worst answer this header
            " can give, and it is what the silent catch here used to produce.
            " Only the running system knows why the overview app of the other
            " repository did not start, so let it say so.
            client->message_box_display( text = |{ nav }: { lx_nav->get_text( ) }| type = \`error\` ).
        ENDTRY.

    ENDCASE.

  ENDMETHOD.


  METHOD row_of.

    " the catalog row behind a pressed table row, by its class name (the only
    " thing the press event carries). OPTIONAL, not a bare table expression:
    " the 702 downport turns \`tab[ … ]\` into a raise the transpiled runtime
    " maps to an uncatchable ASSERT.
    DATA(catalog) = get_catalog( ).
    result = VALUE #( catalog[ class = val ] OPTIONAL ).
    IF result IS INITIAL.
      RETURN.
    ENDIF.

    derive( CHANGING app = result ).

  ENDMETHOD.


  METHOD view_display.

    DATA(catalog) = get_catalog( ).
    CLEAR t_app.
    LOOP AT catalog ASSIGNING FIELD-SYMBOL(<app>).

      derive( CHANGING app = <app> ).

      " only the columns the table renders, sorts or filters on go into the
      " bound model - the notes, the live-check text and the four URLs stay in
      " the catalog and are fetched per row in on_event (see ty_s_row)
      INSERT VALUE #( module        = <app>-module
                      ctrl_name     = <app>-ctrl_name
                      name          = <app>-name
                      class         = <app>-class
                      start_url     = <app>-start_url
                      has_check     = <app>-has_check
                      has_notes     = <app>-has_notes
                      has_p171      = <app>-has_p171
                      since         = <app>-since
                      since_sort    = <app>-since_sort
                      since_post171 = <app>-since_post171
                      ui5_only      = <app>-ui5_only
                      is_post171    = <app>-is_post171
                      is_deprecated = <app>-is_deprecated
                      dep_text      = <app>-dep_text
                      ctrl_html     = <app>-ctrl_html
                      score         = <app>-score
                      score_tip     = <app>-score_tip
                      filter        = <app>-filter ) INTO TABLE t_app.

    ENDLOOP.

    t_demo = get_demo_apps( ).
    LOOP AT t_demo ASSIGNING FIELD-SYMBOL(<demo>).
      <demo>-start_url = start_url_of( <demo>-class ).
    ENDLOOP.

    DATA(view) = z2ui5_cl_ui5_view_builder=>factory( ).

    DATA(page) = view->ele( n = \`View\` ns = \`mvc\`
        )->a( n = \`xmlns\`      v = \`sap.m\`
        )->a( n = \`xmlns:mvc\`  v = \`sap.ui.core.mvc\`
        )->a( n = \`xmlns:core\` v = \`sap.ui.core\`

        )->ele( \`Shell\`
            " Shell on/off = letterboxing (limited app width); two-way bound so the
            " header Switch toggles it live on the client
            )->a( n = \`appWidthLimited\` v = |\\{= !!\${ client->_bind( shell_on ) } \\}|
            )->ele( \`Page\` ).

    " title and back button come with the custom header (render_header), not
    " with the page - a Page renders either its own header or a custom one
    render_header( page = page title = |abap2UI5 Demo Kit (\{ lines( t_app ) \})| ).

    page->ele( \`subHeader\`
                    )->ele( \`OverflowToolbar\`
                        " client-side filter over the table: liveChange/search run
                        " a binding_call Contains filter via follow_up_action (no round-trip)
                        )->tag( \`SearchField\`
                            )->a( n = \`placeholder\` v = \`Search the table - module, control, since, sample, class\`
                            )->a( n = \`width\`       v = \`24rem\`
                            " two-way bound so the typed query is part of the model and
                            " comes back with the app state (round-trip, draft restore);
                            " the filtering itself stays client-side (below)
                            )->a( n = \`value\`       v = client->_bind( search_query )
                            )->a( n = \`liveChange\`  v = ${filterCall('${$parameters>/newValue}')}
                            )->a( n = \`search\`      v = ${filterCall('${$parameters>/query}')}
                        " default-on filter checkboxes; each is two-way bound and the row
                        " visible expression reacts live (no round-trip)
                        )->tag( \`CheckBox\`
                            )->a( n = \`text\`     v = \`Hide non-OpenUI5\`
                            )->a( n = \`selected\` v = client->_bind( hide_non_ui5 )
                            )->a( n = \`tooltip\`  v = \`Hide samples whose control is not part of OpenUI5\`
                        )->tag( \`CheckBox\`
                            )->a( n = \`text\`     v = \`Hide newer than 1.71 (2020)\`
                            )->a( n = \`selected\` v = client->_bind( hide_post171 )
                            )->a( n = \`tooltip\`  v = \`Hide samples that need a UI5 release newer than 1.71\`
                        )->tag( \`CheckBox\`
                            )->a( n = \`text\`     v = \`Hide deprecated\`
                            )->a( n = \`selected\` v = client->_bind( hide_deprecated )
                            )->a( n = \`tooltip\`  v = \`Hide samples whose control is deprecated\`
                        )->tag( \`ToolbarSpacer\`
                        " the src/04 demo apps sit behind this button, in a dialog of
                        " their own (demo_display) - see the class documentation
                        )->tag( \`Button\`
                            )->a( n = \`text\`    t = |Demo apps ({ lines( t_demo ) })|
                            )->a( n = \`icon\`    v = \`sap-icon://product\`
                            )->a( n = \`tooltip\` v = \`The UI5 demo apps - whole applications, one class each\`${demos.length ? '' : `
                            )->a( n = \`visible\` v = \`false\``}
                            )->a( n = \`press\`   v = client->_event( \`DEMO_APPS\` )
                        )->tag( \`Label\`
                            )->a( n = \`text\` v = \`Shell\`
                        " Shell on/off = sap.m.Shell letterboxing (two-way, drives appWidthLimited)
                        )->tag( \`Switch\`
                            )->a( n = \`state\`   v = client->_bind( shell_on )
                            )->a( n = \`tooltip\` v = \`Toggle the Shell letterboxing (limited app width)\`

                    )->end(
                )->end(

                )->ele( \`Table\`
                    )->a( n = \`id\`         v = \`${ID_TABLE}\`
                    )->a( n = \`sticky\`     v = \`ColumnHeaders\`
                    " a hidden row is hidden from the search result as well
                    )->a( n = \`noDataText\` v = \`No sample shown - the Hide checkboxes above may be hiding a match\`
                    )->a( n = \`items\`      v = client->_bind( t_app )

                    )->ele( \`columns\`
${columnsBlock}
                    )->end(

                    )->ele( \`items\`
                        )->ele( \`ColumnListItem\`
                            " header checkboxes filter the table entirely on the client: a
                            " row is hidden when a hide-flag (two-way bound model-root) is set
                            " AND the row carries that trait (UI5_ONLY / IS_POST171 /
                            " IS_DEPRECATED). Expression binding, re-evaluated live on toggle,
                            " no round-trip - like the Shell Switch.
                            )->a( n = \`visible\` v = |\\{= !(\${ client->_bind( hide_non_ui5 ) } && $\\{UI5_ONLY\\}) && !(\${ client->_bind( hide_post171 ) } && $\\{IS_POST171\\}) && !(\${ client->_bind( hide_deprecated ) } && $\\{IS_DEPRECATED\\}) \\}|
                            )->ele( \`cells\`
                                )->tag( \`Text\`
                                    )->a( n = \`text\` v = \`{MODULE}\`
                                " control name, struck through when deprecated (never
                                " coloured); FormattedText so the strikethrough can vary per row
                                )->tag( \`FormattedText\`
                                    )->a( n = \`htmlText\` v = \`{CTRL_HTML}\`
                                    )->a( n = \`tooltip\`  v = \`{DEP_TEXT}\`
                                " Since: the release the control appeared in; coloured orange
                                " (Warning) when it is newer than UI5 1.71
                                )->tag( \`ObjectStatus\`
                                    )->a( n = \`text\`    v = \`{SINCE}\`
                                    )->a( n = \`state\`   v = |\\{= $\\{SINCE_POST171\\} ? 'Warning' : 'None' \\}|
                                    )->a( n = \`tooltip\` v = \`{DEP_TEXT}\`
                                )->tag( \`Text\`
                                    )->a( n = \`text\` v = \`{NAME}\`
                                )->tag( \`Text\`
                                    )->a( n = \`text\` v = \`{CLASS}\`
                                " rating 1-5 (by feel): how much attention the port
                                " deserves - complexity, rework, review, test-priority
                                " (not coloured); tooltip lists the drivers
                                )->tag( \`Text\`
                                    )->a( n = \`text\`    v = \`{SCORE} / 5\`
                                    )->a( n = \`tooltip\` v = \`{SCORE_TIP}\`

                                " Open column: three buttons, each anchored to its own runtime
                                " id (\$event.getSource().getId()). First opens the links popover (the
                                " four reference targets); second launches the abap2UI5 app
                                " directly in a new tab (open_new_tab - the start URL is
                                " same-origin, so it passes isValidRedirectURL), leaving the
                                " overview open in its own tab; third opens the
                                " generation-notes popover - shown only on a row that HAS
                                " something to say (checked / post-1.71 / notes)
                                )->ele( \`HBox\`
                                    )->tag( \`Button\`
                                        )->a( n = \`icon\`    v = \`sap-icon://chain-link\`
                                        )->a( n = \`type\`    v = \`Transparent\`
                                        )->a( n = \`tooltip\` v = \`Links: Control API Reference, Sample Link, Sample Source Code, abap2UI5 Source Code\`
                                        " only the row KEY travels (the four URLs are rebuilt
                                        " server-side in on_event, so they stay out of the model
                                        " and out of the persisted draft), plus the button's own
                                        " runtime id as the popover anchor
                                        )->a( n = \`press\`   v = client->_event( val = \`LINKS\` t_arg = VALUE #(
                                            ( \`\${CLASS}\` ) ( \`\$event.getSource().getId()\` ) ) )
                                    )->tag( \`Button\`
                                        )->a( n = \`icon\`    v = \`sap-icon://action\`
                                        )->a( n = \`type\`    v = \`Transparent\`
                                        )->a( n = \`tooltip\` v = \`Start this abap2UI5 app in a new tab\`
                                        )->a( n = \`press\`   v = client->follow_up_action( val = client->cs_event-open_new_tab t_arg = VALUE #( ( \`\${START_URL}\` ) ) )
                                    )->tag( \`Button\`
                                        )->a( n = \`icon\`    v = \`sap-icon://message-information\`
                                        )->a( n = \`type\`    v = \`Transparent\`
                                        )->a( n = \`tooltip\` v = \`Generation notes: how this port was built - live-check status, post-1.71 members, deviations\`
                                        " a backtick literal, not a |…| template: ABAP ends a string
                                        " template at the next |, so the expression binding's || would
                                        " close it mid-way. Nothing here needs interpolation anyway.
                                        )->a( n = \`visible\` v = \`{= \${HAS_CHECK} || \${HAS_P171} || \${HAS_NOTES} }\`
                                        )->a( n = \`press\`   v = client->_event( val = \`INFO\` t_arg = VALUE #(
                                            ( \`\${CLASS}\` ) ( \`\$event.getSource().getId()\` ) ) )

                                )->end(
                            )->end(
                        )->end(
                    )->end(
                )->end( ).

    client->view_display( view->stringify( ) ).

    " A JSONModel hands a bound aggregation at most 100 rows, and the catalog
    " has several hundred. The header checkboxes hide rows via visible, which
    " still counts them, so without this the table stopped far short of its
    " title's count. Raised to the row count, so it keeps up as ports are added.
    client->follow_up_action( val   = client->cs_event-set_size_limit
                              t_arg = VALUE #( ( |{ lines( t_app ) }| ) ( client->cs_view-main ) ) ).

    " Re-apply the client-side table filter for a restored query. The filter is
    " a frontend-only binding operation (the model keeps all rows), so a rebuilt
    " view starts unfiltered - while the SearchField, being two-way bound, does
    " show the query again. follow_up_action runs the very same binding_call
    " after the view was rendered, so both are back in sync.
    IF search_query IS NOT INITIAL.
      client->follow_up_action( val   = client->cs_event-binding_call
                                t_arg = VALUE #( ( \`${ID_TABLE}\` ) ( \`items\` ) ( \`filter\` ) ( \`FILTER\` ) ( \`Contains\` ) ( search_query ) ) ).
    ENDIF.

  ENDMETHOD.


  METHOD demo_display.

    " the src/04 demo apps - whole applications, one class each - in a dialog
    " opened from the subheader button; see the class documentation. t_demo is
    " filled by view_display( ), which every display of this app runs first.
    DATA(popup) = z2ui5_cl_ui5_view_builder=>factory( ).

    popup->ele( n = \`FragmentDefinition\` ns = \`core\`
        )->a( n = \`xmlns\`      v = \`sap.m\`
        )->a( n = \`xmlns:core\` v = \`sap.ui.core\`

        )->ele( \`Dialog\`
            )->a( n = \`title\`        t = |UI5 demo apps - whole applications, one class each ({ lines( t_demo ) })|
            )->a( n = \`contentWidth\` v = \`60rem\`
            )->a( n = \`stretch\`      v = \`{device>/system/phone}\`

            )->ele( \`content\`
                )->ele( \`Table\`
                    )->a( n = \`items\` v = client->_bind( t_demo )

                    )->ele( \`columns\`
${demoColumnsBlock}
                    )->end(

                    )->ele( \`items\`
                        )->ele( \`ColumnListItem\`
                            )->ele( \`cells\`
                                )->tag( \`Text\`
                                    )->a( n = \`text\` v = \`{NAME}\`
                                )->tag( \`Text\`
                                    )->a( n = \`text\` v = \`{CATEGORY}\`
                                )->tag( \`Text\`
                                    )->a( n = \`text\` v = \`{DESCR}\`
                                )->tag( \`Text\`
                                    )->a( n = \`text\` v = \`{CLASS}\`
                                " the same start button as the ports table's Open column
                                )->tag( \`Button\`
                                    )->a( n = \`icon\`    v = \`sap-icon://action\`
                                    )->a( n = \`type\`    v = \`Transparent\`
                                    )->a( n = \`tooltip\` v = \`Start this abap2UI5 app in a new tab\`
                                    )->a( n = \`press\`   v = client->follow_up_action( val = client->cs_event-open_new_tab t_arg = VALUE #( ( \`\${START_URL}\` ) ) )

                            )->end(
                        )->end(
                    )->end(
                )->end(
            )->end(

            )->ele( \`endButton\`
                )->tag( \`Button\`
                    )->a( n = \`text\`  v = \`Close\`
                    " closing is the frontend's business - no round-trip
                    )->a( n = \`press\` v = client->follow_up_action( client->cs_event-popup_close ) ).

    client->popup_display( popup->stringify( ) ).

  ENDMETHOD.


  METHOD derive.

    " everything a catalog row does not carry as a generated fact: the bare
    " control name, the four reference links, the start URL, the three
    " has-something flags, the control's display markup and the search blob.
    " Called per row when the table is built, and for the single row a popover
    " asks about (row_of) - so the links exist without living in the model.
    DATA(libpath) = replace( val = app-module
                             sub = \`.\`
                             with = \`/\`
                             occ = 0 ).
    " a group-nested sample is named <Group>.<Child> and lives in
    " sample/<Group>/<Child> - the dotted name 404s as a folder
    DATA(samplepath) = replace( val = app-name
                                sub = \`.\`
                                with = \`/\`
                                occ = 0 ).

    " display only the bare control, without its namespace (sap.f.GridList -> GridList)
    DATA(dot) = find( val = app-control sub = \`.\` occ = -1 ).
    app-ctrl_name = COND #( WHEN dot >= 0 THEN substring( val = app-control off = dot + 1 ) ELSE app-control ).

    " the three reference links point into OpenUI5 - API reference, sample
    " source, live runner - so they only exist for a library OpenUI5 ships.
    " A ui5_only row (control not in the OpenUI5 checkout) has none of the
    " three there: leaving them built would hand out four links of which three
    " 404, and the commercial host is not an option (pattern-lint
    " commercial-ui5-host).
    " They stay empty and the popover renders only what resolves - the ABAP
    " class link is repository-local and always correct
    IF app-ui5_only = abap_false.
      app-api_url = |https://sdk.openui5.org/api/{ app-control }|.
      " the sample source opens at the commit the archived original was taken
      " from (ui5/archive-lock.json) - master shows what the sample has become
      " since, which is not what this port was rebuilt from
      app-js_url  = |https://github.com/SAP/openui5/tree/| &&
                    COND string( WHEN app-src_ref IS INITIAL THEN \`master\` ELSE app-src_ref ) &&
                    |/src/{ app-module }/test/{ libpath }/demokit/sample/{ samplepath }|.
      app-ui5_url = |https://sdk.openui5.org/resources/sap/ui/documentation/sdk/index.html| &&
                    |?sap-ui-xx-sample-id={ app-module }.sample.{ app-name }| &&
                    |&sap-ui-xx-sample-lib={ app-module }|.
    ENDIF.
    app-abap_url  = |https://github.com/abap2UI5/samples-controls/blob/main/{ app-path }|.
    app-start_url = start_url_of( app-class ).
    app-has_check = xsdbool( app-checked IS NOT INITIAL ).
    app-has_notes = xsdbool( app-notes IS NOT INITIAL ).
    app-has_p171  = xsdbool( app-post171 IS NOT INITIAL ).

    " control name: struck through when the control is deprecated, otherwise
    " plain - never coloured (carried as FormattedText htmlText so the
    " strikethrough can vary per row); a plain control is rendered as-is
    app-ctrl_html = COND string(
        WHEN app-dep_text IS NOT INITIAL
        THEN |<span style="text-decoration:line-through">{ app-ctrl_name }</span>|
        ELSE app-ctrl_name ).

    " the client-side sorter compares text, where 1.9 comes after 1.87 - so the
    " Since column sorts on a copy with every part padded to four digits
    " (1.9.2 -> 0001.0009.0002.); an unknown release stays blank and sorts lowest
    CLEAR app-since_sort.
    SPLIT app-since AT \`.\` INTO TABLE DATA(t_part).
    LOOP AT t_part INTO DATA(part).
      app-since_sort = |{ app-since_sort }{ part WIDTH = 4 ALIGN = RIGHT PAD = '0' }.|.
    ENDLOOP.

    " one blob per row, bound as the FILTER column that the table search's
    " client-side Contains filter (binding_call) matches against. Only the
    " VISIBLE text columns feed it - Module, Control, Since, Sample, abap2UI5
    " (class) - so a query like "Date" no longer matches hidden text buried in
    " the notes/checked/post-1.71 fields. The full control name leads, because
    " sap.m.Title is how everything outside this table writes a control, and
    " module and bare name are two columns here
    app-filter = app-control && \` \` &&
                 app-module && \` \` && app-ctrl_name && \` \` &&
                 app-since  && \` \` && app-name      && \` \` &&
                 app-class.

  ENDMETHOD.


  METHOD get_catalog.

    " A single VALUE #( ) holding every catalog row exceeds the maximum permitted
    " ABAP statement length, so the generator emits the catalog in size-bounded
    " chunks (a few rows each); every chunk after the first appends to the
    " previous ones via VALUE #( BASE result ). Texts too long to fit into their
    " own row are assigned to textN just ahead of it - such a row is always
    " alone in its statement, because the next hoisting row reuses the variable.
    "
    " abap2ui5lint-disable -- this method is DATA, not code: every literal
    " below quotes a sidecar deviation verbatim, and a linter rule that reads
    " the SOURCE for a call shape - popover_display( by_id = \`\` ), a {/path}
    " written as text, a sap-icon:// name - reads that prose as this class's
    " own code. Measured 2026-09-12: 24 findings on this class, 23 of them in
    " this method and every one of them a quote (the real one was the INFO
    " button's icon in view_display). The block ends at the -enable below, so
    " the overview's actual view code stays fully judged.
${catalogDecl}

${catalogStatements}

    " abap2ui5lint-enable

    " the class names above are written without the installation's prefix
    DATA(prefix) = own_prefix( ).
    LOOP AT result ASSIGNING FIELD-SYMBOL(<row>).
      <row>-class = prefix && <row>-class.
    ENDLOOP.

  ENDMETHOD.


  METHOD get_demo_apps.

    " the src/04 demo apps - generated from ui5/demoapps.json, whose ports
    " block maps each class to the demo kit app it rebuilds (a demo app has
    " no meta sidecar, AGENTS section 3)
${demoStatement}

    " written without the installation's prefix, as in get_catalog( )
    DATA(prefix) = own_prefix( ).
    LOOP AT result ASSIGNING FIELD-SYMBOL(<row>).
      <row>-class = prefix && <row>-class.
    ENDLOOP.

  ENDMETHOD.


  METHOD start_url_of.

    " the new tab is a new session: without the client and the language of
    " this one it logs on to the system's default client instead
    DATA(config) = client->get( )-s_config.
    DATA(search) = shift_left( val = config-search sub = \`?\` ).
    SPLIT search AT \`&\` INTO TABLE DATA(t_param).
    DATA(keep) = \`\`.
    LOOP AT t_param INTO DATA(param).
      IF param CP \`sap-client=*\` OR param CP \`sap-language=*\`.
        keep = |{ keep }&{ param }|.
      ENDIF.
    ENDLOOP.

    result = |{ config-origin }{ config-pathname }?app_start={ to_upper( class ) }{ keep }|.

  ENDMETHOD.


  METHOD render_header.

    " ONLY INLINE CONTROLS BELONG INTO A sap.m.Bar. Its content containers
    " became flex boxes only after 1.71: on the oldest release abap2UI5
    " supports, .sapMBarLeft/.sapMBarRight are plain absolutely positioned
    " blocks that lay their children out in normal flow, so a block-level
    " child - a ToolbarSpacer or a ToolbarSeparator, both of which render a
    " <div> - starts a new line, and everything from that line on is cut away
    " by the overflow:hidden the container carries at the bar's height of
    " 3rem. This row used to put a ToolbarSeparator between its two groups and
    " lost the documentation and GitHub icons on 1.71 because of it; the gap
    " now rides on the first icon of the second group (group_start).
    DATA(bar) = page->ele( \`customHeader\` )->ele( \`Bar\` ).

    " left: what the stock page header would render on its own
    DATA(left) = bar->ele( \`contentLeft\` ).

    left->tag( \`Button\`
        )->a( n = \`icon\`    v = \`sap-icon://nav-back\`
        )->a( n = \`type\`    v = \`Transparent\`
        )->a( n = \`tooltip\` v = \`Back\`
        )->a( n = \`visible\` b = client->check_app_prev_stack( )
        )->a( n = \`press\`   v = client->_event_nav_app_leave( ) ).

    left->tag( \`Title\`
        )->a( n = \`text\`  t = title
        )->a( n = \`level\` v = \`H2\` ).

    " right: the sample repositories of the abap2UI5 family, one icon each ...
    DATA(right) = bar->ele( \`contentRight\` ).

    header_button( toolbar   = right
                   icon      = \`sap-icon://lightbulb\`
                   name      = \`Samples\`
                   descr     = \`binding, events, popups, tables and much more\`
                   class     = cs_overview-samples
                   class_old = cs_overview-samples_old
                   href      = cs_url-samples ).

    header_button( toolbar = right
                   icon    = \`sap-icon://palette\`
                   name    = \`Control Samples\`
                   descr   = \`the UI5 Demo Kit, rebuilt with abap2UI5\`
                   class   = cs_overview-controls
                   href    = cs_url-controls
                   here    = abap_true ).

    header_button( toolbar   = right
                   icon      = \`sap-icon://database\`
                   name      = \`Stack Samples\`
                   descr     = \`OData, RAP, WebSockets and the Fiori Launchpad\`
                   class     = cs_overview-stack
                   class_old = cs_overview-stack_old
                   href      = cs_url-stack ).

    " ... and then, set apart by a wider gap, the two entries that leave the
    " system: the three icons above open an app, these open a site
    header_button( toolbar     = right
                   icon        = \`sap-icon://learning-assistant\`
                   name        = \`Documentation\`
                   descr       = \`guides, tutorials and the API reference\`
                   href        = cs_url-docs
                   group_start = abap_true ).

    " not source-code: in the shared header that icon is reserved for the
    " per-sample source links the overviews render in their lists
    header_button( toolbar = right
                   icon    = \`sap-icon://globe\`
                   name    = \`GitHub\`
                   descr   = \`the source code of this repository\`
                   href    = cs_url-controls ).

  ENDMETHOD.


  METHOD install_display.

    DATA(info) = z2ui5_cl_ui5_view_builder=>factory( ).

    info->ele( n = \`FragmentDefinition\` ns = \`core\`
        )->a( n = \`xmlns\`      v = \`sap.m\`
        )->a( n = \`xmlns:core\` v = \`sap.ui.core\`

        )->ele( \`Popover\`
            )->a( n = \`title\`        t = |{ name } - not installed|
            )->a( n = \`placement\`    v = \`Bottom\`
            )->a( n = \`contentWidth\` v = \`26rem\`

            )->ele( \`VBox\`
                )->a( n = \`class\` v = \`sapUiContentPadding\`

                )->tag( \`Text\`
                    )->a( n = \`text\` t = |This system does not have { name } installed, so there is no app to | &&
                                          |jump to. Install the repository with abapGit, then this icon opens it right here.|
                )->tag( \`Link\`
                    )->a( n = \`text\`   v = href
                    )->a( n = \`href\`   v = href
                    )->a( n = \`target\` v = \`_blank\`
                    )->a( n = \`class\`  v = \`sapUiSmallMarginTop\` ).

    client->popover_display( xml = info->stringify( ) by_id = anchor ).

  ENDMETHOD.


  METHOD header_button.

    DATA target TYPE string.
    DATA hint   TYPE string.
    DATA color  TYPE string.
    DATA press  TYPE string.

    DATA(tooltip) = |{ name } - { descr }|.
    " cs_overview names the apps without the installation's prefix
    DATA(app)     = COND string( WHEN class IS NOT INITIAL THEN own_prefix( ) && class ).
    DATA(app_old) = COND string( WHEN class_old IS NOT INITIAL THEN own_prefix( ) && class_old ).

    IF here = abap_true.

      " where you are: the entry stays, so every overview shows the same row,
      " but there is nowhere to go - and no press
      hint  = |{ tooltip } - you are here|.
      color = cs_color-inactive.

    ELSE.

      color = cs_color-active.

      IF app IS NOT INITIAL AND class_installed( app ) = abap_true.
        target = app.
      ELSEIF app_old IS NOT INITIAL AND class_installed( app_old ) = abap_true.
        target = app_old.
      ENDIF.

      IF target IS NOT INITIAL.
        " installed on this system: jump right into it, the back button returns
        hint  = tooltip.
        press = client->_event( val = \`${EV_NAV}\` arg = target ).

      ELSEIF class IS INITIAL.
        " no CLASS to look for: the documentation and GitHub entries are no
        " destination inside the system to begin with, they open their site -
        " link_press is the same URLHELPER REDIRECT wire the link popover uses
        hint  = tooltip.
        press = link_press( href ).

      ELSE.
        " a repository that is not on this system is a normal, active entry -
        " the press says what is missing and where to get it (install_display),
        " instead of dropping the user on GitHub without a word. The anchor is
        " the icon's id below - the name WITHOUT the installation's prefix
        hint  = |{ tooltip } - not installed on this system|.
        press = client->_event( val   = \`${EV_INSTALL}\`
                                t_arg = VALUE #( ( class )
                                                 ( href )
                                                 ( name ) ) ).
      ENDIF.

    ENDIF.

    " a core:Icon, not a Button: on 1.71 a Button cannot carry a colour - the
    " coloured sap.m.ButtonType values (Critical, Neutral, ...) are 1.73+ - and
    " the colour is what separates the active entries from the ONE inactive
    " one, the overview you are already in. Everything else is active, whether
    " its repository is on this system or not. The class name (without
    " the prefix) doubles as the icon id, so install_display( ) can anchor its
    " popover to the icon pressed.
    " the wider begin margin is what sets a new group of the row apart - a
    " margin rather than a separator control, see render_header( )
    DATA(css_class) = COND string( WHEN group_start = abap_true
                                   THEN \`sapUiMediumMarginBegin sapUiTinyMarginEnd\`
                                   ELSE \`sapUiTinyMarginBeginEnd\` ).

    toolbar->tag( n = \`Icon\` ns = \`core\`
        )->a( n = \`src\`     t = icon
        )->a( n = \`size\`    v = \`1.125rem\`
        )->a( n = \`class\`   t = css_class
        )->a( n = \`tooltip\` t = hint ).

    " a( ) writes on the element just added, and an EMPTY attribute would be
    " rendered as one - color="" is not a valid IconColor and press="" is not a
    " valid handler, so the three optional ones are added only when they carry
    " something
    IF class IS NOT INITIAL.
      toolbar->a( n = \`id\` t = class ).
    ENDIF.

    IF color IS NOT INITIAL.
      toolbar->a( n = \`color\` t = color ).
    ENDIF.

    " press is decided per branch above and written here once: the linter's
    " reconstructor follows neither a handle held in a variable (it drops the
    " attribute - client-handle-capture) nor an attribute written in several
    " IF branches (it reads them as one control set thrice - duplicate-
    " property), and of the two the dropped wire is the one that only costs
    " this generated class a finding, which its own config accepts
    IF press IS NOT INITIAL.
      toolbar->a( n = \`press\` v = press ).
    ENDIF.

  ENDMETHOD.


  METHOD class_installed.

    " Is the class ON this system - the same question the framework's start
    " page asks (z2ui5_cl_ui5_util_context=>rtti_check_class_exists), and
    " deliberately NOT "can it be instantiated". CREATE OBJECT was the check
    " here, and it answers a far bigger question than the header has: it loads
    " the whole class pool of the OTHER repository's overview app together with
    " everything that pool statically references, and runs its constructor.
    " Every failure in there - a helper class of that repository the release
    " cannot activate, a repository that landed on the system only in part -
    " came back as "not installed on this system", so the icon offered the
    " abapGit link for a repository that is sitting right there and refused to
    " navigate into it.
    " Existence is what this row has to decide. Whether the app then starts is
    " the navigation's question, and since the silent catch there is gone, a
    " jump that cannot happen says why instead of doing nothing.
    " The name has to be upper case - the repository stores it that way, and
    " the class constants above follow the repository's lower-case spelling rule.
    DATA(name) = to_upper( val ).

    TRY.
        cl_abap_classdescr=>describe_by_name( EXPORTING  p_name         = name
                                              EXCEPTIONS type_not_found = 1 ).
        IF sy-subrc = 0.
          result = abap_true.
        ENDIF.

      CATCH cx_root ##CATCH_ALL.
        result = abap_false.
    ENDTRY.

  ENDMETHOD.


  METHOD own_prefix.

    " z2ui5_ - or, in an installation renamed into another namespace (npm run
    " rename), the customer name or namespace that took its place: the part of
    " this class's own name in front of CL_SMPC_APP_000. Every class name the
    " overview starts, looks up or links to is written without it, because the
    " rename rewrites references and never a literal.
    DATA(name) = substring_after( val = cl_abap_classdescr=>get_class_name( me ) sub = \`=\` ).
    result = to_lower( substring_before( val = name sub = \`CL_SMPC_APP_000\` ) ).

  ENDMETHOD.


  METHOD link_press.

    " the press wire of the popover's four link buttons: open an EXTERNAL url in
    " a new tab, entirely on the client. cs_event-open_new_tab is same-origin
    " only (isValidRedirectURL) and three of the four targets live on
    " sdk.openui5.org / github.com, so the redirect goes through the URLHELPER
    " frontend action, whose REDIRECT takes a URL/NEW_WINDOW object-literal
    " t_arg - NEW_WINDOW true is what target="_blank" did on the former Links.
    result = client->follow_up_action( val   = client->cs_event-urlhelper
                                       t_arg = VALUE #( ( \`REDIRECT\` ) ( |\\{ URL: '{ url }', NEW_WINDOW: true \\}| ) ) ).

  ENDMETHOD.

ENDCLASS.
`;

const xml = `﻿<?xml version="1.0" encoding="utf-8"?>
<abapGit version="v1.0.0" serializer="LCL_OBJECT_CLAS" serializer_version="v1.0.0">
 <asx:abap xmlns:asx="http://www.sap.com/abapxml" version="1.0">
  <asx:values>
   <VSEOCLASS>
    <CLSNAME>${CLASS.toUpperCase()}</CLSNAME>
    <LANGU>E</LANGU>
    <DESCRIPT>abap2UI5 - samples-controls overview</DESCRIPT>
    <STATE>1</STATE>
    <CLSCCINCL>X</CLSCCINCL>
    <FIXPT>X</FIXPT>
    <UNICODE>X</UNICODE>
   </VSEOCLASS>
  </asx:values>
 </asx:abap>
</abapGit>
`;

return { abap, xml };
}
