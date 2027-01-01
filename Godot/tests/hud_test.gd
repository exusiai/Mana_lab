extends SceneTree

const Hud = preload("res://game/hud.gd")
const R = preload("res://game/rules.gd")
const C = preload("res://game/config.gd")
const Inventory = preload("res://game/inventory.gd")

var failures := 0
var checks := 0
var received: Dictionary = {}

func _initialize() -> void:
	_run.call_deferred()

func _check(value: bool, description: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(description)

func _run() -> void:
	var hud := Hud.new()
	root.add_child(hud)
	hud.action_requested.connect(func(a): received = a)
	var state := R.initial(["a"])
	state.players.a.y = 1.0
	hud.refresh(state, "a", false, false, "", false)
	await process_frame
	hud.primary_action()
	_check(received == {"kind": "interact", "point": "npc"}, "nearby NPC exposes keyboard interaction")
	_check(hud.primary_button.get_global_rect().end.y <= hud.root.size.y, "lower controls remain inside viewport")
	_check(hud.atlas.get_global_rect().end.x <= hud.root.size.x, "map remains inside viewport")
	var mana_fill: StyleBoxFlat = hud.mana_bar.get_theme_stylebox("fill")
	var town_color := mana_fill.bg_color
	_check(hud.mana_density.text == "环境 Mana" and is_equal_approx(hud.mana_bar.ratio, 1.0 / 3.0),
		"town Mana has a unitless label and a shared color scale")
	state.mana.town.density = 0.0124
	hud.refresh(state, "a", false, false, "", false)
	_check(hud.mana_density.text == "环境 Mana" and is_equal_approx(hud.mana_bar.value, 0.0124)
		and mana_fill.bg_color != town_color, "low Mana has an unrounded fill and a different color")
	state.mana.town.density = 0.0001
	hud.refresh(state, "a", false, false, "", false)
	_check(hud.mana_bar.value > 0.0, "trace Mana remains represented by the bar")
	state.mana.town.density = 30.0
	hud.refresh(state, "a", false, false, "", false)
	_check(is_equal_approx(hud.mana_bar.ratio, 1.0), "deep-region baseline fills the shared Mana scale")
	state.mana.town.density = C.AREA_DENSITY.town
	state.players.a.hp = 15.0
	hud.refresh(state, "a", false, false, "", false)
	_check(is_equal_approx(hud.health.ratio, 0.25) and hud.health_text.text == "生命  15 / 60",
		"health bar displays the current health independently")
	state.players.a.hp = state.players.a.hp_max

	var player: Dictionary = state.players.a
	player.inventory = {"iron_spear": 2, "vigor_draught": 11}
	hud.open_inventory()
	await process_frame
	var panel := hud.inventory_panel
	var slots: GridContainer = panel.slots
	var quantities: Array[String] = []
	for slot in slots.get_children():
		var quantity := slot.find_child("Quantity", true, false) as Label
		if quantity:
			quantities.append(quantity.text)
	_check(slots.get_child_count() == C.INVENTORY.capacity and quantities == ["×1", "×1", "×10", "×1"]
		and panel.balance.text.contains("4 / 12"), "stack limits set occupied and empty cells without counting the starter weapon")
	_check(slots.get_child(0).position.y == slots.get_child(1).position.y
		and slots.get_child(0).position.x < slots.get_child(1).position.x, "adjacent backpack slots are laid out in a grid")
	player.weapon = "iron_spear"
	panel.refresh(player, true, false)
	_check(panel._starter_button.disabled
		and (slots.get_child(2).find_child("ItemAction", true, false) as Button).disabled,
		"battle without an available action blocks re-equipping the starter weapon and using items")
	panel.refresh(player, true, true)
	_check(not (slots.get_child(2).find_child("ItemAction", true, false) as Button).disabled,
		"taking a battle turn enables the item action")
	panel.refresh(player, false, false)
	panel._starter_button.pressed.emit()
	_check(received == {"kind": "equip", "item": Inventory.DEFAULT_WEAPON}, "starter weapon can be re-equipped without a slot")
	hud.close_modal()

	hud.open_info("equipment")
	_check(hud.menu_open() and hud.info_text.text.contains("铁尖矛"), "equipment panel shows the equipped weapon")
	hud.close_modal()
	hud.open_info("quest")
	_check(hud.info_text.text.contains("没有进行中"), "unaccepted quest is not listed as active")
	hud.close_modal()
	state.quest.status = "active"
	hud.refresh(state, "a", false, false, "", false)
	hud.open_info("quest")
	_check(hud.info_text.text.contains(C.QUEST.title) and hud.info_text.text.contains("未取得"),
		"quest panel shows the active quest and its progress")
	hud.close_modal()

	state.area = "dungeon"
	state.battle.active = true
	state.battle.actor = "a"
	hud.refresh(state, "a", false, false, "", false)
	hud.position_combat_target(Vector2(400, 250))
	await process_frame
	var first_position: Vector2 = hud.target_card.position
	hud.position_combat_target(Vector2(500, 300))
	_check(hud.target_card.visible and hud.target_card.position != first_position
		and hud.target_card.is_ancestor_of(hud.attack_parts.body), "attack choices follow the projected enemy")
	var head: Button = hud.attack_parts.head
	var body: Button = hud.attack_parts.body
	_check(head.get_parent() == hud.target_card and body.get_parent() == hud.target_card
		and head.position != body.position and head.scale == Vector2.ONE
		and head.get_theme_font_size("font_size") / hud._combat_pixel_scale() >= 13.5
		and head.size.x / hud._combat_pixel_scale() >= 48.0,
		"separate attack buttons keep readable screen-space text and compact frames")
	state.monster.hp = 7.0
	hud.refresh(state, "a", false, false, "", false)
	_check(hud.monster_health_text.text == "守廊兽 生命  7 / 12"
		and is_equal_approx(hud.monster_health_bar.ratio, 7.0 / 12.0),
		"combat HUD displays cumulative monster health")
	hud.position_combat_target(Vector2(-1000, -1000))
	_check(hud.target_card.position.x >= 0 and hud.target_card.position.y >= 0, "target choices stay on screen")
	state.battle.active = false
	state.area = "town"
	hud.refresh(state, "a", false, false, "", false)
	_check(not hud.target_card.visible, "target choices disappear outside battle")

	received = {}
	hud.refresh(state, "a", true, true, "ABCDEF1234", false)
	hud.primary_action()
	_check(received.is_empty() and hud.turn_text.text.contains("暂停"), "paused room reports pause and cannot send actions")
	state.players.a.y = R.point("town", "exit").y
	for host in [true, false]:
		hud.refresh(state, "a", true, false, "ABCDEF1234", host)
		hud.primary_action()
		_check(received.is_empty() and not hud.travel_button.visible and hud.atlas.goal.is_empty()
			and hud.objective.text.contains("暂不可转场"), "online town offers no transfer, even at the exit")
	hud.refresh(state, "a", false, false, "", false)
	hud.primary_action()
	_check(received == {"kind": "travel", "point": "exit"} and hud.travel_button.visible,
		"returning to offline restores exit interaction")

	hud.play_ending()
	_check(not hud.ending_cover.visible, "world stays visible initially")
	hud.ending_tween.custom_step(C.ENDING.show + C.ENDING.fade * 0.5)
	_check(hud.ending_cover.visible and hud.ending_cover.modulate.a > 0.0
		and hud.ending_cover.modulate.a < 1.0 and not hud.ending_title.visible, "screen fades before title")
	hud.ending_tween.custom_step(C.ENDING.fade * 0.5 + C.ENDING.title + 0.01)
	_check(hud.ending_title.visible and is_equal_approx(hud.ending_title.modulate.a, 1.0), "title holds after automatic fade")
	hud.reset_ending()
	_check(not hud.ending_cover.visible and hud.network_toggle.is_visible_in_tree(), "restart restores HUD")
	print("Manalab HUD: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
