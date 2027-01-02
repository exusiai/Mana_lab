// A small demonstration contract. It does not execute or authorize actions.
export const intentSchema = {
  type: 'object',
  properties: {
    kind: { type: 'string', enum: ['buy_item', 'observe', 'clarify'] },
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
      !['buy_item', 'observe', 'clarify'].includes(value.kind) ||
      typeof value.item !== 'string' || typeof value.question !== 'string' ||
      !Number.isSafeInteger(value.quantity) || value.quantity < 0 ||
      (value.kind === 'buy_item' && (!value.item.trim() || value.quantity < 1)) ||
      (value.kind === 'clarify' && !value.question.trim())) {
    throw new Error('Invalid intent response');
  }
  return value;
}

export async function parseIntent(adapter, input) {
  const result = await adapter.chat({
    schema: intentSchema,
    messages: [
      { role: 'system', content: '你负责理解跑团玩家的意图。只输出符合给定 JSON Schema 的对象。购买用 buy_item，观察用 observe，信息不足或无法确定用 clarify。非购买时 item 为空字符串，quantity 为 0。无需提问时 question 为空字符串。不要声称行动已经成功。' },
      { role: 'user', content: input },
    ],
  });
  return { intent: validateIntent(result.data), usage: result.usage };
}
