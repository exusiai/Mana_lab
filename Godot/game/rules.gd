extends RefCounted

const C = preload("res://game/config.gd")
const L = preload("res://world/layout.gd")
const I = preload("res://game/inventory.gd")

static func initial(ids: Array) -> Dictionary:
	var state := {
		"area": "town", "players": {}, "order": [], "time": 0.0, "rng": C.SEED,
		"mana": {"town": _area_mana("town"), "dungeon": _area_mana("dungeon"),
			"dungeon_deep": _area_mana("dungeon_deep")},
		"loot": I.initial_loot(),
		"trail_monsters": {},
		"monster": _new_monster(), "battle": _empty_battle(),
		"quest": {"status": "unaccepted", "result": ""},
		"evidence_found": false, "safe_route_open": false, "threat_defeated": false,
		"ending": false, "failed": false, "attempt": 1, "checkpoint": {},
		"log": ["欢迎来到闻风镇。去中央广场找维斯佩尔，领取协会委托。"],
	}
	for area in L.TRAILS:
		state.mana[area] = _area_mana(area)
		state.trail_monsters[area] = _new_monster(L.TRAIL_MONSTERS[area])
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
	var enemy_action := ""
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
				"travel": error = _travel(next, p, action.get("point", "exit"), offline)
				"attack", "cast": error = _attack(next, actor, p, kind, action.get("part", "body"), offline)
				"buy", "equip", "use":
					if offline:
						error = _item_action(next, actor, p, kind, action)
					else:
						error = "背包与交易仅在离线旅程可用。"
				"rescue": error = _rescue(next, actor, p, action.get("target"))
				"end_turn":
					if next.battle.active and next.battle.actor == actor:
						enemy_action = _next_turn(next, next.order.find(actor) + 1)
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
	return {"state": next, "error": "", "enemy_action": enemy_action}

static func critical(player: Dictionary) -> bool:
	return player.hp <= 0.0

static func pos(entity: Dictionary) -> Vector2:
	return Vector2(entity.x, entity.y)

static func point(area: String, id: String) -> Vector2:
	var xy: Array = L.POINTS[area][id]
	return Vector2(xy[0], xy[1])

static func can_reach(state: Dictionary, p: Dictionary, id: String) -> bool:
	return L.POINTS[state.area].has(id) and _near_point(state, p, id)

static func melee_range(p: Dictionary) -> float:
	return _weapon(p).reach

static func _weapon(p: Dictionary) -> Dictionary:
	return I.ITEMS.get(p.weapon, I.ITEMS[I.DEFAULT_WEAPON])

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

static func _new_monster(at: Array = L.MONSTER) -> Dictionary:
	return {"x": at[0], "y": at[1], "hp": C.MONSTER_MAX_HP, "hp_max": C.MONSTER_MAX_HP,
		"limited": {}, "dead": false, "disabled": false,
		"alert": true, "weapon": 0.0}

static func active_monster(state: Dictionary) -> Dictionary:
	return state.trail_monsters[state.area] if state.area in L.TRAILS else state.monster

static func monster_name(area: String) -> String:
	return "林地小兽" if area in L.TRAILS else "守廊兽"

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
		"talent_points": C.TALENT_POINTS, "weapon": I.DEFAULT_WEAPON, "skills": {}, "knowledge": [C.SPELL.knowledge],
		"inventory": {}, "copper": C.STARTING_COPPER,
		"hp": cap, "hp_max": cap, "s": cap, "m": cap, "s_max": cap, "m_max": cap, "s_base": cap, "m_base": cap,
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
	var burden := I.stamina_multiplier(p.inventory) if offline else 1.0
	# Rounding each movement request would make short input steps cost more per meter.
	var cost := traveled * (C.RUN_COST if running else C.MOVE_COST) * burden
	if cost > float(p.s) + 0.00001:
		return "体力不足，停止奔跑或休息。"
	if traveled <= 0.00001:
		return "前方不能通行。"
	_place(p, cursor)
	p.s = maxf(0.0, float(p.s) - cost)
	p.resting = false
	if battle.active:
		battle.moved = minf(C.MOVE_LIMIT, float(battle.moved) + traveled)
		if not _engaged(state):
			_close_battle(state)
			_log(state, "队伍脱离了%s的警戒范围。" % monster_name(state.area) if state.area in L.TRAILS
				else "队伍脱离了遗迹生物的警戒范围。")
	elif enters_battle:
		_start_battle(state)
	return ""

