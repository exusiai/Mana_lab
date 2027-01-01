extends RefCounted

const C = preload("res://game/config.gd")
const L = preload("res://world/layout.gd")

static func initial(ids: Array) -> Dictionary:
	var state := {
		"area": "town", "players": {}, "order": [], "time": 0.0, "rng": C.SEED,
		"mana": {"town": _area_mana("town"), "dungeon": _area_mana("dungeon")},
		"monster": _new_monster(), "battle": _empty_battle(),
		"quest": {"status": "unaccepted", "result": ""},
		"evidence_found": false, "safe_route_open": false, "threat_defeated": false,
		"ending": false, "failed": false, "attempt": 1, "checkpoint": {},
		"log": ["欢迎来到闻风镇。去中央广场找维斯佩尔，领取协会委托。"],
	}
	for raw_id in ids:
		var id := str(raw_id)
		if not id.is_empty() and not state.players.has(id) and state.order.size() < C.PARTY_LIMIT:
			_add_player(state, id)
	return state

static func apply(state: Dictionary, actor: String, action: Dictionary, offline := false) -> Dictionary:
	var kind = action.get("kind", "")
	if not kind is String:
		return _error("无效指令。")
	if kind not in ["join", "leave"] and not state.players.has(actor) and not (kind == "tick" and actor.is_empty()):
		return _error("队伍中没有这位旅人。")
	var next := state.duplicate(true)
	var error := ""
	match kind:
		"join":
			if actor.is_empty():
				error = "旅人身份缺失。"
			elif not next.players.has(actor):
				if next.order.size() >= C.PARTY_LIMIT:
					error = "队伍已满。"
				elif next.battle.active or next.ending:
					error = "当前不能加入，请等队伍结束遭遇。"
				else:
					_add_player(next, actor)
		"leave":
			_remove_player(next, actor)
		"tick":
			var dt = action.get("dt")
			if not _number(dt) or dt <= 0.0 or dt > C.TICK_DT_MAX:
				error = "时间步长无效。"
			elif not next.battle.active and not next.order.is_empty() and not next.failed and not next.ending:
				_advance_time(next, dt * C.WORLD_RATE)
		_:
			if next.ending:
				return _error("旅程已结束。")
			if next.failed and kind != "retry":
				return _error("请先重整队伍。")
			var p: Dictionary = next.players[actor]
			var point_id = action.get("point")
			var hospital: bool = kind == "interact" and point_id is String and point_id == "hospital"
			if critical(p) and not (hospital or kind in ["retry", "travel"]):
				return _error("你已濒死，无法行动。")
			match kind:
				"move": error = _move(next, actor, p, action, offline)
				"interact": error = _interact(next, actor, p, action.get("point"), offline)
				"travel": error = _travel(next, p)
				"attack", "cast": error = _attack(next, actor, p, kind, action.get("part", "body"))
				"rescue": error = _rescue(next, actor, p, action.get("target"))
				"end_turn":
					if next.battle.active and next.battle.actor == actor:
						_next_turn(next, next.order.find(actor) + 1)
					else:
						error = "现在不是你的回合。"
				"retreat":
					if not next.battle.active or next.battle.actor != actor:
						error = "只能在自己的回合撤离。"
					elif not _near_point(next, p, "exit"):
						error = "请先退到遗迹入口。"
					elif not _team_at_entrance(next):
						error = "请所有仍能行动的队友退回入口。"
					else:
						_close_battle(next)
						_log(next, "队伍撤至入口，脱离遭遇。")
				"rest":
					if next.battle.active:
						error = "遭遇中不能休息。"
					else:
						p.resting = not p.resting
				"retry":
					if not next.failed:
						error = "目前无需重整。"
					else:
						next.failed = false
						next.attempt += 1
						_log(next, "委托依然有效。请先在医院治疗，再前往遗迹。")
				_: error = "尚不支持该行动。"
	if not error.is_empty():
		return _error(error)
	return {"state": next, "error": ""}

static func critical(player: Dictionary) -> bool:
	return player.s_max <= 0.0 and player.m_max <= 0.0

