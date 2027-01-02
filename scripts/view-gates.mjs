#!/usr/bin/env node
/*
 * view-gates — the corpus side of abap2UI5-linter.
 *
 * The gates themselves live in @abap2ui5/linter, which was extracted from the
 * three scripts this replaces (property-check, structure-lint, render-smoke):
 * the view is reconstructed from the builder calls, every control and member
 * resolved against the UI5 metadata snapshot, the builder tree checked for
 * structural defects, and the whole thing rendered with a real XMLView.create
 * in headless Chromium against the OpenUI5 runtime.
 *
 * What stays here is the corpus POLICY - the part that is about ai-demokit
 * and not about abap2UI5 views in general:
 *
 *   - which ports are checked: the meta/ sidecars, not a directory walk
 *   - a post-1.71 member is allowed when a deviation NAMES it (AGENTS §5):
 *     1:1 fidelity wins, but the deviation has to be written down
 *   - a port may declare `render_smoke.skip` with a reason, and that skip is
 *     verified against the actual render: the moment the view renders clean
 *     the skip is stale and FAILS, so a skip can never quietly rot
 *   - findings the linter has learned since (accessibility, unhandled events,
 *     …) are reported as advisories rather than gating the corpus
 *
 *   node scripts/view-gates.mjs               advisory report
 *   node scripts/view-gates.mjs --strict      exit 1 on any violation
 *   node scripts/view-gates.mjs --no-render   the static gates only (no browser)
 *   node scripts/view-gates.mjs --only 164    one port
 */
import './lib/blocking-stdio.mjs';
import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';
import { checkFiles } from '@abap2ui5/linter';
import { severityOf } from '@abap2ui5/linter/findings';
import { badgeEndpoint, runStats } from '@abap2ui5/linter/report';
import { cmpVersion, MIN_UI5 } from './lib-universe.mjs';
import { cover, apiKeyLists, suggest } from './lib/deviation-targets.mjs';

const ROOT = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const META = path.join(ROOT, 'meta');
const STRICT = process.argv.includes('--strict');
/* The linter's own Downstream job (abap2UI5/linter, downstream.yml) runs this
 * script with its UNRELEASED main substituted for the pinned linter, and says
 * so with VIEW_GATES_LINTER=next. Three things differ in that mode, and only
 * there: the ratchet reads NEXT_LINTER_BUDGET for the types it lists, a port
 * is excused from the findings NEXT_LINTER_ACCEPTS lists for it, and a
 * property_gate skip that no longer fires is a note, not a failure - the
 * pinned linter still needs it, and removing it is the job of the bump that
 * moves the pin. This repository's own CI never sets the variable, so the
 * pinned linter is judged exactly as before. */
const NEXT_LINTER = process.env.VIEW_GATES_LINTER === 'next';
const RENDER = !process.argv.includes('--no-render');
const ONLY = process.argv.includes('--only')
  ? process.argv[process.argv.indexOf('--only') + 1]
  : null;
if (process.argv.includes('--only') && !ONLY) {
  console.error('view-gates: --only needs a class name (e.g. --only z2ui5_cl_smpc_app_001)');
  process.exit(2);
}

/** The version floor every port is held to. */

/* The metadata snapshot the linter judges against, read here so a sidecar's
 * CLAIM about a member's @since can be checked against the same source the
 * gate itself uses. */
const PROPS = JSON.parse(fs.readFileSync(
  path.join(ROOT, 'node_modules', '@abap2ui5', 'linter', 'data', 'properties.json'), 'utf8'));

/** The declared @since of one member, or null when the snapshot has no entry -
 *  which is a metadata gap, never evidence about the member. */
function memberSince(control, member) {
  const c = PROPS.controls?.[control];
  if (!c) return null;
  for (const section of ['properties', 'aggregations', 'associations', 'events']) {
    const since = c[section]?.[member]?.since;
    if (since) return since;
  }
  return null;
}

/** Is `since` at or below the floor, i.e. NOT post-1.71? */
const withinFloor = (since) => cmpVersion(since, MIN_UI5) <= 0;

/* Version findings are the ones a deviation may excuse: using a member the
 * original sample uses is fidelity, and the porting policy allows it as long
 * as the sidecar names it. Everything else is a defect, not a choice. */
