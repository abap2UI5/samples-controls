/*
 * The workflows against what they promise: every step of the local gate chain
 * runs on a pull request, a job that needs node_modules installs them, and a
 * run that was replaced or cancelled loses no ABAP.
 *
 * The YAML is read line by line (no parser is installed here): every workflow
 * in this repository is written in one shape, and a step that stops being
 * found fails a test below instead of passing it.
 */
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'fs';
import os from 'os';
import path from 'path';
import { execFileSync, spawnSync } from 'child_process';
import { fileURLToPath } from 'url';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const WF = path.join(ROOT, '.github', 'workflows');
const read = (rel) => fs.readFileSync(path.join(ROOT, rel), 'utf8');
const workflow = (name) => read(`.github/workflows/${name}`);
const pkg = JSON.parse(read('package.json'));

const indentOf = (l) => l.length - l.trimStart().length;

/** The jobs of a workflow, each with its steps as raw text, comments left out. */
function jobsOf(text) {
  const lines = text.slice(text.search(/^jobs:\s*$/m)).split('\n').slice(1)
    .filter((l) => !/^\s*#/.test(l));
  const jobs = [];
  let step = null;
  let stepIndent = -1;
  for (const l of lines) {
    const head = /^ {2}([\w-]+):\s*$/.exec(l);
    if (head) { jobs.push({ name: head[1], steps: [] }); step = null; stepIndent = -1; continue; }
    if (/^ {4}steps:\s*$/.test(l)) { stepIndent = -2; continue; }
    if (stepIndent === -2 && /^\s*- /.test(l)) stepIndent = indentOf(l);
    if (stepIndent < 0) continue;
    if (indentOf(l) === stepIndent && /^\s*- /.test(l)) { step = []; jobs.at(-1).steps.push(step); }
    if (step) step.push(l);
  }
  return jobs.map((j) => ({ name: j.name, steps: j.steps.map((s) => s.join('\n')) }));
}

/** What a step's `run:` executes; '' for none. */
function runOf(step) {
  const lines = step.split('\n');
  const at = lines.findIndex((l) => /^\s*(- )?run:/.test(l));
  if (at < 0) return '';
  const first = lines[at].replace(/^\s*(- )?run:\s*/, '');
  if (!/^[|>]/.test(first)) return first;
  const body = [];
  const indent = indentOf(lines[at + 1]);
  for (const l of lines.slice(at + 1)) {
    if (l.trim() && indentOf(l) < indent) break;
    body.push(l.slice(indent));
  }
  return body.join('\n');
}

/** An npm script down to the commands it ends in, through `npm run x`. */
function expand(command) {
  return command.split(/&&|;|\|(?!\|)|\n/).map((c) => c.trim()).filter(Boolean).flatMap((c) => {
    const m = /^npm (?:run (?:--silent )?([\w:-]+)|(test))\b/.exec(c);
    const script = m && pkg.scripts[m[1] ?? m[2]];
    return script ? expand(script) : [c];
  });
}

/* The two spellings of one command: the linter's binary is called by version
 * through npx in chain-format, by name in package.json. */
const normal = (c) => c
  .replace(/^npx (?:--yes )?"?@abap2ui5\/linter(?:@[^"\s]+)?"?/, 'abap2ui5lint')
  .replace(/\s*\d?>.*$/, '')
  .replace(/\s+/g, ' ')
  .trim();

const onPullRequest = fs.readdirSync(WF).filter((f) => /\.ya?ml$/.test(f))
  .filter((f) => /^ {2}pull_request:/m.test(workflow(f)));

for (const chain of ['gates', 'check']) {
  test(`every step of \`npm run ${chain}\` runs in a pull request workflow`, () => {
    const inCi = new Set(onPullRequest.flatMap((f) => jobsOf(workflow(f)))
      .flatMap((j) => j.steps).flatMap((s) => expand(runOf(s))).map(normal));
    assert.ok(inCi.size > 20, `only ${inCi.size} commands found - is the reader above blind?`);
    const steps = expand(pkg.scripts[chain]).map(normal);
    assert.ok(steps.length > 15, `only ${steps.length} steps found in ${chain}`);
    assert.deepEqual(steps.filter((s) => !inCi.has(s)), [], 'steps that run only locally');
  });
}

