// A small demonstration contract. It does not execute or authorize actions.
export const intentSchema = {
  type: 'object',
  properties: {
    kind: { type: 'string', enum: ['buy_item', 'observe', 'clarify', 'travel', 'talk', 'discover_quests', 'accept_quest', 'investigate', 'complete_quest', 'check_observe'] },
    item: { type: 'string' },
    quantity: { type: 'integer', minimum: 0 },
    question: { type: 'string' },
  },
  required: ['kind', 'item', 'quantity', 'question'],
  additionalProperties: false,
};

export function validateIntent(value) {
  if (!value || typeof value !== 'object' || Array.isArray(value) ||
      Object.keys(value).some(k => !intentSchema.required.includes(k)) ||
      !intentSchema.properties.kind.enum.includes(value.kind) ||
      typeof value.item !== 'string' || typeof value.question !== 'string' ||
      !Number.isSafeInteger(value.quantity) || value.quantity < 0 ||
      (value.kind === 'buy_item' && (!value.item.trim() || value.quantity < 1)) ||
      (value.kind === 'clarify' && !value.question.trim()) ||
      (['travel', 'talk', 'investigate'].includes(value.kind) && !value.item.trim())) {
    throw new Error('Invalid intent response');
  }
  return value;
}

export async function parseIntent(adapter, input, context) {
  const result = await adapter.chat({
    schema: intentSchema,
    messages: [
      { role: 'system', content: '你负责理解跑团玩家的意图。只输出符合给定 JSON Schema 的对象。购买用 buy_item，普通观察用 observe，明确进行观察判定用 check_observe，前往地点用 travel，与NPC交谈用 talk，了解协会委托用 discover_quests，接受委托用 accept_quest，调查目标用 investigate，交付委托用 complete_quest，信息不足或无法确定用 clarify。item 填物品、地点、NPC 或调查目标名称，无目标时为空字符串。购买时 quantity 为数量，其他行动为 0。无需提问时 question 为空字符串。不要声称行动已经成功。' },
      ...(context ? [{ role: 'system', content: '当前游戏信息：' + JSON.stringify(context) }] : []),
      { role: 'user', content: input },
    ],
  });
  return { intent: validateIntent(result.data), usage: result.usage };
}
