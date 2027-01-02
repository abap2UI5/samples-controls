// The matching the three gates share: a deviation excuses a finding only by
// listing it in `target`, exactly, and a target nothing asks for is stale.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { cover, apiKeys, apiKeyLists, viewKeys, TARGET_RE } from '../lib/deviation-targets.mjs';

const meta = (...deviations) => ({ deviations });

test('cover: exact match only - prose, substrings and case do not declare', () => {
  const c = cover(meta(
    { type: 'NOTE', what: 'the Button and the liveChange round-trip' },
    { type: 'NOTE', target: ['view:ToggleButton'], what: 'x' },
  ), 'view');
  assert.equal(c.covers(['Button']), false, 'a name in prose is not a target, nor is ToggleButton');
  assert.equal(c.covers(['togglebutton']), false, 'case is part of the name');
  assert.equal(c.covers(['ToggleButton']), true);
});

test('cover: each gate sees its own prefix, and reports what it never used', () => {
  const m = meta({ type: 'POST_171', since: '1.94', target: ['api:sap.m.Input.showClearIcon', 'view:Input.showClearIcon', 'view:Dialog'], what: 'x' });
  const api = cover(m, 'api');
  const view = cover(m, 'view');
  assert.equal(api.size, 1);
  assert.equal(view.size, 2);
  assert.equal(view.covers(['Input.showClearIcon', 'Input']), true);
  assert.deepEqual(view.stale(), ['view:Dialog'], 'nothing asked for the Dialog');
  assert.deepEqual(api.stale(), ['api:sap.m.Input.showClearIcon']);
  api.covers(apiKeys({ type: 'member-too-new', control: 'sap.m.Input', member: 'showClearIcon' }));
  assert.deepEqual(api.stale(), []);
});

test('cover: a control-level target covers its members and is used by any of them', () => {
  const c = cover(meta({ type: 'POST_171', since: '1.90', target: ['api:sap.m.NotificationList'], what: 'x' }), 'api');
  assert.equal(c.covers(apiKeys({ type: 'aggregation-too-new', control: 'sap.m.NotificationList', member: 'items' })), true);
  assert.deepEqual(c.stale(), []);
  assert.equal(c.covers(apiKeys({ type: 'member-too-new', control: 'sap.m.NotificationListItem', member: 'title' })), false, 'another control is another name');
});

test('apiKeys: the finding types that carry their name elsewhere', () => {
  assert.deepEqual(apiKeys({ type: 'icon-too-new', value: 'da' }), ['sap-icon://da'], 'an icon is its URI - `da` alone would sit inside "data"');
  assert.deepEqual(apiKeys({ type: 'binding-type-too-new', control: 'sap.m.Text', member: 'text', value: 'sap.ui.model.odata.type.DateTimeWithTimezone' }),
    ['sap.ui.model.odata.type.DateTimeWithTimezone'], 'a model type is not excused by the property it is bound on');
  assert.deepEqual(apiKeys({ type: 'enum-value-too-new', control: 'sap.m.GenericTile', member: 'frameType', value: 'OneByHalf' }),
    ['sap.m.GenericTile.frameType=OneByHalf', 'sap.m.GenericTile.frameType', 'sap.m.GenericTile']);
  assert.deepEqual(apiKeys({ type: 'control-too-new', control: 'sap.m.Avatar' }), ['sap.m.Avatar']);
});

test('apiKeyLists: a finding that names several event parameters asks for each of them', () => {
  const one = { type: 'event-parameter-too-new', control: 'sap.tnt.NavigationListItem', member: 'ctrlKey' };
  assert.deepEqual(apiKeyLists(one), [apiKeys(one)]);
  assert.deepEqual(apiKeyLists({ ...one, params: [{ name: 'ctrlKey' }, { name: 'altKey' }] }).map((k) => k[0]),
    ['sap.tnt.NavigationListItem.ctrlKey', 'sap.tnt.NavigationListItem.altKey']);
});

test('viewKeys: an attribute difference is covered by its control, a control by itself only', () => {
  assert.deepEqual(viewKeys('Select.change'), ['Select.change', 'Select']);
  assert.deepEqual(viewKeys('Button'), ['Button']);
  assert.deepEqual(viewKeys('#idProductsTable'), ['#idProductsTable']);
});

test('TARGET_RE: a gate prefix and a name without blanks', () => {
  for (const t of ['api:sap.m.Input.showClearIcon', 'api:sap-icon://information', 'view:#id', 'asset:person.png', 'data:url']) assert.ok(TARGET_RE.test(t), t);
  for (const t of ['Button', 'gate:Button', 'view:', 'view:two words']) assert.equal(TARGET_RE.test(t), false, t);
});
