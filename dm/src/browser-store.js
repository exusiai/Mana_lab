import * as engine from './game-engine.js';
import { withCharacterTalents } from './character-rules.js';
import { findLocation } from './town.js';

export class BrowserStore {
  constructor(storage, key = 'manalab-dm-play-v1') {
    this.storage = storage;
    this.key = key;
    const saved = storage.getItem(key);
    this.current = saved ? JSON.parse(saved) : engine.initialState();
    this.current.character = withCharacterTalents(this.current.character);
    this.current.town.locations = this.current.town.locations.map(location => ({
      ...location, description: findLocation(location.id)?.description ?? location.description,
    }));
    if (saved && !this.current.questDiscoveryVersion) {
      if (this.current.town.questStatus === 'available') this.current.town.questStatus = 'undiscovered';
      this.current.questDiscoveryVersion = 1;
      storage.setItem(key, JSON.stringify(this.current));
    }
  }
  state() { return structuredClone(this.current); }
  reset() {
    this.storage.removeItem(this.key);
    this.current = engine.initialState();
  }
  mutate(action) {
    const draft = this.state();
    const result = action(draft);
    if (!result.ok) return result;
    const id = (draft.events[0]?.id ?? 0) + 1;
    result.event.id = id;
    draft.events.unshift(structuredClone(result.event));
    draft.events = draft.events.slice(0, 30);
    this.storage.setItem(this.key, JSON.stringify(draft));
    this.current = draft;
    return result;
  }
  purchase(name, quantity) { return this.mutate(s => engine.purchase(s, name, quantity)); }
  townAction(kind, target) { return this.mutate(s => engine.townAction(s, kind, target)); }
  observeCheck(options) { return this.mutate(s => engine.observeCheck(s, options)); }
}
