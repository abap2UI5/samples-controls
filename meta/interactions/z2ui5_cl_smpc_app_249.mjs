// ButtonWithBadge: the BadgeCustomData.value of the two Default buttons and the
// StepInput.value share one two-way field - both badges follow the stepper
// client-side - and the accepted min/max reach both buttons through
// setBadgeMinValue/setBadgeMaxValue. The two Attention buttons are the
// control group: they keep their literal 5 and their own bounds throughout.
//
// The second half is the leg that only a REBUILT view can fail: badgeMinValue
// and badgeMaxValue are no properties (badgeStyle is the only badge property
// sap.m.Button declares), they live in the private _badgeMinValue/
// _badgeMaxValue that Button.init resets to 1/9999 - so a control call alone
// does not survive a new Button, while the bound badgemin/badgemax do. The
// draft is restored through the KEEP route (#/app/<CLASS>/<draft>, what
// app_state_get_href( ) hands out), the framework's "come back to this
// app" path (check_on_navigated -> view_display), and the hidden badges
// have to stay hidden: the current value (3 on OpenUI5 1.154, see below) is
// below the restored minimum 5.
import { waitForUi5, ui5All, draftId, UI5_ALL_SRC } from '../../scripts/lib-e2e.mjs';

// BUTTON_IDS of the original controller, and the two buttons it never touches
const DEFAULT = ['DefaultIconButton', 'DefaultTextButton'];
const ATTENTION = ['AttentionIconButton', 'AttentionTextButton'];
// the badge value lives in the data-badge attribute of the indicator (CSS
// content); null while the button hides its badge
const badgesOf = (page, ids) => page.evaluate(
  (names) => names.map((n) => document.querySelector(`[id$="${n}-sapMBadge"]`)?.getAttribute('data-badge') ?? null),
  ids,
);
const waitForBadges = async (page, ids, value, message) => {
  await page.waitForFunction(
    ([names, v]) => names.every((n) => (document.querySelector(`[id$="${n}-sapMBadge"]`)?.getAttribute('data-badge') ?? null) === v),
    [ids, value],
    { timeout: 10000 },
  ).catch(async () => { throw new Error(`${message} (expected ${value}, got ${JSON.stringify(await badgesOf(page, ids))})`); });
};
const boundsOf = (page, ids) => page.evaluate(`(() => { ${UI5_ALL_SRC}
  return ${JSON.stringify(ids)}.map((n) => {
    const btn = ui5All().find((c) => c.getId().endsWith(n));
    return btn._badgeMinValue + '/' + btn._badgeMaxValue;
  }); })()`);
const enter = async (page, suffix, value) => {
  const input = page.locator(`[id$="${suffix}"] input`).first();
  await input.click();
  await input.fill(value);
  await page.keyboard.press('Enter');
};

export default async (page, expect) => {
  await waitForBadges(page, DEFAULT, '1', 'the Default badges do not start at the StepInput value');
  await waitForBadges(page, ATTENTION, '5', 'the Attention badges do not carry their literal value');
  const input = page.locator('.sapMStepInput input').first();
  await input.click();
  await page.keyboard.press('ArrowUp');
  await page.keyboard.press('Enter');
  // The leg proves the SHARED binding: whatever the StepInput commits, both
  // Default badges show. It must not pin the size of one keyboard step. In OpenUI5 1.154 a
  // single ArrowUp steps by TWO: the inner sap.m.NumericInput handles onsapup
  // (and only marks the event), then the event bubbles to StepInput.onsapup,
  // which forwards it to the same NumericInput again. Measured 2026-12-14 on a
  // bare StepInput with no abap2UI5 involved (1 -> 3, one change event with 3),
  // so this is UI5's behaviour, not the port's. The old `=== '2'` failed here
  // and the draft-restore half below never ran.
  await waitForUi5(page, () => {
    const si = ui5All().find((c) => c.getId().endsWith('CurrentValue'));
    const v = si && String(si.getValue());
    return !!v && v !== '1';
  }, 'the ArrowUp never reached the StepInput');
  const current = await page.evaluate(`(() => { ${UI5_ALL_SRC}
    return Number(ui5All().find((c) => c.getId().endsWith('CurrentValue')).getValue()); })()`);
  await waitForBadges(page, DEFAULT, String(current), 'the badges did not follow the StepInput through the shared /BADGECURRENT binding');
  if (!(current > 1 && current < 5)) {
    throw new Error(`one ArrowUp left the StepInput at ${current} - the minimum-5 leg below needs a value between 1 and 5`);
  }

  // MIN_CHANGE accepts 5 and pushes it to both Default buttons: their value
  // now sits below the minimum, so Button.badgeValueFormatter hides the indicators
  await enter(page, 'MinInput', '5');
  await waitForBadges(page, DEFAULT, null, 'MIN_CHANGE did not reach setBadgeMinValue - a badge stayed visible below the minimum');
  await enter(page, 'MaxInput', '50');
  await waitForUi5(page, () => {
    const all = ui5All();
    return ['DefaultIconButton', 'DefaultTextButton'].every((n) => {
      const btn = all.find((c) => c.getId().endsWith(n));
      return !!btn && Number(btn._badgeMaxValue) === 50;
    });
  }, 'MAX_CHANGE did not reach setBadgeMaxValue on both Default buttons');
  const untouched = await boundsOf(page, ATTENTION);
  if (untouched.some((b) => b !== '1/9999')) {
    throw new Error(`the min/max change reached the Attention buttons (${untouched.join(', ')} - the original leaves them at 1/9999)`);
  }

  // come back to the app: the saved draft is restored through the KEEP
  // route (#/app/<CLASS>/<draft>), so the backend takes the
  // check_on_navigated path and rebuilds the view
  const draft = await draftId(page);
  // the run's own backend, whichever port it listens on (e2e-smoke --port)
  const origin = new URL(page.url()).origin;
  await page.goto('about:blank');
  await page.goto(`${origin}/?app_start=z2ui5_cl_smpc_app_249#/app/Z2UI5_CL_SMPC_APP_249/${draft}`,
    { waitUntil: 'domcontentloaded', timeout: 30000 });
  await waitForUi5(page, () => {
    const btn = ui5All().find((c) => c.getId().endsWith('DefaultTextButton'));
    const min = ui5All().find((c) => c.getId().endsWith('MinInput'));
    return !!btn && !!btn.getDomRef() && !!min && min.getValue() === '5';
  }, 'the restored draft never rebuilt the view with the accepted minimum');
  await expect(page.locator('[id$="MaxInput"] input'), 'the restored maximum').toBeVisible();

  // the re-issued setters run after the view is displayed, so wait for them
  await waitForUi5(page, () => {
    const all = ui5All();
    return ['DefaultIconButton', 'DefaultTextButton'].every((n) => {
      const btn = all.find((c) => c.getId().endsWith(n));
      return !!btn && Number(btn._badgeMinValue) === 5 && Number(btn._badgeMaxValue) === 50;
    });
  }, 'the rebuilt buttons lost the accepted badge bounds 5/50');
  await waitForBadges(page, DEFAULT, null, 'a badge came back on a rebuilt button although the value is below the accepted minimum');
};
