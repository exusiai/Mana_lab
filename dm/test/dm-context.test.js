import test from 'node:test';
import assert from 'node:assert/strict';
import { GameStore } from '../src/game-store.js';
import { buildDmContext } from '../src/dm-context.js';

test('context selects local information from game state', () => {
  const store = new GameStore();
  try {
    assert.equal(buildDmContext(store.state()).goods.length, 2);
    store.townAction('travel', '冒险者协会');
    const guild = buildDmContext(store.state());
    assert.equal(guild.npc, '维斯佩尔');
    assert.equal(guild.goods, undefined);
    assert.equal(guild.quest.name, undefined);
    store.townAction('discover_quests');
    store.townAction('accept_quest');
    store.townAction('travel', '遗迹入口');
    assert.equal(buildDmContext(store.state()).investigationTarget, '石碑');
  } finally { store.close(); }
});
