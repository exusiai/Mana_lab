extends RefCounted

const EPOCH := "_ml_move_epoch"


static func phase(state: Dictionary) -> Array:
	var battle: Dictionary = state.get("battle", {})
	return [state.area, battle.get("active", false), battle.get("actor", ""),
		int(battle.get("round", 0)), int(state.get("attempt", 0)),
		state.get("ending", false), state.get("failed", false)]


static func context(snapshot: Dictionary, actor: String) -> Array:
	var state: Variant = snapshot.get("state")
	if not (state is Dictionary) or not state.players.has(actor) or snapshot.ballot != null:
		return []
	return [phase(state), int(state.get(EPOCH, 0))]


static func transition(before: Dictionary, after: Dictionary, force := false) -> Dictionary:
	if not force and phase(before) == phase(after):
		return after
	var next := after.duplicate()
	next[EPOCH] = int(before.get(EPOCH, 0)) + 1
	return next
