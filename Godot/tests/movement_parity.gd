extends SceneTree

const R := preload("res://game/rules.gd")
const C := preload("res://game/config.gd")
const L := preload("res://world/layout.gd")

func _same_numbers(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for index in a.size():
		if a[index] is Array and b[index] is Array:
			if not _same_numbers(a[index], b[index]):
				return false
		elif not is_equal_approx(float(a[index]), float(b[index])):
			return false
	return true

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		push_error("Expected server town data and movement cases")
		quit(1)
		return
	var fixture: Dictionary = JSON.parse_string(args[0])
	var data: Dictionary = fixture.town
	var same: bool = _same_numbers(data.bounds, L.BOUNDS.town) and _same_numbers(data.spawn, L.SPAWNS.town) \
		and _same_numbers(data.obstacles, L.OBSTACLES.town) and is_equal_approx(data.speed, C.MOVE_SPEED) \
		and is_equal_approx(data.cost, C.MOVE_COST) and is_equal_approx(data.regen, C.REGEN_S) \
		and data.maxStamina == C.BASE_RESOURCE + C.RESOURCE_PER_ATTR * C.BASE_ATTR
	if not same:
		push_error("Town constants mismatch: bounds=%s spawn=%s obstacles=%s speed=%s cost=%s regen=%s max=%s" % [
			data.bounds == L.BOUNDS.town, data.spawn == L.SPAWNS.town, data.obstacles == L.OBSTACLES.town,
			data.speed == C.MOVE_SPEED, data.cost == C.MOVE_COST, data.regen == C.REGEN_S,
			data.maxStamina == C.BASE_RESOURCE + C.RESOURCE_PER_ATTR * C.BASE_ATTR])
	for row: Dictionary in fixture.cases:
		var actual := R._step("town", Vector2(row.start[0], row.start[1]), Vector2(row.offset[0], row.offset[1]))
		if actual.distance_to(Vector2(row.result[0], row.result[1])) > 0.0001:
			push_error("Town collision mismatch: %s vs %s" % [row, actual])
			same = false
	for row: Dictionary in fixture.moves:
		var state := R.initial(["p"])
		state.players.p.x = row.start[0]
		state.players.p.y = row.start[1]
		state.players.p.s = minf(C.BASE_RESOURCE + C.RESOURCE_PER_ATTR * C.BASE_ATTR,
			float(row.stamina) + C.REGEN_S * float(row.dt))
		var applied := R.apply(state, "p", {"kind": "move", "dx": row.direction[0],
			"dy": row.direction[1], "dt": row.dt})
		var result: Dictionary = applied.get("state", state)
		var player: Dictionary = result.players.p
		if absf(player.x - row.result[0]) > 0.0001 or absf(player.y - row.result[1]) > 0.0001 \
				or absf(player.s - row.result[2]) > 0.0001:
			push_error("Town move mismatch: %s vs %s" % [row, player])
			same = false
	if not same:
		push_error("Node movement data or collision differs from Godot")
	print("Town movement parity: %d collision and %d movement cases, %s" % [
		fixture.cases.size(), fixture.moves.size(), "passed" if same else "FAILED"])
	quit(0 if same else 1)
