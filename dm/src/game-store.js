import { DatabaseSync } from 'node:sqlite';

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
    `);
    this.db.prepare('INSERT OR IGNORE INTO player VALUES (1, 500)').run();
    const insert = this.db.prepare('INSERT OR IGNORE INTO goods VALUES (?, ?, ?, ?)');
    for (const item of catalog) insert.run(item.id, item.name, item.price, item.stock);
  }

  state() {
    return {
      copper: this.db.prepare('SELECT copper FROM player WHERE id = 1').get().copper,
      capacity,
      goods: this.db.prepare('SELECT * FROM goods ORDER BY id').all().map(g => ({ ...g, buyPrice: playerPrice(g.price) })),
      inventory: this.db.prepare('SELECT i.item_id AS id, g.name, i.quantity FROM inventory i JOIN goods g ON g.id = i.item_id ORDER BY i.item_id').all(),
      events: this.db.prepare('SELECT id, type, payload FROM events ORDER BY id DESC LIMIT 30').all().map(e => ({ ...e, payload: JSON.parse(e.payload) })),
    };
  }

  purchase(itemName, quantity) {
    if (typeof itemName !== 'string' || !Number.isSafeInteger(quantity) || quantity < 1) {
      return { ok: false, reason: '购买数量或物品无效。' };
    }
    this.db.exec('BEGIN IMMEDIATE');
    try {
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

  close() { this.db.close(); }
}