/* `aggregation-too-new` is the linter's 2026-08 split of `member-too-new`: an
 * aggregation TAG newer than the floor is an error rather than a warning,
 * because UI5 resolves the unknown lowercase tag as a control class and the
 * 404 takes the whole view down instead of dropping one attribute. It is a
 * version finding like the others, so a POST_171 deviation naming the
 * aggregation excuses it exactly as before — 24 ports on this corpus depend
 * on that, and without this entry a linter bump would fail every one of them.
 * `icon-too-new` joins for the same reason: same floor, same deviation.
 *
 * `frontend-action-too-new` (linter 0.6.0) is the same finding read from the
 * other side. The six above judge what the VIEW writes; this one judges what
 * the CLASS SENDS - a follow_up_action( control_global, … ) whose target the
 * frontend resolves with a lazy require, so below its release the require
 * returns undefined, the dispatch hits its "not available" guard and the wire
 * does NOTHING. Silently: no console error, no failed render, just a control
 * that never hears about it.
 *
 * That is a floor question with a deliberate answer, which is exactly what a
 * POST_171 is for - and without this entry the sidecar mechanism does not
 * apply to it at all, so six ports fail with no way to declare them. The
 * match works on the member name (`announce`, `setWithinArea`,
 * `setCustomCurrencies`), which `declares( )` already reads off the finding.
 *
 * `binding-type-too-new` (linter, from the ui5-check rules) is the floor
 * question asked of a binding's MODEL TYPE: `type: 'sap.ui.model.odata.type.
 * DateTimeWithTimezone'` (@since 1.99) runs untyped on an older release, and
 * as a core:require it 404s. App 018 keeps that type 1:1 and has said so in a
 * POST_171 since it was ported - without this entry that declaration could
 * never excuse the finding. The type name rides in `value`, which is what
 * `declares( )` matches for this type. */
const VERSION_TYPES = new Set(['control-too-new', 'member-too-new', 'aggregation-too-new',
  'event-parameter-too-new', 'enum-value-too-new', 'icon-too-new',
  'frontend-action-too-new', 'binding-type-too-new']);

/* Reported, never gating per finding: rules the linter grew after this corpus
 * was built. They are worth seeing on every run - an icon-only button really
 * is unusable with a screen reader - but turning 41 of them into a red build
 * is a decision for the corpus, not a side effect of upgrading the linter. */
const ADVISORY_TYPES = new Set(['missing-accessibility', 'event-without-handler']);

/* …but "never gating" must not mean "growing unnoticed": the RATCHET pins the
 * accepted advisory debt per finding type. The existing findings stay
 * tolerated; a batch that ADDS one fails strict, and a batch that removes
 * some prints the lower number so the budget can be ratcheted down in the
 * same change. An advisory type with no entry here has budget 0 - a linter
 * bump that introduces a new advisory rule surfaces at the bump PR, where the
 * debt decision belongs, instead of accruing silently.
 * Counts pinned 2026-08-04. */
