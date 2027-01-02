import test from 'node:test';
import assert from 'node:assert/strict';
import { BudgetedAdapter } from '../src/context-budget.js';

test('budget rejects oversized input before calling provider and sets output cap', async () => {
  let calls = 0;
  const adapter = { chat: async request => {
    calls++;
    assert.equal(request.options.num_ctx, 100);
    assert.equal(request.options.num_predict, 20);
    return { text: 'ok', usage: { inputTokens: 30 } };
  } };
  const budget = new BudgetedAdapter(adapter, { limit: 100, outputReserve: 20, countTokens: r => r.count });
  await assert.rejects(budget.chat({ count: 81 }), /预算/);
  assert.equal(calls, 0);
  assert.equal((await budget.chat({ count: 80 })).text, 'ok');
  assert.throws(() => new BudgetedAdapter(adapter, { limit: 64001 }), /预算/);
});

test('checks reported provider usage', async () => {
  const budget = new BudgetedAdapter({ chat: async () => ({ usage: { inputTokens: 90 } }) },
    { limit: 100, outputReserve: 20, countTokens: () => 10 });
  await assert.rejects(budget.chat({}), /模型报告/);
});