static func pos(entity: Dictionary) -> Vector2:
	return Vector2(entity.x, entity.y)

static func point(area: String, id: String) -> Vector2:
	var xy: Array = L.POINTS[area][id]
	return Vector2(xy[0], xy[1])

static func can_reach(state: Dictionary, p: Dictionary, id: String) -> bool:
	return L.POINTS[state.area].has(id) and _near_point(state, p, id)

static func task_ready(state: Dictionary) -> bool:
	for requirement in C.QUEST.all:
		if not state[requirement]:
			return false
	for alternative in C.QUEST.any:
		if state[alternative]:
			return true
	return C.QUEST.any.is_empty()

static func _set_quest_status(state: Dictionary, status: String, result: String = "") -> bool:
	if not C.QUEST_TRANSITIONS.get(state.quest.status, []).has(status):
		return false
	state.quest.status = status
	state.quest.result = result
	return true

static func action_range(attrs: Dictionary, skill: String, weapon: float = 0.0) -> Vector2i:
	var score := 0.0
	for attr in C.WEIGHTS[skill]:
		score += float(C.WEIGHTS[skill][attr]) * float(attrs[attr])
	var lo := maxi(0, floori(C.ROLL_LOW * score))
	var hi := maxi(lo, floori(C.ROLL_HIGH * score))
	var w := clampf(weapon, 0.0, 100.0)
	lo += floori(C.WEAPON_FLOOR * sqrt(w / 100.0))
	hi += floori(C.WEAPON_CEILING * maxf(0.0, w - C.WEAPON_THRESHOLD) / (100.0 - C.WEAPON_THRESHOLD))
	return Vector2i(mini(lo, hi), hi)

static func _number(v: Variant) -> bool:
	return (v is float or v is int) and is_finite(float(v))

static func _error(text: String) -> Dictionary:
	return {"error": text}

static func _log(state: Dictionary, text: String) -> void:
	state.log.push_back(text)
	if state.log.size() > 12:
		state.log.pop_front()

static func _empty_battle() -> Dictionary:
	return {"active": false, "actor": "", "round": 0, "moved": 0.0, "free": 0.0, "acted": false}

static func _area_mana(area: String) -> Dictionary:
	var bounds: Array = L.BOUNDS[area]
	var square_meters: float = 4.0 * bounds[0] * bounds[1]
	return {"area": square_meters, "density": C.AREA_DENSITY[area], "amount": square_meters * C.AREA_DENSITY[area]}

static func _new_monster() -> Dictionary:
	return {"x": L.MONSTER[0], "y": L.MONSTER[1], "limited": {}, "dead": false, "disabled": false,
		"alert": true, "weapon": 0.0}

static func _add_player(state: Dictionary, id: String) -> void:
	var attrs := {}
	var potential := {}
	for attr in C.ATTRIBUTES:
		attrs[attr] = C.BASE_ATTR
		potential[attr] = C.ATTR_POTENTIAL
	var cap := C.BASE_RESOURCE + C.RESOURCE_PER_ATTR * C.BASE_ATTR
	var slot := 0
	while state.players.values().any(func(member): return int(member.slot) == slot):
		slot += 1
	var p := {"id": id, "slot": slot, "attrs": attrs, "potential": potential, "level": int(C.BASE_ATTR),
		"talent_points": C.TALENT_POINTS, "weapon": 0.0, "skills": {}, "knowledge": [C.SPELL.knowledge],
		"s": cap, "m": cap, "s_max": cap, "m_max": cap, "s_base": cap, "m_base": cap,
		"resting": false, "rescued": false, "practiced": {}}
	state.players[id] = p
	state.order.append(id)
	_spawn_player(p, state.area)

static func _spawn_player(p: Dictionary, area: String) -> void:
	var xy: Array = L.SPAWNS[area]
	_place(p, Vector2(xy[0] + float(p.slot) * 0.55, xy[1]))
	p.resting = false
	p.rescued = false

static func _remove_player(state: Dictionary, id: String) -> void:
	var index: int = state.order.find(id)
	if index < 0:
		return
	state.players.erase(id)
	state.order.remove_at(index)
	if state.battle.active:
		if state.order.is_empty() or not _engaged(state):
			_close_battle(state)
		elif state.battle.actor == id:
			_next_turn(state, index)
	_check_failure(state)