const ADVISORY_BUDGET = {
  // raised 2026-08-09 (batch b08, sap.tnt): the two ToolPage ports keep the
  // original's alt-less sap.m.Image logo 1:1 — adding an alt would invent text
  // raised 2026-08-10 (batch b19, app 350 ProductHomeLayout): the same shape —
  // a tnt:ToolHeader with the alt-less SAP logo Image and the icon-only
  // search/bell Buttons the sample gives no tooltip; both kept 1:1
  // raised 2026-08-12 (batches b25–b28 + uxap b07, the samples-repo backlog):
  // five more of the same shape — the alt-less sap.m.Image in apps 397/399
  // (img>/products/pic1) and 401 (the uxap linkedin/Twitter icons), and the
  // icon-only Buttons apps 395/397 inherit from their OverflowToolbar
  // originals. Every one is alt/tooltip-less in the demo kit sample itself,
  // so supplying one would invent text the original does not have
  // raised 2026-08-12 (batch b30, apps 405/406 PageListReport*): two more of
  // the same shape — the icon-only group-2 / action-settings Buttons in the
  // AnalyticalTable's OverflowToolbar extension, tooltip-less in both demo kit
  // samples; a tooltip here would be invented text, not a port
  // raised 2026-08-12 (batch b08 uxap, apps 413/414/417): three more of the
  // same shape — the alt-less social-icon / profile sap.m.Images the
  // ObjectPageHeader samples ship without alt; kept 1:1, an alt would be
  // invented text
  // raised 2026-08-22 (batch b33, app 431 ContainerResponsivePadding): one more
  // of the same shape - the icon-only settings / drop-down-list Buttons the
  // sample puts in the Panel's header Toolbar without a tooltip; kept 1:1
  // raised 2026-08-22 (batch b34, app 440 MenuEndContent): one more of the same
  // shape - the transparent icon-only Buttons the sample puts in its MenuItem
  // endContent, tooltip-less in the demo kit fragment itself; kept 1:1
  // raised 2026-08-22 (batch b41, app 508 ListToolbar): one more of the same
  // shape - the three icon-only Buttons in the List's header OverflowToolbar,
  // tooltip-less in the demo kit sample itself; kept 1:1
  // raised 2026-08-22 (batch b42, app 522 ListLoading): one more of the same
  // shape - the icon-only refresh Button in the List's header OverflowToolbar,
  // tooltip-less in the demo kit sample itself; kept 1:1
  // raised 2026-08-22 (batch b44, app 541 PlanningCalendarWithLegend): one more
  // of the same shape - the icon-only legend ToggleButton in the calendar's
  // toolbar, tooltip-less in the demo kit sample itself; kept 1:1
  // raised 2026-08-22 (batch b46, catching up on batch b45): three of the same
  // shape that b45 landed without raising the budget, so the ratchet has been
  // red since that commit - app 553's icon-only legend ToggleButton and app
  // 554's legend ToggleButton plus its icon-only Button, all tooltip-less in
  // the demo kit samples themselves; kept 1:1. Batch b46 (apps 556-565) adds
  // none: every icon-only button it ports got a tooltip
  // ratcheted down 2026-08-14 with the linter bump to 51cce10: 6afb902
  // ("missing-accessibility: stop asking for an attribute UI5 ignores") drops
  // the findings on controls where the attribute is ignored anyway, so 26 of
  // the 55 were never real. The ones above stay — they are the alt/tooltip-less
  // originals, kept 1:1
  // raised 2026-09-27 to 93 with the 0.8.0 bump (the NEXT_LINTER_BUDGET
  // count measured 2026-09-24, see there): 82 tooltip-less and 11 alt-less
  // controls in 36 ports. The linter reconstructs more of each view than
  // 0.6.1 did, so controls it never reached are judged now; nothing in the
  // corpus changed. Not read per finding - the ones named above are the
  // alt/tooltip-less originals kept 1:1, and the rest is owed that reading
  // before this number moves again. Raised 2026-10-20 to 107 by the 48
  // post-1.71 control ports: 14 tooltip-less icon Buttons (apps 647/648 and
  // the UploadSetwithTable decline buttons, 652-660), all in the originals
  // Raised to 109 by app 249: the two icon-only Buttons today's original has
  'missing-accessibility': 109,
  'event-without-handler': 5, // ratcheted down 2026-08-05: the four calendar ports wired their select handler
  // raised 2026-08-23 (app 600 TreeDnD): a wire that exists ONLY to carry
  // prevent_default_expr. The sample's onDragStart vetoes a drag starting
  // outside the current selection - a condition known per firing, so
  // check_prevent_default (baked per wire at render time) cannot express it and
  // the wire was previously dropped. on_event deliberately ignores DRAG_START:
  // the veto is already decided on the client by the time the event lands, and
  // the round trip is what carrying the expression costs. "Dead control unless
  // the roundtrip alone is intended" is exactly the case here, and the
  // interaction module proves all three outcomes (no selection: drag allowed;
  // outside the selection: vetoed; on the selected row: allowed)
  // raised 2026-08-21 (app 298, sap.m.table.columnmenu.QuickSort): the same
  // shape as 268, and here the metadata is not merely incomplete but WRONG.
  // QuickSort.change declares `key` and `sortOrder` and fires neither —
  // onChange does `this.fireChange({item: oItem})` and nothing else
  // (node_modules/@openui5/sap.m/src/sap/m/table/columnmenu/QuickSort.js:85).
  // Reading the declared names is what the linter would accept and what
  // delivers two empty strings at runtime, so the port reads `item`, like the
  // sample's own onSortChange does. Satisfying this rule here would mean
  // breaking the port.
  // raised 2026-08-22 (batch b47, app 571 TableIColumnHeaderMenu): the SAME
  // QuickSort.change metadata gap app 298 documents above - the event declares
  // key and sortOrder and fires neither, so this port reads the `item` the
  // control really passes, exactly as the sample's own handler does
  // raised 2026-09-27 to 5 with the 0.8.0 bump: all five are app 268 now,
  // counted per wire (four change + one liveChange), while 298/571 no longer
  // fire - the same one decision, counted differently
  // app 268: ColorPickerPopover forwards colorString undeclared — works live.
  // apps 044, 288 and 442 (4): PDFViewer error `errorType` came with 1.155, the
  // metadata is 1.154 - declared POST_171; back to 5 once the pin reaches 1.155
  'unknown-event-parameter': 9,
  // both entries below are new rules from the 2026-08-12 linter bump (363c6e9),
  // budgeted here because the bump PR is where the debt decision belongs:
  // apps 101/102/144/268/280/407 — a liveChange/live wire that round-trips per
  // keystroke. Every one is the sample's POINT (live name validation, the live
  // Slider/ColorPicker/SearchField readout), so the original's live handler is
  // what a 1:1 port carries; the final-value event the rule prefers would be a
  // fidelity deviation, not a fix
  // raised 2026-08-22 (batch b36, app 462 InputValueUpdate): the same shape -
  // the sample exists to COMPARE oInput.getValue() with the model property, so
  // the getValue Text has to follow every keystroke; a final-value event would
  // erase the difference the sample demonstrates
  // ratcheted down 2026-08-28 to 10: app 462 no longer round-trips at all. Its
  // liveChange is a roundtrip-free follow_up_action control_by_id setText since
  // the A2UI5_PIN bump to 2567ee10 carried abap2UI5's control-action-empty-
  // string-arg fix, so the entry above is spent - the port kept the live wire
  // and lost the round trip
  // raised 2026-08-22 (batch b40, app 499 ListSelectionSearch): the sample's own
  // SearchField wires liveChange to the list filter, so the search IS the live
  // wire; a final-value event would change what the sample demonstrates
  // raised 2026-08-22 (batch b46, and catching up on batch b43): three of the
  // same shape, two of which b43 landed without raising the budget, so the
  // ratchet has been red since that commit - apps 533/535 and now 560, the
  // wizard samples whose per-keystroke liveChange IS the step validation
  // (validateStep/invalidateStep at three characters); a final-value event
  // would gate the Next button one keystroke late
  // ratcheted down 2026-09-27 to 0 with the 0.8.0 bump: the rule no longer
  // reports a live wire that carries check_queue_last / check_no_busy, which
  // every one of the ten above does since 2026-09-19 (AGENTS section 10)
  'live-event-roundtrip': 0,
  // raised 2026-08-28 (app 462 InputValueUpdate): the rule asks for a two-way
  // binding instead of a setText action, and this is the one port where that
  // would break the sample. InputValueUpdate exists to COMPARE
  // oInput.getValue() with the model property while valueLiveUpdate is off -
  // i.e. exactly while the two disagree - so a bound Text would show the model
  // value and the sample would demonstrate nothing. The original's own
  // controller writes it imperatively (`this.byId('getValue').setText(...)`),
  // which is what this port now does on the client with no round trip. The
  // "survives a view rebuild" half of the rule's reasoning does not apply
  // either: the value is a keystroke echo, and the original loses it on a
  // rebuild too
  'settable-property-via-action': 1,
  // apps 005/080/121/127/236 — a press/post wired next to a LITERAL
  // enabled="false". The rule doc grants this exact case ("a 1:1 port of a
  // sample demonstrating the disabled STATE legitimately carries the original's
  // handler") - all five samples exist to SHOW the disabled control.
  // All five ARE counted since the 2026-08-14 linter bump (0168979): its
  // reconstructor knew `_event_client` but not `follow_up_action`, so after
  // the rename the four frontend wires were dropped from the reconstructed
  // view instead of judged and only app 121 reached the tally. The budget was
  // deliberately left at the TRUE count of 5 for exactly this moment, and the
  // count landed on 5 - keep it there rather than ratcheting
  // ratcheted down 2026-08-27 to 4, and the "keep it there" above is now spent:
  // it guarded against an UNDER-count from the reconstructor gap, and this drop
  // is not one. App 121 no longer fires because #148 gave it a real fix - the
  // Button's `enabled` is `client->_bind( version_enabled )`, a bound flag the
  // radio group flips, which is precisely what the rule's message asks for
  // ("bind enabled if it should ever flip"). The four below are still the
  // literal enabled="false" samples that exist to SHOW the disabled control.
  // Measured on the 0.5.1 bump; the count was already 4 on 0.4.1, so this is
  // pre-existing slack the bump surfaced rather than anything the bump moved.
  // raised 2026-09-27 to 7 with the 0.8.0 bump: the same four samples
  // (apps 005/080/127/236), counted per control now - app 080's four
  // literal-disabled ToggleButtons were one finding under 0.6.1. Raised
  // 2026-10-20 to 8: app 624's enabled="false" Avatar with a press handler,
  // as sap.m.sample.Avatar ships it
  'event-on-disabled-control': 8,

  // raised 2026-08-30 with the 0.6.0 bump: `unresolved-attribute-value` is new
  // in that release. It does not claim the value is wrong - it says the gate
  // could not FOLLOW it, so the enum check that would have caught a bad one
  // did not run. On this corpus that is a limit of static resolution, not a
  // defect, and all four were read by hand against the snapshot's enum:
  //
  //   app 273  sap.m.Dialog.state          a method parameter, filled at five
  //            call sites with ``, Success, Warning, Error and Information.
  //            The four non-empty ones are the enum; the empty one never
  //            reaches the view, because the builder guards it
  //            (`IF state IS NOT INITIAL.`) - the default dialog is the one
  //            the original builds without a state.
  //   app 445  sap.m.Text.wrappingType     an EXPRESSION binding, resolved in
  //            the client: `{= … ? 'Hyphenated' : 'Normal' }`. Both arms are
  //            sap.m.WrappingType, and switching the property live is what the
  //            sample demonstrates - a statically resolvable value would mean
  //            deleting the subject.
  //   app 452  sap.m.MessageStrip.colorSet  the same shape:
  //            `{= … ? 'ColorSet1' : 'ColorSet2' }`, both in
  //            sap.m.MessageStripColorSet.
  //   app 454  sap.m.TableSelectDialog.initialFocus  a `COND #( WHEN growing
  //            = abap_true THEN `SearchField` ELSE `List` )`; both arms are
  //            literal and both are the enum. The property is also @since
  //            1.117, which its POST_171 already declares.
  //
  // So the budget records four values that were checked the way the rule
  // would have, not four unchecked ones. A FIFTH finding is new debt and must
  // be read the same way before this number moves again.
  // raised 2026-09-27 to 17 with the 0.8.0 bump: the same four ports read
  // above (273, 445 x5, 452 x10, 454), counted per control instead of per
  // port - no fifth port, so nothing new to read
  // ratcheted down 2026-11-17 to 1 with the 0.11.0 bump: the linter now
  // follows 16 of the 17 values itself, so only one is still unresolved
  'unresolved-attribute-value': 1,

  // The five below are rules 0.8.0 is the first pinned release to carry,
  // budgeted at the counts NEXT_LINTER_BUDGET measured on 2026-09-24 and
  // re-measured unchanged at the bump (2026-09-27). Each was read per TYPE,
  // with samples, not per finding - 501 findings, and the reading below is
  // what the samples showed:
  //
  // editable-control-without-binding (343 in 106 ports: 171 value, 87
  //   selected, 73 selectedKey, 12 state) - a demo kit sample shows an input
  //   control, not a form that goes anywhere; the originals leave these
  //   unbound and so do the 1:1 ports. Binding them would add model fields
  //   the sample does not have. Raised 2026-10-20 to 356 by the post-1.71
  //   control ports: the original Switches/Inputs of the SidePanel samples
  //   (663-665) and app 644's RadioButtons, whose group's selectedIndex IS
  //   bound - a linter false positive
  'editable-control-without-binding': 356,
  // external-link-without-target (8: apps 062 x3, 160, 223 x4) - the
  //   original Links carry no target; kept 1:1.
  'external-link-without-target': 8,
  // insecure-asset-url (15 in 12 ports) - every one an http://sap.com-style
  //   href the original sample writes; kept 1:1.
  'insecure-asset-url': 15,
  // undefined-css-class (34 in 14 ports) - every class name is the one the
  //   original writes on the same control. In 12 of the 14 ports no archived
  //   stylesheet of the sample defines it either (column1, viewPadding,
  //   DRS1, ... - a hook, styled by nothing in the demo kit); only the
  //   gridWrapper of apps 169/345 is defined by the sample's own style.css,
  //   and whether those two ports carry it is the open question this entry
  //   records - owed a per-finding reading before the number moves.
  // Raised to 40 by app 589: `test test2 test3`, which its original added
  'undefined-css-class': 40,
  // unused-namespace-declaration (100 in 90 ports) - the original view's
  //   root declares the same unused prefix (apps 001/015/018 checked
  //   against ui5/), and the port mirrors the root 1:1.
  'unused-namespace-declaration': 100,
};