test('the jobs whose command reads node_modules install them first', () => {
  for (const [file, command] of [
    ['tooling-tests.yaml', /^npm test$/],
    ['check-pins.yaml', /check-pins\.mjs/],
    ['meta-valid.yaml', /generate-overview\.mjs/],
  ]) {
    const runs = jobsOf(workflow(file)).flatMap((j) => j.steps.map(runOf));
    const at = runs.findIndex((r) => command.test(r));
    const install = runs.findIndex((r) => /^npm ci\b/.test(r));
    assert.ok(at >= 0, `${file} no longer runs ${command}`);
    assert.ok(install >= 0 && install < at, `${file} runs ${command} without an npm ci before it`);
  }
});

test('auto-downport: the ABAP of a push whose run never finished is still in the next range', () => {
  const script = jobsOf(workflow('auto-downport.yaml')).flatMap((j) => j.steps.map(runOf))
    .find((r) => r.includes('abap-scope.mjs'));
  assert.ok(script, 'the scope step is gone');

  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'downport-scope-'));
  try {
    const repo = path.join(dir, 'repo');
    const git = (...args) => execFileSync('git', ['-c', 'user.name=t', '-c', 'user.email=t@t', '-c', 'commit.gpgsign=false', ...args],
      { cwd: repo, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] }).trim();
    const commit = (file, text) => {
      fs.mkdirSync(path.dirname(path.join(repo, file)), { recursive: true });
      fs.writeFileSync(path.join(repo, file), text);
      git('add', '-A');
      git('commit', '-qm', file);
      return git('rev-parse', 'HEAD');
    };
    const verdict = (before) => {
      const out = path.join(dir, 'output');
      fs.writeFileSync(out, '');
      const r = spawnSync('bash', ['-c', script], {
        cwd: repo, encoding: 'utf8', env: { ...process.env, GITHUB_OUTPUT: out, BEFORE_SHA: before },
      });
      assert.equal(r.status, 0, r.stderr);
      return /^run=(.*)$/m.exec(fs.readFileSync(out, 'utf8'))?.[1];
    };

    fs.mkdirSync(repo);
    git('init', '-q');
    commit('scripts/abap-scope.mjs', read('scripts/abap-scope.mjs'));
    const built = commit('src/a.clas.abap', 'a');
    const noBranch = commit('docs/one.md', '1');
    assert.equal(verdict(built), 'true', 'no 702 branch yet: build it');

    // the 702 branch: one commit on top of the main it was built from
    git('checkout', '-q', '--detach', built);
    git('update-ref', 'refs/remotes/origin/702', commit('src/a.clas.abap', 'downported'));
    git('checkout', '-q', '--detach', noBranch);
    assert.equal(verdict(built), 'false', 'only documentation since the last build');

    const abap = commit('src/a.clas.abap', 'b');
    commit('docs/two.md', '2');
    assert.equal(verdict(abap), 'true', 'the run for the ABAP push was replaced - this one has to catch up');
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

test('abap-702: a push to main does not cancel the run of the push before it', () => {
  const group = /^concurrency:\n {2}group: (.*)$/m.exec(workflow('abap-702.yaml'))?.[1] ?? '';
  assert.match(group, /github\.event_name == 'pull_request' && github\.ref \|\| github\.run_id/);
});

