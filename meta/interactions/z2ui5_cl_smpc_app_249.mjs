// ButtonWithBadge: BadgeCustomData.value and StepInput.value share one
// two-way field - the badge follows the stepper client-side - and the accepted
// min/max reach the Button through setBadgeMinValue/setBadgeMaxValue.
//
// The second half is the leg that only a REBUILT view can fail: badgeMinValue
// and badgeMaxValue are no properties (badgeStyle is the only badge property
// sap.m.Button declares), they live in the private _badgeMinValue/
// _badgeMaxValue that Button.init resets to 1/9999 - so a control call alone
// does not survive a new Button, while the bound badgemin/badgemax do. The
// draft is restored through the KEEP route (#/app/<CLASS>/<draft>, what
// app_state_get_href( ) hands out), the framework's "come back to this
// app" path (check_on_navigated -> view_display), and the hidden badge
// has to stay hidden: the current value (3 on OpenUI5 1.154, see below) is
// below the restored minimum 5.
import { waitForUi5, ui5All, draftId, UI5_ALL_SRC } from '../../scripts/lib-e2e.mjs';

const badgeOf = (page) => page.evaluate(
  () => document.querySelector('.sapMBadgeIndicator')?.getAttribute('data-badge') ?? null,
);
const enter = async (page, suffix, value) => {
  const input = page.locator(`[id$="${suffix}"] input`).first();
  await input.click();
  await input.fill(value);
  await page.keyboard.press('Enter');
};

export default async (page, expect) => {
  const badge = page.locator('.sapMBadgeIndicator').first();
  await badge.waitFor({ state: 'attached', timeout: 10000 });
  // the badge value lives in the data-badge attribute (CSS content)
  await page.waitForFunction(
    () => document.querySelector('.sapMBadgeIndicator')?.getAttribute('data-badge') === '1',
    undefined,
    { timeout: 10000 },
  );
  const input = page.locator('.sapMStepInput input').first();
  await input.click();
  await page.keyboard.press('ArrowUp');
  await page.keyboard.press('Enter');
  // The leg proves the SHARED binding: whatever the StepInput commits, the badge
  // shows. It must not pin the size of one keyboard step. In OpenUI5 1.154 a
  // single ArrowUp steps by TWO: the inner sap.m.NumericInput handles onsapup
  // (and only marks the event), then the event bubbles to StepInput.onsapup,
  // which forwards it to the same NumericInput again. Measured 2026-12-14 on a
  // bare StepInput with no abap2UI5 involved (1 -> 3, one change event with 3),
  // so this is UI5's behaviour, not the port's. The old `=== '2'` failed here
  // and the draft-restore half below never ran.
  await waitForUi5(page, () => {
    const si = ui5All().find((c) => c.getId().endsWith('CurrentValue'));
    const v = si && String(si.getValue());
    return !!v && v !== '1'
      && document.querySelector('.sapMBadgeIndicator')?.getAttribute('data-badge') === v;
  }, 'the badge did not follow the StepInput through the shared /BADGECURRENT binding');
  const current = await page.evaluate(`(() => { ${UI5_ALL_SRC}
    return Number(ui5All().find((c) => c.getId().endsWith('CurrentValue')).getValue()); })()`);
  if (!(current > 1 && current < 5)) {
    throw new Error(`one ArrowUp left the StepInput at ${current} - the minimum-5 leg below needs a value between 1 and 5`);
  }

  // MIN_CHANGE accepts 5 and pushes it to the Button: the current badge value
  // now sits below the minimum, so Button.badgeValueFormatter hides the indicator
  await enter(page, 'MinInput', '5');
  await page.waitForFunction(() => !document.querySelector('.sapMBadgeIndicator'), undefined, { timeout: 10000 })
    .catch(() => { throw new Error('MIN_CHANGE did not reach setBadgeMinValue - the badge stayed visible below the minimum'); });
  await enter(page, 'MaxInput', '50');
  await waitForUi5(page, () => {
    const btn = ui5All().find((c) => c.getId().endsWith('BadgedButton'));
    return !!btn && Number(btn._badgeMaxValue) === 50;
  }, 'MAX_CHANGE did not reach setBadgeMaxValue');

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
    const btn = ui5All().find((c) => c.getId().endsWith('BadgedButton'));
    const min = ui5All().find((c) => c.getId().endsWith('MinInput'));
    return !!btn && !!btn.getDomRef() && !!min && min.getValue() === '5';
  }, 'the restored draft never rebuilt the view with the accepted minimum');
  await expect(page.locator('[id$="MaxInput"] input'), 'the restored maximum').toBeVisible();

  const bounds = await page.evaluate(`(() => {
    const all = Object.values(sap.ui.require("sap/ui/core/Element").registry.all());
    const btn = all.find((c) => c.getId().endsWith('BadgedButton'));
    return { min: Number(btn._badgeMinValue), max: Number(btn._badgeMaxValue) };
  })()`);
  if (bounds.min !== 5 || bounds.max !== 50) {
    throw new Error(`the rebuilt Button lost the accepted badge bounds (min ${bounds.min}, max ${bounds.max} - expected 5/50)`);
  }
  if (await badgeOf(page) !== null) {
    throw new Error('the badge came back on the rebuilt Button although the value is below the accepted minimum');
  }
};