/* The advisory counts of the linter's unreleased main over this corpus, for
 * the linter's Downstream job (VIEW_GATES_LINTER=next): a type listed here
 * overrides its ADVISORY_BUDGET entry in that mode only, so a rule the next
 * release adds or re-counts can be recorded before the pin moves, and the
 * Downstream job fails on a change that MOVES it rather than on the backlog
 * it already knows. The bump that moves the pin reads these per type and
 * moves them into ADVISORY_BUDGET above.
 * The eleven counts measured 2026-09-24 (linter 1248a22) were what 0.8.0
 * shipped, and they moved up with that bump on 2026-09-27. */
const NEXT_LINTER_BUDGET = {
  // measured 2026-11-26 (linter 17dac02, abap2UI5/linter#205): two hints the
  // next release adds - a ValueState/enum cell bound without a fallback on rows
  // the source does not show, and the run-time shape of a namespaced column
  // read from the model root. Advisory backlog, moved into ADVISORY_BUDGET by
  // the bump that pins that release.
  'enum-binding-no-fallback': 21,
  'namespaced-row-binding': 2,
  // measured 2027-01-02 (abap2UI5/linter#286): app 283, whose original writes
  // demandPopin without the minScreenWidth that would enable it
  'setting-without-enabling-property': 1,
};