test('a linter bump regenerates what is written from the linter, and hands it over', () => {
  // every generator that imports the linter, directly or through scripts/lib
  const readsLinter = (rel, seen = new Set()) => {
    if (seen.has(rel)) return false;
    seen.add(rel);
    const text = read(rel);
    if (/from '@abap2ui5\/linter/.test(text)) return true;
    return [...text.matchAll(/from '(\.[^']+)'/g)]
      .some((m) => readsLinter(path.posix.join(path.posix.dirname(rel), m[1]), seen));
  };
  const generators = fs.readdirSync(path.join(ROOT, 'scripts'))
    .filter((f) => /^generate-.*\.mjs$/.test(f) && readsLinter(`scripts/${f}`));
  assert.ok(generators.includes('generate-derived.mjs'), 'the import scan found nothing');
  for (const g of generators) assert.ok(pkg.scripts['deps:post'].includes(`scripts/${g}`), `deps:post leaves out ${g}`);

  const jobs = jobsOf(workflow('bump-linter.yaml'));
  const runs = jobs[0].steps.map(runOf);
  const upload = jobs[0].steps.findIndex((s) => s.includes('actions/upload-artifact@'));
  const post = runs.indexOf('npm run deps:post');
  assert.ok(post >= 0 && post < upload, 'deps:post has to run before the files are handed over');

  const list = (step, key) => {
    const lines = step.split('\n');
    const at = lines.findIndex((l) => l.trim() === `${key}: |`);
    const out = [];
    for (const l of lines.slice(at + 1)) {
      if (indentOf(l) <= indentOf(lines[at])) break;
      out.push(l.trim());
    }
    return out;
  };
  const uploaded = list(jobs[0].steps[upload], 'path');
  const proposed = list(jobs[1].steps.find((s) => s.includes('create-pull-request@')), 'add-paths');
  assert.deepEqual(proposed, uploaded, 'the pull request carries exactly the files handed over');
  for (const f of ['package-lock.json', 'catalogue-derived.json', 'src/z2ui5_cl_smpc_app_000.clas.abap']) {
    assert.ok(uploaded.includes(f), `${f} is not handed over`);
  }
});

test('generate-result: the install scripts run in a job that cannot write, the writing job runs none', () => {
  const text = workflow('generate-result.yaml');
  const jobs = jobsOf(text);
  assert.deepEqual(jobs.map((j) => j.name), ['generate-result', 'pr']);
  for (const s of jobs.flatMap((j) => j.steps).filter((x) => x.includes('actions/checkout@'))) {
    assert.match(s, /persist-credentials: false/);
  }
  const [head, pr] = text.split(/^ {2}pr:$/m);
  assert.doesNotMatch(head.replace(/^\s*#.*$/gm, ''), /: write\b/, 'a write permission outside `pr`');
  assert.match(pr, /contents: write\n\s+pull-requests: write/);
  assert.match(pr, /^ {4}needs: generate-result$/m);
  assert.ok(jobs[0].steps.some((s) => /npm ci/.test(runOf(s))), 'the install is where the write token is not');
  assert.ok(!jobs[0].steps.some((s) => s.includes('create-pull-request@')));
  for (const s of jobs[1].steps) assert.doesNotMatch(runOf(s), /\b(npm|npx|node)\b/, 'the writing job runs code of the checkout');
});

test('generate-result: what the first job changed is what the second lays over its checkout', () => {
  const [work, pr] = jobsOf(workflow('generate-result.yaml'));
  const temp = fs.mkdtempSync(path.join(os.tmpdir(), 'handover-'));
  try {
    const git = (cwd, ...a) => execFileSync('git', ['-c', 'user.name=t', '-c', 'user.email=t@example.invalid', ...a], { cwd, encoding: 'utf8' });
    const a = path.join(temp, 'a');
    const b = path.join(temp, 'b');
    fs.mkdirSync(a);
    git(a, 'init', '-q');
    fs.writeFileSync(path.join(a, 'README.md'), 'old\n');
    fs.writeFileSync(path.join(a, 'gone.md'), 'x\n');
    git(a, 'add', '-A');
    git(a, 'commit', '-qm', 'base');
    git(temp, 'clone', '-q', a, b);
    fs.writeFileSync(path.join(a, 'README.md'), 'new\n');
    fs.writeFileSync(path.join(a, 'added.bin'), Buffer.from([0, 1, 2, 255]));
    fs.rmSync(path.join(a, 'gone.md'));
    const sh = (cwd, steps, name) => {
      const step = steps.find((s) => s.includes(name));
      assert.ok(step, `no step "${name}"`);
      execFileSync('bash', ['-c', runOf(step)], { cwd, env: { ...process.env, RUNNER_TEMP: temp }, stdio: 'pipe' });
    };
    sh(a, work.steps, 'Hand the changes over');
    sh(b, pr.steps, 'Lay the changes over the checkout');
    assert.equal(fs.readFileSync(path.join(b, 'README.md'), 'utf8'), 'new\n');
    assert.deepEqual([...fs.readFileSync(path.join(b, 'added.bin'))], [0, 1, 2, 255]);
    assert.ok(!fs.existsSync(path.join(b, 'gone.md')));
  } finally {
    fs.rmSync(temp, { recursive: true, force: true });
  }
});
