extends SceneTree

const World = preload("res://world/world.gd")
const R = preload("res://game/rules.gd")

var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(value: bool, description: String) -> void:
	if not value:
		failures += 1
		push_error(description)

func _run() -> void:
	var world := World.new()
	root.add_child(world)
	root.size = Vector2i(1280, 720)
	await process_frame
	var state := R.initial(["a"])
	state.area = "dungeon"
	world.render(state, "a", 0.1)
	var wolf: Node3D = world._monster
	var player := wolf.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_check(world.monster_screen_position().is_finite(), "enemy projects to a screen position")
	world.monster_action("hit")
	world.render(state, "a", 0.1)
	_check(player.current_animation.to_lower().contains("hitreact"), "enemy plays hit reaction")
	world.monster_action("attack")
	world.render(state, "a", 0.1)
	_check(player.current_animation.to_lower().contains("attack"), "enemy plays attack animation")
	player.advance(0.5)
	world.monster_action("attack")
	world.render(state, "a", 0.1)
	_check(player.current_animation_position < 0.5, "a second attack restarts its animation")
	for i in 12:
		world.render(state, "a", 0.1)
	_check(player.current_animation.to_lower().contains("idle"), "enemy returns to idle after attacking")
	state.monster.dead = true
	world.render(state, "a", 0.1)
	_check(player.current_animation.to_lower().contains("death"), "defeat overrides attack animation")
	print("Manalab combat presentation: %d failures" % failures)
	quit(1 if failures else 0)