/* The same for findings that would FAIL: what the next release reports and a
 * port keeps 1:1 from its original. A sidecar cannot say it yet - the pinned
 * linter does not report it, so the target or the property_gate type would be
 * stale there. Class -> finding types, read under VIEW_GATES_LINTER=next
 * only. The bump that moves the pin moves each entry into the sidecar: an
 * enum value as `api:` targets of the POST_171 that already describes it,
 * everything else as `property_gate` with its reason. */
const NEXT_LINTER_ACCEPTS = {
  // the IndicationColor values 06 to 20 (1.75 / 1.120), which the release
  // before did not resolve; both sidecars describe them
  z2ui5_cl_smpc_app_042: ['enum-value-too-new'],
  z2ui5_cl_smpc_app_132: ['enum-value-too-new'],
  // class="sapUiTinyMarginStart" in TokenizerBasic - UI5 has ...Begin
  z2ui5_cl_smpc_app_085: ['misspelt-spacing-class'],
  // sorter: { path: 'Name' } over Filters, whose entries carry `type` only
  z2ui5_cl_smpc_app_106: ['unknown-sorter-or-filter-path'],
  z2ui5_cl_smpc_app_107: ['unknown-sorter-or-filter-path'],
  // sorter: { ..., ascending: false } - UI5 reads `descending`, so the
  // suggestions of the original are sorted ascending too
  z2ui5_cl_smpc_app_507: ['ignored-binding-option'],
  z2ui5_cl_smpc_app_613: ['ignored-binding-option'],
};
const budgetOf = (type) => (NEXT_LINTER && type in NEXT_LINTER_BUDGET
  ? NEXT_LINTER_BUDGET[type]
  : ADVISORY_BUDGET[type] ?? 0);

