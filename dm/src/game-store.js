import { DatabaseSync } from 'node:sqlite';
import { town, findLocation } from './town.js';
import { createCharacter, level, resolveCheck, spendResource } from './character-rules.js';

// Demo content. Prices and quantities are configurable prototype values.
const catalog = [
  { id: 'iron_sword', name: '铁剑', price: 100, stock: 8 },
  { id: 'bandage', name: '绷带', price: 12, stock: 20 },
];
const capacity = 12;
const stackLimit = 10;
export const playerPrice = price => Math.floor((price * 110 + 50) / 100);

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
    this.db.prepare('INSERT OR IGNORE INTO player VALUES (1, 500)').run();
    this.db.prepare("INSERT OR IGNORE INTO town_progress VALUES (1, 'shop', 'available')").run();
    this.db.prepare('INSERT OR IGNORE INTO characters VALUES (1, ?)').run(JSON.stringify(createCharacter()));
    const insert = this.db.prepare('INSERT OR IGNORE INTO goods VALUES (?, ?, ?, ?)');
    for (const item of catalog) insert.run(item.id, item.name, item.price, item.stock);
  }

  state() {
    const progress = this.db.prepare('SELECT location, quest FROM town_progress WHERE id = 1').get();
    const character = JSON.parse(this.db.prepare('SELECT data FROM characters WHERE id = 1').get().data);
    return {
      character: { ...character, level: level(character) },
      town: { ...town, location: progress.location, questStatus: progress.quest },
      copper: this.db.prepare('SELECT copper FROM player WHERE id = 1').get().copper,
      capacity,
      goods: this.db.prepare('SELECT * FROM goods ORDER BY id').all().map(g => ({ ...g, buyPrice: playerPrice(g.price) })),
      inventory: this.db.prepare('SELECT i.item_id AS id, g.name, i.quantity FROM inventory i JOIN goods g ON g.id = i.item_id ORDER BY i.item_id').all(),
      events: this.db.prepare('SELECT id, type, payload FROM events ORDER BY id DESC LIMIT 30').all().map(e => ({ ...e, payload: JSON.parse(e.payload) })),
    };
  }

  observeCheck({ random } = {}) {
    this.db.exec('BEGIN IMMEDIATE');
    try {
      const character = JSON.parse(this.db.prepare('SELECT data FROM characters WHERE id = 1').get().data);
      const spend = spendResource(character, 'spirit', 2);
      if (!spend.ok) {
        this.db.exec('ROLLBACK');
        return { ok: false, reason: '精神力不足，仍可进行普通对话。' };
      }
      const check = resolveCheck(character, 'observe', { ...(random ? { random } : {}) });
      this.db.prepare('UPDATE characters SET data = ? WHERE id = 1').run(JSON.stringify(character));
      const payload = { action: 'observe', ...check, spiritCost: spend.cost };
      const result = this.db.prepare('INSERT INTO events (type, payload) VALUES (?, ?)').run('action_checked', JSON.stringify(payload));
      this.db.exec('COMMIT');
      return { ok: true, event: { id: Number(result.lastInsertRowid), type: 'action_checked', payload } };
    } catch (error) {
      this.db.exec('ROLLBACK');
      throw error;
    }
  }

  purchase(itemName, quantity) {
    if (typeof itemName !== 'string' || !Number.isSafeInteger(quantity) || quantity < 1) {
      return { ok: false, reason: '购买数量或物品无效。' };
    }
    this.db.exec('BEGIN IMMEDIATE');
    try {
      if (this.db.prepare('SELECT location FROM town_progress WHERE id = 1').get().location !== 'shop') {
        this.db.exec('ROLLBACK');
        return { ok: false, reason: '请先前往商店。' };
      }
      const item = this.db.prepare('SELECT * FROM goods WHERE name = ? OR id = ?').get(itemName.trim(), itemName.trim());
      const player = this.db.prepare('SELECT copper FROM player WHERE id = 1').get();
      const inventory = this.db.prepare('SELECT item_id, quantity FROM inventory').all();
      const current = inventory.find(i => i.item_id === item?.id)?.quantity ?? 0;
      const occupied = inventory.reduce((sum, i) => sum + Math.ceil(i.quantity / (i.item_id === 'iron_sword' ? 1 : stackLimit)), 0);
      const limit = item?.id === 'iron_sword' ? 1 : stackLimit;
      const extra = Math.ceil((current + quantity) / limit) - Math.ceil(current / limit);
      const cost = item ? playerPrice(item.price) * quantity : 0;
      let reason;
      if (!item) reason = '商店没有这件物品。';
      else if (quantity > item.stock) reason = '商店库存不足。';
      else if (cost > player.copper) reason = '铜币不足。';
      else if (occupied + extra > capacity) reason = '背包空间不足。';
      if (reason) {
        this.db.exec('ROLLBACK');
        return { ok: false, reason };
      }
      this.db.prepare('UPDATE player SET copper = copper - ? WHERE id = 1').run(cost);
      this.db.prepare('UPDATE goods SET stock = stock - ? WHERE id = ?').run(quantity, item.id);
      this.db.prepare('INSERT INTO inventory VALUES (?, ?) ON CONFLICT(item_id) DO UPDATE SET quantity = quantity + excluded.quantity').run(item.id, quantity);
      const payload = { itemId: item.id, name: item.name, quantity, cost };
      const event = this.db.prepare('INSERT INTO events (type, payload) VALUES (?, ?)').run('item_purchased', JSON.stringify(payload));
      this.db.exec('COMMIT');
      return { ok: true, event: { id: Number(event.lastInsertRowid), type: 'item_purchased', payload } };
    } catch (error) {
      this.db.exec('ROLLBACK');
      throw error;
    }
  }

  townAction(kind, target = '') {
    this.db.exec('BEGIN IMMEDIATE');
    try {
      const progress = this.db.prepare('SELECT location, quest FROM town_progress WHERE id = 1').get();
      let type, payload, reason;
      if (kind === 'travel') {
        const location = findLocation(target);
        if (!location) reason = '没有找到这个地点。';
        else if (location.id === progress.location) reason = '你已经在这里了。';
        else {
          this.db.prepare('UPDATE town_progress SET location = ? WHERE id = 1').run(location.id);
          type = 'traveled'; payload = { location: location.name };
        }
      } else if (kind === 'talk') {
        if (progress.location !== town.npc.location || ![town.npc.name, '联络员'].includes(target)) reason = '这里没有这个人。';
        else { type = 'npc_talked'; payload = { name: town.npc.name, dialogue: town.npc.dialogue }; }
      } else if (kind === 'accept_quest') {
        if (progress.location !== 'guild') reason = '请到冒险者协会接受委托。';
        else if (progress.quest !== 'available') reason = '这项委托已经接受或完成。';
        else {
          this.db.prepare("UPDATE town_progress SET quest = 'active' WHERE id = 1").run();
          type = 'quest_accepted'; payload = { name: town.quest.name };
        }
      } else if (kind === 'investigate') {
        if (progress.location !== 'ruins' || target !== town.target) reason = '这里没有可调查的目标。';
        else if (progress.quest !== 'active') reason = '请先接受委托，或调查已经完成。';
        else {
          this.db.prepare("UPDATE town_progress SET quest = 'investigated' WHERE id = 1").run();
          type = 'clue_found'; payload = { target: town.target, clue: '石碑上刻着一道异常的裂纹。' };
        }
      } else if (kind === 'complete_quest') {
        if (progress.location !== 'guild') reason = '请回冒险者协会交付委托。';
        else if (progress.quest !== 'investigated') reason = '委托条件尚未满足，或奖励已经领取。';
        else {
          this.db.prepare("UPDATE town_progress SET quest = 'completed' WHERE id = 1").run();
          this.db.prepare('UPDATE player SET copper = copper + ? WHERE id = 1').run(town.quest.reward);
          type = 'quest_completed'; payload = { name: town.quest.name, reward: town.quest.reward };
        }
      } else reason = '暂不支持这个行动。';
      if (reason) {
        this.db.exec('ROLLBACK');
        return { ok: false, reason };
      }
      const result = this.db.prepare('INSERT INTO events (type, payload) VALUES (?, ?)').run(type, JSON.stringify(payload));
      this.db.exec('COMMIT');
      return { ok: true, event: { id: Number(result.lastInsertRowid), type, payload } };
    } catch (error) {
      this.db.exec('ROLLBACK');
      throw error;
    }
  }

  close() { this.db.close(); }
}
