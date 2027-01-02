// Can this interaction module fail? A module that only looks at the page is
// counted as coverage while proving nothing, so validate-meta asks for one
// real assertion - read off the CODE, since a comment or a log text that
// mentions `throw` or `expect(` asserts nothing.

/* The lib-e2e helpers that throw when the app is not in the state they were
 * asked for. The reading ones (ui5All, draftId, busyOverlayCount) and
 * waitForIdle are left out on purpose: they pass on any app that boots. */
export const ASSERTING_HELPERS = [
  'waitForUi5', 'waitForCount', 'waitForPopup', 'valueStateRows', 'sliderDrivenWidth',
  'pressHeaderMarker', 'pressHeaderAction', 'pressBreadcrumb', 'revealInOverflow', 'typeLive',
  'formFieldValues',
];

/* The matchers of the expect( ) in scripts/e2e-smoke.mjs that are synchronous:
 * these fail a module without `await`, every other one is a promise. */
export const SYNC_MATCHERS = new Set(['toEqual', 'toBe', 'toBeTruthy']);

/* the call is waited for, so its rejection reaches the harness */
const WAITED = '(?:\\bawait|\\breturn|=>)\\s*';

/** The module's code with comments, string contents and regex literals blanked.
 *  `${ … }` inside a template stays code. */
export function codeOnly(src) {
  let out = '';
  let i = 0;
  const regexMayStart = () => /(?:^|[(,=:[!&|?{};>+]|\b(?:return|typeof|case|await))\s*$/.test(out.slice(-40));
  const quoted = (q) => {
    for (i++; i < src.length && src[i] !== q; i++) if (src[i] === '\\') i++;
    i++;
    out += `${q}${q}`;
  };
  const template = () => {
    out += '`';
    for (i++; i < src.length && src[i] !== '`';) {
      if (src[i] === '\\') i += 2;
      else if (src.startsWith('${', i)) { i += 2; out += ' '; code('}'); i++; out += ' '; }
      else i++;
    }
    i++;
    out += '`';
  };
  const regex = () => {
    let inClass = false;
    for (i++; i < src.length && (src[i] !== '/' || inClass) && src[i] !== '\n'; i++) {
      if (src[i] === '\\') i++;
      else if (src[i] === '[') inClass = true;
      else if (src[i] === ']') inClass = false;
    }
    i++;
    out += '0';
  };
  /* up to `until` at this nesting level, or the end of the source */
  function code(until) {
    for (let depth = 0; i < src.length;) {
      const c = src[i];
      if (src.startsWith('//', i)) { while (i < src.length && src[i] !== '\n') i++; }
      else if (src.startsWith('/*', i)) { const end = src.indexOf('*/', i + 2); i = end < 0 ? src.length : end + 2; out += ' '; }
      else if (c === "'" || c === '"') quoted(c);
      else if (c === '`') template();
      else if (c === '/' && regexMayStart()) regex();
      else {
        if (until && c === until && depth === 0) return;
        if (c === '{') depth++;
        else if (c === '}') depth--;
        out += c;
        i++;
      }
    }
  }
  code(null);
  return out;
}

/* An expect( ) counts with its matcher only: alone it compares nothing, and an
 * async matcher nobody waits for rejects after the module has passed. */
function hasMatcher(code) {
  for (const m of code.matchAll(new RegExp(`(${WAITED})?\\bexpect\\s*\\(`, 'g'))) {
    let depth = 1;
    let i = m.index + m[0].length;
    for (; i < code.length && depth; i++) {
      if (code[i] === '(') depth++;
      else if (code[i] === ')') depth--;
    }
    const matcher = code.slice(i).match(/^\s*\.\s*(\w+)\s*\(/)?.[1];
    if (matcher && (m[1] || SYNC_MATCHERS.has(matcher))) return true;
  }
  return false;
}

/** True when the module holds at least one assertion that can fail it. */
export function canFail(src) {
  const code = codeOnly(src);
  return /\bthrow\b/.test(code)
    || hasMatcher(code)
    || ASSERTING_HELPERS.some((h) => new RegExp(`${WAITED}${h}\\s*\\(`).test(code)
      && new RegExp(`import\\s*\\{[^}]*\\b${h}\\b[^}]*\\}\\s*from\\b`).test(code));
}
