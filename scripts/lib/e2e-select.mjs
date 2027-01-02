/*
 * Which apps one e2e run covers - ONE answer for e2e-smoke, which boots them,
 * and e2e-build, which downports and transpiles them.
 *
 * Until 2026-12-23 only the smoke could be narrowed: every nightly shard built
 * all 671 ports to boot a quarter of them, and a pull request touching one
 * port built the corpus for it. Nearly all of that time is `abaplint --fix`
 * downporting the copy, and it grows with the classes in it: 27 to 50 minutes
 * per shard, until shard 1 of 2026-12-23 ran into the 60-minute job limit.
 *
 * The two have to agree class by class. A port the smoke boots and the build
 * left out answers HTTP 500, so a drift is red - but it reads like a broken
 * port, which is why the selection lives here and not in both scripts.
 */
import fs from 'fs';
import path from 'path';

/* Text order from a FIXED locale: a bare localeCompare( ) collates in the
 * machine's own, and the shards must not depend on where they run. */
export const collate = new Intl.Collator('en').compare;

const NUMBERED = /^z2ui5_cl_smpc_app_\d+$/;

/** `--shard <i>/<n>` (1-based): the slice, null without the flag, an Error when it is malformed */
export function readShard(argv) {
  const i = argv.indexOf('--shard');
  if (i === -1) return null;
  const m = /^(\d+)\/(\d+)$/.exec(argv[i + 1] || '');
  if (!m) return new Error('--shard wants <index>/<total>, 1-based (e.g. --shard 2/4)');
  const [index, total] = [Number(m[1]), Number(m[2])];
  if (index < 1 || total < 1 || index > total) return new Error(`--shard ${index}/${total} is out of range`);
  return { index, total };
}

/** `--only <class>[,<class>...]`: the list, null without the flag, an Error when it is empty */
export function readOnly(argv) {
  const i = argv.indexOf('--only');
  if (i === -1) return null;
  const only = (argv[i + 1] || '').split(',').map((s) => s.trim()).filter(Boolean);
  return only.length ? only : new Error('--only needs a comma-separated class list (e.g. --only z2ui5_cl_smpc_app_001)');
}

/** a class named by --only, in full or by its last part (`--only 462`) */
export const isNamed = (cls, only) => only.some((o) => cls.endsWith(o));

/**
 * the --only entries that name none of `classes`. A typo boots nothing and would
 * otherwise read as a green strict run.
 */
export const unknownOnly = (only, classes) => (only || []).filter((o) => !classes.some((c) => isNamed(c, [o])));

/** the numbered ports with a sidecar in `metaDir`, sorted - the list the shards slice */
export function numberedPorts(metaDir) {
  return fs.readdirSync(metaDir).filter((f) => f.endsWith('.json'))
    .map((f) => JSON.parse(fs.readFileSync(path.join(metaDir, f), 'utf8')).class)
    .filter((c) => NUMBERED.test(c))
    .sort(collate);
}

/** the numbered ports of a run: --only first, then the shard's slice, round-robin over what is left */
export function bootedPorts({ shard, only, ports }) {
  const named = only ? ports.filter((c) => isNamed(c, only)) : ports;
  return shard ? named.filter((_, i) => i % shard.total === shard.index - 1) : named;
}

/**
 * The classes a build has to hold for the run: `(class) => boolean`.
 * Everything that is no numbered port - the overview app, the demo apps, and
 * the src/03 collection, which is transpiled but never booted - rides with
 * shard 1, as in the smoke, so the four shards together still build the corpus.
 */
export function buildFilter({ shard, only, ports }) {
  const all = new Set(ports);
  const slice = new Set(bootedPorts({ shard, only, ports }));
  return (cls) => (all.has(cls)
    ? slice.has(cls)
    : (!only || isNamed(cls, only)) && (!shard || shard.index === 1));
}
