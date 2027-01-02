export interface GameState {
  copper: number;
  character: { stamina: number; staminaMax: number; spirit: number; spiritMax: number };
  goods: { id: string; name: string; buyPrice: number }[];
  inventory: { id: string; name: string; quantity: number }[];
  town: { location: string; questStatus: string; locations: { id: string; name: string }[] };
  events: { id: number; type: string; payload: unknown }[];
}
export interface ActionResult {
  ok: boolean;
  reason?: string;
  event?: { type: string; payload: unknown };
}
export function initialState(): GameState;
export function purchase(state: GameState, name: string, quantity: number): ActionResult;
export function townAction(state: GameState, kind: string, target: string): ActionResult;
export function observeCheck(state: GameState): ActionResult;
