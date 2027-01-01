extends RefCounted

const Movement := preload("res://net/movement.gd")


static func prepare(rules: Script, snapshot: Dictionary, dt: float) -> Dictionary:
	var members: Array = snapshot.members
	var host: String = snapshot.host
	var original: Variant = snapshot.state
	var state: Dictionary = rules.initial([host]) if original == null else original
	var ids: Array = []
	for member: Dictionary in members:
		ids.append(member.id)
	for id: String in state.players.keys():
		if id not in ids:
			state = Movement.transition(state, rules.apply(state, id, {"kind": "leave"}).get("state", state))
			if original != null and state.area != original.area:
				return _proposal(snapshot, state, [], "evacuate")
	for id: String in ids:
		if not state.players.has(id):
			state = rules.apply(state, id, {"kind": "join"}).get("state", state)

	var ballot: Dictionary = {} if snapshot.ballot == null else snapshot.ballot.duplicate(true)
	var expired: bool = ballot.get("expired", false)
	var mode := "cancel" if expired else "keep"
	if expired:
		state = Movement.transition(state, state, true)
	var outcomes: Array = []
	for request: Dictionary in snapshot.queued:
		var actor: String = request.player_id
		var action: Dictionary = request.action
		var error := ""
		if int(request.expected_version) != int(snapshot.version):
			error = "conflict"
		elif not state.players.has(actor):
			error = "not_ready"
		elif expired:
			error = "travel_expired"
		elif action.kind == "travel":
			if ballot.is_empty():
				if actor != host:
					error = "host_starts_travel"
				elif request.ballot_id != null:
					error = "old_ballot"
				else:
					var preview: Dictionary = rules.apply(state, actor, action)
					error = str(preview.get("error", ""))
					if error.is_empty() and str(preview.get("state", {}).get("area", "")) == state.area:
						error = "invalid_travel"
					if error.is_empty():
						ballot = {"id": request.id, "actor": actor, "votes": [actor]}
						state = Movement.transition(state, state, true)
			elif request.ballot_id != ballot.id:
				error = "old_ballot"
			elif actor not in ballot.votes:
				ballot.votes.append(actor)
		elif not ballot.is_empty():
			error = "travel_pending"
		elif action.kind == "move" and original != null and int(state.get(Movement.EPOCH, 0)) \
				!= int(original.get(Movement.EPOCH, 0)):
			error = "move_context"
		else:
			var result: Dictionary = rules.apply(state, actor, action)
			error = str(result.get("error", ""))
			if error.is_empty():
				state = Movement.transition(state, result.get("state", state))
		outcomes.append({"id": request.id, "error": error.left(128)})
		if original != null and state.area != original.area:
			return _proposal(snapshot, state, outcomes, "evacuate")

	if not ballot.is_empty() and not expired:
		var unanimous := true
		for member: Dictionary in members:
			if member.online and member.id not in ballot.votes:
				unanimous = false
				break
		if unanimous:
			var result: Dictionary = rules.apply(state, ballot.actor, {"kind": "travel"})
			var next: Dictionary = result.get("state", state)
			if str(result.get("error", "")).is_empty() and next.area != state.area:
				state = Movement.transition(state, next)
				mode = "complete"
			else:
				state = Movement.transition(state, state, true)
				mode = "cancel"
	elif not expired and dt > 0.0:
		state = Movement.transition(state,
			rules.apply(state, host, {"kind": "tick", "dt": minf(dt, 1.0)}).get("state", state))

	if state == original and outcomes.is_empty() and mode == "keep":
		return {}
	return _proposal(snapshot, state, outcomes, mode)


static func _proposal(snapshot: Dictionary, state: Dictionary, outcomes: Array, mode: String) -> Dictionary:
	return {"p_version": int(snapshot.version), "p_roster": int(snapshot.roster_version),
		"p_state": state, "p_results": outcomes, "p_ballot_mode": mode}
