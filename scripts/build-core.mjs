#!/usr/bin/env node
/*
 * build-core - the small way in: the tree of the `core` branch.
 *
 *   node scripts/build-core.mjs --out <dir>
 *
 * Pulling main with abapGit activates every class of the repository - the
 * ports for OpenUI5 <= 1.71, the ones that need a newer runtime, the SAPUI5
 * collection and the demo apps - and takes minutes. Most people who want to
 * see how a control is written in ABAP need the first group. `core` is that
 * group and nothing else:
 *
 *   src/01/**                       the ports every system renders
 *   src/z2ui5_cl_smpc_app_000       the overview app, listing exactly those
 *   src/package.devc.xml, .abapgit.xml, LICENSE, README.md
 *
 * Every class stands alone (AGENTS, "Every class stands alone"), so a folder
 * can be left out without breaking another - which is what makes this a copy
 * and not a build. The one generated file is the overview: main's lists
 * every port, and a row whose class is not installed would start nothing.
 *
 * The branch is written by .github/workflows/build-core.yaml on every push
 * to main; nothing on it is edited by hand.
 */
import './lib/blocking-stdio.mjs';
import fs from 'fs';
import path from 'path';
import { spawnSync } from 'child_process';
import { fileURLToPath } from 'url';

const ROOT = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const CATEGORY = 'src/01';
const i = process.argv.indexOf('--out');
const OUT = i > -1 && process.argv[i + 1] ? path.resolve(process.argv[i + 1]) : null;
if (!OUT) { console.error('usage: node scripts/build-core.mjs --out <dir>'); process.exit(2); }
if (fs.existsSync(OUT) && fs.readdirSync(OUT).length) { console.error(`build-core: ${OUT} is not empty - it is written from scratch`); process.exit(2); }

fs.mkdirSync(path.join(OUT, 'src'), { recursive: true });
for (const f of ['.abapgit.xml', 'LICENSE', 'src/package.devc.xml']) fs.copyFileSync(path.join(ROOT, f), path.join(OUT, f));
fs.cpSync(path.join(ROOT, CATEGORY), path.join(OUT, CATEGORY), { recursive: true });

const r = spawnSync('node', [path.join(ROOT, 'scripts', 'generate-overview.mjs'), '--only', CATEGORY, '--out', path.join(OUT, 'src')], { encoding: 'utf8' });
process.stdout.write(r.stdout);
if (r.status !== 0) { process.stderr.write(r.stderr); process.exit(1); }

const classes = fs.readdirSync(path.join(OUT, CATEGORY), { recursive: true }).filter((f) => String(f).endsWith('.clas.abap')).length;
fs.writeFileSync(path.join(OUT, 'README.md'), `# abap2UI5 samples-controls - core

Generated from [main](https://github.com/abap2UI5/samples-controls) - do not edit, do not open pull requests against this branch.

**${classes} ports for OpenUI5 <= 1.71**, the ones every system renders, plus the overview app
\`z2ui5_cl_smpc_app_000\` that lists them. Pull this branch with abapGit for a quick start; pull
\`main\` for everything - the ports that need a newer UI5 runtime, the SAPUI5 collection and the
demo apps. Both install the same class names, so switch the branch in abapGit rather than
installing both.
`);
console.log(`build-core: ${classes} classes of ${CATEGORY} + the overview app -> ${OUT}`);
