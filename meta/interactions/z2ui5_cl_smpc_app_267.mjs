// DynamicSideContent breakpointChanged round-trip: the footer Toggle button
// follows the transported breakpoint (the original enables it on S only).
// Shrinking the viewport into the S range is the only way to make the
// round-trip fire, so this drives the resize itself.
import { waitForUi5, ui5All } from '../../scripts/lib-e2e.mjs';

export default async (page, expect) => {
  await expect(page.locator('body'), 'main and side content side by side').toContainText('Side content');
  await page.setViewportSize({ width: 400, height: 900 });
  await waitForUi5(page, () => {
    const b = ui5All().find((c) => c.getMetadata().getName() === 'sap.m.Button' && c.getText() === 'Toggle');
    return !!(b && b.getEnabled());
  }, 'the Toggle button never became enabled on a window narrower than the S breakpoint');
  // the button's enabled also ORs the window width (breakpointChanged never
  // fires for the first layout), so the round trip is read off the bound flag
  await waitForUi5(page, () => {
    const b = ui5All().find((c) => c.getMetadata().getName() === 'sap.m.Button' && c.getText() === 'Toggle');
    const parts = (b && b.getBindingInfo('enabled') || {}).parts || [];
    return parts.some((p) => /TOGGLE_ENABLED$/.test(p.path) && b.getModel(p.model).getProperty(p.path) === true);
  }, 'the breakpointChanged round-trip did not transport "S"');
};