static func _cost(amount: float, proficiency: float = 0.0) -> float:
	return ceilf(amount * (1.0 - C.SKILL_EFFICIENCY * proficiency / 100.0) * C.COST_PRECISION - 0.000001) / C.COST_PRECISION

static func _alerts(state: Dictionary, xy: Vector2) -> bool:
	if state.area != "dungeon" and state.area not in L.TRAILS:
		return false
	var monster := active_monster(state)
	return not monster.dead and not monster.disabled and (state.area != "dungeon" or not state.threat_defeated) \
		and bool(monster.alert) and xy.distance_to(pos(monster)) <= C.ALERT_RANGE \
		and _clear(state.area, xy, pos(monster))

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
	_log(state, "%s发出警告。遭遇开始，队员按顺序行动。" % monster_name(state.area))
	_next_turn(state, 0)

static func _close_battle(state: Dictionary) -> void:
	state.battle = _empty_battle()

static func _next_turn(state: Dictionary, start_index: int) -> String:
	if not state.battle.active:
		return ""
	for i in range(start_index, state.order.size()):
		var id: String = state.order[i]
		if not critical(state.players[id]):
			_set_turn(state, id)
			return ""
	var enemy_action := _enemy_turn(state)
	_advance_time(state, C.ROUND_SECONDS)
	_check_failure(state)
	if not state.battle.active:
		return enemy_action
	if not _engaged(state):
		_close_battle(state)
		_log(state, "守廊兽不再追击，恢复自由探索。")
		return enemy_action
	state.battle.round += 1
	for id in state.order:
		if not critical(state.players[id]):
			_set_turn(state, id)
			return enemy_action
	return enemy_action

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
	if not id is String or not L.POINTS[state.area].has(id) or id in ["exit", "stairs", "trail", "onward"]:
		return "这里没有这个交互目标。"
	if not _near_point(state, p, id):
		return "请走到目标两米内，且中间不能隔墙。"
	var invalid := _available_action(state, actor)
	if not invalid.is_empty():
		return invalid
	match id:
		"gem", "chest", "gem_deep", "chest_deep", "trail_chest":
			if not offline:
				return "额外战利品仅在离线旅程可拾取。"
			var picked: Dictionary = state.loot[state.area]
			if picked[id]:
				return "这里的物品已经取走。"
			var item_id: String = I.PICKUPS[state.area][id]
			if not I.add(p.inventory, item_id):
				return "背包空间不足。"
			picked[id] = true
			_spend_action(state, p)
			_log(state, "拾取了%s。" % I.ITEMS[item_id].name)
		"blacksmith", "apothecary":
			if not offline:
				return "商店仅在离线旅程营业。"
		"npc":
			if state.quest.status != "unaccepted":
				return C.NPC_DIALOGUE
			_set_quest_status(state, "active")
			_log(state, "已接取协会委托：%s。" % C.QUEST.title if offline else C.NPC_DIALOGUE)
			_record_quest(state)
		"hospital":
			if p.hp >= p.hp_max and p.s_max == p.s_base and p.m_max == p.m_base:
				return "医生：你的生命已恢复。休息可以恢复体力与精神。"
			p.hp = p.hp_max
			p.s_max = p.s_base
			p.m_max = p.m_base
			p.rescued = false
			_log(state, "旅人 %s 的生命已恢复，现有体力与精神不变。" % _number_label(p))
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

