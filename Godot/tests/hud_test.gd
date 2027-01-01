extends SceneTree

const Hud = preload("res://game/hud.gd")
const R = preload("res://game/rules.gd")
const C = preload("res://game/config.gd")

var failures := 0
var received: Dictionary = {}

func _initialize() -> void:
	_run.call_deferred()

func _check(value: bool, description: String) -> void:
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

	received = {}
	hud.refresh(state, "a", true, true, "ABCDEF", false)
	hud.primary_action()
	_check(received.is_empty(), "paused room cannot send gameplay actions")
	state.players.a.y = 3.0
	hud.refresh(state, "a", true, false, "ABCDEF", false)
	hud.primary_action()
	_check(received == {"kind": "travel"}, "guest can confirm travel even away from exit")

	hud.play_ending()
	_check(not hud.ending_cover.visible, "world stays visible initially")
	hud.ending_tween.custom_step(C.ENDING.show + C.ENDING.fade * 0.5)
	_check(hud.ending_cover.visible and hud.ending_cover.modulate.a > 0.0
		and hud.ending_cover.modulate.a < 1.0 and not hud.ending_title.visible, "screen fades before title")
	hud.ending_tween.custom_step(C.ENDING.fade * 0.5 + C.ENDING.title + 0.01)
	_check(hud.ending_title.visible and is_equal_approx(hud.ending_title.modulate.a, 1.0), "title holds after automatic fade")
	hud.reset_ending()
	_check(not hud.ending_cover.visible and hud.network_toggle.is_visible_in_tree(), "restart restores HUD")
	print("Manalab HUD: 9 checks, %d failures" % failures)
	quit(1 if failures else 0)
