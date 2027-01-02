// Build a compact, single-player view from authoritative state.
export function buildDmContext(state) {
  const location = state.town.locations.find(l => l.id === state.town.location);
  const context = {
    location: { name: location.name, description: location.description },
    destinations: state.town.locations.map(l => l.name),
    character: { level: state.character.level, stamina: state.character.stamina,
      spirit: state.character.spirit, staminaMax: state.character.staminaMax, spiritMax: state.character.spiritMax },
    quest: state.town.questStatus === 'undiscovered' ? { status: 'undiscovered' }
      : { name: state.town.quest.name, status: state.town.questStatus },
  };
  if (location.id === 'shop') context.goods = state.goods.map(g => ({ name: g.name, price: g.buyPrice, stock: g.stock }));
  if (location.id === state.town.npc.location) context.npc = state.town.npc.name;
  if (location.id === 'ruins' && state.town.questStatus === 'active') context.investigationTarget = state.town.target;
  return context;
}