static func _place(entity: Dictionary, xy: Vector2) -> void:
	entity["x"] = xy.x
	entity["y"] = xy.y

static func _crosses(from: Vector2, to: Vector2, rect: Array) -> bool:
	var enter := 0.0
	var exit := 1.0
	for axis in 2:
		var start := from[axis]
		var diff := to[axis] - start
		if is_zero_approx(diff):
			if start < rect[axis] or start > rect[axis + 2]:
				return false
		else:
			var a: float = (rect[axis] - start) / diff
			var b: float = (rect[axis + 2] - start) / diff
			enter = maxf(enter, minf(a, b))
			exit = minf(exit, maxf(a, b))
			if enter > exit:
				return false
	return true

static func _clear(area: String, from: Vector2, to: Vector2) -> bool:
	var bounds: Array = L.BOUNDS[area]
	if absf(to.x) > float(bounds[0]) or absf(to.y) > float(bounds[1]):
		return false
	for rect in L.OBSTACLES[area]:
		if _crosses(from, to, rect):
			return false
	return true

static func _near_point(state: Dictionary, p: Dictionary, id: String) -> bool:
	var target := point(state.area, id)
	return pos(p).distance_to(target) <= C.INTERACT_RANGE and _clear(state.area, pos(p), target)

static func _step(area: String, start: Vector2, offset: Vector2) -> Vector2:
	if _clear(area, start, start + offset):
		return start + offset
	var x := Vector2(offset.x, 0)
	var y := Vector2(0, offset.y)
	if absf(offset.y) > absf(offset.x):
		var swap := x
		x = y
		y = swap
	if not x.is_zero_approx() and _clear(area, start, start + x):
		return start + x
	if not y.is_zero_approx() and _clear(area, start, start + y):
		return start + y
	return start

static func _move(state: Dictionary, actor: String, p: Dictionary, action: Dictionary, offline: bool) -> String:
	var dx = action.get("dx")
	var dy = action.get("dy")
	var dt = action.get("dt")
	var running = action.get("running", false) if offline else false
	if not _number(dx) or not _number(dy) or not _number(dt) or absf(dx) > 1 or absf(dy) > 1 or dt <= 0 or dt > C.MOVE_DT_MAX:
		return "移动参数无效。"
	if not running is bool:
		return "跑步参数无效。"
	var battle: Dictionary = state.battle
	if battle.active and battle.actor != actor:
		return "等待当前旅人结束回合。"
	var direction := Vector2(dx, dy).limit_length()
	if direction.is_zero_approx():
		return "没有移动方向。"
	var length: float = (C.RUN_SPEED if running else C.MOVE_SPEED) * dt * direction.length()
	if battle.active:
		length = minf(length, C.MOVE_LIMIT - float(battle.moved))
		if length <= 0.00001:
			return "本回合移动距离已用完。"
	var start := pos(p)
	var cursor := start
	var remaining := length
	var traveled := 0.0
	var enters_battle := false
	while remaining > 0.00001:
		var stride := minf(0.125, remaining)
		var destination := _step(state.area, cursor, direction.normalized() * stride)
		traveled += cursor.distance_to(destination)
		cursor = destination
		remaining -= stride
		if not battle.active and _alerts(state, cursor):
			enters_battle = true
			break
	var free := false
	var cost := _cost(traveled * C.MOVE_COST)
	if cost > float(p.s) + 0.00001:
		var available := C.FREE_MOVE - float(battle.free) if battle.active else 0.0
		if available <= 0.00001:
			return "体力不足，停下休息或结束回合。"
		free = true
		remaining = minf(available, length)
		traveled = 0.0
		cursor = start
		while remaining > 0.00001:
			var stride := minf(0.125, remaining)
			var destination := _step(state.area, cursor, direction.normalized() * stride)
			traveled += cursor.distance_to(destination)
			cursor = destination
			remaining -= stride
		cost = 0.0
	if traveled <= 0.00001:
		return "前方不能通行。"
	_place(p, cursor)
	p.s = maxf(0.0, float(p.s) - cost)
	p.resting = false
	if battle.active:
		battle.moved = minf(C.MOVE_LIMIT, float(battle.moved) + traveled)
		if free:
			battle.free = minf(C.FREE_MOVE, float(battle.free) + traveled)
		if not _engaged(state):
			_close_battle(state)
			_log(state, "队伍脱离了遗迹生物的警戒范围。")
	elif enters_battle:
		_start_battle(state)
	return ""

