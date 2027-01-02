import test from 'node:test';
import assert from 'node:assert/strict';
import { mkdtempSync, rmSync, writeFileSync, readFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { pathToFileURL, fileURLToPath } from 'node:url';
import { execFileSync } from 'node:child_process';
import { BrowserStore } from '../src/browser-store.js';
import { GameStore } from '../src/game-store.js';

function memoryStorage() {
  const data = new Map();
  return { getItem: k => data.get(k) ?? null, setItem: (k, v) => data.set(k, v), removeItem: k => data.delete(k) };
}

test('old browser saves migrate undiscovered quests without resetting discovered progress', () => {
  const storage = memoryStorage();
  const old = new BrowserStore(storage).state();
  delete old.questDiscoveryVersion;
  old.town.questStatus = 'available';
  storage.setItem('manalab-dm-play-v1', JSON.stringify(old));
  const migrated = new BrowserStore(storage);
  assert.equal(migrated.state().town.questStatus, 'undiscovered');
  migrated.townAction('travel', '冒险者协会');
  migrated.townAction('discover_quests');
  assert.equal(new BrowserStore(storage).state().town.questStatus, 'available');
});

test('legacy character saves expose unallocated talent points', () => {
  const storage = memoryStorage();
  const old = new BrowserStore(storage).state();
  delete old.character.talents;
  old.character.talents = { 力量: 2 };
  storage.setItem('manalab-dm-play-v1', JSON.stringify(old));
  const character = new BrowserStore(storage).state().character;
  assert.equal(character.talents.力量, 2);
  assert.equal(character.talents.感知, 0);
  assert.equal(Object.keys(character.talents).length, 8);
});

test('browser and SQLite stores share rules and browser saves reload', () => {
  const storage = memoryStorage();
  const browser = new BrowserStore(storage);
  const sqlite = new GameStore();
  try {
    for (const store of [browser, sqlite]) {
      assert.equal(store.purchase('铁剑', 2).ok, true);
      store.townAction('travel', '冒险者协会');
      store.townAction('discover_quests');
      store.townAction('accept_quest');
      store.townAction('travel', '遗迹入口');
      store.townAction('investigate', '石碑');
      store.townAction('travel', '冒险者协会');
      store.townAction('complete_quest');
    }
    assert.deepEqual(browser.state().town, sqlite.state().town);
    assert.equal(browser.state().copper, sqlite.state().copper);
    assert.equal(new BrowserStore(storage).state().town.questStatus, 'completed');
    browser.reset();
    assert.equal(new BrowserStore(storage).state().copper, 500);
  } finally { sqlite.close(); }
});

test('built Pages client plays without a backend', async () => {
  const dir = mkdtempSync(join(tmpdir(), 'manalab-pages-'));
  try {
    execFileSync(process.execPath, [fileURLToPath(new URL('../scripts/build-pages.js', import.meta.url)), dir]);
    assert.match(readFileSync(join(dir, 'scene.svg'), 'utf8'), /<svg/);
    assert.match(readFileSync(join(dir, 'index.html'), 'utf8'), /scene-card/);
    writeFileSync(join(dir, 'package.json'), '{"type":"module"}');
    globalThis.localStorage = memoryStorage();
    const { api } = await import(pathToFileURL(join(dir, 'client.js')).href);
    assert.equal((await api.act('我想买两把铁剑')).state.copper, 280);
    await api.act('前往冒险者协会');
    await api.act('了解委托');
    assert.equal((await api.act('接受委托')).state.town.questStatus, 'active');
    assert.equal((await api.reset()).copper, 500);
  } finally {
    delete globalThis.localStorage;
    rmSync(dir, { recursive: true, force: true });
  }
});