static func _item_action(state: Dictionary, actor: String, p: Dictionary, kind: String, action: Dictionary) -> String:
	var id = action.get("item")
	if not id is String or not I.ITEMS.has(id):
		return "没有这个物品。"
	var item: Dictionary = I.ITEMS[id]
	match kind:
		"buy":
			var shop = action.get("shop")
			if not shop is String or not I.SHOPS.get(shop, []).has(id):
				return "该商店不卖此物。"
			if state.area != "town" or not can_reach(state, p, shop):
				return "请走到商人两米内，且中间不能隔墙。"
			var price := C.quote_copper(item.price, true)
			if int(p.copper) < price:
				return "铜币不足。"
			if not I.add(p.inventory, id):
				return "背包空间不足。"
			p.copper = int(p.copper) - price
			_log(state, "支付 %d 铜币，购得%s。" % [price, item.name])
		"equip":
			if state.battle.active:
				return "遭遇中不能更换装备。"
			if item.kind != "weapon" or (id != I.DEFAULT_WEAPON and int(p.inventory.get(id, 0)) == 0):
				return "没有可装备的这件武器。"
			p.weapon = id
			_log(state, "已装备%s。" % item.name)
		"use":
			if int(p.inventory.get(id, 0)) == 0:
				return "背包里没有这个物品。"
			var invalid := _available_action(state, actor)
			if not invalid.is_empty():
				return invalid
			match item.kind:
				"chest":
					I.remove_one(p.inventory, id)
					for reward in item.contents:
						if not I.add(p.inventory, reward, item.contents[reward]):
							return "背包空间不足，无法取出箱内物品。"
					p.copper = int(p.copper) + int(item.copper)
					_log(state, "打开%s，取出内藏的物品和 %d 铜币。" % [item.name, item.copper])
				"potion":
					if item.has("heal_hp"):
						if p.hp >= p.hp_max:
							return "生命已满，无需治疗。"
						p.hp = minf(p.hp_max, p.hp + item.heal_hp)
						_log(state, "使用%s：恢复了生命。" % item.name)
					else:
						if p.s >= p.s_max and p.m >= p.m_max:
							return "当前体力与精神均已充足。"
						p.s = minf(p.s_max, p.s + item.restore_s)
						p.m = minf(p.m_max, p.m + item.restore_m)
						_log(state, "使用%s：恢复了现量，体力与精神上限不变。" % item.name)
					I.remove_one(p.inventory, id)
				_:
					return "此物不可直接使用。"
			_spend_action(state, p)
	return ""

static func _record_quest(state: Dictionary) -> void:
	if task_ready(state) and _set_quest_status(state, "completed", "combat" if state.threat_defeated else "safe_route"):
		_log(state, "委托已完成：调查有据，通路已安全。可以继续记录深处的异常。")

static func _team_at_entrance(state: Dictionary) -> bool:
	for p in state.players.values():
		if not critical(p) and not _near_point(state, p, "exit"):
			return false
	return true

static func _travel(state: Dictionary, p: Dictionary, id: Variant, offline: bool) -> String:
	if state.battle.active:
		return "必须先脱离回合遭遇。"
	var from: String = state.area
	if id is String and not L.trail_destination(from, id).is_empty():
		return _travel_trail(state, p, id) if offline else "林间小径仅在离线旅程可探索。"
	if not id is String or id not in ["exit", "stairs"] or not L.POINTS[from].has(id):
		return "这里没有这个出口。"
	if not offline and (id == "stairs" or from == "dungeon_deep"):
		return "深层回廊仅在离线旅程可探索。"
	var near := _near_point(state, p, id)
	if critical(p) and from != "town" and id == "exit":
		for other in state.players.values():
			near = near or (not critical(other) and _near_point(state, other, id))
	if not near:
		return "请先靠近区域出口。"
	if from == "town":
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
		if offline:
			var packs := {}
			for member in state.players.values():
				packs[member.id] = {"inventory": member.inventory.duplicate(true),
					"copper": member.copper, "weapon": member.weapon}
			state.checkpoint.merge({"packs": packs, "loot": state.loot.duplicate(true),
				"deep_mana": state.mana.dungeon_deep.duplicate(true)})
		state.area = "dungeon"
		_log(state, "进入失声回廊。西侧有机关，东侧传来了野兽的声音。")
	else:
		for member in state.players.values():
			if critical(member) and (id == "stairs" or (not member.rescued and not _near_point(state, member, id))):
				return "还有濒死队友留在遗迹内，先将其救到入口。"
		if id == "stairs":
			state.area = "dungeon_deep"
			_log(state, "进入深层回廊。这里的 Mana 浓度明显更高。")
		elif from == "dungeon_deep":
			state.area = "dungeon"
			_log(state, "沿楼梯返回失声回廊。")
		else:
			state.area = "town"
			state.checkpoint = {}
			_log(state, "返回闻风镇。遗迹的探索进度已保留。")
	for member in state.players.values():
		_spawn_player(member, state.area)
		if from == "dungeon_deep":
			_place(member, point("dungeon", "stairs") + Vector2(float(member.slot) * 0.4, 0))
		elif state.area == "town" and critical(member):
			_place(member, point("town", "hospital") + Vector2(float(member.slot) * 0.55, 0))
	return ""

