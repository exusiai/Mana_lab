extends SceneTree

const Session := preload("res://net/session.gd")
const Authority := preload("res://net/authority.gd")
const Rules := preload("res://game/rules.gd")
const Config := preload("res://game/config.gd")


class FixtureRules extends RefCounted:
	static func initial(ids: Array) -> Dictionary:
		var players := {}
		for id: String in ids:
			players[id] = {"x": 0}
		return {"area": "town", "players": players, "picks": 0, "time": 0.0}

	static func apply(state: Dictionary, actor: String, action: Dictionary) -> Dictionary:
		var next := state.duplicate(true)
		match action.kind:
			"join":
				next.players[actor] = {"x": 0}
			"leave":
				next.players.erase(actor)
			"tick":
				next.time += action.dt
			"move":
				next.players[actor].x += action.dx
			"interact":
				if next.picks > 0:
					return {"error": "already_picked"}
				next.picks += 1
			"travel":
				next.area = "dungeon" if next.area == "town" else "town"
			"end_turn":
				next.battle.actor = "next"
		return {"state": next, "error": ""}


class Client:
	var session: Session
	var state: Dictionary = {}
	var id := ""
	var code := ""
	var host := false
	var paused := true
	var fought := false
	var notices := PackedStringArray()

	func _init(root: Node, rules_override: Script = null) -> void:
		session = Session.new()
		session.updated.connect(func(next: Dictionary, player: String):
			state = next
			id = player
			fought = fought or next.get("battle", {}).get("active", false))
		session.room_changed.connect(func(invite: String, authority: bool):
			code = invite
			host = authority)
		session.paused.connect(func(value: bool): paused = value)
		session.notice.connect(func(text: String): notices.append(text))
		root.add_child(session)
		if rules_override != null:
			session._rules = rules_override

	func ready_with(count: int, area: String) -> bool:
		return not code.is_empty() and not paused and state.get("area", "") == area \
			and state.get("players", {}).size() == count and not id.is_empty()

	func mentioned(text: String) -> bool:
		for message in notices:
			if message.contains(text):
				return true
		return false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if not _check_turn_boundary():
		return
	var url := OS.get_environment("MANALAB_SUPABASE_URL")
	if not url.begins_with("http://127.0.0.1:") \
			or OS.get_environment("MANALAB_SUPABASE_PUBLISHABLE_KEY") != "sb_publishable_local_fixture":
		_fail("requires the local protocol fixture")
		return
	OS.unset_environment("MANALAB_SUPABASE_URL")
	var unconfigured := Client.new(root)
	unconfigured.session.host_room()
	OS.set_environment("MANALAB_SUPABASE_URL", url)
	if not unconfigured.mentioned("联机未配置") or not unconfigured.code.is_empty():
		_fail("missing configuration is reported without a connection")
		return
	unconfigured.session.queue_free()

	var a := Client.new(root, FixtureRules)
	var b := Client.new(root, FixtureRules)
	var c := Client.new(root, FixtureRules)
	a.session.host_room()
	if not await _until(func(): return a.ready_with(1, "town") and a.host, 5.0, "host ready"):
		return
	b.session.join_room(a.code)
	c.session.join_room(a.code)
	if not await _until(func(): return a.ready_with(3, "town") and b.ready_with(3, "town") and c.ready_with(3, "town"),
			5.0, "three authenticated sessions share a room"):
		return
	if not await _until(func():
			b.session.submit({"kind": "move", "dx": 1, "dy": 0, "dt": 0.25})
			return a.state.players[b.id].x > 0 and c.state.players[b.id].x > 0,
			4.0, "guest move reaches host and other guest", 0.25):
		return
	if not await _until(func():
			if b.state.picks == 0:
				b.session.submit({"kind": "interact", "point": "evidence"})
				c.session.submit({"kind": "interact", "point": "evidence"})
			return a.state.picks == 1 and b.state.picks == 1 and c.state.picks == 1,
			4.0, "contending pickup is applied once", 0.25):
		return

	var queued_x: float = c.state.players[c.id].x
	c.session.set_process(false)
	c.session.submit({"kind": "move", "dx": 1, "dy": 0, "dt": 0.25})
	if not await _until(func():
			if not a.mentioned("切区已确认"):
				a.session.submit({"kind": "travel"})
			return b.mentioned("请再次提交切区行动"),
			4.0, "host starts ballot while another guest has an unsent move", 0.25):
		return
	c.session.set_process(true)
	if not await _until(func(): return c.mentioned("请再次提交切区行动"), 3.0, "second guest receives ballot"):
		return
	b.session.submit({"kind": "travel"})
	if not await _until(func(): return b.mentioned("切区已确认"), 3.0, "one guest confirms"):
		return
	if a.state.area != "town" or b.state.area != "town" or c.state.area != "town":
		_fail("room travelled before all confirmations")
		return
	c.session.submit({"kind": "travel"})
	if not await _until(func(): return a.ready_with(3, "dungeon") and b.ready_with(3, "dungeon") \
			and c.ready_with(3, "dungeon"), 4.0, "the entire party switches area"):
		return
	if c.state.players[c.id].x != queued_x:
		_fail("unsent movement survived a travel ballot")
		return

	var previous_id := c.id
	c.session.reconnect()
	if not c.paused:
		_fail("reconnect did not pause input pending a fresh snapshot")
		return
	if not await _until(func(): return c.ready_with(3, "dungeon") and c.id == previous_id,
			4.0, "guest reconnect restores its identity and latest snapshot"):
		return
	a.session._url = "http://127.0.0.1:1"
	if not await _until(func(): return a.paused and a.mentioned("后端不可用"),
			5.0, "REST outage pauses the host"):
		return
	a.session._url = url
	if not await _until(func(): return a.ready_with(3, "dungeon") and a.state.picks == 1,
			5.0, "host automatically recovers from the REST outage"):
		return
	a.session.set_process(false)
	a.session._realtime.stop()
	if not await _until(func(): return b.paused and c.paused and b.mentioned("房主离线"),
			13.0, "original host loss pauses both guests"):
		return
	var frozen_time: float = b.state.time
	await create_timer(0.5).timeout
	if b.state.time != frozen_time:
		_fail("world time advanced without the host")
		return
	a.session.set_process(true)
	a.session.reconnect()
	if not await _until(func(): return a.ready_with(3, "dungeon") and b.ready_with(3, "dungeon") \
			and c.ready_with(3, "dungeon") and c.state.picks == 1,
			5.0, "original host restores play without losing progress"):
		return

	c.session.leave()
	if not await _until(func(): return c.code.is_empty() and b.ready_with(2, "dungeon"),
			4.0, "explicit leave removes its role from the snapshot"):
		return
	a.session.leave()
	if not await _until(func(): return a.code.is_empty() and b.code.is_empty(), 4.0, "host departure closes room"):
		return
	print("PASS three-player loopback: auth, snapshot, movement, pickup, travel, reconnect, pause, leave")
	for client in [a, b, c]:
		client.session.queue_free()
	if await _run_real_rules():
		quit(0)