const metas = fs.readdirSync(META)
  .filter((f) => f.endsWith('.json'))
  .sort()
  .map((f) => JSON.parse(fs.readFileSync(path.join(META, f), 'utf8')))
  /* both spellings the usage line above promises: the number (`--only 164`)
   * and the class name (`--only z2ui5_cl_smpc_app_164`) - the second used to
   * match nothing, because it was compared as a `_<suffix>` */
  .filter((m) => !ONLY || m.class === ONLY || m.class.endsWith(`_${ONLY}`))
  .filter((m) => fs.existsSync(path.join(ROOT, m.file)));

if (!metas.length) {
  console.error(ONLY ? `view-gates: no port matching --only ${ONLY}` : 'view-gates: no ports found');
  process.exit(1);
}

const byFile = new Map(metas.map((m) => [path.join(ROOT, m.file), m]));
const results = await checkFiles([...byFile.keys()], {
  minUi5: MIN_UI5,
  render: RENDER,
  properties: true,
  /* The ports are OpenUI5 rebuilds (AGENTS §3: 1:1 porting is for OpenUI5
   * only; a SAPUI5-only control has no original to rebuild against and is
   * collected in src/03 instead). Saying so makes `sapui5-only-control` an
   * ERROR on a port rather than the hint it is when nobody has said which
   * distribution the target ships - the same fact the scope gate enforces
   * from the sample side. Measured at zero findings before it was set
   * (2026-09-12); the collection is judged under "sapui5" by its own config. */
  distribution: 'openui5',
});

/* A deviation excuses a VERSION finding when it lists the finding among its
 * `target`s - `api:<control>.<member>`, `api:<control>` for everything on a
 * control, `api:sap-icon://<name>`, `api:<type>` for a binding's model type
 * (scripts/lib/deviation-targets.mjs has the whole list and the reasoning).
 *
 * It used to be a SUBSTRING search of the deviation's prose, and each of its
 * three accidents is why the field exists: icon names go down to two letters
 * and `da` occurs inside "data" (app 134, excused by a NOTE about Cyrillic
 * homoglyphs); a NOTE that described what liveChange DOES satisfied the gate
 * for ColorPickerPopover.liveChange and left a post-1.71 port in src/01
 * (app 268); a POST_171 containing the word "value" would have excused a
 * too-new model type bound on `value`. A sentence that contains a name is
 * not a declaration about that name.
 *
 * Only a POST_171 or DROPPED_171 may carry an `api:` target - that is the
 * whole meaning of those two types, and a POST_171 is also what files the
 * class under src/02. validate-meta refuses the prefix on any other type, so
 * this gate does not have to ask. */
let failing = 0;
let skipped = 0;
let advisories = 0;
const advisoryTally = new Map(); // finding type -> count, for the ratchet
const lines = [];

