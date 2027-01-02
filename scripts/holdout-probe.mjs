#!/usr/bin/env node
/*
 * holdout-probe — measure the GENERATOR, repeatably.
 *
 * The 24 samples of ui5/holdout.json are generated from scratch, first try,
 * from restricted inputs, and the gates are run over the raw output exactly
 * once. Probes #1 and #2 (2026-07, docs/history.md) did this by hand from a
 * protocol written in prose; nobody ran a third. This is the protocol as two
 * commands, and the result as a file.
 *
 *   node scripts/holdout-probe.mjs prepare --openui5 <checkout> [--dir <path>] [--refs 007,040,022]
 *   node scripts/holdout-probe.mjs score   [--dir <path>] [--model <name>] [--render] [--date YYYY-MM-DD]
 *   node scripts/holdout-probe.mjs clean   [--dir <path>]
 *
 * prepare  a detached git worktree of HEAD (default ../<repo>-holdout-probe),
 *          in which every port of a hold-out sample is REMOVED (class, sidecar,
 *          interaction module) and all 24 samples are scaffolded afresh. Next
 *          to it, under <dir>/probe/, the only things a generator may read:
 *
 *            probe/common/      generation-prompt.txt, AGENTS.md, CAPABILITIES.md,
 *                               ui5/properties.json, ui5/universe.json, ui5/mock/,
 *                               refs/<class>/ - three worked reference ports with
 *                               their originals and sidecars
 *            probe/<class>/     TASK.md, original/ (the sample's own files),
 *                               skeleton/ (class, .clas.xml, sidecar), out/
 *            probe/manifest.json
 *
 *          One fresh generator per sample, given probe/common and its own
 *          folder and nothing else - no other port, no STATUS/TRAINING, no
 *          scripts, no validation run. It writes into out/.
 *
 * score    copies each out/ into the worktree, runs the gates ONCE over the
 *          raw output, attributes every finding line to the class it names,
 *          and writes docs/probes/<date>.json: the commit, the hash of the
 *          generation prompt, the linter versions, the model, per sample the
 *          findings per gate. A sample whose class still is the scaffold
 *          skeleton is reported as not generated and is no measurement; with
 *          nothing generated no file is written. A sidecar the gates cannot
 *          read is that port's finding (the skeleton's stands in for it), and
 *          a gate that does not reach its closing line ends the run without a
 *          result: it has not measured the ports after the one it broke on.
 *
 * The probe ports are never merged - only the result file lands.
 */
import './lib/blocking-stdio.mjs';
import fs from 'fs';
import path from 'path';
import crypto from 'crypto';
import { spawnSync } from 'child_process';
import { fileURLToPath } from 'url';
import { attribute, capture, FIDELITY_GATES } from './lib/probe-attribute.mjs';
import { GATE_DONE, isUnattributed, sidecarProblem } from './lib/probe-score.mjs';
import { portPath } from './lib-packages.mjs';

const ROOT = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const argv = process.argv.slice(2);
const cmd = argv[0];
const opt = (name, dflt = null) => (argv.includes(name) ? argv[argv.indexOf(name) + 1] : dflt);
const DIR = path.resolve(opt('--dir', path.join(ROOT, '..', `${path.basename(ROOT)}-holdout-probe`)));
const PROBE = path.join(DIR, 'probe');
const MANIFEST = path.join(PROBE, 'manifest.json');
// the three worked references of probe #2 (idiom-lookup skill: CheckBox,
// MultiInput, FacetFilter) - recorded in the result, so a probe that used
// others says so
const REFS = opt('--refs', '007,040,022').split(',').map((n) => `z2ui5_cl_smpc_app_${n.trim()}`);
/** The text scaffold.mjs leaves in a view it did not build. */
const SKELETON_MARK = 'TODO: port ';

const die = (m) => { console.error(`holdout-probe: ${m}`); process.exit(2); };
const sh = (c, args, o = {}) => spawnSync(c, args, { encoding: 'utf8', maxBuffer: 256 * 1024 * 1024, ...o });
const git = (args, cwd = ROOT) => {
  const r = sh('git', args, { cwd });
  if (r.status !== 0) die(`git ${args.join(' ')} failed\n${r.stderr}`);
  return r.stdout.trim();
};
const readJson = (f) => JSON.parse(fs.readFileSync(f, 'utf8'));
const sha256 = (f) => crypto.createHash('sha256').update(fs.readFileSync(f)).digest('hex');
const copy = (from, to) => { fs.mkdirSync(path.dirname(to), { recursive: true }); fs.cpSync(from, to, { recursive: true }); };

