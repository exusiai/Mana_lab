extends RefCounted

const PARTY_LIMIT := 3
const SEED := 8147
const WORLD_RATE := 1.0
const ROUND_SECONDS := 6.0
const MOVE_SPEED := 6.0
const RUN_SPEED := 10.0
const MOVE_LIMIT := 6.0
const FREE_MOVE := 1.0
const MOVE_DT_MAX := 0.5
const TICK_DT_MAX := 1.0
const ALERT_RANGE := 8.0
const MELEE_RANGE := 1.5
const INTERACT_RANGE := 2.0
const BASE_ATTR := 10.0
const ATTR_POTENTIAL := 100.0
const TALENT_POINTS := 0
const GROWTH := 0.01
const TALENT_FACTOR := 1.0
const WEIGHTS := {
	"melee": {"strength": 0.7, "agility": 0.3},
	"shoot": {"strength": 0.2, "agility": 0.8},
	"observe": {"perception": 0.8, "agility": 0.2},
	"cast": {"intellect": 0.7, "perception": 0.3},
	"negotiate": {"charm": 0.6, "perception": 0.4},
}
const ATTRIBUTES := ["strength", "agility", "constitution", "intellect",
	"perception", "will", "creativity", "charm"]
const ROLL_LOW := 0.6
const ROLL_HIGH := 1.4
const WEAPON_FLOOR := 4.0
const WEAPON_CEILING := 2.0
const WEAPON_THRESHOLD := 80.0
const SKILL_BONUS := 2.0
const SKILL_EFFICIENCY := 0.2
const DIFFICULTY := {"easy": 7, "normal": 10, "hard": 13}
const BASE_RESOURCE := 10.0
const RESOURCE_PER_ATTR := 5.0
const REGEN_S := 0.2
const REGEN_M := 0.1
const REST_FACTOR := 2.0
const MOVE_COST := 0.0
const RUN_COST := 0.5
const INTERACT_COST := 2.0
const COST_PRECISION := 10.0
const DEFENSE_DC := int(DIFFICULTY.normal)
const MONSTER_DEFENSE_DC := int(DIFFICULTY.normal)
const PLAYER_ARMOR := 0
const MONSTER_MAX_HP := 12.0
const MONSTER_DAMAGE := [12, 2]
const LEG_PENALTY := 0.5
const ATTACK_LIMB_PENALTY := 2
const DISABLED_PARTS := ["left_leg", "right_leg"]
const PARTS := {
	"body": {"name": "躯干", "dc": 0, "armor": 0, "lethal": 5, "function": "core"},
	"head": {"name": "头部", "dc": 2, "armor": 0, "lethal": 3, "function": "sense"},
	"left_leg": {"name": "左腿", "dc": 1, "armor": 0, "lethal": null, "function": "move"},
	"right_leg": {"name": "右腿", "dc": 1, "armor": 0, "lethal": null, "function": "move"},
	"claw": {"name": "前爪", "dc": 1, "armor": 0, "lethal": null, "function": "attack"},
}
const AREA_DENSITY := {"town": 10.0, "dungeon": 15.0, "dungeon_deep": 30.0,
	"autumn_path": 12.0, "giant_path": 14.0, "giant_valley": 16.0, "white_manor": 11.0}
const MANA_DRAW_AREA := 1.0
const THROUGHPUT := 10.0
const RESCUE_MANA := 25.0
const RESCUE_RANGE := 2.0
const SPELL := {
	"name": "牵风式", "range": 4.5, "part": "body", "mana": 5.0, "mental": 5.0,
	"duration": 1.0, "knowledge": "motion", "phase": "motion", "sources": ["environment"],
	"target": "monster", "target_count": 1, "precision": 1.0, "intensity": 1.0, "control": 10.0,
}
const GROWTH_QUALITY := {"melee": 1.0, "cast": 1.0, "observe": 0.5}
const QUEST := {
	"title": "失声的回廊",
	"issuer": "维斯佩尔 · 行旅协会",
	"brief": "采集队至今未归。回廊只传回一阵奇怪的低鸣，谁也没看清里头的东西。带回调查记录，并设法让后队安全通过。",
	"all": ["evidence_found"], "any": ["threat_defeated", "safe_route_open"],
}
const NPC_DIALOGUE := "维斯佩尔：" + QUEST.brief
const QUEST_TRANSITIONS := {
	"unaccepted": ["active", "expired", "resolved_by_others"],
	"active": ["completed", "failed", "expired", "resolved_by_others"],
}
const ENDING := {"show": 4.0, "fade": 2.0, "title": 3.0}

# P1 uses backpack slots and merchant markup; storage and resale remain reserved.
const INVENTORY := {"capacity": 12, "stack": 10, "equipment_stack": 1, "burden": 0.5,
	"storage": 48, "deposit_mana": 5, "deposit_range": 2.0}
const ECONOMY := {"copper_per_silver": 1000, "copper_per_gold": 1000000, "markup": 0.10, "markdown": 0.10}
const STARTING_COPPER := 66

static func quote_copper(price: int, merchant_sells: bool) -> int:
	var rate: float = 1.0 + ECONOMY.markup if merchant_sells else 1.0 - ECONOMY.markdown
	return floori(price * rate + 0.5)