for (const r of results) {
  const meta = byFile.get(r.file);
  const cls = meta.class;
  const declaredSkip = meta.render_smoke?.skip === true;

  /* A port whose view parts are built in helper methods cannot be
   * reconstructed statically, so the render gate is skipped - but only ever
   * with a declared reason. An undeclared one is a failure, not a silent gap. */
  if (r.skippedRender) {
    if (declaredSkip) {
      skipped++;
      lines.push(`SKIP  ${cls}  (declared render_smoke.skip: ${r.helperTokens} builder call(s) in helper methods)`);
    } else {
      failing++;
      lines.push(`FAIL  ${cls}  (${r.helperTokens} builder call(s) in helper methods — not statically reconstructable and no render_smoke.skip declared)`);
      continue;
    }
  }

  const violations = [];
  const advisory = [];
  /* A sidecar may declare `property_gate: { skip: true, reason, types: [...] }`
   * for the case the corpus keeps meeting: the UI5 metadata says one thing and
   * the control's own code does another, so satisfying the rule would mean
   * breaking the port. It is deliberately narrower than the render / data /
   * structural skips - it must NAME the finding types it covers, and a named
   * type that does not fire is stale and fails the port, exactly like a stale
   * render skip. */
  const gateSkip = meta.property_gate?.skip === true ? meta.property_gate : null;
  const skipUsed = new Set();
  const targets = cover(meta, 'api');
  const nextAccepts = (NEXT_LINTER && NEXT_LINTER_ACCEPTS[cls]) || [];
  const nextUsed = new Set();
  for (const f of r.findings) {
    if (ADVISORY_TYPES.has(f.type)) { advisory.push(f); continue; }
    if (VERSION_TYPES.has(f.type)) {
      const open = apiKeyLists(f).filter((keys) => !targets.covers(keys));
      if (!open.length) continue;
      // say what would declare it - the finding's own message only says what is wrong
      f.message += ` — keep it with a POST_171 (or drop it with a DROPPED_171) carrying ${open.map((keys) => suggest('api', keys)).join(', ')}`;
    }
    if (nextAccepts.includes(f.type)) { nextUsed.add(f.type); continue; }
    if (gateSkip && gateSkip.types.includes(f.type)) { skipUsed.add(f.type); continue; }
    if (severityOf(f) === 'hint') { advisory.push(f); continue; }
    violations.push(f);
  }
  /* A POST_171 whose claim the snapshot CONTRADICTS. The excuse check above
   * runs in one direction only: a version finding is accepted when a POST_171
   * names it, and nothing ever asked whether the POST_171 is true. That is not
   * a harmless kind of wrong — per AGENTS §3 the first POST_171 is also what
   * files the class under src/02/<lib>/ instead of src/01/<lib>/. App 443
   * declared "sap.m.Text.renderWhitespace is @since 1.89"; it is @since 1.51
   * (1.89 belongs to Link.emptyIndicatorMode), and on that the port sat in
   * src/02 for two weeks with a wrong stated runtime floor.
   *
   * Deliberately narrow. It judges ONE shape — a deviation naming
   * <Control>.<member> together with an @since — and only fires when the
   * snapshot resolves that member and says it is NOT newer than the floor.
   * Everything else stays silent, which matters because the most valuable
   * POST_171s are the ones the property gate cannot see at all: an
   * aggregation-level dependency (app 079), a formatOptions value inside a
   * binding string (135), a core:require on the view root (139). "No finding
   * fired" is therefore NOT evidence of a false declaration — that was the
   * first cut of this check and it flagged 19 ports, nearly all of them
   * correct. A member the snapshot does not carry is also left alone: that is
   * the metadata gap, not a wrong claim. */
  for (const d of (meta.deviations || []).filter((x) => x.type === 'POST_171')) {
    const text = String(d.what || '');
    /* The pair has to be ADJACENT and the claim has to be that the member is
     * TOO NEW. Both halves are load-bearing. A good deviation names members it
     * is NOT about: app 292 declares the enum VALUE
     * sap.m.PanelBackgroundDesign.Contrast and mentions "backgroundDesign
     * itself is @since 1.30" precisely to explain why the member-level check
     * cannot see it. Matching the member anywhere in the prose flagged that;
     * requiring the adjacent version AND requiring it to be above the floor
     * separates "the sidecar asserts this is too new" from "the sidecar
     * explains that it is not". */
    for (const m of text.matchAll(/\b(sap(?:\.\w+)+)\.(\w+)\b[^.]{0,60}?@?since\s+(?:UI5\s+)?(?:version\s+)?(\d+\.\d+(?:\.\d+)?)/gi)) {
      if (withinFloor(m[3])) continue;   // the sidecar is not claiming it is too new
      const decl = memberSince(m[1], m[2]);
      if (decl && withinFloor(decl)) {
        violations.push({
          type: 'unfounded-post171',
          message: `POST_171 claims ${m[1]}.${m[2]} is @since ${m[3]}, but the metadata says @since ${decl} — not newer than the floor`
            + ' — and a POST_171 is also what files the class under src/02',
        });
      }
    }
  }
  /* A target no finding asked for. It excuses something that is not there:
   * the member was removed from the port, renamed, or was never too new (app
   * 443 declared Text.renderWhitespace, @since 1.51) - and a stale `api:`
   * target on a POST_171 is also a class filed in src/02 on a claim nothing
   * backs. Same rule as a stale skip: it fails until it is removed. */
  for (const t of targets.stale()) {
    violations.push({
      type: 'stale-target',
      message: `a deviation declares "${t}" but no version finding fires for it — remove the target (and the deviation, if that was all it declared)`,
    });
  }
  for (const t of nextAccepts) {
    if (!nextUsed.has(t)) lines.push(`note: NEXT_LINTER_ACCEPTS lists "${t}" for ${cls}, which the unreleased linter does not report - remove it (scripts/view-gates.mjs)`);
  }
  if (gateSkip) {
    for (const t of gateSkip.types) {
      if (!skipUsed.has(t) && NEXT_LINTER) {
        lines.push(`note: ${cls} declares property_gate for "${t}", which the unreleased linter no longer reports - remove it with the bump that moves the pin`);
      } else if (!skipUsed.has(t)) {
        violations.push({
          type: 'stale-skip',
          message: `declares property_gate for "${t}" but no such finding fires — remove it`,
        });
      }
    }
  }

  /* The render skip is verified against the real render: honoured only while
   * the view still errors. The moment it renders clean the skip is stale. */
  let renderErrors = r.renderErrors;
  if (RENDER && declaredSkip && !r.skippedRender) {
    if (renderErrors.length) {
      skipped++;
      lines.push(`SKIP  ${cls}  (declared render_smoke.skip, still erroring: ${renderErrors[0].slice(0, 90)})`);
      renderErrors = [];
    } else {
      violations.push({
        type: 'stale-skip',
        message: 'declares render_smoke.skip but renders clean — remove the skip',
      });
    }
  }

  advisories += advisory.length;
  for (const f of advisory) advisoryTally.set(f.type, (advisoryTally.get(f.type) || 0) + 1);
  if (!violations.length && !renderErrors.length) {
    if (!r.skippedRender && !declaredSkip) {
      lines.push(`pass  ${cls}${r.docs.length ? `  (${r.docs.length} doc(s))` : ''}`);
    }
  } else {
    failing++;
    lines.push(`FAIL  ${cls}`);
    for (const f of violations) {
      const where = f.line ? `${meta.file}:${f.line}` : meta.file;
      lines.push(`  ! ${where} — ${f.message}`);
    }
    for (const e of renderErrors) lines.push(`  ! render: ${e.slice(0, 200)}`);
  }
  for (const f of advisory) {
    lines.push(`  · ${f.line ? `${meta.file}:${f.line}` : meta.file} — ${f.message}`);
  }
}

