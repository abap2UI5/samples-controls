#!/usr/bin/env node
/*
 * e2e-smoke — run every PORT as the real abap2UI5 app in a headless browser.
 *
 * Unlike render-smoke (which reconstructs a view statically and loads only that
 * XML), this boots the transpiled backend (scripts/e2e-build.mjs -> the
 * framework's express shim), starts each port via ?app_start=<class>, and lets
 * the real UI5 Component do the initial roundtrip and render. It catches what a
 * static reconstruction cannot: a backend exception on start, a broken
 * Component boot, a runtime JS error, an event wired to a control that rejects
 * it. UI5 is served from the local @openui5 packages (the sandbox has no CDN),
 * so the shell's sdk.openui5.org requests are routed to the package sources.
 *
 * Assertions are generic (no per-port authoring): a port must BOOT UI5, RENDER
 * controls, and raise NO page/console error (benign theme/preload/i18n noise
 * from unbundled source is filtered). Per-port interaction modules under
 * meta/interactions/<class>.mjs add a real click -> assert check as a richer
 * proof — extend them freely, but the boot+render+no-error gate already covers
 * every port. The overview app (not a numbered port) is checked last, with its
 * info-popover round-trip, and so are the src/04 DEMO APPS.
 *
 * The demo apps are sidecar-less by construction (AGENTS section 3, `src/04`),
 * so the port loop below — which walks meta/*.json — cannot see them, and until
 * 2026-09-14 nothing booted them at all: the render gate stood in for the
 * harness. That gate reconstructs a view; it cannot see a flag baked into the
 * XML that no round-trip ever updates, and six of those had accumulated across
 * the five apps (a team calendar that would not go away, a filter bar that
 * never appeared, a search result list that stayed invisible). They are read
 * from ui5/demoapps.json's `ports` block — the registry that already maps each
 * class to the app it rebuilds — so a new demo app is covered the moment it is
 * mapped there.
 *
 *   node scripts/e2e-smoke.mjs            advisory report
 *   node scripts/e2e-smoke.mjs --strict   exit 1 on any failing port
 *   node scripts/e2e-smoke.mjs --only 005      single port (debugging)
 *   node scripts/e2e-smoke.mjs --only 005,270  a comma-separated list
 *   node scripts/e2e-smoke.mjs --shard 2/4     the 2nd of 4 round-robin slices
 *   node scripts/e2e-smoke.mjs --port 3001     serve the backend on another port
 *                       (default 3000), so shards can run side by side
 *   node scripts/e2e-smoke.mjs --headed   show the browser (debugging)
 *   node scripts/e2e-smoke.mjs --dump-interactions
 *                       print every loaded interaction (key + source) and exit
 *   node scripts/e2e-smoke.mjs --list-demo-apps
 *                       print the src/04 demo-app classes it would boot and exit
 */
import './lib/blocking-stdio.mjs';
import fs from 'fs';
import path from 'path';
import http from 'http';
import { spawn } from 'child_process';
import { isDeepStrictEqual } from 'util';
import { fileURLToPath, pathToFileURL } from 'url';
import { resolveA2UI5 } from './lib-a2ui5.mjs';
import { loadDemoApps } from './lib/demoapps.mjs';
import { bootedPorts, isNamed, numberedPorts, readOnly, readShard } from './lib/e2e-select.mjs';

const ROOT = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const META = path.join(ROOT, 'meta');
const STRICT = process.argv.includes('--strict');
const HEADED = process.argv.includes('--headed');
/* exits 2 on a malformed flag; the selection itself is shared with e2e-build,
 * which has to build what this boots (lib/e2e-select.mjs) */
const flag = (value) => {
  if (!(value instanceof Error)) return value;
  console.error(`e2e-smoke: ${value.message}`);
  process.exit(2);
};
const ONLY = flag(readOnly(process.argv));

