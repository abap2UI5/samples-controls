/* condense: an ABAP statement the way the kernel measures it against its
 * 28 KB statement limit - comment lines and " comments dropped, every
 * whitespace run outside a literal or template reduced to one blank.
 *
 * It was the measure of scripts/check-statement-size-702.mjs, which judged
 * the downported tree until 2026-12-11. abaplint applies the same limit
 * with the same measure from 2.120.128 on (STATEMENT_MAX_LENGTH = 28000,
 * "Statement too long", at every syntax version) - measured: 28,000
 * condensed characters pass both, 28,010 fail both, and a statement of
 * 118,394 raw / 29,126 condensed characters fails both - so the lint is the
 * gate now. json-to-abap.mjs keeps the measure to size the statements it
 * emits. */

const BT = String.fromCharCode(96);

export function condense(text) {
  const src = text.split('\n').filter((l) => !l.startsWith('*')).join('\n');
  let out = '';
  let gap = false;
  for (let i = 0; i < src.length;) {
    const c = src[i];
    if (c === BT || c === "'" || c === '|') {
      let j = i + 1;
      while (j < src.length) {
        if (src[j] === c) {
          if (c !== '|' && src[j + 1] === c) { j += 2; continue; }
          break;
        }
        j++;
      }
      if (gap && out) out += ' ';
      gap = false;
      out += src.slice(i, j + 1);
      i = j + 1;
      continue;
    }
    if (c === '"') {
      while (i < src.length && src[i] !== '\n') i++;
      continue;
    }
    if (/\s/.test(c)) { gap = true; i++; continue; }
    if (gap && out) out += ' ';
    gap = false;
    out += c;
    i++;
  }
  return out;
}
