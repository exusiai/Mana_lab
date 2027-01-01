extends RefCounted

const C = preload("res://game/config.gd")

const DEFAULT_WEAPON := "traveler_blade"
const ITEMS := {
	"traveler_blade": {"name": "旅人短剑", "description": "初始装备。近战距离 1.5 米。", "price": 0,
		"kind": "weapon", "reach": C.MELEE_RANGE, "armor_piercing": 0},
	"iron_spear": {"name": "铁尖矛", "description": "长柄可攻击 2.5 米内的敌人，尖头穿透 1 点护甲。", "price": 50,
		"kind": "weapon", "reach": 2.5, "armor_piercing": 1},
	"vigor_draught": {"name": "醒神饮剂", "description": "恢复现有体力 18、精神 12；不能治疗伤势或提高上限。", "price": 10,
		"kind": "potion", "restore_s": 18.0, "restore_m": 12.0},
	"wound_salve": {"name": "愈伤药剂", "description": "恢复 16 点生命，不能用于濒死者。", "price": 20,
		"kind": "potion", "heal_hp": 16.0},
	"wind_gem": {"name": "凝风宝石", "description": "失声回廊中凝结的淡色晶石。", "price": 8, "kind": "gem"},
	"deep_gem": {"name": "深辉宝石", "description": "深层高浓度 Mana 留下的晶石。", "price": 18, "kind": "gem"},
	"sealed_chest": {"name": "封缄宝箱", "description": "拾取后可在背包打开，内有铜币与醒神饮剂。", "price": 0,
		"kind": "chest", "contents": {"vigor_draught": 1}, "copper": 30},
	"deep_chest": {"name": "深层宝箱", "description": "拾取后可在背包打开，内有铜币与愈伤药剂。", "price": 0,
		"kind": "chest", "contents": {"wound_salve": 1}, "copper": 60},
	"trail_chest": {"name": "小宝箱", "description": "拾取后可在背包打开，内有少量铜币与醒神饮剂。", "price": 0,
		"kind": "chest", "contents": {"vigor_draught": 1}, "copper": 15},
}
const SHOPS := {
	"blacksmith": ["iron_spear"],
	"apothecary": ["vigor_draught", "wound_salve"],
}
const PICKUPS := {
	"dungeon": {"gem": "wind_gem", "chest": "sealed_chest"},
	"dungeon_deep": {"gem_deep": "deep_gem", "chest_deep": "deep_chest"},
	"autumn_path": {"trail_chest": "trail_chest"},
	"giant_path": {"trail_chest": "trail_chest"},
	"giant_valley": {"trail_chest": "trail_chest"},
	"white_manor": {"trail_chest": "trail_chest"},
}

static func initial_loot() -> Dictionary:
	var loot := {}
	for area in PICKUPS:
		loot[area] = {}
		for id in PICKUPS[area]:
			loot[area][id] = false
	return loot

static func slots_used(bag: Dictionary) -> int:
	var slots := 0
	for id in bag:
		var kind: String = ITEMS.get(id, {}).get("kind", "")
		var stack: int = C.INVENTORY.equipment_stack if kind == "weapon" else C.INVENTORY.stack
		slots += ceili(float(bag[id]) / stack)
	return slots

static func add(bag: Dictionary, id: String, count := 1) -> bool:
	var previous := int(bag.get(id, 0))
	bag[id] = previous + count
	if slots_used(bag) <= C.INVENTORY.capacity:
		return true
	if previous == 0:
		bag.erase(id)
	else:
		bag[id] = previous
	return false

static func remove_one(bag: Dictionary, id: String) -> void:
	var remaining := int(bag[id]) - 1
	if remaining == 0:
		bag.erase(id)
	else:
		bag[id] = remaining

static func stamina_multiplier(bag: Dictionary) -> float:
	return 1.0 + C.INVENTORY.burden * slots_used(bag) / C.INVENTORY.capacity