/* `--shard <i>/<n>`: run the i-th of n equal slices of the port list.
 *
 * The nightly ran all 623 apps in ONE job and took 90 minutes of wall clock,
 * so one flaky port reddened the whole run and a real regression waited for a
 * single serial pass. The slice is taken ROUND-ROBIN over the sorted class
 * list rather than in contiguous blocks, deliberately: the ports are numbered
 * in batch order, so contiguous blocks would put a whole library — and its
 * whole class of failure — in one shard, and a shard that is always red stops
 * being read. Round-robin spreads them.
 *
 * Deterministic and stateless: shard i of n always holds the same classes for
 * a given corpus, so a red shard is reproducible with the same flag. */
const SHARD = flag(readShard(process.argv));
/* `--port <n>`: the port the run's own backend listens on (default 3000).
 *
 * Each run spawns its own backend, and the backend keeps its drafts in an
 * in-memory SQLite database, so two runs share nothing but the read-only
 * transpiled output - what kept them from running side by side was this one
 * fixed number. Four local shards at --port 3001..3004 take a quarter of the
 * wall clock of one serial pass. Interaction modules must not name the port:
 * a module that navigates builds its URL from `new URL(page.url()).origin`. */
const PORT = (() => {
  const i = process.argv.indexOf('--port');
  if (i === -1) return 3000;
  const v = process.argv[i + 1] || '';
  if (!/^\d+$/.test(v) || Number(v) < 1 || Number(v) > 65535) {
    console.error(`e2e-smoke: --port wants a TCP port number (e.g. --port 3001), got ${v || 'nothing'}`);
    process.exit(2);
  }
  return Number(v);
})();
const ORIGIN = `http://localhost:${PORT}`;

// the overview app is checked alongside the numbered ports (its interaction
// module sits in meta/interactions/ like every other)
const OVERVIEW = 'z2ui5_cl_smpc_app_000';

/* the src/04 demo apps, from the registry that owns them. An unmapped class in
 * src/04 already FAILS the generators (AGENTS section 3), so this list and the
 * folder cannot drift apart. */
const DEMO_APPS = Object.keys(loadDemoApps(ROOT).ports).sort();
// --list-demo-apps: print the demo-app classes this run would boot and exit —
// needs neither the backend nor a browser; the tooling test holds the list to
// the registry through it
if (process.argv.includes('--list-demo-apps')) {
  for (const cls of DEMO_APPS) console.log(cls);
  process.exit(0);
}

// richer per-port checks (optional): ONE MODULE PER PORT under
// meta/interactions/<class>.mjs, each default-exporting
// `async (page, expect) => { … }` (shared assertions in scripts/lib-e2e.mjs).
// After boot the driver runs the port's module when one exists; the generic
// boot+render+no-error gate runs for EVERY port regardless.
//
// GROW THE DIRECTORY — it is the automated close path for the LIVE_TEST
// backlog; the per-class coverage catalogue lives in
// meta/interactions/README.md. Keying the map by FILENAME makes a duplicate
// key impossible by construction (the old in-file map carried two
// z2ui5_cl_smpc_app_133 entries — the last one silently won).
const INTERACTIONS_DIR = path.join(META, 'interactions');
const INTERACTIONS = {};
for (const f of fs.readdirSync(INTERACTIONS_DIR).sort()) {
  if (!f.endsWith('.mjs')) continue;
  const cls = path.basename(f, '.mjs');
  const mod = await import(pathToFileURL(path.join(INTERACTIONS_DIR, f)).href);
  if (typeof mod.default !== 'function') {
    console.error(`meta/interactions/${f}: default export is not a function`);
    process.exit(2);
  }
  INTERACTIONS[cls] = mod.default;
}
// --dump-interactions: print every loaded interaction (key + source) and
// exit — needs neither the backend nor a browser; the migration/refactor
// proof is diffing this dump before and after a change
if (process.argv.includes('--dump-interactions')) {
  for (const cls of Object.keys(INTERACTIONS).sort()) {
    console.log(`=== ${cls} ===`);
    console.log(INTERACTIONS[cls].toString());
    console.log('');
  }
  process.exit(0);
}

const A2 = resolveA2UI5();
if (!A2) { console.error('abap2UI5 checkout not found — run `npm run node:setup` or set A2UI5_HOME'); process.exit(1); }

