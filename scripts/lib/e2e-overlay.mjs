/*
 * The framework catches a fatal error and RENDERS it, so nothing reaches
 * `pageerror` and a port passes while the user sees an overlay saying the app
 * terminated. That has bitten twice: the sap.tnt ports passed on their
 * Application Error popup, and app 362 passed while dying on `"" is of type
 * string, expected sap.ui.core.SortOrder`. Per-port interactions caught both,
 * one port at a time; this catches the class.
 *
 * Matched on the overlay's own heading rather than on a CSS class: the heading
 * is the framework's text and the dialog markup is UI5's, which changes between
 * releases.
 */

/** the overlay's text, or null - also for a page that is already closed */
export async function fatalOverlay(page) {
  const text = await page.evaluate(() => document.body.innerText || '').catch(() => '');
  const m = /Unexpected Error Occurred[^]{0,400}/.exec(text);
  return m ? m[0].replace(/\s+/g, ' ').slice(0, 220) : null;
}

/* The last round trip of a module may still be on its way when it returns. */
const SETTLE_MS = 300;

/**
 * Runs an interaction and answers its errors. An app that dies on an event the
 * interaction fires is reported as the overlay, also when what the module saw
 * of it was only a locator that timed out.
 */
export async function runInteraction(page, run, { booted = null, settle = SETTLE_MS } = {}) {
  let failure = null;
  try { await run(); } catch (e) { failure = e; }
  if (!failure) await page.waitForTimeout(settle).catch(() => {});
  // an overlay the boot already showed is reported there
  const fatal = booted ? null : await fatalOverlay(page);
  if (fatal) return [`fatal overlay after the interaction: ${fatal}`];
  if (failure) return [`boot: ${String(failure.message).split('\n')[0].slice(0, 160)}`];
  return [];
}