static func _cost(amount: float, proficiency: float = 0.0) -> float:
	return ceilf(amount * (1.0 - C.SKILL_EFFICIENCY * proficiency / 100.0) * C.COST_PRECISION - 0.000001) / C.COST_PRECISION

static func _alerts(state: Dictionary, xy: Vector2) -> bool:
	return state.area == "dungeon" and not state.threat_defeated and bool(state.monster.alert) \
		and xy.distance_to(pos(state.monster)) <= C.ALERT_RANGE and _clear(state.area, xy, pos(state.monster))

static func _engaged(state: Dictionary) -> bool:
	for p in state.players.values():
		if not critical(p) and _alerts(state, pos(p)):
			return true
	return false

static func _start_battle(state: Dictionary) -> void:
	state.battle = _empty_battle()
	state.battle.active = true
	state.battle.round = 1
	for p in state.players.values():
		p.resting = false
	_log(state, "守廊兽发出警告。遭遇开始，队员按顺序行动。")
	_next_turn(state, 0)

static func _close_battle(state: Dictionary) -> void:
	state.battle = _empty_battle()

static func _next_turn(state: Dictionary, start_index: int) -> void:
	if not state.battle.active:
		return
	for i in range(start_index, state.order.size()):
		var id: String = state.order[i]
		if not critical(state.players[id]):
			_set_turn(state, id)
			return
	_enemy_turn(state)
	_advance_time(state, C.ROUND_SECONDS)
	_check_failure(state)
	if not state.battle.active:
		return
	if not _engaged(state):
		_close_battle(state)
		_log(state, "守廊兽不再追击，恢复自由探索。")
		return
	state.battle.round += 1
	for id in state.order:
		if not critical(state.players[id]):
			_set_turn(state, id)
			return

static func _set_turn(state: Dictionary, id: String) -> void:
	state.battle.actor = id
	state.battle.moved = 0.0
	state.battle.free = 0.0
	state.battle.acted = false

static func _advance_time(state: Dictionary, dt: float) -> void:
	state.time += dt
	for p in state.players.values():
		if critical(p):
			continue
		var rest := C.REST_FACTOR if p.resting else 1.0
		p.s = minf(float(p.s_max), float(p.s) + C.REGEN_S * rest * dt * float(p.s_max) / float(p.s_base))
		p.m = minf(float(p.m_max), float(p.m) + C.REGEN_M * rest * dt * float(p.m_max) / float(p.m_base))

static func _available_action(state: Dictionary, actor: String) -> String:
	if state.battle.active:
		if state.battle.actor != actor:
			return "现在不是你的回合。"
		if state.battle.acted:
			return "本回合的主要行动已用完。"
	return ""

static func _spend_action(state: Dictionary, p: Dictionary) -> void:
	p.resting = false
	if state.battle.active:
		state.battle.acted = true

