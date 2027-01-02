// Apply only to a disposable Tableloom checkout at the tested revision.
import { execFileSync } from 'node:child_process';
import { existsSync, mkdirSync, readFileSync, writeFileSync, copyFileSync } from 'node:fs';
import { resolve, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const checkout = process.argv[2] && resolve(process.argv[2]);
if (!checkout) throw new Error('Usage: node experiments/install-tableloom-overlay.js <Tableloom checkout>');
const expected = '6081380f1c38f3192e4a8cf2d524b5e85214579a';
const head = execFileSync('git', ['-C', checkout, 'rev-parse', 'HEAD'], { encoding: 'utf8' }).trim();
if (head !== expected) throw new Error('Tableloom revision differs from the tested revision');
const destination = resolve(checkout, 'systems/manalab-dm/src');
if (existsSync(destination)) throw new Error('Overlay already exists; use a fresh checkout');
const edits = [
  ['apps/server/src/modules.ts', [
    ['export const installedModules = [cyberpunk, bikes, brooms];',
      'import { manifest as manalab } from "../../../systems/manalab-dm/src/index.js";\nexport const installedModules = [cyberpunk, bikes, brooms, manalab];'],
  ]],
  ['apps/server/src/document-modules.ts', [
    ['export const documentSystems = [cyberpunk, bikes, brooms];',
      'import { system as manalab } from "../../../systems/manalab-dm/src/server.js";\nexport const documentSystems = [cyberpunk, bikes, brooms, manalab];'],
  ]],
  ['apps/web/src/App.tsx', [
    ['const modules = [cyberpunk, bikes, brooms];',
      'import { browserSystem as manalab } from "../../../systems/manalab-dm/src/client.js";\nimport { manifest as manalabManifest } from "../../../systems/manalab-dm/src/index.js";\nconst modules = [cyberpunk, bikes, brooms, manalabManifest];'],
    ['const panels = {', 'const panels = {\n  "manalab-dm": manalab,'],
  ]],
];
const files = edits.map(([path, replacements]) => {
  const file = resolve(checkout, path);
  let content = readFileSync(file, 'utf8');
  for (const [from, to] of replacements) {
    if (content.split(from).length !== 2) throw new Error('Cannot patch ' + path);
    content = content.replace(from, to);
  }
  return [file, content];
});
mkdirSync(resolve(destination, 'engine'), { recursive: true });
for (const file of ['index.ts', 'server.ts', 'client.tsx'])
  copyFileSync(resolve(root, 'experiments/tableloom', file), resolve(destination, file));
for (const file of ['game-engine.js', 'character-rules.js', 'town.js'])
  copyFileSync(resolve(root, 'src', file), resolve(destination, 'engine', file));
copyFileSync(resolve(root, 'experiments/tableloom/game-engine.d.ts'), resolve(destination, 'engine/game-engine.d.ts'));
copyFileSync(resolve(root, 'experiments/tableloom/document-probe.template.ts'),
  resolve(checkout, 'apps/server/src/manalab-probe.test.ts'));
for (const [file, content] of files) writeFileSync(file, content);
console.log('Manalab overlay installed in disposable Tableloom checkout.');
