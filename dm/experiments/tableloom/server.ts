import { z } from "zod";
import { defineServerSystem, defineDocumentAction, defineCampaignDataTransfer } from "@tableloom/module-sdk/server";
import { system as shared } from "./index.js";
import { purchase, townAction, observeCheck, type GameState, type ActionResult } from "./engine/game-engine.js";

function update(data: Record<string, unknown>, apply: (state: GameState) => ActionResult) {
  const draft = structuredClone(data);
  const state = draft as unknown as GameState;
  const result = apply(state);
  if (!result.ok || !result.event) throw new Error(result.reason || "行动未完成");
  const id = (state.events[0]?.id ?? 0) + 1;
  state.events = [{ ...result.event, id }, ...state.events].slice(0, 30);
  return draft;
}
const buy = defineDocumentAction(shared, {
  id: "shop.buy",
  inputSchema: z.object({ name: z.string().min(1).max(100), quantity: z.number().int().positive().max(99) }),
  run: ({ data, input }) => update(data, s => purchase(s, input.name, input.quantity)),
});
const town = defineDocumentAction(shared, {
  id: "town.act",
  inputSchema: z.object({ kind: z.enum(["travel", "talk", "discover_quests", "accept_quest", "investigate", "complete_quest"]), target: z.string().max(100) }),
  run: ({ data, input }) => update(data, s => townAction(s, input.kind, input.target)),
});
const observe = defineDocumentAction(shared, {
  id: "observe.check", inputSchema: z.object({}).strict(),
  run: ({ data }) => update(data, s => observeCheck(s)),
});
export const system = defineServerSystem({
  ...shared,
  documentActions: [buy, town, observe],
  documentTransfer: defineCampaignDataTransfer(shared.documentSchema, () => []),
});