static func _interact(state: Dictionary, actor: String, p: Dictionary, id: Variant, offline: bool) -> String:
	if not id is String or not L.POINTS[state.area].has(id) or id == "exit":
		return "这里没有这个交互目标。"
	if not _near_point(state, p, id):
		return "请走到目标两米内，且中间不能隔墙。"
	var invalid := _available_action(state, actor)
	if not invalid.is_empty():
		return invalid
	match id:
		"npc":
			if state.quest.status != "unaccepted":
				return C.NPC_DIALOGUE
			_set_quest_status(state, "active")
			_log(state, "已接取协会委托：%s。" % C.QUEST.title if offline else C.NPC_DIALOGUE)
			_record_quest(state)
		"hospital":
			if p.s_max == p.s_base and p.m_max == p.m_base:
				return "医生：你的伤势已经痊愈。休息可以恢复体力与精神。"
			p.s_max = p.s_base
			p.m_max = p.m_base
			p.rescued = false
			_log(state, "旅人 %s 的伤势已治愈，上限恢复，现有体力与精神不变。" % _number_label(p))
		"evidence", "lever", "anomaly":
			if id == "evidence" and state.evidence_found:
				return "调查记录已有一份，无需重复拾取。"
			if id == "lever" and state.safe_route_open:
				return "侧廊闸门已经打开。"
			if id == "anomaly" and (state.quest.status != "completed" or state.battle.active):
				return "先完成委托并脱离遭遇，再调查异常。"
			var cost := _cost(C.INTERACT_COST)
			if p.m < cost:
				return "精神不足，无法调查或操作。"
			p.m -= cost
			_spend_action(state, p)
			match id:
				"evidence":
					state.evidence_found = true
					_train(p, "observe", "evidence")
					_log(state, "取得采集队的残页。脚印止于一堵完整的石墙。")
				"lever":
					state.safe_route_open = true
					_log(state, "西侧闸门开启，安全通路已确认；守廊兽仍然活着。")
				"anomaly":
					state.ending = true
					_log(state, "异常已经记录。石穹之上，一对古老的翅膀展开。")
			_record_quest(state)
	return ""

static func _record_quest(state: Dictionary) -> void:
	if task_ready(state) and _set_quest_status(state, "completed", "combat" if state.threat_defeated else "safe_route"):
		_log(state, "委托已完成：调查有据，通路已安全。可以继续记录深处的异常。")

static func _team_at_entrance(state: Dictionary) -> bool:
	for p in state.players.values():
		if not critical(p) and not _near_point(state, p, "exit"):
			return false
	return true

static func _travel(state: Dictionary, p: Dictionary) -> String:
	if state.battle.active:
		return "必须先脱离回合遭遇。"
	var near := _near_point(state, p, "exit")
	if critical(p) and state.area == "dungeon":
		for other in state.players.values():
			near = near or (not critical(other) and _near_point(state, other, "exit"))
	if not near:
		return "请先靠近区域出口。"
	if state.area == "town":
		if state.quest.status == "unaccepted":
			return "请先到行旅协会领取委托。"
		for member in state.players.values():
			if critical(member):
				return "仍有濒死队友，请在医院治疗后再出发。"
		state.checkpoint = {
			"monster": state.monster.duplicate(true), "mana": state.mana.dungeon.duplicate(true),
			"evidence_found": state.evidence_found, "safe_route_open": state.safe_route_open,
			"threat_defeated": state.threat_defeated, "rng": state.rng,
		}
		state.area = "dungeon"
		_log(state, "进入失声回廊。西侧有机关，东侧传来了野兽的声音。")
	else:
		for member in state.players.values():
			if critical(member) and not member.rescued and not _near_point(state, member, "exit"):
				return "还有濒死队友留在遗迹内，先将其救到入口。"
		state.area = "town"
		state.checkpoint = {}
		_log(state, "返回闻风镇。遗迹的探索进度已保留。")
	for member in state.players.values():
		_spawn_player(member, state.area)
		if state.area == "town" and critical(member):
			_place(member, point("town", "hospital") + Vector2(float(member.slot) * 0.55, 0))
	return ""

static func _train(p: Dictionary, kind: String, context: String) -> void:
	var token := kind + ":" + context
	if p.practiced.has(token):
		return
	p.practiced[token] = true
	for attr in C.WEIGHTS[kind]:
		p.attrs[attr] = minf(float(p.potential[attr]), float(p.attrs[attr]) + C.GROWTH * C.GROWTH_QUALITY[kind] * C.TALENT_FACTOR)
	var total := 0.0
	for value in p.attrs.values():
		total += float(value)
	p.level = maxi(1, floori(total / C.ATTRIBUTES.size()))

