extends SceneTree

const R = preload("res://game/rules.gd")
const C = preload("res://game/config.gd")
const I = preload("res://game/inventory.gd")

const BUY_SPEAR := {"kind": "buy", "shop": "blacksmith", "item": "iron_spear"}
const BUY_VIGOR := {"kind": "buy", "shop": "apothecary", "item": "vigor_draught"}
const PICK_GEM := {"kind": "interact", "point": "gem"}
const PICK_CHEST := {"kind": "interact", "point": "chest"}
const OPEN_CHEST := {"kind": "use", "item": "sealed_chest"}
const DOWN := {"kind": "travel", "point": "stairs"}
const EXIT := {"kind": "travel", "point": "exit"}

var failures := 0
var checks := 0

func _initialize() -> void:
	_trade_and_equipment()
	_potions()
	_pickup_and_capacity()
	_deep_and_rollback()
	_movement_cost()
	print("Manalab inventory and movement rules: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func _check(value: bool, description: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(description)

func _act(s: Dictionary, a: Dictionary) -> Dictionary:
	var result := R.apply(s, "a", a, true)
	if not result.has("state"):
		_check(false, "%s @ %s: %s" % [a, s.area, result.error])
		return s
	return result.state

func _rejected(s: Dictionary, a: Dictionary, offline := true) -> bool:
	return not R.apply(s, "a", a, offline).has("state")

func _at(s: Dictionary, xy: Vector2) -> Dictionary:
	s.players.a.x = xy.x
	s.players.a.y = xy.y
	return s

func _near(s: Dictionary, id: String) -> Dictionary:
	return _at(s, R.point(s.area, id))

func _enter(s: Dictionary) -> Dictionary:
	if s.quest.status == "unaccepted":
		s = _act(_near(s, "npc"), {"kind": "interact", "point": "npc"})
	return _act(_near(s, "exit"), {"kind": "travel"})

func _trade_and_equipment() -> void:
	var s := R.initial(["a"])
	var price := C.quote_copper(I.ITEMS.iron_spear.price, true)
	_check(s.players.a.weapon == I.DEFAULT_WEAPON and s.players.a.inventory.is_empty(), "default weapon is equipped outside the backpack")
	_check(_rejected(s, BUY_SPEAR), "buying requires proximity")
	_near(s, "blacksmith")
	_check(_rejected(s, BUY_SPEAR, false), "online buying is blocked even within range")
	_check(_rejected(s, {"kind": "buy", "shop": "blacksmith", "item": "wound_salve"}), "shop stock gates purchases")
	s.players.a.copper = price - 1
	_check(_rejected(s, BUY_SPEAR) and s.players.a.inventory.is_empty(), "one copper short cannot buy")
	s.players.a.copper = price
	var original := s
	s = _act(s, BUY_SPEAR)
	_check(s.players.a.copper is int and s.players.a.copper == 0 and s.players.a.inventory == {"iron_spear": 1}
		and original.players.a.copper == price, "exact-price purchase debits integer copper and does not mutate input")
	var equip := {"kind": "equip", "item": "iron_spear"}
	var attrs: Dictionary = s.players.a.attrs.duplicate()
	_check(_rejected(s, equip, false), "online equipping is blocked")
	s = _act(s, equip)
	_check(s.players.a.weapon == "iron_spear" and s.players.a.attrs == attrs and s.players.a.inventory.iron_spear == 1,
		"equipping uses an owned weapon and does not add attributes or copies")
	s = _enter(s)
	_at(s, Vector2(s.monster.x, s.monster.y + 2.0))
	s.battle.active = true
	s.battle.actor = "a"
	var short := s.duplicate(true)
	short.players.a.weapon = I.DEFAULT_WEAPON
	var attack := {"kind": "attack", "part": "left_leg"}
	_check(_rejected(short, attack), "short blade cannot attack at two meters")
	s.players.a.s = 0.0
	s = _act(s, attack)
	_check(s.players.a.s == 0.0 and s.battle.acted, "spear reaches the target without consuming stamina")

func _potions() -> void:
	var s := R.initial(["a"])
	_near(s, "apothecary")
	s = _act(s, BUY_VIGOR)
	s = _act(s, {"kind": "buy", "shop": "apothecary", "item": "wound_salve"})
	var p: Dictionary = s.players.a
	var vigor := {"kind": "use", "item": "vigor_draught"}
	var salve := {"kind": "use", "item": "wound_salve"}
	_check(_rejected(s, vigor) and _rejected(s, salve), "unnecessary medicine is not wasted")
	p.s_max = 30.0
	p.m_max = 42.0
	p.s = 17.0
	p.m = 20.0
	p.hp = 20.0
	s = _act(s, vigor)
	p = s.players.a
	_check(p.s == 30.0 and p.m == 32.0 and p.s_max == 30.0 and p.m_max == 42.0
		and not p.inventory.has("vigor_draught"), "vigor only restores current values within injured caps")
	s = _act(s, salve)
	p = s.players.a
	_check(p.s == 30.0 and p.m == 32.0 and p.hp == 36.0 and p.inventory.is_empty(),
		"salve restores health without altering stamina or spirit")

func _pickup_and_capacity() -> void:
	var s := R.initial(["a"])
	var full := C.INVENTORY.capacity * C.INVENTORY.stack
	s.players.a.inventory = {"deep_gem": full}
	_near(s, "blacksmith")
	var copper: int = s.players.a.copper
	_check(_rejected(s, BUY_SPEAR) and s.players.a.copper == copper, "full backpack refuses purchase without charging")
	s = _enter(s)
	_at(s, Vector2.ZERO)
	_check(_rejected(s, PICK_GEM), "pickup requires reach")
	_near(s, "gem")
	_check(_rejected(s, PICK_GEM, false), "online loot interactions are blocked")
	_check(_rejected(s, PICK_GEM) and not s.loot.dungeon.gem, "full backpack refuses pickup without consuming ground loot")
	s.players.a.inventory = {"wind_gem": full - 1}
	s = _act(s, PICK_GEM)
	_check(s.loot.dungeon.gem and s.players.a.inventory.wind_gem == full and I.slots_used(s.players.a.inventory) == 12,
		"compatible pickup fills an existing partial stack even at twelve occupied slots")
	_check(_rejected(s, PICK_GEM), "ground gem cannot be picked up twice")
	_near(s, "chest")
	_check(_rejected(s, PICK_CHEST), "chest pickup also needs a free slot")
	s.players.a.inventory = {"wind_gem": full - C.INVENTORY.stack}
	s = _act(s, PICK_CHEST)
	_check(_rejected(s, PICK_CHEST) and s.loot.dungeon.chest, "ground chest also disappears exactly once")
	s = _act(s, OPEN_CHEST)
	_check(s.players.a.copper is int and s.players.a.copper == copper + I.ITEMS.sealed_chest.copper
		and s.players.a.inventory.vigor_draught == 1 and _rejected(s, OPEN_CHEST),
		"opening a chest replaces its last slot with the reward and credits integer copper exactly once")

func _deep_and_rollback() -> void:
	var s := _act(_near(R.initial(["a"]), "blacksmith"), BUY_SPEAR)
	s = _enter(s)
	_check(_rejected(s, DOWN), "second floor requires approaching stairs")
	s = _act(_near(s, "chest"), PICK_CHEST)
	s = _act(_near(s, "exit"), EXIT)
	_check(s.area == "town" and s.loot.dungeon.chest and s.players.a.inventory.sealed_chest == 1, "unopened chest persists on a normal return")
	var baseline: Dictionary = s.duplicate(true)
	s = _enter(s)
	s = _act(s, OPEN_CHEST)
	s = _act(s, {"kind": "equip", "item": "iron_spear"})
	s = _act(_near(s, "gem"), PICK_GEM)
	_near(s, "stairs")
	_check(_rejected(s, DOWN, false), "online cannot enter the second floor")
	s = _act(s, DOWN)
	_check(s.area == "dungeon_deep" and s.mana.dungeon_deep.density > s.mana.dungeon.density
		and s.quest.status == "active" and not s.ending and not s.battle.active, "deep Mana is independent; the P0 quest and encounter stay upstairs")
	_check(_rejected(s, {"kind": "interact", "point": "anomaly"}), "deep floor has no P0 ending trigger")
	s = _act(_near(s, "gem_deep"), {"kind": "interact", "point": "gem_deep"})
	s = _act(_near(s, "chest_deep"), {"kind": "interact", "point": "chest_deep"})
	s = _act(s, {"kind": "use", "item": "deep_chest"})
	s = _act(_near(s, "exit"), EXIT)
	_check(s.area == "dungeon" and R.can_reach(s, s.players.a, "stairs") and s.loot.dungeon_deep.chest_deep
		and s.players.a.inventory.deep_gem == 1 and s.players.a.inventory.wound_salve == 1
		and s.players.a.copper == baseline.players.a.copper + I.ITEMS.sealed_chest.copper + I.ITEMS.deep_chest.copper,
		"deep exit brings loot and wallet back to the first-floor stairs")
	var returned := _act(_near(s.duplicate(true), "exit"), EXIT)
	returned = _enter(returned)
	returned = _act(_near(returned, "stairs"), DOWN)
	_check(returned.loot == s.loot and returned.players.a.inventory == s.players.a.inventory
		and returned.players.a.weapon == s.players.a.weapon and returned.players.a.copper == s.players.a.copper
		and _rejected(_near(returned, "gem_deep"), {"kind": "interact", "point": "gem_deep"}),
		"normal town round-trip retains both floors' loot, equipment, pack and wallet")
	_at(s, Vector2(s.monster.x, s.monster.y + 1.0))
	s.battle.active = true
	s.battle.actor = "a"
	s.players.a.hp = 1.0
	for turn in 12:
		s = _act(s, {"kind": "end_turn"})
		if s.failed:
			break
	var p: Dictionary = s.players.a
	_check(s.failed and s.area == "town" and s.quest.status == baseline.quest.status and R.critical(p),
		"defeat returns to hospital with injuries and preserves the active quest")
	_check(s.loot == baseline.loot and p.inventory == baseline.players.a.inventory
		and p.weapon == baseline.players.a.weapon and p.copper == baseline.players.a.copper,
		"failure restores unopened persistent chest, previously bought spear once, original equipped weapon, wallet and both floors")
	s = _act(s, {"kind": "retry"})
	s = _act(_near(s, "hospital"), {"kind": "interact", "point": "hospital"})
	s = _enter(s)
	_check(_rejected(_near(s, "chest"), PICK_CHEST) and not _rejected(_near(s, "gem"), PICK_GEM),
		"retry permits rolled-back pickups, but never duplicates loot from the earlier completed visit")

func _movement_cost() -> void:
	for count in [0, 11]:
		var s := R.initial(["a"])
		if count:
			s.players.a.inventory = {"vigor_draught": count}
		var burden := 1.0 + (C.INVENTORY.burden * 2 / C.INVENTORY.capacity if count else 0.0)
		var start := R.pos(s.players.a)
		var walk := {"kind": "move", "dx": 0.0, "dy": -1.0, "dt": 0.5}
		var whole := _act(s, walk)
		var split := s
		walk.dt = 0.05
		for step in 10:
			split = _act(split, walk)
		var run := walk.duplicate()
		run.running = true
		run.dy = -0.6
		run.dt = 0.5
		var ran := _act(s, run)
		var split_run := s
		run.dt = 0.1
		for step in 5:
			split_run = _act(split_run, run)
		_check(is_equal_approx(R.pos(whole.players.a).distance_to(start), 3.0)
			and is_equal_approx(R.pos(split.players.a).distance_to(start), 3.0)
			and is_equal_approx(R.pos(ran.players.a).distance_to(start), 3.0)
			and is_equal_approx(R.pos(split_run.players.a).distance_to(start), 3.0),
			"walk and analog run at the same speed cover three meters regardless of slicing")
		var walk_cost: float = s.players.a.s - whole.players.a.s
		var split_cost: float = s.players.a.s - split.players.a.s
		var run_cost: float = s.players.a.s - ran.players.a.s
		_check(is_zero_approx(walk_cost) and is_equal_approx(walk_cost, split_cost)
			and is_equal_approx(run_cost, 1.5 * burden) and is_equal_approx(run_cost, s.players.a.s - split_run.players.a.s),
			"walking is free; running costs 0.5 S/m with burden, independently of slicing")
	var tired := R.initial(["a"])
	tired.players.a.s = 0.25
	_check(not _rejected(tired, {"kind": "move", "dx": 0, "dy": -1, "dt": 0.5})
		and _rejected(tired, {"kind": "move", "dx": 0, "dy": -1, "dt": 0.5, "running": true}),
		"exhausted explorers can walk but cannot overdraw stamina by running")
