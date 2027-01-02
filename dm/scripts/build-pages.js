import { mkdirSync, copyFileSync } from 'node:fs';
import { resolve, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
if (!process.argv[2]) throw new Error('请提供输出目录');
const output = resolve(process.argv[2]);
mkdirSync(resolve(output, 'src'), { recursive: true });
copyFileSync(resolve(root, 'web/index.html'), resolve(output, 'index.html'));
for (const file of ['app.js', 'app.css', 'scene.svg']) copyFileSync(resolve(root, 'web', file), resolve(output, file));
copyFileSync(resolve(root, 'web/pages-client.js'), resolve(output, 'client.js'));
for (const file of ['browser-store.js', 'game-engine.js', 'character-rules.js', 'town.js',
  'dm-service.js', 'dm-context.js', 'intent.js']) {
  copyFileSync(resolve(root, 'src', file), resolve(output, 'src', file));
}