console.log(lines.join('\n'));

/* The ratchet: compare the advisory tally against the pinned budget. Only on
 * full runs - a --only subset would read as "the debt shrank". */
let ratchetExceeded = 0;
if (!ONLY) {
  const types = new Set([...advisoryTally.keys(), ...Object.keys(ADVISORY_BUDGET),
    ...(NEXT_LINTER ? Object.keys(NEXT_LINTER_BUDGET) : [])]);
  for (const type of [...types].sort()) {
    const n = advisoryTally.get(type) || 0;
    const budget = budgetOf(type);
    if (n > budget) {
      ratchetExceeded++;
      console.log(`FAIL advisory ratchet: ${type} ${n} > budget ${budget} — new advisory debt; fix it or raise the budget deliberately (scripts/view-gates.mjs ${NEXT_LINTER && type in NEXT_LINTER_BUDGET ? 'NEXT_LINTER_BUDGET' : 'ADVISORY_BUDGET'})`);
    } else if (n < budget) {
      console.log(`note: advisory budget for ${type} can ratchet down to ${n} (currently ${budget})`);
    }
  }
}

console.log(
  `\nview-gates: ${results.length} ports, ${failing} failing, ${skipped} skipped, `
  + `${advisories} advisory (target OpenUI5 ${MIN_UI5}${RENDER ? ', render gate on' : ', render gate off'}).`
);

/* The two README badges — the same pair abap2UI5/samples and
 * abap2UI5/samples-stack carry, written from the same linter helper so all
 * three read alike. They are written HERE rather than by `abap2ui5lint
 * --badge`, because the CLI has never seen this corpus' policy: it would
 * count the 24 aggregation-too-new findings a POST_171 deviation excuses and
 * the declared render skips as problems, and report a red badge over a green
 * gate. The verdict below is the gate's own.
 *
 * Only a FULL run with the render gate on may write them: `--only` sees one
 * port and `--no-render` sees fewer gates, and either would overwrite the
 * badges of the real run with a smaller truth. Same reason check-abap2UI5
 * passes --no-badge to its markdown second pass in the other two repos. */
if (!ONLY && RENDER) {
  const stats = runStats(results);
  /* Shaped like the linter's own summarize(), with the gate verdict in place
   * of the raw finding counts: a failing port is an error, and an advisory is
   * deliberately not a problem — the ratchet is what holds those, per type,
   * and a badge that counted them would move on debt the budget already
   * pins. `files` drives the "nothing checkable" grey, which is the state
   * this badge exists to make visible. */
  const verdict = failing + ratchetExceeded;
  const summary = {
    files: results.length,
    skipped,
    totals: { error: verdict, warning: 0, hint: 0 },
    problems: verdict,
  };
  for (const badge of [
    { kind: 'corpus', file: '.github/badges/abap2ui5.json' },
    { kind: 'checks', file: '.github/badges/check-abap2ui5.json' },
  ]) {
    const file = path.join(ROOT, badge.file);
    fs.mkdirSync(path.dirname(file), { recursive: true });
    fs.writeFileSync(file, `${JSON.stringify(badgeEndpoint(summary, stats, { kind: badge.kind }), null, 2)}\n`);
    console.log(`badge: wrote ${badge.file}`);
  }
}

if (STRICT && (failing || ratchetExceeded)) process.exit(1);