/** meta/<class>.json of every port in `root`, keyed by sample id. */
function sidecarsBySample(root) {
  const out = new Map();
  for (const f of fs.readdirSync(path.join(root, 'meta'))) {
    if (!/^z2ui5_cl_smpc_app_\d+\.json$/.test(f)) continue;
    const m = readJson(path.join(root, 'meta', f));
    out.set(m.sample, m);
  }
  return out;
}
const archiveOf = (root, sample) => {
  const [lib, name] = sample.split('.sample.');
  return path.join(root, 'ui5', lib, name);
};

/* ------------------------------------------------------------- prepare */
function prepare() {
  const given = opt('--openui5') || process.env.OPENUI5_SRC;
  // absolute: the scaffolder that reads it runs in the worktree, not here
  const openui5 = given && path.resolve(given);
  if (!openui5 || !fs.existsSync(path.join(openui5, 'src'))) die('prepare needs --openui5 <checkout> (an OpenUI5 clone with src/<lib>/test/**/demokit/sample)');
  if (fs.existsSync(DIR)) die(`${DIR} exists - run \`clean\` first, or pass another --dir`);

  const commit = git(['rev-parse', 'HEAD']);
  git(['worktree', 'add', '--detach', DIR, commit]);
  // from here on a failure takes the half-made worktree with it - `clean`
  // only removes what carries a manifest, and a failed prepare has none
  const fail = (m) => { sh('git', ['worktree', 'remove', '--force', DIR], { cwd: ROOT }); die(m); };
  fs.symlinkSync(path.join(ROOT, 'node_modules'), path.join(DIR, 'node_modules'), 'dir');

  const holdout = [...readJson(path.join(DIR, 'ui5', 'holdout.json')).samples].sort();
  // 1. a hold-out sample that was ported is not held any more: take its port
  //    out of the worktree, so nothing the generator or a gate reads is it
  const before = sidecarsBySample(DIR);
  let removed = 0;
  for (const sample of holdout) {
    const m = before.get(sample);
    if (!m) continue;
    for (const f of [m.file, m.file.replace(/\.abap$/, '.xml'), `meta/${m.class}.json`, `meta/interactions/${m.class}.mjs`]) {
      fs.rmSync(path.join(DIR, f), { force: true });
    }
    fs.rmSync(archiveOf(DIR, sample), { recursive: true, force: true });
    removed++;
  }

  // 2. scaffold all of them afresh, in the order of their names - class
  //    numbers follow from that, so two probes of one commit agree
  const samples = [];
  for (const sample of holdout) {
    const r = sh('node', ['scripts/scaffold.mjs', sample, '--new-batch'], { cwd: DIR, env: { ...process.env, OPENUI5_SRC: openui5 } });
    if (r.status !== 0) fail(`scaffold ${sample} failed\n${r.stdout}${r.stderr}`);
    const m = sidecarsBySample(DIR).get(sample);
    if (!m) fail(`scaffold ${sample} wrote no sidecar`);
    samples.push({ sample, class: m.class, file: m.file, sidecar: `meta/${m.class}.json`, original: path.relative(DIR, archiveOf(DIR, sample)) });
  }

  // 3. the generator's inputs - copies, so a generator confined to them
  //    cannot read another port
  const common = path.join(PROBE, 'common');
  for (const f of ['scripts/generation-prompt.txt', 'AGENTS.md', 'CAPABILITIES.md', 'ui5/properties.json', 'ui5/universe.json', 'ui5/mock']) {
    copy(path.join(DIR, f), path.join(common, f));
  }
  const all = sidecarsBySample(DIR);
  for (const cls of REFS) {
    const m = [...all.values()].find((x) => x.class === cls);
    if (!m) fail(`reference port ${cls} does not exist`);
    if (holdout.includes(m.sample)) fail(`reference port ${cls} is a hold-out sample`);
    copy(path.join(DIR, m.file), path.join(common, 'refs', cls, path.basename(m.file)));
    copy(path.join(DIR, 'meta', `${cls}.json`), path.join(common, 'refs', cls, `${cls}.json`));
    copy(archiveOf(DIR, m.sample), path.join(common, 'refs', cls, 'original'));
  }
  for (const s of samples) {
    const own = path.join(PROBE, s.class);
    copy(path.join(DIR, s.original), path.join(own, 'original'));
    for (const f of [s.file, s.file.replace(/\.abap$/, '.xml'), s.sidecar]) copy(path.join(DIR, f), path.join(own, 'skeleton', path.basename(f)));
    fs.mkdirSync(path.join(own, 'out'), { recursive: true });
    fs.writeFileSync(path.join(own, 'TASK.md'), [
      `# Port ${s.sample} as ${s.class}`,
      '',
      'Write the port from scratch, in one go. You may read exactly two folders:',
      '',
      '- `../common/` - the generation prompt (`scripts/generation-prompt.txt`, read it first),',
      '  `AGENTS.md`, `CAPABILITIES.md`, `ui5/properties.json`, `ui5/universe.json`, `ui5/mock/`,',
      `  and three worked reference ports under \`refs/\` (${REFS.join(', ')}), each with its`,
      '  original and its sidecar',
      '- this folder - `original/` holds the sample, `skeleton/` the scaffolded class,',
      '  its `.clas.xml` and its sidecar',
      '',
      'Nothing else: no other port, no script, no linter, no validation run, no second attempt.',
      '',
      'Write three files into `out/`, named as in `skeleton/`:',
      '',
      `- \`${path.basename(s.file)}\` - the class`,
      `- \`${path.basename(s.file).replace(/\.abap$/, '.xml')}\` - unchanged unless the description has to change`,
      `- \`${s.class}.json\` - the sidecar, with every deviation declared; keep \`"evidence": {}\` and \`"holdout": true\``,
      '',
    ].join('\n'));
  }

  const manifest = {
    prepared: new Date().toISOString().slice(0, 10),
    commit,
    prompt_sha256: sha256(path.join(DIR, 'scripts', 'generation-prompt.txt')),
    openui5: sh('git', ['rev-parse', 'HEAD'], { cwd: openui5 }).stdout.trim() || null,
    refs: REFS,
    samples,
  };
  fs.writeFileSync(MANIFEST, `${JSON.stringify(manifest, null, 2)}\n`);
  console.log(`holdout-probe: worktree ${DIR} at ${commit.slice(0, 8)} - ${removed} ported hold-out sample(s) removed, ${samples.length} scaffolded (${samples[0].class}..${samples[samples.length - 1].class})`);
  console.log(`inputs: ${PROBE}/common and ${PROBE}/<class>/ - one fresh generator per sample, output into <class>/out/`);
  console.log('then:   node scripts/holdout-probe.mjs score --model <name>');
}

