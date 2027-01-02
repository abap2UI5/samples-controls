// the four view types collapse to four sections; the block and breadcrumb toasts
import { waitForUi5, ui5All } from '../../scripts/lib-e2e.mjs';

export default async (page, expect) => {
  await waitForUi5(page, () => {
    const secs = ui5All().filter((c) => c.getMetadata().getName() === 'sap.uxap.ObjectPageSection');
    return secs.map((s) => s.getTitle()).join('|') === 'Typed View|JSON View|HTML View|XML View';
  }, 'the four view-type sections never rendered');

  // the typed view's own spelling and its Button are what tell it apart
  await expect(page.locator('.sapUiForm').first(), 'the typed view block')
    .toContainText('Evangelize the UI framework accross the company');
  await waitForUi5(page, () => ui5All().some((c) => c.getMetadata().getName() === 'sap.m.Button'
    && c.getText() === 'Hello from a typed view'), 'the typed view button never rendered');
  await waitForUi5(page, () => ui5All().some((c) => c.getMetadata().getName() === 'sap.m.Button'
    && c.getText() === 'Hello from JSON view'), 'the JSON view button never rendered');
  await waitForUi5(page, () => ui5All().some((c) => c.getMetadata().getName() === 'sap.m.Button'
    && c.getText() === 'Hello from HTML view'), 'the HTML view button never rendered');

  // the shared GoalsBlockController handler, reached from a block's button
  await page.getByRole('button', { name: 'Hello from HTML view', exact: true }).first().click();
  await expect(page.locator('.sapMMessageToast').last(), 'the block button toast')
    .toContainText('Button was presed');

  // the breadcrumb handler. The links may sit in the overflow select, so the
  // press is fired on the control instead of clicked
  await page.evaluate(() => {
    const reg = Object.values(sap.ui.require('sap/ui/core/Element').registry.all());
    reg.find((c) => c.getMetadata().getName() === 'sap.m.Link'
      && c.getText() === 'Page 2 long link').firePress();
  });
  await expect(page.locator('.sapMMessageToast').last(), 'the breadcrumb toast')
    .toContainText('Page 2 long link clicked');
};
