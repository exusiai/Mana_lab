extends Node

signal changed
signal positions_changed

enum Status { DISCONNECTED, CONNECTING, READY, IN_ROOM, RECONNECTING, CLOSING }

const DEFAULT_URL := "ws://127.0.0.1:8080"
const MAX_PLAYERS := 3
const PROTOCOL_VERSION := 2
const RECONNECT_WINDOW_MS := 65_000
const REQUEST_TIMEOUT_MS := 8_000
const INPUT_INTERVAL_MS := 250

var status := Status.DISCONNECTED
var room_code := ""
var player_id := ""
var players: Array = []
var error_code := ""
var error_message := ""
var pending := ""
var positions: Dictionary = {}

var _peer: WebSocketPeer
var _url := ""
var _resume_token := ""
var _revision := 0
var _deadline := 0
var _retry_until := 0
var _retry_at := 0
var _retry_delay := 1000
var _disconnect_after_leave := false
var _world_tick := -1
var _input_seq := 0
var _direction := Vector2.ZERO
var _sent_direction := Vector2.ZERO
var _last_input_at := 0

static func configured_url() -> String:
	var override := OS.get_environment("MANALAB_WS_URL")
	return override if not override.is_empty() else str(ProjectSettings.get_setting(
		"manalab/network/server_url", DEFAULT_URL))

static func endpoint(address: String) -> String:
	var pattern := RegEx.create_from_string(
		"\\A(ws|wss)://(\\[[0-9A-Fa-f:]+\\]|[A-Za-z0-9.-]+)(?::([0-9]{1,5}))?(?:/ws|/)?\\z")
	var parts := pattern.search(address.strip_edges())
	if not parts:
		return ""
	var scheme := parts.get_string(1)
	var host := parts.get_string(2)
	var port := parts.get_string(3)
	if not port.is_empty() and (port.to_int() < 1 or port.to_int() > 65535):
		return ""
	if scheme == "ws" and host.to_lower() not in ["localhost", "127.0.0.1", "[::1]"]:
		return ""
	if scheme == "ws" and host.to_lower() == "localhost":
		host = "127.0.0.1"
	return "%s://%s%s/ws" % [scheme, host, "" if port.is_empty() else ":" + port]

static func valid_code(value: String) -> bool:
	if value.length() != 10:
		return false
	for character in value:
		if not "0123456789ABCDEF".contains(character):
			return false
	return true

func connect_to_server(address: String) -> void:
	if status != Status.DISCONNECTED:
		return
	_url = endpoint(address)
	if _url.is_empty():
		_problem("invalid_url", "请输入 WSS 服务地址；WS 仅支持本机。")
		return
	_open(false)

func disconnect_from_server() -> void:
	if status in [Status.DISCONNECTED, Status.CLOSING]:
		return
	if status == Status.IN_ROOM:
		_disconnect_after_leave = true
		if pending.is_empty():
			leave_room()
		else:
			changed.emit()
		return
	_close()

func create_room() -> void:
	if status == Status.READY and pending.is_empty():
		_request("create_room")

func join_room(code: String) -> void:
	if status != Status.READY or not pending.is_empty():
		return
	var clean := code.strip_edges().to_upper()
	if not valid_code(clean):
		_problem("invalid_room_code", "房间码应为 10 位十六进制字符。")
		return
	_request("join_room", {"roomCode": clean})

func leave_room() -> void:
	if status == Status.IN_ROOM and pending.is_empty():
		set_movement(Vector2.ZERO)
		_request("leave_room")

func set_movement(direction: Vector2) -> void:
	_direction = direction.limit_length() if status == Status.IN_ROOM and pending.is_empty() else Vector2.ZERO

