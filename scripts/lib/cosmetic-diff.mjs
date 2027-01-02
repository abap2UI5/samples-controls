/*
 * cosmetic-diff — are two versions of a file the same program?
 *
 * check-upstream-drift compares the archived original with today's, and a
 * large share of what OpenUI5 changes in a sample is a comment: a licence
 * header, an explanatory block above a control, JSDoc on a handler. Such a
 * file is "changed" byte for byte and identical in everything a port
 * rebuilds. This decides that, for the two kinds a port reads - XML (views,
 * fragments) and JavaScript (controllers, formatters) - by comparing TOKENS:
 * comments are dropped, whitespace counts only where the language reads it.
 *
 * FAIL CLOSED. Both tokenizers return null for anything they are not sure
 * how to read (an unterminated string, a `/` that may or may not begin a
 * regular expression), and null is never equal to anything. A wrong "same"
 * would take a changed original into the archive without its port being
 * re-read; a wrong "different" costs a re-read. So the rare construct is
 * reported as a difference.
 *
 * What is treated as the same:
 *   XML  comments; whitespace between tags, between attributes and around
 *        `=`; whitespace-only text. Attribute values and any other text are
 *        compared exactly - a binding is an attribute value.
 *   JS   comments; whitespace between tokens. String, template and regex
 *        literals are compared exactly. A line break after `return`,
 *        `throw`, `break`, `continue`, `yield` or `async` and one before
 *        `++` or `--` is kept (it ends the statement), and so is a space
 *        between two operator characters (`a + +b` is not `a ++ b`).
 */

/** XML as tokens, or null when it cannot be read with certainty. */
export function xmlTokens(source) {
  const s = String(source).replace(/^\uFEFF/, '');
  const out = [];
  let i = 0;
  while (i < s.length) {
    if (s.startsWith('<!--', i)) {
      const end = s.indexOf('-->', i + 4);
      if (end < 0) return null;
      i = end + 3;
      continue;
    }
    if (s.startsWith('<![CDATA[', i)) {
      const end = s.indexOf(']]>', i);
      if (end < 0) return null;
      out.push(s.slice(i, end + 3));
      i = end + 3;
      continue;
    }
    if (s[i] === '<') {
      // a tag, up to the `>` that is not inside a quoted value - a binding
      // such as {i18n>title} puts `>` inside one
      let j = i + 1;
      let quote = null;
      let tag = '<';
      let gap = false;
      for (; j < s.length; j++) {
        const c = s[j];
        if (quote) {
          tag += c;
          if (c === quote) quote = null;
          continue;
        }
        if (c === '"' || c === "'") { quote = c; tag += c; gap = false; continue; }
        if (c === '>') break;
        if (/\s/.test(c)) { gap = true; continue; }
        // one space where there was whitespace, none around `=` or before `/`
        if (gap && c !== '=' && c !== '/' && c !== '?' && !tag.endsWith('=') && tag !== '<') tag += ' ';
        gap = false;
        tag += c;
      }
      if (j >= s.length || quote) return null;
      out.push(`${tag}>`);
      i = j + 1;
      continue;
    }
    const next = s.indexOf('<', i);
    const text = s.slice(i, next < 0 ? s.length : next);
    if (text.trim()) out.push(text);
    i = next < 0 ? s.length : next;
  }
  return out;
}

// no whitespace: a no-break space separates two words like any other blank
const WORD = /(?!\s)[A-Za-z0-9_$\u00A0-\uFFFF]/;
// after these a `/` begins a regular expression, and a line break ends the statement
const REGEX_AFTER_WORD = new Set(['return', 'typeof', 'case', 'in', 'of', 'delete', 'void', 'throw', 'new', 'else', 'do', 'instanceof', 'yield', 'await']);
const NEWLINE_ENDS = new Set(['return', 'throw', 'break', 'continue', 'yield', 'async']);
// the `)` that closes one of these heads is followed by a statement, so a `/` there begins a regex
const HEAD = new Set(['if', 'while', 'for', 'with']);
// `}` is deliberately absent: it closes a block (a regex may follow) or an
// object literal (a division may), and this does not know which
const REGEX_AFTER_CHAR = new Set([...'(,=:[!&|?{;+-*%<>~^']);
const OPERATOR = new Set([...'+-/<>=!&|*%^~?:.']);