/* --------------------------------------------------------------- score */
/* Every gate runs once over the whole worktree. Everything but the probe
 * ports is the committed corpus, which is green, so a finding that names a
 * probe class is that port's. `find` picks the finding lines out of a gate's
 * output - each gate prints advisory lines too. Some gates print a block per
 * port (a header naming the class, indented findings under it), so a line
 * belongs to the last class named above it. */
const GATES = [
  { id: 'abaplint', cmd: ['npx', 'abaplint', './abaplint.jsonc'], find: /\.clas\.abap\[\d+, \d+\]/ },
  { id: 'chains', cmd: ['npm', 'run', '--silent', 'check:chains'], find: /\.clas\.abap:\d+/ },
  { id: 'pattern_lint', cmd: ['node', 'scripts/pattern-lint.mjs'], find: /\b(ERROR|WARN(ING)?)\b/ },
  { id: 'validate_meta', cmd: ['node', 'scripts/validate-meta.mjs'], find: /^ERROR / },
  ...FIDELITY_GATES,
];
function score() {
  if (!fs.existsSync(MANIFEST)) die(`${MANIFEST} not found - run \`prepare\` first`);
  const manifest = readJson(MANIFEST);
  const render = argv.includes('--render');

  for (const s of manifest.samples) {
    const out = path.join(PROBE, s.class, 'out');
    const put = (name, to) => { if (fs.existsSync(path.join(out, name))) fs.copyFileSync(path.join(out, name), path.join(DIR, to)); };
    put(path.basename(s.file), s.file);
    put(path.basename(s.file).replace(/\.abap$/, '.xml'), s.file.replace(/\.abap$/, '.xml'));
    const side = path.join(out, `${s.class}.json`);
    const problem = fs.existsSync(side) ? sidecarProblem(fs.readFileSync(side, 'utf8')) : null;
    // one unreadable sidecar would crash three gates and leave every other
    // port unmeasured - the skeleton's stays in, and the port gets a finding
    s.badSidecar = problem !== null;
    if (problem) console.log(`  ${s.class}  unreadable sidecar: ${problem}`);
    else put(`${s.class}.json`, s.sidecar);
    s.generated = !fs.readFileSync(path.join(DIR, s.file), 'utf8').includes(SKELETON_MARK);
    s.gates = {};
  }

  // The folder is bookkeeping, not generation: a port that declares POST_171
  // belongs in src/02, and the generator could only write where the skeleton
  // was. `file` is derived, so derive it - whether the sidecar still names the
  // skeleton's path or already the right one.
  for (const s of manifest.samples) {
    if (!s.generated || s.badSidecar) continue;
    const side = readJson(path.join(DIR, s.sidecar));
    const target = portPath({ ...side, class: s.class, sample: s.sample });
    if (!target) continue;
    if (target !== s.file) {
      fs.mkdirSync(path.dirname(path.join(DIR, target)), { recursive: true });
      for (const ext of ['.abap', '.xml']) {
        const from = path.join(DIR, s.file.replace(/\.abap$/, ext));
        // gone when a second `score` follows one that moved it already
        if (fs.existsSync(from)) fs.renameSync(from, path.join(DIR, target.replace(/\.abap$/, ext)));
      }
      s.file = target;
    }
    if (side.file !== target) fs.writeFileSync(path.join(DIR, s.sidecar), `${JSON.stringify({ ...side, file: target }, null, 2)}\n`);
  }

  const gateRuns = {};
  for (const g of GATES) {
    const c = render && g.render ? g.render : g.cmd;
    // through a file: a gate's output over a pipe arrives cut off (lib/probe-attribute.mjs)
    const r = capture(c[0], c.slice(1), { cwd: DIR });
    if (!GATE_DONE[g.id].test(r.output)) {
      die(`${g.id} did not finish (exit ${r.status}) - no result is written. Its output ends with:\n${r.output.trimEnd().split('\n').slice(-25).join('\n')}`);
    }
    const found = attribute(r.output, g.find);
    gateRuns[g.id] = { exit: r.status, command: c.join(' ') };
    for (const s of manifest.samples) s.gates[g.id] = found.get(s.class) || 0;
    // a gate that fails without naming a probe port has failed on something
    // else - say so rather than let the table read green
    const named = manifest.samples.reduce((n, s) => n + s.gates[g.id], 0);
    if (isUnattributed(g.id, r, named)) gateRuns[g.id].unattributed = true;
    console.log(`  ${g.id.padEnd(16)} exit ${r.status}  ${named} finding line(s) on probe ports${gateRuns[g.id].unattributed ? '  (FAILED without naming one - read its output)' : ''}`);
  }

  for (const s of manifest.samples) if (s.badSidecar) s.gates.validate_meta++;
  for (const s of manifest.samples) s.green = s.generated && Object.values(s.gates).every((n) => n === 0);
  const generated = manifest.samples.filter((s) => s.generated);
  const version = (pkg) => { try { return readJson(path.join(ROOT, 'node_modules', pkg, 'package.json')).version; } catch { return null; } };
  const result = {
    date: opt('--date', new Date().toISOString().slice(0, 10)),
    commit: manifest.commit,
    prompt_sha256: manifest.prompt_sha256,
    openui5: manifest.openui5,
    refs: manifest.refs,
    model: opt('--model'),
    linter: { abaplint: version('@abaplint/cli'), abap2ui5: version('@abap2ui5/linter') },
    render,
    gates: gateRuns,
    totals: {
      samples: manifest.samples.length,
      generated: generated.length,
      first_try_green: generated.filter((s) => s.green).length,
      failing: Object.fromEntries(GATES.map((g) => [g.id, generated.filter((s) => s.gates[g.id] > 0).length])),
    },
    samples: manifest.samples.map(({ sample, class: cls, generated: gen, green, gates }) => ({ sample, class: cls, generated: gen, green, gates })),
  };

  console.log('');
  for (const s of manifest.samples) {
    const bad = Object.entries(s.gates).filter(([, n]) => n > 0).map(([k, n]) => `${k} ${n}`).join(', ');
    console.log(`  ${s.class}  ${s.generated ? (s.green ? 'green   ' : 'FINDINGS') : 'skeleton'}  ${s.sample}${s.generated && bad ? `  - ${bad}` : ''}`);
  }
  console.log(`\nholdout-probe: ${result.totals.first_try_green} of ${generated.length} generated port(s) green on the first try (${manifest.samples.length - generated.length} of ${manifest.samples.length} not generated)`);

  const explicit = opt('--out');
  if (!generated.length && !explicit) {
    console.log('nothing was generated - this is no measurement, and no result file is written.');
    return;
  }
  if (!result.model && !explicit) die('a result needs --model <name>: a number without the generator that produced it cannot be compared');
  const file = explicit ? path.resolve(explicit) : path.join(ROOT, 'docs', 'probes', `${result.date}.json`);
  fs.mkdirSync(path.dirname(file), { recursive: true });
  fs.writeFileSync(file, `${JSON.stringify(result, null, 2)}\n`);
  console.log(`result: ${path.relative(ROOT, file)} - commit it; the probe ports themselves are never merged.`);
}

/* --------------------------------------------------------------- clean */
function clean() {
  if (!fs.existsSync(DIR)) return console.log(`holdout-probe: ${DIR} does not exist`);
  if (!fs.existsSync(MANIFEST)) die(`${DIR} is not a probe worktree (no probe/manifest.json) - not removing it`);
  git(['worktree', 'remove', '--force', DIR]);
  console.log(`holdout-probe: removed ${DIR}`);
}

if (cmd === 'prepare') prepare();
else if (cmd === 'score') score();
else if (cmd === 'clean') clean();
else die('usage: holdout-probe.mjs prepare --openui5 <checkout> | score --model <name> [--render] | clean   [--dir <path>]');