static func _travel_trail(state: Dictionary, p: Dictionary, id: String) -> String:
	var from: String = state.area
	var near := _near_point(state, p, id)
	if not near and critical(p) and id == "exit":
		for other in state.players.values():
			near = near or (not critical(other) and _near_point(state, other, id))
	if not near:
		return "请先靠近区域出口。"
	for member in state.players.values():
		if critical(member) and (id != "exit" or (not member.rescued and not _near_point(state, member, id))):
			return "还有濒死队友，请先救援或治疗。"
	var destination := L.trail_destination(from, id)
	state.area = destination
	for member in state.players.values():
		_spawn_player(member, destination)
		var offset := Vector2(float(member.slot) * 0.55, 0)
		if destination == "town":
			_place(member, point("town", "hospital" if critical(member) else "trail") + offset + (
				Vector2.ZERO if critical(member) else Vector2(0, -3)))
		elif id == "exit":
			_place(member, point(destination, "onward") + Vector2(0, 3) + offset)
	_log(state, "抵达%s。" % L.AREA_NAMES[destination])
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

static func _attack(state: Dictionary, actor: String, p: Dictionary, kind: String, raw_part: Variant, offline: bool) -> String:
	if not state.battle.active:
		return "没有可以攻击的遭遇目标。"
	var invalid := _available_action(state, actor)
	if not invalid.is_empty():
		return invalid
	var is_spell := kind == "cast"
	var part_id = C.SPELL.part if is_spell else raw_part
	if not part_id is String or not C.PARTS.has(part_id):
		return "无效的攻击部位。"
	var monster := active_monster(state)
	var name := monster_name(state.area)
	var target := pos(monster)
	var weapon := _weapon(p)
	var reach: float = C.SPELL.range if is_spell else melee_range(p)
	if pos(p).distance_to(target) > reach or not _clear(state.area, pos(p), target):
		return "目标超出距离，或被障碍遮挡。"
	var proficiency := clampf(float(p.skills.get(kind, 0.0)), 0.0, 100.0)
	if is_spell:
		var cost := _cost(C.SPELL.mental, proficiency)
		if C.SPELL.knowledge not in p.knowledge or not C.SPELL.sources.has("environment") or p.attrs.intellect < C.SPELL.control:
			return "术式知识、供能来源或控制能力不足。"
		if p.m < cost or not _draw_mana(state, C.SPELL.mana, C.SPELL.duration):
			return "精神力、可用 Mana 或吞吐不足。"
		p.m -= cost
	_spend_action(state, p)
	var part: Dictionary = C.PARTS[part_id]
	var action_type := "cast" if is_spell else "melee"
	var familiarity := float(p.weapon) if not is_spell and _number(p.weapon) else 0.0
	var roll := _roll(state, p, action_type, familiarity, proficiency)
	var dc := C.MONSTER_DEFENSE_DC + int(part.dc) - (2 if state.area in L.TRAILS else 0)
	var armor := int(part.armor) if is_spell else maxi(0, int(part.armor) - int(weapon.armor_piercing))
	var impact := _impact(roll, dc, armor)
	if is_spell:
		impact = floori(float(impact) * float(C.SPELL.intensity))
	_log(state, "%s · %s：判定 %d / %d。" % [C.SPELL.name if is_spell else weapon.name, part.name, roll, dc])
	_train(p, action_type, str(part_id))
	if impact <= 0:
		_log(state, "%s避开了攻击或防住了冲击。" % name)
		return ""
	monster.hp = maxf(0.0, float(monster.hp) - impact)
	monster.limited[part_id] = true
	_log(state, "%s的%s受限，受到%d点伤害（生命 %.0f/%.0f）。" % [
		name, part.name, impact, float(monster.hp), float(monster.hp_max)])
	if monster.hp <= 0.0 or (part.lethal != null and impact >= int(part.lethal)):
		monster.dead = true
		_finish_threat(state, "%s倒下，不再构成威胁。" % name)
	elif _monster_disabled(monster):
		monster.disabled = true
		_finish_threat(state, "%s双腿失能，已无法追击。" % name)
	else:
		_log(state, "%s的%s受限。" % [name, part.name])
	return ""

