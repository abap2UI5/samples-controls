/*
 * deviation-targets — how a deviation excuses a gate finding.
 *
 * A deviation's `what` is prose for a reader. Until 2027-01 it was also what
 * three gates searched: the property gate looked for a member name as a
 * SUBSTRING of a POST_171, structural-diff for a control name as a word in
 * any deviation, data-fidelity for a file name. Every one of them was widened
 * or narrowed after an accident (icon `da` inside "data", a NOTE that merely
 * said "liveChange", a POST_171 that mentioned "value"), because a sentence
 * that happens to contain a name is not a declaration about that name.
 *
 * `target` is the declaration: the list of things a deviation is asked to
 * excuse, each prefixed by the gate that reads it —
 *
 *   api:<control>                 property gate: the whole control is too new
 *   api:<control>.<member>        … one property / aggregation / event
 *   api:<control>.<member>=<v>    … one enum value
 *   api:sap-icon://<name>         … an icon
 *   api:<type>                    … a binding's model type
 *   view:<Control>                structural-diff: the control count differs
 *   view:<Control>.<attr>         … an attribute is missing / a binding or
 *                                 literal differs (view:<Control> covers it too)
 *   view:#<id>                    … an original control id the port lost
 *   asset:<file name>             data-fidelity: an asset the archive lacks
 *   data:<field>                  … a seeded field that is not the mock's value
 *   data:<array>                  … rows of that mock array the port leaves out
 *
 * A gate asks `covers(keys)` with the keys of one finding, most specific
 * first, and gets a yes when a deviation lists one of them. Every target that
 * answered is remembered; `stale()` returns the ones that never did — a
 * target nothing matches excuses a finding that no longer exists, and is an
 * error in the gate that owns its prefix. Matching is exact and
 * case-sensitive: a target is a name, not a search term.
 */

export const TARGET_GATES = {
  api: 'the property gate (view-gates)',
  view: 'structural-diff',
  asset: 'data-fidelity',
  data: 'data-fidelity',
};
export const TARGET_RE = /^(api|view|asset|data):\S+$/;

/** deviation types that may carry an `api:` target — only these two say
 *  "newer than the floor, kept / dropped deliberately" */
export const API_TYPES = new Set(['POST_171', 'DROPPED_171']);

/**
 * The targets of one sidecar for one gate.
 * @param {object} meta    the sidecar
 * @param {string} prefix  'api' | 'view' | 'asset' | 'data'
 */
export function cover(meta, prefix) {
  const own = [];
  (meta.deviations || []).forEach((d, i) => {
    for (const t of Array.isArray(d.target) ? d.target : []) {
      if (typeof t === 'string' && t.startsWith(`${prefix}:`)) own.push({ i, type: d.type, key: t.slice(prefix.length + 1), used: false });
    }
  });
  return {
    /** true when a deviation lists one of `keys`; marks every target that does */
    covers(keys) {
      let hit = false;
      for (const o of own) if (keys.includes(o.key)) { o.used = true; hit = true; }
      return hit;
    },
    /** the targets no finding asked for, as written in the sidecar */
    stale: () => own.filter((o) => !o.used).map((o) => `${prefix}:${o.key}`),
    size: own.length,
  };
}

/** The keys of a property-gate version finding, most specific first. */
export function apiKeys(f) {
  if (f.type === 'binding-type-too-new') return [String(f.value)];
  if (f.type.startsWith('icon-')) return [`sap-icon://${f.value}`];
  const keys = [];
  if (f.control && f.member) {
    if (f.type === 'enum-value-too-new' && f.value !== undefined) keys.push(`${f.control}.${f.member}=${f.value}`);
    keys.push(`${f.control}.${f.member}`);
  }
  if (f.control) keys.push(String(f.control));
  return keys;
}

/** One key list per thing a version finding names. A linter after 0.13 reports
 *  the event parameters of one `_event( )` call as ONE finding, `params`
 *  listing them all and `member` the first - and each of them has to be
 *  declared, not just the first (app 241). */
export function apiKeyLists(f) {
  return f.params?.length > 1 ? f.params.map((p) => apiKeys({ ...f, member: p.name })) : [apiKeys(f)];
}

/** The keys of a structural difference, most specific first. `name` is
 *  `Control` for a count difference and `Control.attr` for everything else. */
export function viewKeys(name) {
  const dot = name.indexOf('.');
  return dot < 0 ? [name] : [name, name.slice(0, dot)];
}

/** What to write into a sidecar for an undeclared finding — for the message. */
export const suggest = (prefix, keys) => `"target": ["${prefix}:${keys[0]}"]`;
