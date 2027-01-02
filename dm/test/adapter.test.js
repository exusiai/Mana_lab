import test from 'node:test';
import assert from 'node:assert/strict';
import { OllamaAdapter } from '../src/ollama-adapter.js';
import { parseIntent, validateIntent } from '../src/intent.js';

test('sends schema to Ollama and parses a proposed purchase', async () => {
  const adapter = new OllamaAdapter({
    model: 'test-qwen',
    baseUrl: 'http://localhost:11434/',
    fetchImpl: async (url, request) => {
      assert.equal(url, 'http://localhost:11434/api/chat');
      const body = JSON.parse(request.body);
      assert.equal(body.model, 'test-qwen');
      assert.equal(body.stream, false);
      assert.equal(body.format.type, 'object');
      return Response.json({
        message: { content: JSON.stringify({ kind: 'buy_item', item: '铁剑', quantity: 2, question: '' }) },
        prompt_eval_count: 30, eval_count: 15,
      });
    },
  });
  const result = await parseIntent(adapter, '买两把铁剑');
  assert.equal(result.intent.quantity, 2);
  assert.equal(result.usage.inputTokens, 30);
});

test('rejects malformed model output and HTTP errors', async () => {
  const malformed = new OllamaAdapter({ model: 'test', fetchImpl: async () => Response.json({ message: { content: 'oops' } }) });
  await assert.rejects(parseIntent(malformed, '测试'), /invalid JSON/);
  const failed = new OllamaAdapter({ model: 'test', fetchImpl: async () => new Response('', { status: 503 }) });
  await assert.rejects(parseIntent(failed, '测试'), /503/);
  assert.throws(() => validateIntent({ kind: 'buy_item', item: '', quantity: 0, question: '' }), /Invalid intent/);
});
