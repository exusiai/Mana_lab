import { BrowserStore } from './src/browser-store.js';
import { DemoAdapter, DmService } from './src/dm-service.js';

const store = new BrowserStore(localStorage);
const dm = new DmService(store, new DemoAdapter());
export const mode = '静态试玩 · 存档保存在本设备';
export const api = {
  async state() { return store.state(); },
  async act(text) { return { ...await dm.act(text), state: store.state() }; },
  async reset() { store.reset(); return store.state(); },
};
