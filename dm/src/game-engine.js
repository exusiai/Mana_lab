import { createCharacter, level, resolveCheck, spendResource } from './character-rules.js';
import { town, findLocation } from './town.js';

const catalog = [
  { id: 'iron_sword', name: '铁剑', price: 100, stock: 8 },
  { id: 'bandage', name: '绷带', price: 12, stock: 20 },
];
export const playerPrice = price => Math.floor((price * 110 + 50) / 100);

export function initialState() {
  const character = createCharacter();
  return { questDiscoveryVersion: 1, character: { ...character, level: level(character) }, copper: 500, capacity: 12,
    goods: catalog.map(g => ({ ...g, buyPrice: playerPrice(g.price) })), inventory: [], events: [],
    town: { ...structuredClone(town), location: 'shop', questStatus: 'undiscovered' } };
}

const fail = reason => ({ ok: false, reason });
const event = (type, payload) => ({ ok: true, event: { type, payload } });

// Mutates the supplied draft only after all checks pass. Persistence assigns event IDs.
export function purchase(state, itemName, quantity) {
  if (typeof itemName !== 'string' || !Number.isSafeInteger(quantity) || quantity < 1) return fail('购买数量或物品无效。');
  if (state.town.location !== 'shop') return fail('请先前往商店。');
  const item = state.goods.find(g => g.name === itemName.trim() || g.id === itemName.trim());
  if (!item) return fail('商店没有这件物品。');
  if (quantity > item.stock) return fail('商店库存不足。');
  const cost = item.buyPrice * quantity;
  if (cost > state.copper) return fail('铜币不足。');
  const existing = state.inventory.find(i => i.id === item.id);
  const occupied = occupiedSlots(state.inventory);
  const current = existing?.quantity ?? 0;
  const extra = Math.ceil((current + quantity) / slotLimit(item.id)) - Math.ceil(current / slotLimit(item.id));
  if (occupied + extra > state.capacity) return fail('背包空间不足。');
  state.copper -= cost;
  item.stock -= quantity;
  if (existing) existing.quantity += quantity;
  else state.inventory.push({ id: item.id, name: item.name, quantity });
  return event('item_purchased', { itemId: item.id, name: item.name, quantity, cost });
}

export const slotLimit = id => id === 'iron_sword' ? 1 : 10;
export const occupiedSlots = inventory => inventory.reduce((sum, i) => sum + Math.ceil(i.quantity / slotLimit(i.id)), 0);

export function townAction(state, kind, target = '') {
  const progress = state.town;
  if (kind === 'travel') {
    const location = findLocation(target);
    if (!location) return fail('没有找到这个地点。');
    if (location.id === progress.location) return fail('你已经在这里了。');
    progress.location = location.id;
    return event('traveled', { location: location.name, description: location.description });
  }
  if (kind === 'talk') {
    if (progress.location !== town.npc.location || ![town.npc.name, '联络员'].includes(target)) return fail('这里没有这个人。');
    return event('npc_talked', { name: town.npc.name, dialogue: town.npc.dialogue });
  }
  if (kind === 'discover_quests') {
    if (progress.location !== 'guild') return fail('请先前往冒险者协会。');
    if (progress.questStatus !== 'undiscovered') return fail('你已经了解这项委托了。');
    progress.questStatus = 'available';
    return event('quests_discovered', { name: town.quest.name, description: '调查遗迹入口的石碑，并返回协会交付。' });
  }
  if (kind === 'accept_quest') {
    if (progress.location !== 'guild') return fail('请到冒险者协会接受委托。');
    if (progress.questStatus === 'undiscovered') return fail('请先了解协会的委托。');
    if (progress.questStatus !== 'available') return fail('这项委托已经接受或完成。');
    progress.questStatus = 'active';
    return event('quest_accepted', { name: town.quest.name });
  }
  if (kind === 'investigate') {
    if (progress.location !== 'ruins' || target !== town.target) return fail('这里没有可调查的目标。');
    if (progress.questStatus !== 'active') return fail('请先接受委托，或调查已经完成。');
    progress.questStatus = 'investigated';
    return event('clue_found', { target: town.target, clue: '石碑上刻着一道异常的裂纹。' });
  }
  if (kind === 'complete_quest') {
    if (progress.location !== 'guild') return fail('请回冒险者协会交付委托。');
    if (progress.questStatus !== 'investigated') return fail('委托条件尚未满足，或奖励已经领取。');
    progress.questStatus = 'completed';
    state.copper += town.quest.reward;
    return event('quest_completed', { name: town.quest.name, reward: town.quest.reward });
  }
  return fail('暂不支持这个行动。');
}

export function observeCheck(state, { random } = {}) {
  const spend = spendResource(state.character, 'spirit', 2);
  if (!spend.ok) return fail('精神力不足，仍可进行普通对话。');
  const check = resolveCheck(state.character, 'observe', { ...(random ? { random } : {}) });
  return event('action_checked', { action: 'observe', ...check, spiritCost: spend.cost });
}
