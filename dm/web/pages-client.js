import { BrowserStore } from './src/browser-store.js';
import { DemoAdapter, DmService } from './src/dm-service.js';

const store = new BrowserStore(localStorage);
const dm = new DmService(store, new DemoAdapter());
export const mode = '浏览器离线演示 · 存档保存在当前设备';
export const api = {
  async state() { return store.state(); },
  async act(text) { return { ...await dm.act(text), state: store.state() }; },
  async reset() { store.reset(); return store.state(); },
};