func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if not _peer:
		if status == Status.RECONNECTING and now >= _retry_at:
			if now >= _retry_until:
				_close("reconnect_timeout", "未能恢复原房间，请重新连接。")
			else:
				_open(true)
		return
	# WebSocketPeer and the browser respond to Ping control frames; the protocol has no JSON heartbeat.
	_peer.poll()
	if status == Status.CLOSING:
		if _peer.get_ready_state() == WebSocketPeer.STATE_CLOSED or now >= _deadline:
			_peer = null
			status = Status.DISCONNECTED
			changed.emit()
		return
	match _peer.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if status == Status.CONNECTING:
				status = Status.READY
				changed.emit()
			elif status == Status.RECONNECTING and pending.is_empty():
				_request("resume_room", {"roomCode": room_code, "resumeToken": _resume_token})
			while _peer and status != Status.CLOSING and _peer.get_available_packet_count() > 0:
				var packet := _peer.get_packet()
				_receive(packet.get_string_from_utf8() if _peer.was_string_packet() else "")
			if _peer and status == Status.IN_ROOM and pending.is_empty() \
					and (not _direction.is_zero_approx() or not _sent_direction.is_zero_approx()) \
					and now - _last_input_at >= INPUT_INTERVAL_MS:
				_send_movement(now)
		WebSocketPeer.STATE_CLOSED:
			_lost("connection_closed", "连接已断开或无法建立。")
			return
	if _peer and (status in [Status.CONNECTING, Status.RECONNECTING] or not pending.is_empty()) and now >= _deadline:
		_lost("request_timeout", "联机服务响应超时。")

func _open(resuming: bool) -> void:
	error_code = ""
	error_message = ""
	status = Status.RECONNECTING if resuming else Status.CONNECTING
	_peer = WebSocketPeer.new()
	_peer.max_queued_packets = 32
	var result := _peer.connect_to_url(_url)
	if result != OK:
		_lost("connect_failed", "无法连接联机服务（%s）。" % error_string(result))
		return
	_deadline = Time.get_ticks_msec() + REQUEST_TIMEOUT_MS
	changed.emit()

func _request(kind: String, fields: Dictionary = {}) -> void:
	var packet := {"v": PROTOCOL_VERSION, "type": kind}
	packet.merge(fields)
	var result := _peer.send_text(JSON.stringify(packet))
	if result != OK:
		_lost("send_failed", "联机请求发送失败（%s）。" % error_string(result))
		return
	error_code = ""
	error_message = ""
	pending = kind
	_deadline = Time.get_ticks_msec() + REQUEST_TIMEOUT_MS
	changed.emit()

func _send_movement(now: int) -> void:
	var packet := {"v": PROTOCOL_VERSION, "type": "player_input", "seq": _input_seq, "dx": _direction.x, "dy": _direction.y}
	var result := _peer.send_text(JSON.stringify(packet))
	if result != OK:
		_lost("send_failed", "移动请求发送失败（%s）。" % error_string(result))
		return
	_input_seq += 1
	_sent_direction = _direction
	_last_input_at = now

func _receive(text: String) -> void:
	var message: Variant = JSON.parse_string(text)
	if not message is Dictionary or message.get("v") != PROTOCOL_VERSION:
		_close("invalid_response", "联机服务返回了无效或不兼容的消息。")
		return
	match message.get("type"):
		"room_joined", "room_snapshot":
			if not _apply_roster(message):
				_close("invalid_response", "联机服务返回了无效的房间名单。")
		"player_state":
			if status == Status.IN_ROOM and message.get("roomCode") == room_code:
				if not _apply_world(message, _revision, players):
					_close("invalid_response", "联机服务返回了无效的位置状态。")
		"room_left":
			if pending != "leave_room" or message.get("roomCode") != room_code:
				_close("invalid_response", "联机服务返回了无效的离开确认。")
			elif _disconnect_after_leave:
				_close()
			else:
				_clear_room()
				pending = ""
				status = Status.READY
				changed.emit()
		"error":
			_server_error(message)
		_:
			_close("invalid_response", "联机服务返回了未知消息。")

func _apply_roster(message: Dictionary) -> bool:
	var code: Variant = message.get("roomCode")
	var revision: Variant = message.get("revision")
	var roster: Variant = message.get("players")
	var joining: bool = message.type == "room_joined"
	if not code is String or not valid_code(code) or (not room_code.is_empty() and code != room_code) \
		or not (revision is float or revision is int) or revision < 1 or floor(revision) != revision \
		or not roster is Array or roster.is_empty() or roster.size() > MAX_PLAYERS:
		return false
	var own_id: Variant = message.get("playerId") if joining else player_id
	var token: Variant = message.get("resumeToken") if joining else _resume_token
	if joining and (pending not in ["create_room", "join_room", "resume_room"] or not own_id is String \
		or own_id.is_empty() or not token is String or token.length() != 43 \
		or (pending == "resume_room" and own_id != player_id)):
		return false
	if not joining and status != Status.IN_ROOM:
		return false
	var seen := {}
	for entry: Variant in roster:
		if not entry is Dictionary or not entry.get("playerId") is String or entry.playerId.is_empty() \
			or not entry.get("connected") is bool or seen.has(entry.playerId):
			return false
		seen[entry.playerId] = entry.connected
	if seen.get(own_id) != true:
		return false
	if not joining and revision <= _revision:
		return true
	if not _apply_world(message.get("world"), int(revision), roster):
		return false
	room_code = code
	_revision = int(revision)
	players = roster
	if joining:
		player_id = own_id
		_resume_token = token
		pending = ""
		_retry_until = 0
		status = Status.IN_ROOM
		_input_seq = 0
		_direction = Vector2.ZERO
		_sent_direction = Vector2.ZERO
	changed.emit()
	positions_changed.emit()
	return true