// local OpenUI5 sources — ALL installed @openui5 packages, discovered from
// node_modules (a hand-kept list silently starves any library it forgets:
// sap.tnt ports "passed" the generic gate on their Application Error popup
// until 2026-07-30, when the 241 interaction exposed the hollow pass)
const LIB_ROOTS = fs.readdirSync(path.join(ROOT, 'node_modules', '@openui5'))
  .map((p) => path.join(ROOT, 'node_modules', '@openui5', p, 'src'))
  .filter((p) => fs.existsSync(p));
const MIME = { '.js': 'text/javascript', '.css': 'text/css', '.json': 'application/json', '.xml': 'application/xml', '.properties': 'text/plain', '.html': 'text/html', '.png': 'image/png', '.gif': 'image/gif', '.svg': 'image/svg+xml', '.ttf': 'font/ttf' };
function resolveLocal(pathname) {
  const i = pathname.indexOf('/resources/');
  if (i < 0) return null;
  const rel = pathname.slice(i + '/resources/'.length).replace(/^sap-ui-cachebuster\//, '');
  for (const root of LIB_ROOTS) {
    const full = path.join(root, rel);
    if (full.startsWith(root) && fs.existsSync(full) && fs.statSync(full).isFile()) {
      return { body: fs.readFileSync(full), type: MIME[path.extname(full)] || 'application/octet-stream' };
    }
  }
  return null;
}

// benign-noise contract shared with the MCP server — see lib-smoke.mjs
import { benign, allowEvalForSourceUi5 } from './lib-smoke.mjs';
import { appRendered, themeApplied } from './lib-e2e.mjs';

function startBackend() {
  return new Promise((resolve, reject) => {
    // --stack-size: the view builder's chain transpiles to ONE deeply nested
    // expression - `view->ele( )->a( )->a( )->end( )` becomes
    // `await (await (await (…).get().a(…)).get().a(…))`, one level per call -
    // and the generated overview app's view is 177 calls long. Node's default
    // parser stack, already partly spent by the ESM loader walking the 2,340
    // transpiled modules, overflows on it: `RangeError: Maximum call stack
    // size exceeded` inside compileSourceTextModule, before the server ever
    // listens (2026-08-22, at 623 ports). It is a V8 parser limit, not an ABAP
    // one - a real system never parses this - so the harness raises the stack
    // rather than the corpus shortening its chains. --stack-size is a V8
    // option and NODE_OPTIONS rejects it, so it has to be passed on argv.
    const srv = spawn('node', ['--stack-size=10000', path.join(A2, 'node/srv/express.mjs')], { env: { ...process.env, PORT: String(PORT) } });
    let out = '';
    const onData = (d) => { out += d; if (/Listening on/.test(out)) { srv.stdout.off('data', onData); resolve(srv); } };
    srv.stdout.on('data', onData);
    srv.stderr.on('data', (d) => { out += d; });
    srv.on('exit', (c) => reject(new Error(`backend exited (${c}) before listening:\n${out.slice(-500)}`)));
    setTimeout(() => reject(new Error(`backend did not start in 30s:\n${out.slice(-500)}`)), 30000);
  });
}

function waitPort(port, ms = 30000) {
  const deadline = Date.now() + ms;
  return new Promise((resolve, reject) => {
    const tick = () => {
      const req = http.get({ port, path: '/', timeout: 1000 }, (r) => { r.destroy(); resolve(); });
      req.on('error', () => (Date.now() > deadline ? reject(new Error('port timeout')) : setTimeout(tick, 300)));
      req.on('timeout', () => { req.destroy(); Date.now() > deadline ? reject(new Error('port timeout')) : setTimeout(tick, 300); });
    };
    tick();
  });
}

// tiny expect helper (avoid the @playwright/test dependency; playwright core only)
function makeExpect(errs) {
  return (locator, label) => ({
    async toBeVisibleEnabled() {
      await locator.waitFor({ state: 'visible', timeout: 10000 }).catch(() => { throw new Error(`${label}: not visible`); });
      if (!(await locator.isEnabled())) throw new Error(`${label}: not enabled`);
    },
    async toBeVisible() {
      await locator.first().waitFor({ state: 'visible', timeout: 10000 })
        .catch(() => { throw new Error(`${label}: not visible`); });
    },
    async toContainText(txt) {
      await locator.filter({ hasText: txt }).first().waitFor({ state: 'visible', timeout: 10000 })
        .catch(() => { throw new Error(`${label}: never showed text "${txt}"`); });
    },
    // count bound — for a bound `visible` flag that removes ONE of several
    // same-named entries (a plain absence check cannot see that)
    async toHaveCountBelow(n) {
      const deadline = Date.now() + 10000;
      for (;;) {
        if ((await locator.count()) < n) return;
        if (Date.now() > deadline) throw new Error(`${label}: count stayed >= ${n}`);
        await new Promise((r) => setTimeout(r, 250));
      }
    },
    // numeric bound — a MEASURED value (a duration, a count computed in the
    // page) that no locator matcher can express. app 147 needs it: only the
    // LENGTH of the busy overlay's visible episode separates the port's wire
    // from the framework's own per-round-trip show/hide.
    async toBeAtLeast(n) {
      const v = Number(locator);
      if (!(v >= n)) throw new Error(`${label}: ${v} is below ${n}`);
    },
    // the other numeric bound. app 280 needs it for a count that must stay at
    // ZERO: with check_no_busy the per-keystroke wire raises the global busy
    // overlay no times at all, and an upper bound is the only way to say that.
    async toBeAtMost(n) {
      const v = Number(locator);
      if (!(v <= n)) throw new Error(`${label}: ${v} is above ${n}`);
    },
    // value matchers — a value the module READ out of the page (an extractData
    // result, a copied row) rather than a locator. app 523 needs them: it was
    // written against Playwright's names and threw `toEqual is not a function`
    // before proving anything, because these three did not exist here.
    // SYNCHRONOUS on purpose: a module may call them without `await`, and an
    // async matcher would then turn a failed assertion into an unhandled
    // rejection instead of a FAIL.
    toEqual(v) {
      if (!isDeepStrictEqual(locator, v)) throw new Error(`${label}: got ${JSON.stringify(locator)}, expected ${JSON.stringify(v)}`);
    },
    toBe(v) {
      if (!Object.is(locator, v)) throw new Error(`${label}: got ${JSON.stringify(locator)}, expected ${JSON.stringify(v)}`);
    },
    toBeTruthy() {
      if (!locator) throw new Error(`${label}: got ${JSON.stringify(locator)}`);
    },
    // negative form — a filter assertion needs it (the row that must be GONE).
    // Polls until the text is absent so an async re-filter is tolerated.
    async notToContainText(txt) {
      const deadline = Date.now() + 10000;
      for (;;) {
        if (!(await locator.filter({ hasText: txt }).count())) return;
        if (Date.now() > deadline) throw new Error(`${label}: still shows text "${txt}"`);
        await new Promise((r) => setTimeout(r, 250));
      }
    },
  });
}

/* The theme CSS of a THEMED boot (see below) is the one thing this harness takes
 * from the network. A request that failed once left the port unthemed without a
 * word, and the port then failed on the very loop its declaration exists for
 * (app 641, 2026-12-26: "Maximum call stack size exceeded", red one night,
 * green the next at the same commit). So a file is asked for three times and
 * kept for the ports after it; null = it never came. */
const THEME_FILES = new Map();
async function themeFile(route) {
  const url = route.request().url();
  if (THEME_FILES.has(url)) return THEME_FILES.get(url);
  for (let i = 0; i < 3; i++) {
    try {
      const response = await route.fetch({ timeout: 20000 });
      if (response.status() < 500 && response.status() !== 429) {
        const file = { status: response.status(), contentType: response.headers()['content-type'], body: await response.body() };
        if (response.ok()) THEME_FILES.set(url, file);
        return file;
      }
    } catch { /* asked again */ }
    await new Promise((r) => setTimeout(r, 1000 * (i + 1)));
  }
  return null;
}

async function checkPort(browser, cls, { theme = false } = {}) {
  const errs = [];
  const themeLost = new Set();
  const ctx = await browser.newContext();
  const page = await ctx.newPage();
  // real JS exceptions are always a defect (minus known env noise)
  page.on('pageerror', (e) => { if (!benign(e.message)) errs.push('pageerror: ' + e.message.slice(0, 160)); });
  // a backend (localhost:<PORT>) asset or roundtrip that 4xx/5xx is a port/app
  // defect; a UI5 resource we did not serve locally (sdk.openui5.org 404) is
  // benign environment noise and ignored
  page.on('response', (r) => {
    const u = new URL(r.url());
    if (u.hostname === 'localhost' && u.port === String(PORT) && r.status() >= 400) {
      // carry the body along: a bare "backend HTTP 500" says nothing, and the
      // ABAP exception the backend answers with is the whole diagnosis
      // (2026-08-22 — three b50 ports 500'd and the message named no cause)
      r.text().then((b) => {
        // the ABAP side answers an HTML error page; what matters is the
        // exception name and the first transpiled frame under it
        const err = b.match(/Error:\s*([^\n<]{1,80})/);
        const frame = b.match(/at\s+([A-Za-z0-9_$.]+)\s*\((?:file:\/\/)?[^)]*?([A-Za-z0-9_.]+\.mjs:\d+)/);
        const why = err ? err[1].trim() + (frame ? ` @ ${frame[1]} (${frame[2]})` : '') : b.replace(/\s+/g, ' ').slice(0, 160);
        errs.push(`backend HTTP ${r.status()} for ${u.pathname}${u.search.slice(0, 40)} — ${why}`);
      }).catch(() => errs.push(`backend HTTP ${r.status()} for ${u.pathname}${u.search.slice(0, 40)}`));
      return;
    }
  });
  // the GET page itself: its CSP gets the 'unsafe-eval' the source-only UI5
  // below needs (lib-smoke.mjs says why). Documents only - a roundtrip passes.
  await page.route((url) => url.origin === ORIGIN, async (route) => {
    if (route.request().resourceType() !== 'document') return route.fallback();
    let response;
    try { response = await route.fetch({ timeout: 120000 }); } catch { return route.abort().catch(() => {}); }
    if (!(response.headers()['content-type'] || '').includes('text/html')) return route.fulfill({ response });
    return route.fulfill({ response, body: allowEvalForSourceUi5(await response.text()) });
  });
  await page.route('**://sdk.openui5.org/**', async (route) => {
    const { pathname } = new URL(route.request().url());
    const hit = resolveLocal(pathname);
    // a themed boot (sidecar e2e_smoke.theme, see THEMED below): the packages
    // ship the themes as .less only, so the compiled CSS comes from the host
    // the app bootstraps from anyway
    if (!hit && theme && /\/themes\//.test(pathname)) {
      const file = await themeFile(route);
      if (pathname.endsWith('.css') && file?.status !== 200) themeLost.add(pathname);
      // the page may be gone by the time a late file arrives
      return (file ? route.fulfill(file) : route.abort()).catch(() => {});
    }
    return hit ? route.fulfill({ status: 200, contentType: hit.type, body: hit.body }) : route.fulfill({ status: 404, body: '' });
  });
  try {
    await page.goto(`${ORIGIN}/?app_start=${cls}`, { waitUntil: 'domcontentloaded', timeout: 30000 });
    // UI5 booted from source AND the initial roundtrip rendered the port's
    // view - not only the shell (lib-e2e.mjs appRendered says why)
    await page.waitForFunction(
      appRendered,
      // the options are the THIRD argument - the second is the page function's
      // arg, and an options object passed there left Playwright's 30 s default
      undefined,
      { timeout: 60000 },
    );
    // a themed port is themed before its interaction starts: UI5 renders
    // without waiting for the CSS, and a popover opened before it arrived loops
    // like in an unthemed boot (app 641)
    if (theme) await page.waitForFunction(themeApplied, undefined, { timeout: 60000 });
    // let the render settle so a late runtime error still surfaces
    await page.waitForTimeout(600);
    /* The framework catches a fatal error and RENDERS it, so nothing reaches
     * `pageerror` and the port passes while the user sees an overlay saying
     * the app terminated. This has bitten twice: the sap.tnt ports passed on
     * their Application Error popup until an interaction exposed it
     * (2026-07-30), and app 362 passed while dying on `"" is of type string,
     * expected sap.ui.core.SortOrder` (2026-08-17). Per-port interactions
     * caught both, one port at a time; this catches the class.
     *
     * Matched on the overlay's own heading rather than on a CSS class: the
     * heading is the framework's text and the dialog markup is UI5's, which
     * changes between releases. */
    const fatal = await page.evaluate(() => {
      const t = document.body.innerText || '';
      const m = t.match(/(Unexpected Error Occurred[^]{0,400})/);
      return m ? m[1].replace(/\s+/g, ' ').slice(0, 220) : null;
    });
    if (fatal) errs.push('fatal overlay: ' + fatal);
    const interaction = INTERACTIONS[cls];
    if (interaction) await interaction(page, makeExpect(errs));
  } catch (e) {
    errs.push('boot: ' + String(e.message).split('\n')[0].slice(0, 160));
  }
  await ctx.close();
  // named first: whatever else failed, failed in a boot that was not themed
  if (themeLost.size) errs.unshift(`harness: the theme CSS did not load, the port ran unthemed - ${[...themeLost][0]}`);
  return errs;
}

/* the shard is taken AFTER the sort, so the slice is a property of the corpus
 * and not of readdir order (lib/e2e-select.mjs) */
const metas = bootedPorts({ shard: SHARD, only: ONLY, ports: numberedPorts(META) })
  .map((c) => JSON.parse(fs.readFileSync(path.join(META, `${c}.json`), 'utf8')));

console.log(`e2e-smoke: ${metas.length} port(s)${SHARD ? ` (shard ${SHARD.index}/${SHARD.total})` : ''}, backend from ${A2} on ${ORIGIN}`);
const backend = await startBackend();
await waitPort(PORT);
/* prefer the sandbox's pinned Chromium when present, else the playwright-managed
 * one (CI). PW_CHROMIUM overrides the first: CI has no /opt/pw-browsers, so it
 * launches playwright's chrome-headless-shell while a sandbox run launches FULL
 * Chromium, and the two do not render this corpus identically. App 233's
 * unbounded-layout defect reached the browser only on the headless shell — a
 * full-corpus sandbox run passed it while bump-a2ui5 failed it twice — so
 * "green here, red in CI" is worth one re-run on CI's actual binary:
 *   PW_CHROMIUM=/opt/pw-browsers/chromium_headless_shell-*'/chrome-linux/headless_shell' \
 *     node scripts/e2e-smoke.mjs --only <class> --strict
 * (that shell also takes its locale from the environment and UI5 rejects the
 * sandbox default, so pass LANG=en_US.UTF-8 with it). */
const LOCAL_CHROMIUM = process.env.PW_CHROMIUM || '/opt/pw-browsers/chromium';
/* --disable-dev-shm-usage: Chromium's default /dev/shm is small in a container,
 * and the heaviest views in this corpus (app 233 boots in ~100 s, unthemed and
 * unbundled) are where the process dies. Measured 2026-08-25: 4 crashes in ~25
 * runs on that one port. */
const LAUNCH_ARGS = ['--disable-dev-shm-usage'];
/* playwright is loaded here, not at the top: the argument parse and
 * --list-demo-apps run without it, and the tooling tests drive both in a job
 * that installs no node_modules */
const { chromium } = await import('playwright');
const launchBrowser = () => (fs.existsSync(LOCAL_CHROMIUM)
  ? chromium.launch({ headless: !HEADED, executablePath: LOCAL_CHROMIUM, args: LAUNCH_ARGS })
  : chromium.launch({ headless: !HEADED, args: LAUNCH_ARGS }));
let browser = await launchBrowser();

/* A dead browser used to end the RUN, not the port. `checkPort` opens a
 * context on the first line, so when Chromium had gone the throw travelled out
 * of the loop uncaught and Node exited - one crash on port 233 could abort a
 * 623-port nightly mid-way, and the report showed neither the crash nor the
 * hundreds of ports that never ran. Now the port is failed with the reason and
 * the browser is relaunched for the next one. */
const BROWSER_GONE = /Target page, context or browser has been closed|Target closed|browser has been closed/i;
async function checkPortResilient(cls, opts) {
  try {
    return await checkPort(browser, cls, opts);
  } catch (e) {
    if (!BROWSER_GONE.test(String(e && e.message))) throw e;
    try { await browser.close(); } catch { /* already gone */ }
    browser = await launchBrowser();
    return [`the browser died on this view (relaunched for the next port): ${String(e.message).slice(0, 120)}`];
  }
}

/* THEMED boots. The harness serves UI5 from the @openui5 packages, which
 * carry the themes as .less sources and no compiled CSS, so every port runs
 * UNTHEMED - zero-size icons and handles (e2e-debugging guide), and for a
 * control that sizes itself from its own CSS, a different layout altogether:
 * sap.f.AvatarGroup measures its unstyled avatars, re-renders with fewer,
 * measures again and dies on "Rendering has been re-started too many times"
 * (app 662, 2026-10-20; with the theme it renders once). A sidecar
 * `"e2e_smoke": { "theme": true, "reason": "…" }` boots that port with the
 * theme CSS from sdk.openui5.org instead. It is verified like every other
 * declared exception: the port is also booted unthemed, and when that passes
 * too the declaration is STALE and fails. */
let failed = 0;
for (const m of metas) {
  const cls = m.class.replace('z2ui5_cl_smpc_app_', '');
  const themed = m.e2e_smoke?.theme === true;
  const errs = await checkPortResilient(m.class, { theme: themed });
  if (themed && !errs.length && !(await checkPortResilient(m.class)).length) {
    errs.push('stale e2e_smoke.theme: the port passes unthemed too - drop the declaration from its sidecar');
  }
  if (errs.length) { failed++; console.log(`FAIL  ${cls}  ${errs[0]}`); }
  else console.log(`pass  ${cls}${themed ? '  (themed)' : ''}${INTERACTIONS[m.class] ? '  (+interaction)' : ''}`);
}

// the overview app: same generic gate, plus the info-popover round-trip
let overviewChecked = 0;
// the overview app rides with shard 1 (it is one app, and every shard running
// it would report it n times and hide which shard actually failed)
if ((!ONLY || isNamed(OVERVIEW, ONLY)) && (!SHARD || SHARD.index === 1)) {
  overviewChecked = 1;
  const errs = await checkPortResilient(OVERVIEW);
  if (errs.length) { failed++; console.log(`FAIL  overview  ${errs[0]}`); }
  else console.log('pass  overview  (+interaction)');
}

/* the demo apps: the same generic gate plus their own interaction modules.
 * They ride with shard 1 for the reason the overview does — five apps are not
 * worth slicing, and a run that reported them n times would hide which shard
 * actually failed. */
let demosChecked = 0;
for (const cls of DEMO_APPS) {
  if (ONLY && !isNamed(cls, ONLY)) continue;
  if (SHARD && SHARD.index !== 1) continue;
  demosChecked++;
  const errs = await checkPortResilient(cls);
  const name = cls.replace('z2ui5_cl_smpc_', '');
  if (errs.length) { failed++; console.log(`FAIL  ${name}  ${errs[0]}`); }
  else console.log(`pass  ${name}${INTERACTIONS[cls] ? '  (+interaction)' : ''}`);
}

await browser.close();
backend.kill();
console.log(`\ne2e-smoke: ${metas.length + overviewChecked + demosChecked} app(s), ${failed} failing.`);
if (STRICT && failed) process.exit(1);
