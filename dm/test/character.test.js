import test from 'node:test';
import assert from 'node:assert/strict';
import { createCharacter, level, resolveCheck, spendResource, applyInjury, recover, incapacitated } from '../src/character-rules.js';
import { GameStore } from '../src/game-store.js';
import { DemoAdapter, DmService } from '../src/dm-service.js';

test('contract demo checks use one inclusive roll and proficiency modifiers', () => {
  const c = createCharacter();
  assert.equal(level(c), 10);
  assert.equal(c.staminaMax, 60);
  let calls = 0;
  const check = resolveCheck(c, 'observe', { weaponProficiency: 100, skillProficiency: 100,
    random: (lo, hi) => { calls++; assert.equal(lo, 10); assert.equal(hi, 16); return lo; } });
  assert.equal(calls, 1);
  assert.equal(check.result, 12);
  assert.equal(check.success, true);
  assert.equal(resolveCheck(c, 'observe', { outcome: 'impossible', random: () => { throw Error(); } }).rolled, false);
  assert.throws(() => resolveCheck(c, 'unknown'), /权重/);
});

test('resources, injuries and recovery follow independent maxima', () => {
  const c = createCharacter();
  assert.deepEqual(spendResource(c, 'spirit', 2, 100), { ok: true, cost: 1.6 });
  applyInjury(c, 1);
  assert.equal(c.staminaMax, 46);
  assert.equal(c.spiritMax, 53);
  assert.equal(incapacitated(c), false);
  recover(c, 10000);
  assert.equal(c.stamina, 46);
  assert.equal(c.spirit, 53);
  for (let i = 0; i < 10; i++) applyInjury(c, 1);
  assert.equal(incapacitated(c), true);
  assert.equal(spendResource(c, 'spirit', 2).ok, false);
});

test('observation check persists cost and event', async () => {
  const store = new GameStore();
  try {
    const result = await new DmService(store, new DemoAdapter()).act('进行观察判定');
    assert.equal(result.event.type, 'action_checked');
    assert.equal(store.state().character.spirit, 58);
    assert.equal(store.state().events[0].type, 'action_checked');
  } finally { store.close(); }
});