static func _roll(state: Dictionary, p: Dictionary, kind: String, weapon: float, proficiency: float) -> int:
	var bounds := action_range(p.attrs, kind, weapon)
	var count := bounds.y - bounds.x + 1
	# Park–Miller integer state; reject the uneven tail before mapping into a closed interval.
	var limit := 2147483646 - (2147483646 % count)
	var sample: int
	while true:
		state.rng = (int(state.rng) * 48271) % 2147483647
		sample = int(state.rng) - 1
		if sample < limit:
			break
	return bounds.x + (sample % count) + floori(C.SKILL_BONUS * proficiency / 100.0)

static func _attack(state: Dictionary, actor: String, p: Dictionary, kind: String, raw_part: Variant) -> String:
	if not state.battle.active:
		return "没有可以攻击的遭遇目标。"
	var invalid := _available_action(state, actor)
	if not invalid.is_empty():
		return invalid
	var is_spell := kind == "cast"
	var part_id = C.SPELL.part if is_spell else raw_part
	if not part_id is String or not C.PARTS.has(part_id):
		return "无效的攻击部位。"
	var target := pos(state.monster)
	var reach: float = C.SPELL.range if is_spell else C.MELEE_RANGE
	if pos(p).distance_to(target) > reach or not _clear(state.area, pos(p), target):
		return "目标超出距离，或被障碍遮挡。"
	var proficiency := clampf(float(p.skills.get(kind, 0.0)), 0.0, 100.0)
	var cost := _cost(C.SPELL.mental if is_spell else C.ATTACK_COST, proficiency)
	if is_spell:
		if C.SPELL.knowledge not in p.knowledge or not C.SPELL.sources.has("environment") or p.attrs.intellect < C.SPELL.control:
			return "术式知识、供能来源或控制能力不足。"
		if p.m < cost or not _draw_mana(state, C.SPELL.mana, C.SPELL.duration):
			return "精神力、可用 Mana 或吞吐不足。"
		p.m -= cost
	else:
		if p.s < cost:
			return "体力不足，无法近战。"
		p.s -= cost
	_spend_action(state, p)
	var part: Dictionary = C.PARTS[part_id]
	var action_type := "cast" if is_spell else "melee"
	var roll := _roll(state, p, action_type, 0.0 if is_spell else p.weapon, proficiency)
	var dc := C.MONSTER_DEFENSE_DC + int(part.dc)
	var impact := _impact(roll, dc, part.armor)
	if is_spell:
		impact = floori(float(impact) * float(C.SPELL.intensity))
	_log(state, "%s · %s：判定 %d / %d。" % [C.SPELL.name if is_spell else "近战", part.name, roll, dc])
	_train(p, action_type, str(part_id))
	if impact <= 0:
		_log(state, "守廊兽避开了攻击或防住了冲击。")
		return ""
	state.monster.limited[part_id] = true
	if part.lethal != null and impact >= int(part.lethal):
		state.monster.dead = true
		_finish_threat(state, "守廊兽倒下，不再构成威胁。")
	elif _monster_disabled(state.monster):
		state.monster.disabled = true
		_finish_threat(state, "守廊兽双腿失能，已无法追击。")
	else:
		_log(state, "守廊兽的%s受限。" % part.name)
	return ""

static func _monster_disabled(monster: Dictionary) -> bool:
	for part in C.DISABLED_PARTS:
		if not monster.limited.has(part):
			return false
	return not C.DISABLED_PARTS.is_empty()

static func _impact(result: int, dc: int, armor: int) -> int:
	return 0 if result < dc else maxi(0, 1 + result - dc - armor)

static func _finish_threat(state: Dictionary, message: String) -> void:
	state.threat_defeated = true
	_close_battle(state)
	_log(state, message)
	_record_quest(state)

