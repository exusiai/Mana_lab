extends SceneTree

const Main = preload("res://game/main.tscn")
const R = preload("res://game/rules.gd")
const C = preload("res://game/config.gd")
const Inventory = preload("res://game/inventory.gd")
const TouchRouter = preload("res://game/touch_router.gd")

class TestGame extends "res://game/main.gd":
	func _load_world() -> void:
		pass

var failures := 0
var checks := 0
var capture := false
var game: Node

func _initialize() -> void:
	_run.call_deferred()

func _check(value: bool, description: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(description)

func _touch(index: int, point: Vector2, down: bool, canceled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = down
	event.canceled = canceled
	root.push_input(event, true)

func _drag(index: int, point: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = point
	root.push_input(event, true)

func _center(control: Control) -> Vector2:
	return control.get_global_transform_with_canvas() * (control.size * 0.5)

func _rect(control: Control) -> Rect2:
	return control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size)

func _tap(control: Control, index := 8) -> void:
	var point := _center(control)
	_touch(index, point, true)
	_touch(index, point, false)

func _item_button(panel: Control, item: String) -> Button:
	for entry in (panel.slots if panel.shop.is_empty() else panel.rows).get_children():
		var label: Label = entry.get_child(0).get_child(0)
		if label.text.begins_with(Inventory.ITEMS[item].name):
			return entry.find_child("ItemAction", true, false) as Button
	return null

func _place(area: String, name: String) -> void:
	var point := R.point(area, name)
	game.state.players.local.x = point.x
	game.state.players.local.y = point.y
	game._set_snapshot(game.state, "local")
	if capture:
		game.world.render(game.state, "local", 1.0)

func _shot(label: String) -> void:
	if not capture:
		return
	if not game.creation:
		game.world.render(game.state, "local", 1.0)
	await process_frame
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path("res://../Logs/Godot45/mobile-ui-%s.png" % label)
	_check(root.get_texture().get_image().save_png(path) == OK, "saved " + path)

func _run() -> void:
	capture = DisplayServer.get_name() != "headless" and "--capture" in OS.get_cmdline_user_args()
	game = Main.instantiate() if capture else TestGame.new()
	root.add_child(game)
	root.min_size = Vector2i.ZERO
	root.size = Vector2i(740, 420)
	game._touch_enabled = true
	game.hud.set_touch_enabled(true)
	game.creation.set_touch_enabled(true)
	await process_frame
	await process_frame
	var hud: CanvasLayer = game.hud
	var creation: CanvasLayer = game.creation
	_check(creation.preview.texture == null and not creation.creator.visible,
		"portrait is not loaded on the prologue")
	_check(root.get_visible_rect().encloses(_rect(creation.enter_button)), "compact prologue action fits")
	await _shot("prologue")
	root.size = Vector2i(420, 740)
	creation._resize()
	await process_frame
	await process_frame
	_check(root.get_visible_rect().encloses(_rect(creation.enter_button)), "portrait still allows entry from the prologue")
	_tap(creation.enter_button)
	root.size = Vector2i(640, 360)
	creation._resize()
	hud._update_layout()
	await process_frame
	await process_frame
	_check(creation.creator.visible and root.get_visible_rect().encloses(_rect(creation.confirm_button)),
		"compact landscape creation is accessible without scrolling")
	_check(creation.preview.texture != null and creation.preview.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED,
		"visible roster shows the complete selected portrait")
	creation._go_back()
	_check(not creation.creator.visible and creation.preview.texture != null,
		"returning to the prologue hides the portrait without losing the selection")
	creation._open_creator()
	await process_frame
	_tap(creation._role_buttons[2])
	_check(creation.selected == 2, "touch chooses a roster entry")
	await _shot("creation")
	_tap(creation.confirm_button)
	game.set_process(false)
	_check(not is_instance_valid(game.creation) and hud.visible, "touch confirms creation")
	game._process(0.01)
	_place("town", "npc")
	await process_frame
	var stick: Control = hud.touch
	var start: Vector2 = stick.get_global_transform_with_canvas() * (Vector2.ONE * float(stick.radius))
	_touch(1, start, true)
	_drag(1, start + Vector2.RIGHT * stick.radius)
	_check(stick.finger == 1 and stick.direction.is_equal_approx(Vector2.RIGHT), "first finger controls movement")
	_tap(hud.primary_button, 3)
	_check(game.state.quest.status == "active" and stick.finger == 1, "second finger interacts without stopping movement")
	_tap(hud.quest_toggle, 5)
	_check(hud.info_panel.visible and hud.info_text.text.contains(C.QUEST.title) and stick.finger == -1,
		"quest button opens the accepted quest and releases movement")
	hud.close_modal()
	_tap(hud.equipment_toggle, 5)
	_check(hud.info_panel.visible and hud.info_text.text.contains(Inventory.ITEMS[Inventory.DEFAULT_WEAPON].name),
		"equipment button opens the equipped weapon")
	hud.close_modal()
	_touch(1, start, true)
	_drag(1, start + Vector2.RIGHT * stick.radius)
	_tap(stick.run_button, 4)
	var before := R.pos(game.state.players.local)
	game._process(0.1)
	_check(stick.run_button.button_pressed and is_equal_approx(before.distance_to(R.pos(game.state.players.local)), C.RUN_SPEED * 0.1),
		"run toggle works while first touch holds the stick")
	var run_center := _center(stick.run_button)
	_touch(9, run_center, true)
	_drag(9, Vector2(-5, -5))
	_touch(9, run_center, false)
	_check(stick.run_button.button_pressed, "dragging a button touch out cancels its activation")
	_touch(99, start, false)
	_check(stick.finger == 1, "unrelated release does not clear movement")
	_touch(1, start, false, true)
	_check(stick.finger == -1 and stick.direction.is_zero_approx(), "canceled joystick touch resets movement")
	_touch(1, start, true)
	_drag(1, Vector2(-5, -5))
	_check(stick.finger == -1 and stick.direction.is_zero_approx(), "dragging outside viewport releases joystick")
	_touch(1, start + Vector2.RIGHT * 20, true)
	game.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(stick.finger == -1 and not stick.run_button.button_pressed, "focus loss resets run and direction")
	_place("town", "blacksmith")
	await process_frame
	_touch(1, start + Vector2.RIGHT * 20, true)
	_tap(hud.primary_button)
	await process_frame
	var panel: Control = hud.inventory_panel
	var spear := _item_button(panel, "iron_spear")
	var cost := C.quote_copper(Inventory.ITEMS.iron_spear.price, true)
	var copper: int = game.state.players.local.copper
	_check(panel.shop == "blacksmith" and panel.visible and stick.finger == -1
		and panel.rows.get_child(0).get_child(0).get_child(0).text.contains("%d 铜币" % cost),
		"nearby merchant opens modal, clears stick and displays the quoted price")
	await _shot("shop")
	var covered_button := _center(hud.network_toggle)
	_touch(6, covered_button, true)
	_touch(6, covered_button, false)
	_check(panel.visible and not hud.network_dialog.visible, "modal prevents touching underlying HUD")
	_tap(spear)
	_check(game.state.players.local.copper == copper - cost and "购得" in panel.feedback.text, "purchase updates balance and feedback")
	_tap(panel.close_button)
	await process_frame
	_tap(hud.inventory_toggle)
	await process_frame
	var slot_button := _item_button(panel, "iron_spear")
	_check(panel.slots.visible and not panel.rows.visible and panel.slots.columns > 1
		and panel.slots.get_child_count() == C.INVENTORY.capacity
		and slot_button.size.y >= hud._touch_size and _rect(panel._scroll).encloses(_rect(slot_button)),
		"compact landscape renders backpack tiles and keeps their touch targets accessible")
	_tap(slot_button)
	_check(game.state.players.local.weapon == "iron_spear" and "已装备" in panel.feedback.text,
		"inventory equips an owned weapon")
	await _shot("inventory")
	var drag_start := _center(panel._scroll)
	_touch(8, drag_start, true)
	_drag(8, drag_start + Vector2.UP * 65)
	_touch(8, drag_start + Vector2.UP * 65, false)
	_check(panel._scroll.scroll_vertical > 0, "dragging the backpack reveals lower rows")
	_tap(panel.close_button)
	_place("town", "apothecary")
	await process_frame
	_tap(hud.primary_button)
	await process_frame
	_check(panel.shop == "apothecary" and panel.rows.get_child_count() == 2, "the apothecary has its own shop")
	_tap(_item_button(panel, "vigor_draught"))
	_tap(panel.close_button)
	_place("town", "exit")
	hud.primary_action()
	var old_density: float = hud.mana_bar.value
	_place("dungeon", "stairs")
	hud.primary_action()
	_check(game.state.area == "dungeon_deep" and old_density != hud.mana_bar.value
		and hud.mana_density.text == "环境 Mana", "regional Mana remains a separate unitless bar")
	await _shot("deep")
	_place("dungeon_deep", "gem_deep")
	hud.primary_action()
	_check(game.state.loot.dungeon_deep.gem_deep and not hud.primary_button.visible, "collected loot is not offered again")
	_place("dungeon_deep", "chest_deep")
	hud.primary_action()
	hud.open_inventory()
	await process_frame
	var chest := _item_button(panel, "deep_chest")
	_check(chest != null, "picked-up chest appears in the backpack")
	chest.pressed.emit()
	_check(not game.state.players.local.inventory.has("deep_chest") and game.state.players.local.inventory.has("wound_salve")
		and "打开" in panel.feedback.text, "open chest replaces stock and gives success feedback")
	_item_button(panel, "wound_salve").pressed.emit()
	_check("生命" in panel.feedback.text, "rejected potion use gives rule feedback")
	var tired: Dictionary = game.state.players.local
	tired.s -= 10.0
	_item_button(panel, "vigor_draught").pressed.emit()
	_check(is_equal_approx(game.state.players.local.s, tired.s_max) and "恢复了现量" in panel.feedback.text,
		"drinking a potion refreshes resources and the inventory")
	panel.close_button.pressed.emit()
	_place("dungeon_deep", "exit")
	hud.primary_action()
	_check(game.state.area == "dungeon", "deep exit returns to first floor")
	var where := R.pos(game.state.monster) + Vector2(0, 2.4)
	game.state.players.local.x = where.x
	game.state.players.local.y = where.y
	R._start_battle(game.state)
	game._set_snapshot(game.state, "local")
	if capture:
		game.world.render(game.state, "local", 1.0)
		hud.position_combat_target(game.world.monster_screen_position())
	else:
		hud.position_combat_target(Vector2(350, 240))
	await process_frame
	await process_frame
	_check(not hud.attack_parts.body.disabled and not _rect(hud.context_card).intersects(_rect(hud._nav_card))
		and not _rect(stick).intersects(_rect(hud._player_card)), "compact combat keeps attack, navigation and stick separate")
	_check(root.get_visible_rect().encloses(_rect(hud.target_card)), "floating combat choices fit the touch viewport")
	await _shot("combat")
	var old_fill: float = hud.mana_bar.value
	_touch(1, start + Vector2.LEFT * 20, true)
	_tap(hud.spell, 3)
	_check(game.state.battle.acted and hud.mana_bar.value < old_fill and stick.finger == 1,
		"second finger casts during movement and updates the Mana bar below readout precision")
	_touch(1, start, false)
	_tap(hud.end_turn)
	var attack_seed := 1
	while true:
		var probe: Dictionary = game.state.duplicate(true)
		probe.rng = attack_seed
		var attacker: Dictionary = probe.players.local
		var proficiency := clampf(float(attacker.skills.get("melee", 0.0)), 0.0, 100.0)
		var familiarity := float(attacker.weapon) if R._number(attacker.weapon) else 0.0
		var roll := R._roll(probe, attacker, "melee", familiarity, proficiency)
		var impact := R._impact(roll, C.MONSTER_DEFENSE_DC, 0)
		if impact > 0 and impact < int(C.PARTS.body.lethal):
			game.state.rng = attack_seed
			break
		attack_seed += 1
	var hp_before_attack: float = game.state.monster.hp
	game._set_snapshot(game.state, "local")
	_tap(hud.attack_parts.body)
	_check(game.state.monster.hp < hp_before_attack and hud.monster_health_bar.value == game.state.monster.hp
		and game.state.battle.acted, "touch melee attack applies damage and refreshes the monster health bar")
	game._restart()
	root.size = Vector2i(740, 420)
	hud._update_layout()
	hud.show_menu(true)
	hud._show_lobby(true)
	await process_frame
	var lobby_point := _center(hud._lobby_url)
	_touch(8, lobby_point, true)
	_touch(8, lobby_point, false)
	_check(hud._lobby_url.has_focus() and hud._lobby_url.is_editing()
		and hud._lobby_url.virtual_keyboard_enabled
		and hud._lobby_url.virtual_keyboard_type == LineEdit.KEYBOARD_TYPE_URL,
		"touch opens the editable lobby URL field with its virtual keyboard enabled")
	hud._show_lobby(false)
	_place("town", "blacksmith")
	hud.network_updated(true, false, "ABCDEF12", false)
	_check(not hud.inventory_toggle.visible and not hud.primary_button.visible and hud.atlas.online,
		"online UI hides inventory and optional interaction points")
	root.size = Vector2i(420, 740)
	hud.refresh_layout()
	await process_frame
	_check(hud.portrait_notice.visible and not stick.visible, "portrait HUD blocks gameplay with a rotation hint")
	await _shot("portrait")
	print("Manalab mobile UI: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
