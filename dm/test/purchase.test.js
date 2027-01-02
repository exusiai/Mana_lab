import test from 'node:test';
import assert from 'node:assert/strict';
import { mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { GameStore, playerPrice } from '../src/game-store.js';
import { DemoAdapter, DmService } from '../src/dm-service.js';
import { createDmServer } from '../server.js';

test('purchase commits wallet, stock, inventory and event together and persists', () => {
  const dir = mkdtempSync(join(tmpdir(), 'manalab-dm-'));
  const path = join(dir, 'game.sqlite');
  let store = new GameStore(path);
  try {
    assert.equal(playerPrice(12), 13);
    const result = store.purchase('铁剑', 2);
    assert.equal(result.ok, true);
    assert.equal(result.event.payload.cost, 220);
    store.close();
    store = new GameStore(path);
    const state = store.state();
    assert.equal(state.copper, 280);
    assert.equal(state.inventory[0].quantity, 2);
    assert.equal(state.goods.find(g => g.name === '铁剑').stock, 6);
    assert.equal(state.events.length, 1);
    assert.equal(store.purchase('铁剑', 3).ok, false);
    assert.equal(store.purchase('不存在', 1).ok, false);
    assert.equal(store.purchase('绷带', -1).ok, false);
    assert.deepEqual(store.state(), state);
  } finally {
    store.close();
    rmSync(dir, { recursive: true, force: true });
  }
});

test('narration failure does not repeat or undo a completed purchase', async () => {
  const store = new GameStore();
  const demo = new DemoAdapter();
  const adapter = { chat: args => args.schema ? demo.chat(args) : Promise.reject(new Error('offline')) };
  try {
    const result = await new DmService(store, adapter, { narrateWithModel: true }).act('我想买两把铁剑');
    assert.ok(result.narrationWarning);
    assert.equal(store.state().copper, 280);
    assert.equal(store.state().events.length, 1);
  } finally { store.close(); }
});

test('HTTP purchase loop, observation and clarification', async () => {
  const store = new GameStore();
  const server = createDmServer(store, new DmService(store, new DemoAdapter()));
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  const base = `http://127.0.0.1:${server.address().port}`;
  const act = async text => {
    const response = await fetch(base + '/api/act', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ text }) });
    assert.equal(response.status, 200);
    return response.json();
  };
  try {
    assert.equal((await fetch(base)).status, 200);
    const bought = await act('我想买两把铁剑。');
    assert.equal(bought.state.copper, 280);
    assert.equal(bought.event.type, 'item_purchased');
    assert.match((await act('我观察大厅。')).narration, /铁剑/);
    assert.match((await act('帮我买那个。')).narration, /什么操作/);
    assert.equal(store.state().events.length, 1);
  } finally {
    await new Promise(resolve => server.close(resolve));
    store.close();
  }
});
