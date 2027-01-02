/*
 * The hand-written documents against the tree they describe: a link that
 * resolves, a command that does what the sentence says, a rule attributed to
 * the tool that carries it. Every case here was wrong once and read as right.
 */
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'fs';
import os from 'os';
import path from 'path';
import { execFileSync } from 'child_process';
import { fileURLToPath } from 'url';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const read = (rel) => fs.readFileSync(path.join(ROOT, rel), 'utf8');
const list = (dir) => fs.readdirSync(path.join(ROOT, dir)).map((f) => path.posix.join(dir, f));
const SKILLS = list('.claude/skills').map((d) => `${d}/SKILL.md`).filter((f) => fs.existsSync(path.join(ROOT, f)));
// the journal is a record of what was true then
const GUIDES = [
  'AGENTS.md', 'README.md', 'TRAINING.md', 'E2E.md', 'CONTRIBUTING.md', 'scripts/generation-prompt.txt', ...SKILLS,
  ...list('docs').filter((f) => f.endsWith('.md') && f !== 'docs/history.md'),
];

test('every relative link in a document resolves from where the document is', () => {
  // SAMPLES.md and api.md are generated: their links are the generators', held by check:clean
  const docs = [...list('.').filter((f) => f.endsWith('.md') && !/^(SAMPLES|api)\.md$/.test(f)), ...list('docs').filter((f) => f.endsWith('.md')), ...SKILLS];
  const dead = [];
  for (const f of docs) {
    for (const [, target] of read(f).matchAll(/\]\(([^)\s]+)\)/g)) {
      if (/^[a-z]+:|^#/i.test(target)) continue;
      const rel = decodeURIComponent(target.split('#')[0]);
      if (!fs.existsSync(path.join(ROOT, path.dirname(f), rel))) dead.push(`${f}: ${target}`);
    }
  }
  assert.deepEqual(dead, []);
});

test('npm run scaffold is never written without the separator its flags need', () => {
  for (const f of GUIDES) {
    for (const [line] of read(f).matchAll(/npm run scaffold [^`\n]*/g)) {
      assert.match(line, /^npm run scaffold -- /, `${f}: "${line}" - npm keeps the flags for itself`);
    }
  }
});

test('the sidecar example in TRAINING.md is one validate-meta accepts', () => {
  const block = /```jsonc\n([\s\S]*?)```/.exec(read('TRAINING.md'))[1];
  const meta = JSON.parse(block.split('\n').map((l) => l.replace(/\s+\/\/ .*$/, '')).join('\n'));
  const real = JSON.parse(read(`meta/${meta.class}.json`));
  for (const key of ['sample', 'entity', 'file', 'batch']) assert.equal(meta[key], real[key], key);
  for (const d of meta.deviations.filter((x) => x.type === 'POST_171')) {
    assert.ok(d.since, 'a POST_171 names its release');
    assert.ok(real.deviations.some((r) => r.target?.join() === d.target?.join()), `target ${d.target}`);
  }
});

test('a rule is attributed to pattern-lint only when pattern-lint has it', () => {
  const ids = new Set([...read('scripts/pattern-lint.mjs').matchAll(/^\s*id: '([\w-]+)'|ERROR [^\n]*\[([\w-]+)\]/gm)].map((m) => m[1] || m[2]));
  assert.ok(ids.size > 10, 'rule ids found');
  for (const f of GUIDES) {
    for (const [, id] of read(f).matchAll(/pattern-lint`?(?:'s|\s+rule)?\s+\(?(?:\*\*)?`([\w-]+)`/g)) {
      assert.ok(ids.has(id), `${f}: pattern-lint has no rule ${id}`);
    }
  }
});

test('docs/ci.md writes the gate chain in the order package.json runs it', () => {
  const steps = JSON.parse(read('package.json')).scripts.gates.split('&&').map((s) => s.trim()
    .replace(/^npm run /, '').replace(/^node scripts\/([\w-]+)\.mjs.*$/, '$1'));
  const chain = /It chains, in this order:([\s\S]*?)\(/.exec(read('docs/ci.md'))[1];
  assert.deepEqual(chain.replace(/`|npm run /g, '').split('→').map((s) => s.trim()), steps);
});

test('the guides that start and finish a port name the three header generators', () => {
  for (const f of ['.claude/skills/port-a-sample/SKILL.md', '.claude/skills/scaffold-a-port/SKILL.md']) {
    assert.match(read(f), /npm run keywords && npm run summary && npm run origin/, f);
  }
  const gates = JSON.parse(read('package.json')).scripts.gates;
  assert.doesNotMatch(gates, /generate-(keywords|summary|origin)/, 'gates writes them now - simplify the guides');
});

test('the check_pins row asks for the branch key check-pins demands', () => {
  const wanted = /const REQUIRED_BRANCH = '([^']+)'/.exec(read('scripts/check-pins.mjs'))[1];
  const row = read('.claude/skills/run-the-gates/SKILL.md').split('\n').find((l) => l.startsWith('| `check_pins`'));
  assert.ok(row.includes(`exactly one \`"branch"\` key`) && row.includes(`\`"${wanted}"\` in \`abaplint.jsonc\``), row);
});

test('the one-value event form the recipe teaches is arg, not a one-row t_arg', () => {
  for (const f of ['.claude/skills/port-a-sample/SKILL.md', 'scripts/generation-prompt.txt']) {
    assert.doesNotMatch(read(f), /_event\([^)\n]*t_arg = VALUE #\( \( [^()]* \) \)/, f);
    assert.match(read(f), /_event\( val = `X` arg = /, f);
  }
  assert.doesNotMatch(read('.claude/skills/port-a-sample/SKILL.md'), /\(`t_arg = VALUE #\( \( [^()]* \) \)`\)/);
});

test('the SHARED note stands directly above the section it is about', () => {
  const text = read('AGENTS.md');
  assert.match(text, /<!-- The section below is SHARED\.[\s\S]*?-->\n\n## Metadata: /);
  assert.ok(!read('docs/gotchas.md').includes('The section below is SHARED'));
});

test('the baked-in boolean audit sees the ports in a shell without globstar', () => {
  const cmd = /grep -rnE [^\n]*\n/.exec(read('docs/gotchas.md'))?.[0].trim();
  assert.ok(cmd, 'the command is in docs/gotchas.md');
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'audit-'));
  try {
    fs.mkdirSync(path.join(dir, 'src/01/01'), { recursive: true });
    fs.writeFileSync(path.join(dir, 'src/01/01/a.clas.abap'),
      '  )->a( n = `visible` b = flag )\n  )->a( n = `editable` b = abap_true )\n  " NOT `b = flag`\n  DATA(tab = 1\n');
    const out = execFileSync('bash', ['-c', cmd], { cwd: dir, encoding: 'utf8' }).trim().split('\n');
    assert.equal(out.length, 1);
    assert.match(out[0], /b = flag/);
  } finally { fs.rmSync(dir, { recursive: true, force: true }); }
});
