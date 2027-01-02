/**
 * Ollama chat transport. Game actions returned by a model remain proposals.
 * The caller owns context budgeting and game rule execution.
 */
export class OllamaAdapter {
  constructor({ baseUrl = 'http://127.0.0.1:11434', model, timeoutMs = 120000, fetchImpl = globalThis.fetch } = {}) {
    if (typeof model !== 'string' || !model.trim()) throw new Error('An Ollama model name is required');
    if (!Number.isFinite(timeoutMs) || timeoutMs <= 0) throw new Error('Invalid timeoutMs');
    this.baseUrl = baseUrl.replace(/\/+$/, '');
    this.model = model;
    this.timeoutMs = timeoutMs;
    this.fetchImpl = fetchImpl;
    this.capabilities = Object.freeze({ structuredOutput: true, streaming: false, toolCalling: false });
  }

  async chat({ messages, schema, options = {} }) {
    if (!Array.isArray(messages) || !messages.length || messages.some(m =>
      !m || !['system', 'user', 'assistant'].includes(m.role) || typeof m.content !== 'string')) {
      throw new Error('Invalid chat messages');
    }
    const response = await this.fetchImpl(`${this.baseUrl}/api/chat`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ model: this.model, messages, stream: false, ...(schema ? { format: schema } : {}), options }),
      signal: AbortSignal.timeout(this.timeoutMs),
    });
    if (!response.ok) throw new Error(`Ollama returned HTTP ${response.status}`);
    const body = await response.json();
    if (typeof body.message?.content !== 'string' || !body.message.content.trim()) {
      throw new Error('Ollama returned no message content');
    }
    let data;
    if (schema) {
      try { data = JSON.parse(body.message.content); }
      catch { throw new Error('Ollama returned invalid JSON'); }
    }
    return {
      text: body.message.content,
      ...(schema ? { data } : {}),
      usage: { inputTokens: body.prompt_eval_count ?? null, outputTokens: body.eval_count ?? null },
    };
  }
}
