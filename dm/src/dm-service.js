import { parseIntent } from './intent.js';

// Offline fixture for exercising the full loop without a model.
export class DemoAdapter {
  async chat({ messages, schema }) {
    if (!schema) return { text: '', usage: {} };
    const input = messages.at(-1).content;
    const item = ['铁剑', '绷带'].find(name => input.includes(name));
    const match = input.match(/(\d+)\s*(?:把|个|条|卷)/);
    const quantity = match ? Number(match[1]) : input.includes('两') || input.includes('二') ? 2 : 1;
    const kind = /买|购买/.test(input) ? item ? 'buy_item' : 'clarify' : /观察|看看|查看/.test(input) ? 'observe' : 'clarify';
    const data = { kind, item: kind === 'buy_item' ? item : '', quantity: kind === 'buy_item' ? quantity : 0,
      question: kind === 'clarify' ? '你想进行什么操作？购买时请说明物品和数量。' : '' };
    return { data, text: JSON.stringify(data), usage: { inputTokens: null, outputTokens: null } };
  }
}

export class DmService {
  constructor(store, adapter, { narrateWithModel = false } = {}) {
    this.store = store;
    this.adapter = adapter;
    this.narrateWithModel = narrateWithModel;
  }

  async act(input) {
    const { intent, usage } = await parseIntent(this.adapter, input);
    if (intent.kind === 'clarify') return { narration: intent.question, usage };
    if (intent.kind === 'observe') {
      const names = this.store.state().goods.map(g => g.name).join('、');
      return { narration: `你环顾商店，柜台上陈列着${names}。`, usage };
    }
    const result = this.store.purchase(intent.item, intent.quantity);
    if (!result.ok) return { narration: result.reason, usage };
    const { name, quantity, cost } = result.event.payload;
    const fallback = `你花费 ${cost} 铜币，买下了 ${quantity} 件${name}。`;
    let narration = fallback;
    let narrationWarning;
    if (this.narrateWithModel) {
      try {
        const response = await this.adapter.chat({ messages: [
          { role: 'system', content: '根据给定的已执行游戏事件，用一句中文描述结果。不得添加其他行动或改变数值。' },
          { role: 'user', content: JSON.stringify(result.event) },
        ] });
        narration = response.text;
      } catch {
        narrationWarning = '模型叙事失败，已使用交易结果生成描述。';
      }
    }
    return { narration, event: result.event, usage, ...(narrationWarning ? { narrationWarning } : {}) };
  }
}
