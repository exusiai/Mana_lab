// Run with Node 24 and a Tableloom checkout with its dependencies installed.
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { resolve } from 'node:path';
import { pathToFileURL } from 'node:url';
import { createRequire } from 'node:module';
import { GameStore } from '../src/game-store.js';
import { purchase as applyPurchase } from '../src/game-engine.js';

if (!process.argv[2]) throw new Error('Usage: node experiments/tableloom-probe.js <Tableloom checkout>');
const root = resolve(process.argv[2]);
const load = path => import(pathToFileURL(resolve(root, path)).href);
const { chatMessageSchema, chatPageSchema } = await load('packages/core/src/chat.ts');
const { documentData } = await load('packages/module-sdk/src/document-data.ts');
const { defineSystem } = await load('packages/module-sdk/src/index.ts');
const { defineDocumentAction } = await load('packages/module-sdk/src/server.ts');
const { z } = createRequire(resolve(root, 'package.json'))('zod');

const store = new GameStore();
try {
  const system = defineSystem({
    manifest: { id: 'manalab-dm', name: 'Manalab DM', version: '0.1.0', sdkVersion: 1,
      status: 'scaffold', description: 'Local integration probe', accent: '#315947' },
    documentVersion: 1,
    documentSchema: z.record(z.string(), z.unknown()),
    createDocument: () => store.state(),
  });
  const buy = defineDocumentAction(system, {
    id: 'shop.buy', inputSchema: z.object({ name: z.string(), quantity: z.number().int().positive() }),
    run: ({ data, input }) => {
      const draft = structuredClone(data);
      const result = applyPurchase(draft, input.name, input.quantity);
      if (!result.ok) throw new Error(result.reason);
      return draft;
    },
  });
  const adapted = buy.execute(system.createDocument(), { name: '铁剑', quantity: 2 }, { id: randomUUID(), role: 'player' });
  assert.equal(adapted.copper, 280);
  assert.equal(adapted.inventory[0].quantity, 2);
  const purchase = store.purchase('铁剑', 2);
  assert.equal(purchase.ok, true);
  const p = purchase.event.payload;
  const authorId = randomUUID();
  const message = chatMessageSchema.parse({
    id: randomUUID(), audience: 'public', body: `购入 ${p.name} × ${p.quantity}，花费 ${p.cost} 铜币。`,
    authorId, authorName: 'Manalab DM', createdAt: Date.now(),
  });
  chatPageSchema.parse({ campaignId: randomUUID(), viewerId: authorId, messages: [message] });
  const character = documentData({ character: store.state().character, copper: store.state().copper });
  assert.equal(character.copper, 280);
  assert.throws(() => documentData({ invalid: Infinity }));
  assert.equal(chatMessageSchema.safeParse({ ...message, audience: 'party' }).success, false);
  console.log('PASS: Tableloom SDK system/action executes the Manalab purchase; chat and document schemas accept the result.');
  console.log('NOTE: live campaign persistence, UI integration and private channels are not tested by this probe.');
} finally { store.close(); }
