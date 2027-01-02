import { useState } from "react";
import { defineBrowserSystem, type DocumentSheetProps } from "@tableloom/module-sdk/browser";
import { system } from "./index.js";
import type { GameState } from "./engine/game-engine.js";

function ManalabSheet({ data, actionsEnabled, runAction }: DocumentSheetProps<Record<string, unknown>>) {
  const state = data as unknown as GameState;
  const [item, setItem] = useState("绷带");
  const [quantity, setQuantity] = useState(1);
  const [pending, setPending] = useState(false);
  async function act(id: string, input: Record<string, string | number>) {
    if (!actionsEnabled || pending) return;
    setPending(true);
    try { await runAction(id, input); } finally { setPending(false); }
  }
  const disabled = !actionsEnabled || pending;
  return <fieldset className="module-sheet-fields">
    <legend>Manalab · 角色与城镇</legend>
    <p>铜币 {state.copper} · 体力 {state.character.stamina}/{state.character.staminaMax} · 精神 {state.character.spirit}/{state.character.spiritMax}</p>
    <p>地点 {state.town.locations.find(l => l.id === state.town.location)?.name} · 委托 {state.town.questStatus}</p>
    <div>{state.town.locations.filter(l => l.id !== state.town.location).map(l =>
      <button key={l.id} type="button" disabled={disabled} onClick={() => void act("town.act", { kind: "travel", target: l.name })}>前往{l.name}</button>)}</div>
    {state.town.location === "shop" && <div>
      <label>商品<select value={item} onChange={e => setItem(e.target.value)}>
        {state.goods.map(g => <option key={g.id} value={g.name}>{g.name} · {g.buyPrice} 铜币</option>)}
      </select></label>
      <label>数量<input type="number" min={1} max={99} value={quantity} onChange={e => setQuantity(Number(e.target.value))}/></label>
      <button type="button" disabled={disabled || !Number.isInteger(quantity) || quantity < 1 || quantity > 99}
        onClick={() => void act("shop.buy", { name: item, quantity })}>购买</button>
    </div>}
    {state.town.location === "guild" && state.town.questStatus === "available" &&
      <button type="button" disabled={disabled} onClick={() => void act("town.act", { kind: "accept_quest", target: "" })}>接受委托</button>}
    {state.town.location === "guild" && state.town.questStatus === "undiscovered" &&
      <button type="button" disabled={disabled} onClick={() => void act("town.act", { kind: "discover_quests", target: "" })}>了解委托</button>}
    {state.town.location === "ruins" && state.town.questStatus === "active" &&
      <button type="button" disabled={disabled} onClick={() => void act("town.act", { kind: "investigate", target: "石碑" })}>调查石碑</button>}
    {state.town.location === "guild" && state.town.questStatus === "investigated" &&
      <button type="button" disabled={disabled} onClick={() => void act("town.act", { kind: "complete_quest", target: "" })}>交付委托</button>}
    <button type="button" disabled={disabled} onClick={() => void act("observe.check", {})}>观察判定</button>
    <p>背包：{state.inventory.map(i => `${i.name} × ${i.quantity}`).join("、") || "空"}</p>
  </fieldset>;
}
export const browserSystem = defineBrowserSystem(system, ManalabSheet);
