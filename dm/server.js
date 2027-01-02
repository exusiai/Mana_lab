import { createServer } from 'node:http';
import { readFileSync, mkdirSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { GameStore } from './src/game-store.js';
import { DemoAdapter, DmService } from './src/dm-service.js';
import { OllamaAdapter } from './src/ollama-adapter.js';
import { BudgetedAdapter } from './src/context-budget.js';

const root = dirname(fileURLToPath(import.meta.url));
const page = readFileSync(resolve(root, 'web/index.html'), 'utf8');

export function createDmServer(store, service) {
  return createServer(async (req, res) => {
    const json = (status, value) => {
      res.writeHead(status, { 'Content-Type': 'application/json; charset=utf-8' });
      res.end(JSON.stringify(value));
    };
    try {
      const path = new URL(req.url, 'http://localhost').pathname;
      if (req.method === 'GET' && path === '/') {
        res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' });
        return res.end(page);
      }
      if (req.method === 'GET' && path === '/client.js') {
        res.writeHead(200, { 'Content-Type': 'text/javascript; charset=utf-8' });
        return res.end(readFileSync(resolve(root, 'web/client.js'), 'utf8'));
      }
      if (req.method === 'GET' && ['/app.js', '/app.css', '/scene.svg'].includes(path)) {
        const type = path.endsWith('.svg') ? 'image/svg+xml' : path.endsWith('.css') ? 'text/css' : 'text/javascript';
        res.writeHead(200, { 'Content-Type': type + '; charset=utf-8' });
        return res.end(readFileSync(resolve(root, 'web', path.slice(1)), 'utf8'));
      }
      if (req.method === 'GET' && ['/src/game-engine.js', '/src/character-rules.js', '/src/town.js'].includes(path)) {
        res.writeHead(200, { 'Content-Type': 'text/javascript; charset=utf-8' });
        return res.end(readFileSync(resolve(root, path.slice(1)), 'utf8'));
      }
      if (req.method === 'GET' && path === '/api/state') return json(200, store.state());
      if (req.method === 'POST' && path === '/api/act') {
        let body = '';
        for await (const chunk of req) {
          body += chunk;
          if (body.length > 8192) return json(413, { error: '输入过长。' });
        }
        let input;
        try { input = JSON.parse(body).text; } catch { return json(400, { error: '无效 JSON。' }); }
        if (typeof input !== 'string' || !input.trim() || input.length > 1000) return json(400, { error: '请输入 1 至 1000 字的行动。' });
        const result = await service.act(input);
        return json(200, { ...result, state: store.state() });
      }
      return json(404, { error: '页面不存在。' });
    } catch (error) {
      console.error(error.message);
      if (!res.headersSent) json(502, { error: '行动处理失败，请刷新状态后重试。' });
    }
  });
}

if (process.argv[1] && import.meta.url === pathToFileURL(resolve(process.argv[1])).href) {
  const dbPath = process.env.DM_DB || resolve(root, 'data/demo.sqlite');
  if (dbPath !== ':memory:') mkdirSync(dirname(resolve(dbPath)), { recursive: true });
  const store = new GameStore(dbPath);
  const useModel = Boolean(process.env.OLLAMA_MODEL);
  const adapter = useModel ? new OllamaAdapter({
    model: process.env.OLLAMA_MODEL,
    baseUrl: process.env.OLLAMA_URL || 'http://127.0.0.1:11434',
  }) : new DemoAdapter();
  const budgeted = new BudgetedAdapter(adapter, { limit: Number(process.env.DM_CONTEXT_LIMIT || 16000) });
  const server = createDmServer(store, new DmService(store, budgeted, { narrateWithModel: useModel }));
  const port = Number(process.env.PORT || 3000);
  server.listen(port, '127.0.0.1', () => console.log(`Manalab DM: http://127.0.0.1:${port} (${useModel ? 'Ollama' : '离线演示'})`));
  const stop = () => server.close(() => { store.close(); process.exit(0); });
  process.on('SIGINT', stop);
  process.on('SIGTERM', stop);
}
