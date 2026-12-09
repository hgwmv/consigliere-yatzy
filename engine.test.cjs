const test = require('node:test');
const assert = require('node:assert/strict');
const YZ = require('../engine.js');

function finalBox(variant, category, dice) {
  const V = YZ.use(variant);
  const state = { mask: V.full ^ (1 << category), up: V.upT, upRaw: V.upT, yf: 0 };
  return YZ.catOptions(state, dice).find(option => option.cat === category);
}

test('preserves all five original variants and their scorecard lengths', () => {
  assert.deepEqual(Object.keys(YZ.VARIANTS), ['casa', 'scan', 'yahtzee', 'forced', 'maxi']);
  assert.equal(YZ.VARIANTS.casa.turns, 15);
  assert.equal(YZ.VARIANTS.yahtzee.turns, 13);
  assert.equal(YZ.VARIANTS.maxi.turns, 20);
});

test('house rules keep the original full house score', () => {
  assert.equal(finalBox('casa', 12, [6, 6, 6, 5, 5]).pts, 25);
});

test('Scandinavian small straight keeps the original fixed score', () => {
  assert.equal(finalBox('scan', 10, [1, 2, 3, 4, 5]).pts, 15);
});

test('Yahtzee keeps the original five-of-a-kind score', () => {
  assert.equal(finalBox('yahtzee', 14, [6, 6, 6, 6, 6]).pts, 50);
});

test('forced Yatzy only allows the first available box', () => {
  const V = YZ.use('forced');
  const options = YZ.catOptions({ mask: V.full ^ 1, up: 0, upRaw: 0, yf: 0 }, [2, 2, 2, 2, 2]);
  assert.equal(options.length, 1);
  assert.equal(options[0].cat, 0);
});

test('Maxi Yatzy keeps the original six-of-a-kind score', () => {
  assert.equal(finalBox('maxi', 19, [6, 6, 6, 6, 6, 6]).pts, 100);
});
