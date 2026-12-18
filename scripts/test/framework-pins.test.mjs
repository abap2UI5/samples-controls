// e2e-build transpiles against the library commits abap2UI5 pins in
// node/setup/fetch-deps.mjs. The parser reads that file as text, so its shape
// is what this pins down: the three fields of an entry, any order of other
// fields, and nothing taken from an entry that lacks a full SHA.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { parseFrameworkPins } from '../lib/framework-pins.mjs';

const FETCH_DEPS = `
const PINS = [
  {
    name: "steampunk-2305-api-intersect-702",
    url: "https://github.com/abapedia/steampunk-2305-api-intersect-702",
    sha: "cf8ca6123601e503d6aa040e6f4dfe2d374904d6",
  },
  {
    name: "open-abap-core",
    url: "https://github.com/open-abap/open-abap-core",
    sha: "73e0289030c33db171ef4f5b038d8251eb26d5ed",
  },
  {
    name: "express-icf-shim",
    url: "https://github.com/open-abap/express-icf-shim",
    sha: "c1fc36026f69eb0ae7d1830d304e1e1923e9a9a3",
  },
  // a comment between entries
  {
    name: "embed-control",
    url: "https://github.com/abap2UI5-addons/embed-ui5-control",
    sha: "2d8dd2bf9ff75fdf7a7881ec03e75ef703fe6531",
    dir: "tools/deps",
  },
];`;

test('parseFrameworkPins: every entry of the PINS array, by name', () => {
  const pins = parseFrameworkPins(FETCH_DEPS);
  assert.equal(pins.size, 4);
  assert.deepEqual(pins.get('open-abap-core'), {
    url: 'https://github.com/open-abap/open-abap-core',
    sha: '73e0289030c33db171ef4f5b038d8251eb26d5ed',
  });
  assert.equal(pins.get('express-icf-shim').sha, 'c1fc36026f69eb0ae7d1830d304e1e1923e9a9a3');
  assert.equal(pins.get('embed-control').url, 'https://github.com/abap2UI5-addons/embed-ui5-control');
});

test('parseFrameworkPins: an entry without a full SHA is no pin', () => {
  const pins = parseFrameworkPins(`[{ name: "open-abap-core", url: "https://x", sha: "73e0289" }, { name: "b", url: "https://y" }]`);
  assert.equal(pins.size, 0);
});

test('parseFrameworkPins: a source without PINS yields an empty map', () => {
  assert.equal(parseFrameworkPins('console.log(1);').size, 0);
});