func _run_real_rules() -> bool:
	print("RUN real rules: town commission, vote, safe route, ending")
	var host := Client.new(root)
	var guest := Client.new(root)
	var scout := Client.new(root)
	var party := [host, guest, scout]
	host.session.host_room()
	if not await _until(func(): return host.ready_with(1, "town") and host.host, 5.0, "real rules host ready"):
		return false
	guest.session.join_room(host.code)
	scout.session.join_room(host.code)
	if not await _until(func(): return _party_in(party, "town"), 5.0, "real rules three players in town"):
		return false
	if host.state.quest.status != "unaccepted" or host.state.order.size() != 3 \
			or host.id == guest.id or host.id == scout.id or guest.id == scout.id:
		_fail("real rules initial quest and distinct roster")
		return false

	# Stop only the observer's polling; the host tick must advance its authoritative version.
	guest.session.set_process(false)
	var stale_time: float = guest.state.time
	if not await _until(func(): return host.state.time > stale_time + 0.45, 4.0, "real rules tick advances"):
		return false
	guest.session.submit({"kind": "rest"})
	guest.session.set_process(true)
	if not await _until(func(): return guest.mentioned("状态版本已变化") and guest.state.time > stale_time,
			4.0, "stale real rules key action rejected and resynchronized"):
		return false
	if host.state.players[guest.id].resting:
		_fail("stale key action altered the authoritative player")
		return false
	guest.notices.clear()
	var starts: Dictionary = {}
	for player: Client in party:
		starts[player.id] = Rules.pos(player.state.players[player.id])
	var movement_step := 0.2
	if not await _until(func():
			var advanced := true
			for player: Client in party:
				if Rules.pos(player.state.players[player.id]).y < starts[player.id].y + 3.0:
					player.session.submit({"kind": "move", "dx": 0, "dy": 1, "dt": movement_step})
					advanced = false
			return advanced,
			8.0, "ordinary continuous host and guest movement under RPC latency", movement_step):
		return false
	if party.any(func(player: Client): return player.mentioned("状态版本已变化")):
		_fail("continuous movement leaked repetitive version conflicts to the UI")
		return false

	if not await _walk(host, Rules.point("town", "npc"), "town NPC"):
		return false
	if not await _until(func():
			if host.state.quest.status == "unaccepted":
				host.session.submit({"kind": "interact", "point": "npc"})
			return party.all(func(player: Client): return player.state.quest.status == "active"),
			5.0, "the real commission is accepted and visible to all", 0.16):
		return false
	if not await _walk(host, Rules.point("town", "exit"), "town exit"):
		return false
	if not await _until(func():
			if not host.mentioned("切区已确认"):
				host.session.submit({"kind": "travel"})
			return guest.mentioned("请再次提交切区行动") and scout.mentioned("请再次提交切区行动"),
			5.0, "real rules travel ballot reaches both guests", 0.16):
		return false
	guest.session.submit({"kind": "travel"})
	if not await _until(func(): return guest.mentioned("切区已确认"), 3.0, "real rules first vote recorded"):
		return false
	if not _party_in(party, "town"):
		_fail("real rules changed area before the third vote")
		return false
	scout.session.submit({"kind": "travel"})
	if not await _until(func(): return _party_in(party, "dungeon"), 5.0, "real rules three players switch together"):
		return false

	# Bypass the walls and monster through the southern intersection and west corridor.
	var scout_pos := Rules.pos(scout.state.players[scout.id])
	for waypoint: Vector2 in [Vector2(scout_pos.x, 3), Vector2(-12, 3), Rules.point("dungeon", "lever")]:
		if not await _walk(scout, waypoint, "west route to lever"):
			return false
	if not await _until(func():
			if not scout.state.safe_route_open:
				scout.session.submit({"kind": "interact", "point": "lever"})
			return party.all(func(player: Client): return player.state.safe_route_open),
			5.0, "the real safe route is open for all", 0.16):
		return false
	if not await _walk(scout, Rules.point("dungeon", "evidence"), "west route to evidence"):
		return false
	if not await _until(func():
			if not scout.state.evidence_found:
				scout.session.submit({"kind": "interact", "point": "evidence"})
			return party.all(_completed_safe),
			5.0, "all clients receive the completed non-combat quest", 0.16):
		return false
	for waypoint: Vector2 in [Vector2(-12, -22), Rules.point("dungeon", "anomaly")]:
		if not await _walk(scout, waypoint, "north route to anomaly"):
			return false
	if not await _until(func():
			if not scout.state.ending:
				scout.session.submit({"kind": "interact", "point": "anomaly"})
			return party.all(func(player: Client): return player.state.ending and _completed_safe(player)),
			5.0, "all clients receive the real non-combat ending", 0.16):
		return false
	var ticks := float(host.state.time)
	await create_timer(0.4).timeout
	if not party.all(func(player: Client): return player.state == host.state and float(player.state.time) == ticks):
		_fail("ending snapshots differ or time kept advancing after the ending")
		return false
	host.session.leave()
	if not await _until(func(): return party.all(func(player: Client): return player.code.is_empty()),
			4.0, "real rules room closes"):
		return false
	print("PASS three-player real rules: JSON, stale version, tick, movement, commission, unanimous travel, safe route, ending")
	return true