func _apply_world(world: Variant, expected_revision: int, roster: Array) -> bool:
	if not world is Dictionary:
		return false
	if world.has("revision"):
		var revision: Variant = world.get("revision")
		if not (revision is int or revision is float) or floor(revision) != revision:
			return false
		if revision < expected_revision:
			return true
		if revision != expected_revision:
			return false
	var tick: Variant = world.get("tick")
	var rows: Variant = world.get("players")
	if not (tick is int or tick is float) or tick < 0 or floor(tick) != tick \
			or not rows is Array or rows.size() != roster.size():
		return false
	var next := {}
	for row: Variant in rows:
		if not row is Dictionary or not row.get("playerId") is String or next.has(row.playerId):
			return false
		for field: String in ["x", "y", "stamina"]:
			var value: Variant = row.get(field)
			if not (value is int or value is float) or not is_finite(float(value)):
				return false
		if absf(row.x) > 48 or absf(row.y) > 32 or row.stamina < 0 or row.stamina > 60:
			return false
		next[row.playerId] = {"x": float(row.x), "y": float(row.y), "stamina": float(row.stamina)}
	for member: Dictionary in roster:
		if not next.has(member.playerId):
			return false
	if int(tick) < _world_tick:
		return true
	if int(tick) == _world_tick and expected_revision == _revision:
		return true
	positions = next
	_world_tick = int(tick)
	if world.has("revision"):
		positions_changed.emit()
	return true

func _server_error(message: Dictionary) -> void:
	if not message.get("code") is String or not message.get("message") is String:
		_close("invalid_response", "联机服务返回了无效错误。")
		return
	var code: String = message.code
	var detail: String = message.message
	if pending == "resume_room":
		if code == "player_connected":
			_lost(code, detail)
		else:
			_clear_room()
			pending = ""
			status = Status.READY
			_problem(code, detail)
	elif _disconnect_after_leave:
		_close(code, detail)
	else:
		pending = ""
		_problem(code, detail)

func _lost(code: String, detail: String) -> void:
	_direction = Vector2.ZERO
	_sent_direction = Vector2.ZERO
	if _resume_token.is_empty() or _disconnect_after_leave:
		_close(code, detail)
		return
	if _peer:
		_peer.close()
		_peer = null
	pending = ""
	var now := Time.get_ticks_msec()
	if _retry_until == 0:
		_retry_until = now + RECONNECT_WINDOW_MS
		_retry_delay = 1000
	_retry_at = mini(now + _retry_delay, _retry_until)
	_retry_delay = mini(5000, _retry_delay * 2)
	status = Status.RECONNECTING
	_problem(code, detail)

func _close(code := "", detail := "") -> void:
	_clear_room()
	pending = ""
	_retry_until = 0
	_disconnect_after_leave = false
	if _peer and _peer.get_ready_state() != WebSocketPeer.STATE_CLOSED:
		_peer.close(1000)
		_deadline = Time.get_ticks_msec() + 2000
		status = Status.CLOSING
	else:
		_peer = null
		status = Status.DISCONNECTED
	_problem(code, detail)

func _clear_room() -> void:
	room_code = ""
	player_id = ""
	players = []
	_resume_token = ""
	_revision = 0
	positions = {}
	_world_tick = -1
	_direction = Vector2.ZERO
	_sent_direction = Vector2.ZERO
	_retry_until = 0

func _problem(code: String, detail: String) -> void:
	error_code = code
	error_message = detail
	changed.emit()
