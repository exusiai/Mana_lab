import { z } from "zod";
import { defineSystem } from "@tableloom/module-sdk";
import { initialState } from "./engine/game-engine.js";

// Tableloom stores this provisional game snapshot as a module document.
export const documentSchema = z.record(z.string(), z.unknown());
export const system = defineSystem({
  manifest: {
    id: "manalab-dm", name: "Manalab DM", version: "0.1.0",
    sdkVersion: 1, status: "scaffold",
    description: "Manalab town and character prototype", accent: "#315947",
  },
  documentVersion: 1,
  documentSchema,
  createDocument: (): Record<string, unknown> => ({ ...initialState() }),
});
export const manifest = system.manifest;
