import { DatabaseSync } from 'node:sqlite';
import * as engine from './game-engine.js';
import { withCharacterTalents } from './character-rules.js';
export { playerPrice } from './game-engine.js';

export class GameStore {
  constructor(path = ':memory:') {
    this.db = new DatabaseSync(path);
    this.db.exec(`
      CREATE TABLE IF NOT EXISTS player (id INTEGER PRIMARY KEY, copper INTEGER NOT NULL);
      CREATE TABLE IF NOT EXISTS goods (id TEXT PRIMARY KEY, name TEXT NOT NULL, price INTEGER NOT NULL, stock INTEGER NOT NULL);
      CREATE TABLE IF NOT EXISTS inventory (item_id TEXT PRIMARY KEY, quantity INTEGER NOT NULL);
      CREATE TABLE IF NOT EXISTS events (id INTEGER PRIMARY KEY AUTOINCREMENT, type TEXT NOT NULL, payload TEXT NOT NULL);
      CREATE TABLE IF NOT EXISTS town_progress (id INTEGER PRIMARY KEY, location TEXT NOT NULL, quest TEXT NOT NULL);
      CREATE TABLE IF NOT EXISTS characters (id INTEGER PRIMARY KEY, data TEXT NOT NULL);
    `);
    const schemaVersion = this.db.prepare('PRAGMA user_version').get().user_version;
    if (schemaVersion < 1) {
      this.db.exec("BEGIN IMMEDIATE; UPDATE town_progress SET quest = 'undiscovered' WHERE quest = 'available'; PRAGMA user_version = 1; COMMIT;");
    }
    const initial = engine.initialState();
    this.db.prepare('INSERT OR IGNORE INTO player VALUES (1, ?)').run(initial.copper);
    this.db.prepare('INSERT OR IGNORE INTO town_progress VALUES (1, ?, ?)').run(initial.town.location, initial.town.questStatus);
    this.db.prepare('INSERT OR IGNORE INTO characters VALUES (1, ?)').run(JSON.stringify(initial.character));
    const insert = this.db.prepare('INSERT OR IGNORE INTO goods VALUES (?, ?, ?, ?)');
    for (const g of initial.goods) insert.run(g.id, g.name, g.price, g.stock);
  }

  state() {
    const state = engine.initialState();
    const progress = this.db.prepare('SELECT location, quest FROM town_progress WHERE id = 1').get();
    state.town.location = progress.location;
    state.town.questStatus = progress.quest;
    state.character = withCharacterTalents(JSON.parse(this.db.prepare('SELECT data FROM characters WHERE id = 1').get().data));
    state.copper = this.db.prepare('SELECT copper FROM player WHERE id = 1').get().copper;
    state.goods = this.db.prepare('SELECT * FROM goods ORDER BY id').all().map(g => ({ ...g, buyPrice: engine.playerPrice(g.price) }));
    state.inventory = this.db.prepare('SELECT i.item_id AS id, g.name, i.quantity FROM inventory i JOIN goods g ON g.id = i.item_id ORDER BY i.item_id').all().map(i => ({ ...i }));
    state.events = this.db.prepare('SELECT id, type, payload FROM events ORDER BY id DESC LIMIT 30').all().map(e => ({ ...e, payload: JSON.parse(e.payload) }));
    return state;
  }

  mutate(action) {
    this.db.exec('BEGIN IMMEDIATE');
    try {
      const state = this.state();
      const result = action(state);
      if (!result.ok) { this.db.exec('ROLLBACK'); return result; }
      this.db.prepare('UPDATE player SET copper = ? WHERE id = 1').run(state.copper);
      this.db.prepare('UPDATE town_progress SET location = ?, quest = ? WHERE id = 1').run(state.town.location, state.town.questStatus);
      this.db.prepare('UPDATE characters SET data = ? WHERE id = 1').run(JSON.stringify(state.character));
      const stock = this.db.prepare('UPDATE goods SET stock = ? WHERE id = ?');
      for (const g of state.goods) stock.run(g.stock, g.id);
      this.db.exec('DELETE FROM inventory');
      const insert = this.db.prepare('INSERT INTO inventory VALUES (?, ?)');
      for (const i of state.inventory) insert.run(i.id, i.quantity);
      const e = this.db.prepare('INSERT INTO events (type, payload) VALUES (?, ?)').run(result.event.type, JSON.stringify(result.event.payload));
      this.db.exec('COMMIT');
      result.event.id = Number(e.lastInsertRowid);
      return result;
    } catch (error) {
      this.db.exec('ROLLBACK');
      throw error;
    }
  }

  purchase(name, quantity) { return this.mutate(s => engine.purchase(s, name, quantity)); }
  townAction(kind, target) { return this.mutate(s => engine.townAction(s, kind, target)); }
  observeCheck(options) { return this.mutate(s => engine.observeCheck(s, options)); }
  close() { this.db.close(); }
}
