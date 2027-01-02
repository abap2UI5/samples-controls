/*
 * evidence — what is known about a port, and about which code.
 *
 * A sidecar used to carry a ladder: `status` generated -> reviewed -> checked,
 * plus `checked: {date, note}`. A rung says how far a port got and nothing
 * about WHAT was looked at: 599 ports reached `checked` in one commit on a
 * collective statement, 270 `checked` ports have no interaction the nightly
 * run could repeat, and a port rewritten after its check kept its rung.
 *
 * A sidecar now records the two things a person did, each with the code it
 * was done on:
 *
 *   "evidence": {
 *     "read": { "date": "2026-08-12", "code": "3f9a1c0b7e2d" },
 *     "live": { "date": "2026-11-15", "scope": "collective", "code": "…",
 *               "note": "…" }                       // note: optional
 *   }
 *
 *   read   the port was read against the archived original
 *   live   the port was run in a system - `scope` "port" when this port was
 *          opened and tried, "collective" when it was part of a run recorded
 *          as a whole, naming no per-port path
 *   code   codeHash( ) of the class the day the evidence was taken
 *
 * Everything else is DERIVED and never stored: whether the evidence is stale
 * (the class no longer hashes to `code`), whether the nightly e2e drives the
 * port or only boots it (meta/interactions/<class>.mjs exists), and the old
 * three-word status, which the published catalogue keeps for its consumers.
 */

import crypto from 'crypto';

/** The code half of a line: a trailing `"` comment cut off, outside literals. */
export function codeOf(line) {
  let quote = null;
  for (let i = 0; i < line.length; i++) {
    const ch = line[i];
    if (quote) { if (ch === quote) quote = null; continue; }
    if (ch === "'" || ch === '`' || ch === '|') quote = ch;
    else if (ch === '"') return line.slice(0, i);
  }
  return line;
}

/**
 * A hash of what a class DOES: comment lines and trailing comments dropped,
 * indentation and blank lines gone, runs of blanks collapsed. So the
 * generated `" @origin` / `" @summary` / `" @keywords` header, a reflowed
 * chain and a reworded comment leave it alone; a changed literal, binding,
 * attribute or statement does not.
 */
export function codeHash(src) {
  const lines = [];
  for (const raw of String(src).split(/\r?\n/)) {
    if (/^\s*\*/.test(raw)) continue;
    const c = codeOf(raw).replace(/\s+/g, ' ').trim();
    if (c) lines.push(c);
  }
  return crypto.createHash('sha256').update(lines.join('\n')).digest('hex').slice(0, 12);
}

export const EVIDENCE_KINDS = ['read', 'live'];
export const LIVE_SCOPES = ['port', 'collective'];

/** True for a day that exists, written YYYY-MM-DD. The shape alone lets
 *  2026-13-45 through, and Date rolls 2026-02-30 over into March - hence the
 *  round trip (the NaN guard first: toISOString throws on an invalid date). */
export function isCalendarDate(s) {
  if (typeof s !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(s)) return false;
  const d = new Date(`${s}T00:00:00Z`);
  return !Number.isNaN(d.getTime()) && d.toISOString().slice(0, 10) === s;
}

/** True when a date cannot have happened yet anywhere: one day beyond UTC is
 *  allowed, because east of UTC the local date is ahead for part of the day. */
export const isFutureDate = (s, now = Date.now()) => s > new Date(now + 86400000).toISOString().slice(0, 10);

/** The ladder word the evidence amounts to - for the published catalogue and
 *  the places that count. Staleness does not lower it: it is reported next
 *  to it, so a consumer filtering on `checked` keeps seeing what was checked. */
export function statusOf(meta) {
  const e = meta?.evidence || {};
  if (e.live) return 'checked';
  if (e.read) return 'reviewed';
  return 'generated';
}

/**
 * The evidence of one port against its current source.
 * @param {object} meta  the sidecar
 * @param {string|null} src  the class source, or null when it is not at hand
 *                           (then nothing is reported stale)
 */
export function evidenceOf(meta, src = null) {
  const now = src === null ? null : codeHash(src);
  const out = {};
  for (const kind of EVIDENCE_KINDS) {
    const e = meta?.evidence?.[kind];
    if (e) out[kind] = { ...e, stale: now !== null && e.code !== now };
  }
  return out;
}

/**
 * One line a reader can act on:
 *   live 2026-07-20 · e2e interaction
 *   live 2026-11-15 (collective) · code changed since · e2e boot only
 *   read 2026-08-12 · e2e boot only
 *   no evidence - machine-written, not read against the original
 * @param {object} ev           evidenceOf( ) result
 * @param {boolean|null} e2e    true: an interaction module drives the port;
 *                              false: the nightly run only boots it;
 *                              null: leave the e2e half out
 */
export function evidenceLabel(ev, e2e = null) {
  const best = ev.live ? 'live' : ev.read ? 'read' : null;
  const parts = [];
  if (!best) parts.push('no evidence - machine-written, not read against the original');
  else {
    parts.push(`${best} ${ev[best].date}${best === 'live' && ev.live.scope === 'collective' ? ' (collective)' : ''}`);
    if (ev[best].stale) parts.push('code changed since');
  }
  if (e2e !== null) parts.push(e2e ? 'e2e interaction' : 'e2e boot only');
  return parts.join(' · ');
}
