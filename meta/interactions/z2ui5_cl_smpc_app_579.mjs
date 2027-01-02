// the three columns, the two drill-downs and the column-distribution sizes
import { waitForUi5, waitForIdle, ui5All } from '../../scripts/lib-e2e.mjs';

export default async (page, expect) => {
  await waitForUi5(page, () => {
    const fcl = ui5All().find((c) => c.getMetadata().getName() === 'sap.f.FlexibleColumnLayout');
    return fcl && fcl.getLayout() === 'OneColumn';
  }, 'the flexible column layout never started on one column');
  await waitForUi5(page, () => ui5All().some((c) => c.getMetadata().getName() === 'sap.m.Title'
    && c.getText() === 'Products (123)'), 'the master title never got its total count');
  // the seeded column sizes reach the layout data
  await waitForUi5(page, () => ui5All().some((c) => c.getMetadata().getName() === 'sap.f.FlexibleColumnLayoutDataForDesktop'
    && c.getTwoColumnsMidExpanded() === '25/75/0'), 'the desktop column sizes never reached the layout data');
  await waitForUi5(page, () => ui5All().some((c) => c.getMetadata().getName() === 'sap.f.FlexibleColumnLayoutDataForTablet'
    && c.getThreeColumnsMidExpanded() === '20/60/20'), 'the tablet column sizes never reached the layout data');
  /* Rendering a FlexibleColumnLayout fires columnResize, which this sample
     wires to the backend - so the app is still answering a roundtrip of its
     own here, and View1.eB drops a press fired into that without a word. */
  await waitForIdle(page);

  // pressing a product opens the mid column
  await page.evaluate(() => {
    const reg = Object.values(sap.ui.require('sap/ui/core/Element').registry.all());
    const t = reg.find((c) => c.getId().endsWith('productsTable'));
    t.fireItemPress({ listItem: t.getItems()[0] });
  });
  await waitForUi5(page, () => {
    const fcl = ui5All().find((c) => c.getMetadata().getName() === 'sap.f.FlexibleColumnLayout');
    return fcl && fcl.getLayout() === 'TwoColumnsMidExpanded';
  }, 'pressing a product never opened the mid column');
  // and a supplier opens the end column
  await page.waitForTimeout(1500);
  await page.evaluate(() => {
    const reg = Object.values(sap.ui.require('sap/ui/core/Element').registry.all());
    const t = reg.find((c) => c.getId().endsWith('suppliersTable'));
    t.fireItemPress({ listItem: t.getItems()[0] });
  });
  await waitForUi5(page, () => {
    const fcl = ui5All().find((c) => c.getMetadata().getName() === 'sap.f.FlexibleColumnLayout');
    return fcl && fcl.getLayout() === 'ThreeColumnsMidExpanded';
  }, 'pressing a supplier never opened the end column');
  // the link moves the end column on to the about page, full screen
  await page.waitForTimeout(1500);
  await page.evaluate(() => {
    const reg = Object.values(sap.ui.require('sap/ui/core/Element').registry.all());
    reg.find((c) => c.getMetadata().getName() === 'sap.m.Link' && c.getText() === 'Navigate to next page...').firePress();
  });
  await waitForUi5(page, () => {
    const fcl = ui5All().find((c) => c.getMetadata().getName() === 'sap.f.FlexibleColumnLayout');
    const shown = fcl && fcl.getCurrentEndColumnPage();
    return shown && fcl.getLayout() === 'EndColumnFullScreen' && shown.getId().endsWith('aboutPage');
  }, 'the link never showed the about page in the end column');
  // one step back in the history is the supplier route again
  await page.waitForTimeout(1500);
  await page.evaluate(() => window.history.go(-1));
  await waitForUi5(page, () => {
    const fcl = ui5All().find((c) => c.getMetadata().getName() === 'sap.f.FlexibleColumnLayout');
    const shown = fcl && fcl.getCurrentEndColumnPage();
    return shown && fcl.getLayout() === 'ThreeColumnsMidExpanded' && shown.getId().endsWith('supplierPage');
  }, 'history back never returned to the supplier page');
};
