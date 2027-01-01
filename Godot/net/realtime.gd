extends RefCounted

var ready := false
var invalidated := false
var watch_requests := false
var peer: WebSocketPeer
var _topic := ""
var _token := ""
var _sequence := 0
var _join_ref := ""
var _track_ref := ""
var _heartbeat_ref := ""
var _deadline := 0.0
var _heartbeat_at := 0.0


func start(url: String, key: String, token: String, room: String, now: float, timeout: float) -> bool:
	stop()
	_topic = "realtime:ml-room:" + room
	_token = token
	_deadline = now + timeout
	peer = WebSocketPeer.new()
	var ws_url := ("wss://" + url.substr(8)) if url.begins_with("https://") else ("ws://" + url.substr(7))
	if peer.connect_to_url(ws_url + "/realtime/v1/websocket?vsn=1.0.0&apikey=" + key.uri_encode()) != OK:
		stop()
		return false
	return true


func stop() -> void:
	if peer != null:
		peer.close()
	peer = null
	ready = false
	invalidated = false
	_join_ref = ""
	_track_ref = ""
	_heartbeat_ref = ""


func renew(token: String) -> void:
	_token = token
	if not _join_ref.is_empty():
		_send(_topic, "access_token", {"access_token": token}, _next_ref(), _join_ref)


func poll(now: float) -> bool:
	if peer == null:
		return true
	peer.poll()
	var socket_state := peer.get_ready_state()
	if socket_state == WebSocketPeer.STATE_CLOSED or (not ready and now >= _deadline):
		return false
	if socket_state != WebSocketPeer.STATE_OPEN:
		return true
	if _join_ref.is_empty():
		_join_ref = _next_ref()
		_send(_topic, "phx_join", {"access_token": _token, "config": {
			"private": true, "broadcast": {"ack": false, "self": false},
			"presence": {"enabled": true}, "postgres_changes": []
		}}, _join_ref, _join_ref)
	if ready and now >= _heartbeat_at:
		if not _heartbeat_ref.is_empty():
			return false
		_heartbeat_ref = _next_ref()
		_send("phoenix", "heartbeat", {}, _heartbeat_ref, null)
		_heartbeat_at = now + 4.0

	while peer.get_available_packet_count() > 0:
		var message: Variant = JSON.parse_string(peer.get_packet().get_string_from_utf8())
		if not (message is Dictionary):
			continue
		var event: String = message.get("event", "")
		var topic: String = message.get("topic", "")
		var ref: Variant = message.get("ref")
		var payload: Variant = message.get("payload", {})
		if not (payload is Dictionary):
			continue
		if topic == "phoenix" and event == "phx_reply" and ref == _heartbeat_ref:
			if payload.get("status") != "ok":
				return false
			_heartbeat_ref = ""
		elif topic == _topic:
			if event == "phx_error" or event == "phx_close":
				return false
			if event == "phx_reply":
				if ref == _join_ref:
					if payload.get("status") != "ok":
						return false
					_track_ref = _next_ref()
					_send(_topic, "presence", {"type": "presence", "event": "track", "payload": {}}, _track_ref, _join_ref)
				elif ref == _track_ref:
					if payload.get("status") != "ok":
						return false
					ready = true
					invalidated = true
					_heartbeat_at = now + 4.0
			elif event == "presence_diff" or (event == "broadcast" and (
					payload.get("event") == "invalidate" or (watch_requests and payload.get("event") == "request_ready"))):
				invalidated = true
	return true


func _send(topic: String, event: String, payload: Dictionary, ref: String, join_ref: Variant) -> void:
	peer.send_text(JSON.stringify({"topic": topic, "event": event, "payload": payload,
		"ref": ref, "join_ref": join_ref}))


func _next_ref() -> String:
	_sequence += 1
	return str(_sequence)
