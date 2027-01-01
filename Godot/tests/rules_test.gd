extends SceneTree

const R = preload("res://game/rules.gd")
const C = preload("res://game/config.gd")

var failures := 0
var checks := 0

func _initialize() -> void:
	_noncombat()
	_combat()
	_combat_damage_accumulates()
	_turn_order()
	_failure_and_rescue()
	_enemy_health_damage()
	_validation()
	_running()
	print("Manalab rules: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func _check(value: bool, description: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(description)

func _apply(s: Dictionary, a: Dictionary, actor: String = "a") -> Dictionary:
	var result := R.apply(s, actor, a)
	if not result.has("state"):
		_check(false, "%s @ %s: %s" % [a, R.pos(s.players[actor]), result.error])
		return s
	return result.state

func _interact(s: Dictionary, point: String) -> Dictionary:
	return _apply(s, {"kind": "interact", "point": point})

func _walk(s: Dictionary, target: Vector2, actor: String = "a") -> Dictionary:
	for step in 60:
		var offset := target - R.pos(s.players[actor])
		if offset.length() < 0.005:
			return s
		var dir := offset.normalized()
		var next := _apply(s, {"kind": "move", "dx": dir.x, "dy": dir.y,
			"dt": minf(C.MOVE_DT_MAX, offset.length() / C.MOVE_SPEED)}, actor)
		if next == s:
			return s
		s = next
	_check(false, "did not reach %s" % target)
	return s

func _enter(ids: Array = ["a"]) -> Dictionary:
	var s := R.initial(ids)
	s = _walk(s, R.point("town", "npc"))
	s = _interact(s, "npc")
	s = _walk(s, R.point("town", "exit"))
	return _apply(s, {"kind": "travel"})

func _collect(s: Dictionary) -> Dictionary:
	s = _walk(s, Vector2(0, 6))
	s = _walk(s, Vector2(-12, 6))
	s = _walk(s, R.point("dungeon", "evidence"))
	return _interact(s, "evidence")

func _go_east(s: Dictionary) -> Dictionary:
	s = _walk(s, Vector2(-12, 6))
	s = _walk(s, Vector2(0, 6))
	s = _walk(s, Vector2.ZERO)
	return _walk(s, Vector2(10, 0))

func _running() -> void:
	var s := R.initial(["a"])
	var start := R.pos(s.players.a)
	var move := {"kind": "move", "dx": 0, "dy": -1, "dt": 0.5, "running": true}
	var run := R.apply(s, "a", move, true)
	var walk := R.apply(s, "a", move)
	_check(run.has("state") and walk.has("state")
		and is_equal_approx(R.pos(run.state.players.a).distance_to(start), 5.0)
		and is_equal_approx(R.pos(walk.state.players.a).distance_to(start), 3.0),
		"one offline run step covers five meters; online rules still walk")
	if run.has("state"):
		_check(is_equal_approx(s.players.a.s - run.state.players.a.s, 5.0 * C.RUN_COST),
			"running pays for distance at the original rate")
	if walk.has("state"):
		_check(is_equal_approx(s.players.a.s - walk.state.players.a.s, 3.0 * C.MOVE_COST),
			"online walking uses the reduced rate")
	move.running = "true"
	_check(not R.apply(s, "a", move, true).has("state"), "running requires a boolean")
	move.running = true
	move.dt = 0.6
	_check(not R.apply(s, "a", move, true).has("state"), "running does not bypass step validation")
	s = _walk(_enter(), Vector2(10, 0))
	s.battle.moved = 5.5
	move.dt = 0.5
	run = R.apply(s, "a", move, true)
	_check(run.has("state") and is_equal_approx(run.state.battle.moved, 6.0)
		and is_equal_approx(R.pos(run.state.players.a).distance_to(R.pos(s.players.a)), 0.5),
		"running stops at the remaining battle distance")
	s.battle.moved = 0.0
	s.players.a.s = 0.0
	run = R.apply(s, "a", move, true)
	_check(not run.has("state"), "exhausted players cannot run for free")

func _noncombat() -> void:
	var s := _enter(["a", "b", "c"])
	_check(s.area == "dungeon" and s.players.size() == 3 and s.quest.status == "active", "shared travel and quest setup")
	s = _walk(s, Vector2(0, 6))
	s = _walk(s, R.point("dungeon", "lever"))
	s = _interact(s, "lever")
	var prepared: Dictionary = s
	s = _walk(s, R.point("dungeon", "evidence"))
	_check(s.quest.status == "active" and not s.battle.active, "opening route alone cannot finish quest")
	var before: Dictionary = s
	s = _interact(s, "evidence")
	_check(s.quest.status == "completed" and s.quest.result == "safe_route", "noncombat quest records independently")
	_check(not before.evidence_found and not prepared.evidence_found and s.evidence_found, "reducer preserves input")
	_check(not s.threat_defeated and not s.monster.dead, "alternate route remains nonviolent")
	_check(not R.apply(s, "a", {"kind": "interact", "point": "evidence"}).has("state"), "duplicate pickups rejected")
	s = _walk(s, Vector2(-12, -23))
	s = _walk(s, R.point("dungeon", "anomaly"))
	s = _interact(s, "anomaly")
	_check(s.ending and s.quest.status == "completed", "anomaly triggers ending only after independent completion")
	var stopped := _apply(s, {"kind": "tick", "dt": 0.5})
	_check(stopped.time == s.time, "ending freezes world time")

func _combat() -> void:
	var s := _go_east(_collect(_enter()))
	_check(s.battle.active and s.battle.actor == "a", "east passage triggers turn battle")
	var valid_roll: int = s.rng
	_check(not R.apply(s, "a", {"kind": "attack", "part": "body"}).has("state") and s.rng == valid_roll,
		"out-of-reach attacks cannot draw RNG")
	s = _walk(s, Vector2(10, -3.4))
	var mana: float = s.mana.dungeon.amount
	var replay := R.apply(JSON.parse_string(JSON.stringify(s)), "a", {"kind": "cast"})
	s = _apply(s, {"kind": "cast"})
	_check(replay.has("state") and int(replay.state.rng) == int(s.rng)
		and replay.state.monster.limited == s.monster.limited and replay.state.monster.dead == s.monster.dead,
		"random outcome survives JSON snapshot round-trip")
	_check(s.mana.dungeon.amount == mana - 5 and s.battle.acted, "spell uses finite environment and one action")
	_check(not R.apply(s, "a", {"kind": "cast"}).has("state"), "one primary action per turn")
	var time: float = s.time
	s = _apply(s, {"kind": "tick", "dt": 0.5})
	_check(s.time == time, "turn mode ignores real-time regeneration")
	var enemy_turn := R.apply(s, "a", {"kind": "end_turn"})
	_check(enemy_turn.enemy_action == "attack", "enemy turn reports its attack for presentation")
	s = enemy_turn.state
	_check(s.time == time + C.ROUND_SECONDS and s.battle.round == 2, "next round advances six seconds once")
	s = _apply(s, {"kind": "attack", "part": "body"})
	_check(s.threat_defeated and s.monster.dead and not s.battle.active, "lethal body threshold ends battle")
	_check(s.quest.status == "completed" and s.quest.result == "combat" and not s.safe_route_open, "combat route completes without lever")
	s = _apply(s, {"kind": "rest"})
	for second in 50:
		s = _apply(s, {"kind": "tick", "dt": 1})
	s = _walk(s, Vector2(10, -23))
	s = _walk(s, R.point("dungeon", "anomaly"))
	s = _interact(s, "anomaly")
	_check(s.ending, "combat route can reach the dragon")

func _combat_damage_accumulates() -> void:
	var s := _go_east(_collect(_enter()))
	var monster := R.active_monster(s)
	monster.hp = 100.0
	monster.hp_max = 100.0
	s.players.a.x = monster.x
	s.players.a.y = monster.y + 1.0
	var seed := 1
	while true:
		var probe: Dictionary = s.duplicate(true)
		probe.rng = seed
		var p: Dictionary = probe.players.a
		var proficiency := clampf(float(p.skills.get("melee", 0.0)), 0.0, 100.0)
		var familiarity := float(p.weapon) if R._number(p.weapon) else 0.0
		var roll := R._roll(probe, p, "melee", familiarity, proficiency)
		var impact := R._impact(roll, C.MONSTER_DEFENSE_DC, 0)
		if impact > 0 and impact < int(C.PARTS.body.lethal):
			s.rng = seed
			break
		seed += 1
	var result := R.apply(s, "a", {"kind": "attack", "part": "body"}, true)
	_check(result.has("state") and result.state.monster.hp < monster.hp
		and not result.state.monster.dead,
		"nonlethal body hits reduce cumulative monster health: " + str(result.get("error", result)))

func _turn_order() -> void:
	var s := _enter(["a", "b", "c"])
	s = _walk(s, Vector2(10, 0))
	_check(s.battle.active and s.battle.actor == "a", "leader starts fixed order")
	_check(not R.apply(s, "b", {"kind": "move", "dx": 1, "dy": 0, "dt": 0.2}).has("state"),
		"non-active player cannot move")
	var handoff := R.apply(s, "a", {"kind": "end_turn"})
	_check(handoff.enemy_action == "", "player handoff does not report an enemy attack")
	s = handoff.state
	_check(s.battle.actor == "b" and s.time == 0, "next player acts without world-time advance")
	s.players.b.s = 0
	s = _apply(s, {"kind": "move", "dx": 0, "dy": 1, "dt": 0.5}, "b")
	_check(is_equal_approx(s.battle.moved, 3.0) and s.players.b.s == 0
		and not R.critical(s.players.b), "exhaustion still permits walking and is not critical")
	s = _apply(s, {"kind": "move", "dx": 0, "dy": 1, "dt": 0.5}, "b")
	_check(is_equal_approx(s.battle.moved, C.MOVE_LIMIT), "walking remains limited by the turn distance")
	s = _apply(s, {"kind": "leave"}, "b")
	_check(s.battle.actor == "c" and not s.players.has("b"), "departing active player hands off the turn")

func _failure_and_rescue() -> void:
	var s := _go_east(_collect(_enter()))
	s.players.a.avatar = "witch"
	s.players.a.display_name = "艾瑞希尔"
	s = _walk(s, Vector2(10, -3.4))
	s = _apply(s, {"kind": "cast"})
	for turns in 60:
		if s.failed:
			break
		s = _apply(s, {"kind": "end_turn"})
	_check(s.failed and s.area == "town" and s.quest.status == "active", "all critical triggers return without failing quest")
	_check(s.players.a.avatar == "witch" and s.players.a.display_name == "艾瑞希尔", "failure rollback keeps the traveler identity")
	_check(not s.evidence_found and s.monster.limited.is_empty() and s.mana.dungeon.amount == s.mana.dungeon.area * 15,
		"failed exploration rolls back evidence, monster and mana")
	_check(R.critical(s.players.a), "rollback preserves injuries")
	s = _apply(s, {"kind": "retry"})
	var stamina_before: float = s.players.a.s
	var spirit_before: float = s.players.a.m
	s = _interact(s, "hospital")
	_check(s.attempt == 2 and s.players.a.hp == s.players.a.hp_max
		and s.players.a.s == stamina_before and s.players.a.m == spirit_before,
		"hospital restores health without changing stamina or spirit")
	s.players.a.s = 0
	s.players.a.m = 0
	s = _apply(s, {"kind": "rest"})
	s = _apply(s, {"kind": "tick", "dt": 1})
	_check(is_equal_approx(s.players.a.s, 0.4) and is_equal_approx(s.players.a.m, 0.2),
		"rest doubles post-hospital regeneration")
	for second in 75:
		s = _apply(s, {"kind": "tick", "dt": 1})
	s = _walk(s, Vector2(0, -8))
	s = _walk(s, R.point("town", "exit"))
	s = _apply(s, {"kind": "travel"})
	s = _collect(s)
	_check(s.area == "dungeon" and s.evidence_found and s.quest.status == "active", "failed party can genuinely explore again")
	_check(s.players.a.avatar == "witch" and s.players.a.display_name == "艾瑞希尔", "retry and return to the ruins preserve identity")

	s = _enter(["a", "b"])
	s.players.b.hp = 0.0
	var before: float = s.mana.dungeon.amount
	s = _apply(s, {"kind": "rescue", "target": "b"})
	_check(s.players.b.rescued and R.critical(s.players.b)
		and R.pos(s.players.b).distance_to(R.point("dungeon", "exit")) < 1
		and s.mana.dungeon.amount == before - 25, "rescue draws mana but does not heal")

func _enemy_health_damage() -> void:
	var s := R.initial(["a"])
	s.area = "dungeon"
	s.players.a.x = s.monster.x
	s.players.a.y = s.monster.y + 1.0
	var stamina: float = s.players.a.s
	var spirit: float = s.players.a.m
	for turn in 30:
		R._enemy_turn(s)
		if s.players.a.hp < s.players.a.hp_max:
			break
	_check(s.players.a.hp < s.players.a.hp_max and s.players.a.s == stamina and s.players.a.m == spirit
		and s.players.a.s_max == s.players.a.s_base and s.players.a.m_max == s.players.a.m_base,
		"monster damage reduces health without touching stamina, spirit or their caps")
	s.players.a.hp = 0.0
	_check(R.critical(s.players.a), "zero health makes the player critical")

func _validation() -> void:
	var s := R.initial(["a"])
	for a in [{"kind": []}, {"kind": "move", "dx": "1", "dy": 0, "dt": 0.25},
			{"kind": "move", "dx": NAN, "dy": 0, "dt": 0.25},
			{"kind": "move", "dx": 1, "dy": 0, "dt": 42}, {"kind": "tick", "dt": false},
			{"kind": "interact", "point": []}, {"kind": "travel"}]:
		_check(not R.apply(s, "a", a).has("state"), "reject malformed or illegal action: %s" % a)
	_check(not R.apply(s, "nobody", {"kind": "move", "dx": 0, "dy": 1, "dt": 0.5}).has("state"), "unknown actor")
	s = _apply(s, {"kind": "join"}, "b")
	s = _apply(s, {"kind": "join"}, "c")
	_check(not R.apply(s, "d", {"kind": "join"}).has("state"), "party size enforced")
	var p: Dictionary = s.players.a
	_check(R.action_range(p.attrs, "melee", 100) == Vector2i(10, 16), "weapon proficiency changes bounds")
	p.x = -2.6
	p.y = -0.6
	s = _apply(s, {"kind": "move", "dx": -1, "dy": 0, "dt": 0.5})
	_check(s.players.a.x < -2.6 and s.players.a.x > -2.85, "movement cannot tunnel through the fountain")
