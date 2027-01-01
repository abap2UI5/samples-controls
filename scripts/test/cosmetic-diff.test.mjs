// cosmetic-diff: "the same program" for the two kinds of file a port reads.
// The tokenizers fail closed - every case here that is unsure must be a
// difference, never a match.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { xmlTokens, jsTokens, cosmeticOnly } from '../lib/cosmetic-diff.mjs';

test('xml: comments and the whitespace between tags and attributes are not a difference', () => {
  const a = '<mvc:View xmlns="sap.m"\n\txmlns:mvc="sap.ui.core.mvc">\n\t<Button text="{i18n>go}"   press = ".onGo" />\n</mvc:View>\n';
  const b = '\uFEFF<!-- licence -->\n<mvc:View xmlns="sap.m" xmlns:mvc="sap.ui.core.mvc">\n  <!--\n   a block that explains\n   the <Button> below\n  -->\n  <Button text="{i18n>go}" press=".onGo"/>\n</mvc:View>';
  assert.ok(cosmeticOnly('view', a, b));
  assert.deepEqual(xmlTokens(b), ['<mvc:View xmlns="sap.m" xmlns:mvc="sap.ui.core.mvc">', '<Button text="{i18n>go}" press=".onGo"/>', '</mvc:View>']);
});

test('xml: an attribute value, an attribute, a control and a text are differences', () => {
  const base = '<View><Button text="Go" press=".onGo"/></View>';
  for (const other of [
    '<View><Button text="Go " press=".onGo"/></View>',          // whitespace INSIDE a value
    '<View><Button text="Go" press=".onGo" enabled="false"/></View>',
    '<View><Button press=".onGo" text="Go"/></View>',             // order is kept: not judged here
    '<View><Button text="Go" press=".onGo"/><Text/></View>',
    '<View>x<Button text="Go" press=".onGo"/></View>',
    '<View><Button text="Go" press=".onGo"/><!-- open</View>',    // unterminated: unsure
  ]) assert.equal(cosmeticOnly('fragment', base, other), false, other);
});

test('xml: a `>` inside a quoted value does not end the tag, and CDATA is kept exactly', () => {
  assert.deepEqual(xmlTokens('<Text text="{= ${a} > 1 ? \'x\' : \'y\'}" />'), ['<Text text="{= ${a} > 1 ? \'x\' : \'y\'}"/>']);
  assert.equal(cosmeticOnly('view', '<a><![CDATA[ x  <!-- y --> ]]></a>', '<a><![CDATA[ x ]]></a>'), false);
});

test('js: comments, JSDoc and layout are not a difference', () => {
  const a = 'sap.ui.define(["sap/ui/core/mvc/Controller"], function (Controller) {\n\t"use strict";\n\treturn Controller.extend("x.C", {\n\t\tonGo: function () { return 1 / 2; }\n\t});\n});\n';
  const b = '/*!\n * ${copyright}\n */\nsap.ui.define([\n\t"sap/ui/core/mvc/Controller"\n], function (Controller) {\n\t"use strict";\n\n\t/**\n\t * @param {x} y\n\t */\n\treturn Controller.extend("x.C", {\n\t\t// the handler\n\t\tonGo: function () {\n\t\t\treturn 1 / 2; // half\n\t\t}\n\t});\n});\n';
  assert.ok(cosmeticOnly('controller', a, b));
});

test('js: a changed literal, a changed call and a comment marker inside a string are differences', () => {
  const base = 'var u = "http://a//b"; f(u, 1);';
  assert.ok(cosmeticOnly('js', base, 'var u = "http://a//b";\nf( u, 1 ); // call'));
  for (const other of [
    'var u = "http://a//c"; f(u, 1);',        // inside the string, after `//`
    'var u = "http://a//b"; f(u, 2);',
    'var u = "http://a//b"; g(u, 1);',
    'var u = "http://a//b" ; f(u, 1); h();',
  ]) assert.equal(cosmeticOnly('js', base, other), false, other);
});

test('js: regular expressions and templates are literals; what is unsure is a difference', () => {
  // `//` and `/*` inside a regex and a template are text, not comments
  assert.deepEqual(jsTokens('s.replace(/a\\/\\/b[/*]/g, `x // ${ y /* c */ } z`)'),
    ['s', '.', 'replace', '(', '/a\\/\\/b[/*]/g', ',', '`x // ${', 'y', '}', '` z`', ')']);
  assert.equal(cosmeticOnly('js', 'x = `a ${b} c`;', 'x = `a ${b}  c`;'), false);
  assert.equal(cosmeticOnly('js', 'return /a/.test(s);', 'return /b/.test(s);'), false);
  // a `/` after `}` may be either: not read at all
  assert.equal(jsTokens('if (a) {} /x/.test(s)'), null);
  assert.equal(jsTokens('var s = "open'), null);
  assert.equal(jsTokens('a /* open'), null);
  assert.equal(cosmeticOnly('js', 'if (a) {} /x/.test(s)', 'if (a) {} /x/.test(s)'), false);
});

test('js: whitespace the language reads is kept', () => {
  assert.equal(cosmeticOnly('js', 'return\nx;', 'return x;'), false);
  assert.equal(cosmeticOnly('js', 'a + +b', 'a ++ b'), false);
  assert.ok(cosmeticOnly('js', 'a+b', 'a + b'));
});

test('cosmeticOnly: a kind it cannot tokenize is never cosmetic', () => {
  assert.equal(cosmeticOnly('data', '{"a":1}', '{"a":1}'), false);
  assert.equal(cosmeticOnly('css', 'a{}', 'a{}'), false);
});