func _party_in(party: Array, area: String) -> bool:
	return party.all(func(player: Client): return player.ready_with(party.size(), area))


func _check_turn_boundary() -> bool:
	var state := FixtureRules.initial(["first", "next"])
	state["battle"] = {"active": true, "actor": "first", "round": 1}
	var snapshot := {"state": state, "host": "first", "ballot": null, "version": 1, "roster_version": 0,
		"members": [{"id": "first", "online": true}, {"id": "next", "online": true}], "queued": [
			{"id": "turn", "expected_version": 1, "player_id": "first", "action": {"kind": "end_turn"}},
			{"id": "move", "expected_version": 1, "player_id": "next", "action": {"kind": "move", "dx": 1}}]}
	var proposal := Authority.prepare(FixtureRules, snapshot, 0.0)
	if proposal.p_state.battle.actor != "next" or proposal.p_state.players.next.x != 0 \
			or proposal.p_results[1].error != "move_context":
		_fail("same-version move crossed an earlier action's battle turn boundary")
		return false
	print("PASS same-version movement cannot cross a battle turn boundary")
	return true


func _completed_safe(player: Client) -> bool:
	return player.state.quest.status == "completed" and player.state.quest.result == "safe_route" \
		and player.state.safe_route_open and player.state.evidence_found and not player.state.threat_defeated \
		and not player.state.monster.dead and not player.fought


func _walk(client: Client, target: Vector2, label: String) -> bool:
	var reached := await _until(func():
		var offset := target - Rules.pos(client.state.players[client.id])
		if offset.length() <= 0.2:
			return true
		var direction := offset.normalized()
		client.session.submit({"kind": "move", "dx": direction.x, "dy": direction.y,
			"dt": minf(Config.MOVE_DT_MAX, offset.length() / Config.MOVE_SPEED)})
		return false,
		12.0, label, 0.12)
	if not reached:
		print("Waypoint ", target, ", last position ", Rules.pos(client.state.players[client.id]),
			", recent notices ", Array(client.notices).slice(-5))
	return reached


func _until(predicate: Callable, duration: float, label: String, step := 0.05) -> bool:
	var end := Time.get_ticks_msec() + int(duration * 1000.0)
	while Time.get_ticks_msec() < end:
		if predicate.call():
			return true
		await create_timer(step).timeout
	_fail(label)
	return false


func _fail(label: String) -> void:
	push_error("FAIL loopback: " + label)
	quit(1)