static func _monster_disabled(monster: Dictionary) -> bool:
	for part in C.DISABLED_PARTS:
		if not monster.limited.has(part):
			return false
	return not C.DISABLED_PARTS.is_empty()

static func _impact(result: int, dc: int, armor: int) -> int:
	return 0 if result < dc else maxi(0, 1 + result - dc - armor)

static func _finish_threat(state: Dictionary, message: String) -> void:
	_close_battle(state)
	_log(state, message)
	if state.area == "dungeon":
		state.threat_defeated = true
		_record_quest(state)

static func _enemy_turn(state: Dictionary) -> String:
	var monster := active_monster(state)
	var name := monster_name(state.area)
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
		return ""
	var outdoors: bool = state.area in L.TRAILS
	var budget := C.MOVE_LIMIT * (0.65 if outdoors else 1.0)
	var dc := C.DEFENSE_DC + (2 if outdoors else 0)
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
		_log(state, "%s压低身体，向最近的旅人逼近。" % name)
		return "move"
	var attrs := {}
	for attribute in C.ATTRIBUTES:
		attrs[attribute] = C.BASE_ATTR
	var result := _roll(state, {"attrs": attrs}, "melee", monster.weapon, 0.0)
	var impact := _impact(result, dc, C.PLAYER_ARMOR)
	if impact > 0:
		target.hp = maxf(0.0, float(target.hp) - C.MONSTER_DAMAGE[0] - C.MONSTER_DAMAGE[1] * impact)
		_log(state, "%s击中旅人 %s，生命受损%s。" % [name, _number_label(target), "，已濒死" if critical(target) else ""])
	else:
		_log(state, "%s攻击旅人 %s，未能奏效（%d / %d）。" % [name, _number_label(target), result, dc])
	return "attack"

static func _number_label(p: Dictionary) -> String:
	return "%02d" % (int(p.slot) + 1)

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
	if state.area == "town" or not id is String or not state.players.has(id):
		return "没有可救援的队友。"
	var target: Dictionary = state.players[id]
	if not critical(target) or target.rescued or pos(target).distance_to(pos(p)) > C.RESCUE_RANGE or not _clear(state.area, pos(p), pos(target)):
		return "请靠近未获救的濒死队友。"
	if not _draw_mana(state, C.RESCUE_MANA, C.ROUND_SECONDS):
		return "当地 Mana 不足，暂时无法救援。"
	_spend_action(state, p)
	_place(target, point(state.area, "exit") + Vector2(float(target.slot) * 0.4, 0))
	target.rescued = true
	_log(state, "旅人 %s 已传送至入口；伤势尚未治疗。" % _number_label(target))
	return ""

static func _check_failure(state: Dictionary) -> void:
	if state.area == "town" or state.order.is_empty():
		return
	for p in state.players.values():
		if not critical(p):
			return
	var outdoors: bool = state.area in L.TRAILS
	var exploration_finished: bool = state.quest.status == "completed"
	var checkpoint: Dictionary = state.checkpoint
	if not exploration_finished and not checkpoint.is_empty():
		for key in ["monster", "evidence_found", "safe_route_open", "threat_defeated", "rng"]:
			state[key] = checkpoint[key]
		state.mana.dungeon = checkpoint.mana
		state.failed = true
	if checkpoint.has("packs"):
		state.loot = checkpoint.loot
		state.mana.dungeon_deep = checkpoint.deep_mana
		for id in state.players:
			if checkpoint.packs.has(id):
				state.players[id].merge(checkpoint.packs[id], true)
	state.checkpoint = {}
	_close_battle(state)
	state.area = "town"
	for p in state.players.values():
		_place(p, point("town", "hospital") + Vector2(float(p.slot) * 0.55, 0))
		p.rescued = false
		p.resting = false
	if outdoors:
		_log(state, "全队已转送医院；林间小径的探索进度已保留。")
	elif state.failed:
		_log(state, "全队已转送医院；本次探索所得已回滚，委托仍有效。")
	elif checkpoint.has("packs"):
		_log(state, "全队已转送医院；已完成的委托仍然有效，本次战利品已回滚。")
	else:
		_log(state, "全队已转送医院；已完成的委托和已提交证据仍然有效。")