static func _enemy_turn(state: Dictionary) -> void:
	var monster: Dictionary = state.monster
	var start := pos(monster)
	var target: Dictionary = {}
	var distance := INF
	for id in state.order:
		var p: Dictionary = state.players[id]
		var d := pos(p).distance_to(start)
		if not critical(p) and not p.rescued and d < distance and _clear(state.area, start, pos(p)):
			target = p
			distance = d
	if target.is_empty() or distance > C.ALERT_RANGE:
		return
	var budget := C.MOVE_LIMIT
	var dc := C.DEFENSE_DC
	var legs_limited := false
	for part_id in monster.limited:
		var function: String = C.PARTS[part_id].function
		if function == "move":
			legs_limited = true
		elif function == "attack":
			dc += C.ATTACK_LIMB_PENALTY
	if legs_limited:
		budget *= C.LEG_PENALTY
	var offset := (pos(target) - start).limit_length(minf(budget, maxf(0.0, distance - C.MELEE_RANGE + 0.05)))
	_place(monster, start + offset)
	if pos(monster).distance_to(pos(target)) > C.MELEE_RANGE:
		_log(state, "守廊兽压低身体，向最近的旅人逼近。")
		return
	var attrs := {}
	for name in C.ATTRIBUTES:
		attrs[name] = C.BASE_ATTR
	var result := _roll(state, {"attrs": attrs}, "melee", monster.weapon, 0.0)
	var impact := _impact(result, dc, C.PLAYER_ARMOR)
	if impact > 0:
		_injure(target, impact)
		_log(state, "守廊兽击中旅人 %s，体力与精神上限受损%s。" % [_number_label(target), "，已濒死" if critical(target) else ""])
	else:
		_log(state, "守廊兽攻击旅人 %s，未能奏效（%d / %d）。" % [_number_label(target), result, dc])

static func _number_label(p: Dictionary) -> String:
	return "%02d" % (int(p.slot) + 1)

static func _injure(p: Dictionary, impact: int) -> void:
	p.s_max = maxf(0.0, float(p.s_max) - C.INJURY_S[0] - C.INJURY_S[1] * impact)
	p.m_max = maxf(0.0, float(p.m_max) - C.INJURY_M[0] - C.INJURY_M[1] * impact)
	p.s = minf(float(p.s), float(p.s_max))
	p.m = minf(float(p.m), float(p.m_max))

static func _draw_mana(state: Dictionary, amount: float, seconds: float) -> bool:
	var source: Dictionary = state.mana[state.area]
	if amount > minf(float(source.amount), minf(float(source.density) * C.MANA_DRAW_AREA, C.THROUGHPUT) * seconds):
		return false
	source.amount -= amount
	source.density = float(source.amount) / float(source.area)
	return true

static func _rescue(state: Dictionary, actor: String, p: Dictionary, id: Variant) -> String:
	var invalid := _available_action(state, actor)
	if not invalid.is_empty():
		return invalid
	if state.area != "dungeon" or not id is String or not state.players.has(id):
		return "没有可救援的队友。"
	var target: Dictionary = state.players[id]
	if not critical(target) or target.rescued or pos(target).distance_to(pos(p)) > C.RESCUE_RANGE or not _clear(state.area, pos(p), pos(target)):
		return "请靠近未获救的濒死队友。"
	if not _draw_mana(state, C.RESCUE_MANA, C.ROUND_SECONDS):
		return "当地 Mana 不足，暂时无法救援。"
	_spend_action(state, p)
	_place(target, point("dungeon", "exit") + Vector2(float(target.slot) * 0.4, 0))
	target.rescued = true
	_log(state, "旅人 %s 已传送至入口；伤势尚未治疗。" % _number_label(target))
	return ""

static func _check_failure(state: Dictionary) -> void:
	if state.area != "dungeon" or state.order.is_empty():
		return
	for p in state.players.values():
		if not critical(p):
			return
	var exploration_finished: bool = state.quest.status == "completed"
	if not exploration_finished:
		for key in ["monster", "evidence_found", "safe_route_open", "threat_defeated", "rng"]:
			state[key] = state.checkpoint[key]
		state.mana.dungeon = state.checkpoint.mana
		state.failed = true
	state.checkpoint = {}
	_close_battle(state)
	state.area = "town"
	for p in state.players.values():
		_place(p, point("town", "hospital") + Vector2(float(p.slot) * 0.55, 0))
		p.rescued = false
		p.resting = false
	_log(state, "全队已转送医院；本次探索所得已回滚，委托仍有效。" if state.failed else
		"全队已转送医院；已完成的委托和已提交证据仍然有效。")
