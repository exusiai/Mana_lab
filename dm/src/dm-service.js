import { parseIntent } from './intent.js';

// Offline fixture for exercising the full loop without a model.
export class DemoAdapter {
  async chat({ messages, schema }) {
    if (!schema) return { text: '', usage: {} };
    const input = messages.at(-1).content;
    const item = ['铁剑', '绷带'].find(name => input.includes(name));
    const match = input.match(/(\d+)\s*(?:把|个|条|卷)/);
    const quantity = match ? Number(match[1]) : input.includes('两') || input.includes('二') ? 2 : 1;
    let kind = 'clarify', target = '';
    if (/买|购买/.test(input)) { kind = item ? 'buy_item' : 'clarify'; target = item || ''; }
    else if (/前往|去|走到|返回|回到/.test(input)) {
      target = input.includes('协会') ? '冒险者协会' : ['商店', '遗迹入口'].find(name => input.includes(name)) || '';
      kind = target ? 'travel' : 'clarify';
    } else if (/观察判定|判定观察/.test(input)) kind = 'check_observe';
    else if (/交付|交还|提交委托/.test(input)) kind = 'complete_quest';
    else if (/接受|接取|领取委托/.test(input)) kind = 'accept_quest';
    else if (/调查|查探/.test(input)) { target = input.includes('石碑') ? '石碑' : ''; kind = target ? 'investigate' : 'clarify'; }
    else if (/交谈|对话|询问/.test(input)) { target = input.includes('维斯佩尔') ? '维斯佩尔' : input.includes('联络员') ? '联络员' : ''; kind = target ? 'talk' : 'clarify'; }
    else if (/观察|看看|查看/.test(input)) kind = 'observe';
    const data = { kind, item: target, quantity: kind === 'buy_item' ? quantity : 0,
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
    const state = this.store.state();
    const context = { location: state.town.location, locations: state.town.locations.map(l => l.name),
      npc: state.town.npc.name, quest: state.town.quest.name, questStatus: state.town.questStatus,
      goods: state.goods.map(g => ({ name: g.name, price: g.buyPrice, stock: g.stock })) };
    const { intent, usage } = await parseIntent(this.adapter, input, context);
    if (intent.kind === 'clarify') return { narration: intent.question, usage };
    if (intent.kind === 'observe') {
      const location = state.town.locations.find(l => l.id === state.town.location);
      const names = state.goods.map(g => g.name).join('、');
      return { narration: location.description + (location.id === 'shop' ? ` 商品有${names}。` : ''), usage };
    }
    const result = intent.kind === 'buy_item' ? this.store.purchase(intent.item, intent.quantity)
      : intent.kind === 'check_observe' ? this.store.observeCheck()
      : this.store.townAction(intent.kind, intent.item);
    if (!result.ok) return { narration: result.reason, usage };
    const p = result.event.payload;
    const fallback = {
      item_purchased: `你花费 ${p.cost} 铜币，买下了 ${p.quantity} 件${p.name}。`,
      traveled: `你来到${p.location}。`,
      npc_talked: `${p.name}说：${p.dialogue}`,
      quest_accepted: `你接受了委托「${p.name}」。`,
      clue_found: p.clue,
      quest_completed: `你完成了「${p.name}」，获得 ${p.reward} 铜币。`,
      action_checked: `观察判定${p.success ? '成功' : '失败'}，结果 ${p.result}，难度 ${p.dc}，消耗 ${p.spiritCost} 精神力。`,
    }[result.event.type];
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
