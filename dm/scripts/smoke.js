import { OllamaAdapter } from '../src/ollama-adapter.js';
import { parseIntent } from '../src/intent.js';

try {
  const adapter = new OllamaAdapter({
    baseUrl: process.env.OLLAMA_URL || 'http://127.0.0.1:11434',
    model: process.env.OLLAMA_MODEL,
  });
  const input = process.argv.slice(2).join(' ') || '我想买两把铁剑。';
  const result = await parseIntent(adapter, input);
  console.log(JSON.stringify(result, null, 2));
} catch (error) {
  console.error(error.message);
  process.exitCode = 1;
}
