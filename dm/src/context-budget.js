// A model-specific tokenizer can replace the conservative byte-based estimate.
// Counts must include the model's chat template and schema overhead for exact limits.
export const estimateTokens = ({ messages, schema }) =>
  Buffer.byteLength(JSON.stringify({ messages, schema }), 'utf8') + 256 + 64 * messages.length;

export class BudgetedAdapter {
  constructor(adapter, { countTokens = estimateTokens, limit = 64000, outputReserve = 2048 } = {}) {
    if (!Number.isInteger(limit) || limit > 64000 || !Number.isInteger(outputReserve) ||
        outputReserve < 1 || outputReserve >= limit) throw new Error('无效上下文预算');
    this.adapter = adapter;
    this.countTokens = countTokens;
    this.limit = limit;
    this.outputReserve = outputReserve;
  }

  async chat(request) {
    const count = await this.countTokens(request);
    if (!Number.isSafeInteger(count) || count < 0 || count + this.outputReserve > this.limit) {
      throw new Error('上下文超过预算，请减少输入');
    }
    const result = await this.adapter.chat({ ...request, options: { ...request.options,
      num_ctx: this.limit, num_predict: this.outputReserve } });
    if (Number.isFinite(result.usage?.inputTokens) && result.usage.inputTokens + this.outputReserve > this.limit) {
      throw new Error('模型报告的上下文超过预算，请检查分词器配置');
    }
    return result;
  }
}
