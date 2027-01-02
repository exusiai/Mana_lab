import test from 'node:test';
import assert from 'node:assert/strict';
import { GameStore } from '../src/game-store.js';
import { DemoAdapter, DmService } from '../src/dm-service.js';

test('town quest requires travel and investigation and pays only once', async () => {
  const store = new GameStore();
  const dm = new DmService(store, new DemoAdapter());
  try {
    await dm.act('接受委托');
    assert.equal(store.state().town.questStatus, 'undiscovered');
    assert.match((await dm.act('了解委托')).narration, /先前往/);
    await dm.act('前往冒险者协会');
    assert.equal(store.state().town.location, 'guild');
    assert.match((await dm.act('与维斯佩尔交谈')).narration, /公告/);
    await dm.act('接受委托');
    assert.equal(store.state().town.questStatus, 'undiscovered');
    assert.match((await dm.act('了解委托')).narration, /调查石碑/);
    await dm.act('接受委托');
    assert.equal(store.state().town.questStatus, 'active');
    assert.match((await dm.act('我想买铁剑')).narration, /先前往商店/);
    await dm.act('前往遗迹入口');
    await dm.act('调查石碑');
    assert.equal(store.state().town.questStatus, 'investigated');
    await dm.act('返回冒险者协会');
    await dm.act('交付委托');
    assert.equal(store.state().town.questStatus, 'completed');
    assert.equal(store.state().copper, 550);
    await dm.act('交付委托');
    assert.equal(store.state().copper, 550);
    assert.equal(store.state().events.filter(e => e.type === 'quest_completed').length, 1);
  } finally { store.close(); }
});