/** JavaScript as tokens, or null when it cannot be read with certainty. */
export function jsTokens(source) {
  const s = String(source).replace(/^\uFEFF/, '').replace(/\r\n?/g, '\n');
  // two more line ends: they close a comment, but stay themselves in a template
  if (/[\u2028\u2029]/.test(s)) return null;
  const out = [];
  const parens = [];          // per open `(`: does it open the head of an if/while/for/with?
  let headClosed = false;     // the last token is the `)` of such a head
  const braces = [];          // per open template: brace depth inside its ${ }
  let i = 0;
  let gap = false;            // whitespace or a comment since the last token
  let newline = false;        // ... that contained a line break
  const last = () => out[out.length - 1];
  // `x.return` is a property, `...await` is not
  const isProperty = (k) => out[k - 1] === '.' && out[k - 2] !== '.';
  const opensHead = () => {
    const k = out.length - (last() === 'await' ? 2 : 1);      // for await (
    return HEAD.has(out[k]) && !isProperty(k);
  };
  const push = (tok) => {
    const prev = last();
    if (prev !== undefined) {
      const splits = NEWLINE_ENDS.has(prev) || ((tok === '+' || tok === '-') && s[i + 1] === tok);
      if (newline && splits) out.push('\n');
      else if (gap && prev.length === 1 && tok.length === 1 && OPERATOR.has(prev) && OPERATOR.has(tok)) out.push(' ');
    }
    if (tok === '(') parens.push(opensHead());
    headClosed = tok === ')' ? parens.pop() === true : false;
    out.push(tok);
    gap = false;
    newline = false;
  };
  /* A template literal, from the backtick to its end or to a `${` - the
   * text is kept exactly. Returns the index after what it consumed, or -1. */
  const template = (from) => {
    let j = from;
    let text = '';
    for (; j < s.length; j++) {
      const c = s[j];
      if (c === '\\') { text += c + (s[j + 1] ?? ''); j++; continue; }
      if (c === '`') { push(`\`${text}\``); return j + 1; }
      if (c === '$' && s[j + 1] === '{') { push(`\`${text}\${`); braces.push(0); return j + 2; }
      text += c;
    }
    return -1;
  };
  while (i < s.length) {
    const c = s[i];
    if (c === '\n') { gap = true; newline = true; i++; continue; }
    if (/\s/.test(c)) { gap = true; i++; continue; }
    if (c === '/' && s[i + 1] === '/') {
      const end = s.indexOf('\n', i);
      i = end < 0 ? s.length : end;
      gap = true;
      continue;
    }
    if (c === '/' && s[i + 1] === '*') {
      const end = s.indexOf('*/', i + 2);
      if (end < 0) return null;
      if (s.slice(i, end).includes('\n')) newline = true;
      gap = true;
      i = end + 2;
      continue;
    }
    if (c === '"' || c === "'") {
      let j = i + 1;
      for (; j < s.length && s[j] !== c; j++) {
        if (s[j] === '\\') j++;
        else if (s[j] === '\n') return null;
      }
      if (j >= s.length) return null;
      push(s.slice(i, j + 1));
      i = j + 1;
      continue;
    }
    if (c === '`') {
      i = template(i + 1);
      if (i < 0) return null;
      continue;
    }
    if (c === '/') {
      const prev = last();
      // `a++ /` divides, `+ /` does not: two signs in a row are not read
      if ((prev === '+' || prev === '-') && out[out.length - 2] === prev) return null;
      const regex = prev === undefined || headClosed
        || (REGEX_AFTER_WORD.has(prev) && !isProperty(out.length - 1))
        || (prev.length === 1 && REGEX_AFTER_CHAR.has(prev))
        || (prev[0] === '`' && prev.endsWith('${'));
      const division = !regex && prev !== undefined && (WORD.test(prev[prev.length - 1]) || prev === ')' || prev === ']' || /^["'`]/.test(prev));
      if (regex) {
        let j = i + 1;
        let inClass = false;
        for (; j < s.length; j++) {
          const r = s[j];
          if (r === '\\') { j++; continue; }
          if (r === '\n') return null;
          if (r === '[') inClass = true;
          else if (r === ']') inClass = false;
          else if (r === '/' && !inClass) break;
        }
        if (j >= s.length) return null;
        let k = j + 1;
        while (k < s.length && /[a-z]/i.test(s[k])) k++;
        push(s.slice(i, k));
        i = k;
        continue;
      }
      if (!division) return null;       // not sure what this `/` is
      push(c);
      i++;
      continue;
    }
    if (WORD.test(c)) {
      let j = i + 1;
      while (j < s.length && WORD.test(s[j])) j++;
      push(s.slice(i, j));
      i = j;
      continue;
    }
    if (c === '\\') return null;         // an escape outside a literal
    if (braces.length) {
      if (c === '{') braces[braces.length - 1]++;
      else if (c === '}') {
        if (braces[braces.length - 1] === 0) {
          // the end of a ${ }: back into the template's text
          braces.pop();
          push('}');
          i = template(i + 1);
          if (i < 0) return null;
          continue;
        }
        braces[braces.length - 1]--;
      }
    }
    push(c);
    i++;
  }
  return braces.length ? null : out;
}

const same = (a, b) => a !== null && b !== null && a.length === b.length && a.every((t, i) => t === b[i]);

/**
 * Is `theirs` the same as `mine` in everything but comments and the
 * whitespace the language does not read? Only for the kinds this file can
 * tokenize - any other kind is never cosmetic.
 */
export function cosmeticOnly(kind, mine, theirs) {
  if (kind === 'view' || kind === 'fragment') return same(xmlTokens(mine), xmlTokens(theirs));
  if (kind === 'controller' || kind === 'js') return same(jsTokens(mine), jsTokens(theirs));
  return false;
}
