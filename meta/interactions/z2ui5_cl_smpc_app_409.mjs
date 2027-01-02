// No wire to drive, so this is about what the page PAINTS: the light-blue 24em
// outer block containing the pale-blue 16em inner block with its 1em margin and
// padding, both m:VBox stand-ins for the block views' html:div, and the vendor
// line the inner block binds from the model. Asserted through the geometry
// rather than the markup: em resolves against the theme's font size, so
// absolute pixel counts would pin the assertion to a theme, while "the inner
// box sits inside the outer one and is inset by a margin" is the sample's
// actual point.
export default async (page, expect) => {
  await expect(page.locator('.sapUxAPObjectPageLayout'), 'the ObjectPageLayout').toBeVisibleEnabled();
  await expect(page.locator('.sapUxAPObjectPageHeaderTitle'), 'the header identifier').toContainText('Block in Block');
  await expect(page.locator('body'), 'the subsection title').toContainText('Example');
  await expect(page.locator('.innerBlock'), 'the inner block title').toContainText('Inner block (nested)');
  await expect(page.locator('.innerBlock'), 'the bound vendor line').toContainText('Vendor: Robotech Supplies Ltd., Walldorf');

  const box = await page.evaluate(() => {
    const outer = [...document.querySelectorAll('div')]
      .find((d) => getComputedStyle(d).backgroundColor === 'rgb(169, 234, 255)');
    if (!outer) return { err: 'no light-blue outer block rendered' };
    const inner = [...outer.querySelectorAll('div')]
      .find((d) => getComputedStyle(d).backgroundColor === 'rgb(227, 242, 253)');
    if (!inner) return { err: 'the outer block contains no pale-blue inner block' };
    const o = outer.getBoundingClientRect();
    const i = inner.getBoundingClientRect();
    // measured on the LEFT edge: the outer div has neither padding nor border,
    // so the inner div's TOP margin collapses straight through it and
    // `i.top - o.top` is 0 even though the margin is applied. Horizontal
    // margins never collapse, so the left inset is the honest witness.
    return { outerH: o.height, innerH: i.height, margin: getComputedStyle(inner).marginLeft, inset: i.left - o.left };
  });
  if (box.err) throw new Error(box.err);
  if (!(box.outerH > box.innerH && box.innerH > 0)) {
    throw new Error(`the inner block must be shorter than the outer one (outer ${box.outerH}, inner ${box.innerH})`);
  }
  if (parseFloat(box.margin) <= 0 || box.inset <= 0) {
    throw new Error(`the inner block must be inset by its 1em margin (margin ${box.margin}, inset ${box.inset})`);
  }
};
