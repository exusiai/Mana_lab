extends Node

signal updated(state: Dictionary, local_id: String)
signal notice(text: String)
signal room_changed(code: String, is_host: bool)
signal paused(value: bool)

const Authority := preload("res://net/authority.gd")
const Realtime := preload("res://net/realtime.gd")
const Movement := preload("res://net/movement.gd")
const MOVE_RETRIES := 2
const RULES_PATH := "res://game/rules.gd"
const KINDS := ["move", "travel", "interact", "attack", "cast", "rescue",
	"end_turn", "retreat", "rest", "retry"]
const MESSAGES := {
	"unavailable": "房间不存在或已关闭。", "closed": "房间已关闭或你已不在房间内。",
	"full": "房间已满（最多三人）。", "bad_code": "请输入八位十六进制房间码。",
	"not_admitting": "房间正在启动、切区或探索遗迹，暂不接受新成员。",
	"host_offline": "房主离线，游戏暂停。", "not_host": "当前玩家不是房主。",
	"conflict": "状态版本已变化，正在同步；请重试该行动。",
	"duplicate": "请求编号已用于其他行动。", "busy": "行动队列已满，请稍候。",
	"bad_action": "不支持此行动或行动数据无效。", "not_ready": "角色尚未加入快照。",
	"host_starts_travel": "请房主发起切换区域。", "old_ballot": "切区确认已变化，请重试。",
	"travel_pending": "等待切区确认，请提交切区行动确认。", "travel_expired": "切区确认超时。",
	"invalid_travel": "当前无法切换区域。", "invalid_commit": "房主状态提交无效，游戏已暂停。",
	"auth": "匿名认证不可用。"
}

var _rules: Script
var _realtime := Realtime.new()
var _http: HTTPRequest
var _url := ""
var _key := ""
var _period := 0.25
var _timeout := 6.0
var _busy := false
var _blocked := false
var _leaving := false
var _paused := false
var _pause_reason := ""
var _due := 0.0
var _earliest := 0.0
var _backoff := 0.5
var _tick_at := 0.0
var _enter: Dictionary = {}
var _room := ""
var _host := false
var _user := ""
var _token := ""
var _refresh := ""
var _token_until := 0.0
var _snapshot: Dictionary = {}
var _rendered_version := -1
var _ballot_id := ""
var _ballot_prompt := ""
var _outbox: Dictionary = {}
var _pending_commit: Dictionary = {}
var _synced := false
var _input_generation := 0


func _ready() -> void:
	_url = OS.get_environment("MANALAB_SUPABASE_URL").strip_edges().trim_suffix("/")
	_key = OS.get_environment("MANALAB_SUPABASE_PUBLISHABLE_KEY").strip_edges()
	_period = _number_env("MANALAB_NET_INTERVAL", 0.25, 0.1, 1.0)
	_timeout = _number_env("MANALAB_NET_TIMEOUT", 6.0, 2.0, 10.0)
	_http = HTTPRequest.new()
	_http.timeout = _timeout
	_http.body_size_limit = 512 * 1024
	_http.max_redirects = 0
	add_child(_http)
	if ResourceLoader.exists(RULES_PATH):
		_rules = load(RULES_PATH)


func host_room() -> void:
	_begin({"p_room": _uuid(), "p_code": null})


func join_room(code: String) -> void:
	var canonical := code.strip_edges().to_upper()
	var valid := canonical.length() == 8
	for character: String in canonical:
		valid = valid and character in "0123456789ABCDEF"
	if not valid:
		_report("bad_code")
		if _room.is_empty() and _enter.is_empty():
			room_changed.emit("", false)
		return
	_begin({"p_room": null, "p_code": canonical})


func submit(action: Dictionary) -> void:
	var kind: Variant = action.get("kind")
	if kind not in KINDS:
		_report("bad_action")
		return
	if _room.is_empty() or _paused or not _synced or _leaving:
		if kind != "move":
			notice.emit("联机尚未就绪，行动未发送。")
		return
	if not _ballot_id.is_empty() and kind != "travel":
		if kind != "move":
			_report("travel_pending")
		return
	if kind == "travel" and _ballot_id.is_empty() and not _host:
		_report("host_starts_travel")
		return
	for queued: Dictionary in _outbox.values():
		if kind in ["move", "travel"] and queued.params.p_action.kind == kind:
			return
	if _outbox.size() >= 8:
		_report("busy")
		return
	var id := _uuid()
	_outbox[id] = {"sent": false, "bound": false, "retries": 0,
		"context": Movement.context(_snapshot, _user) if kind == "move" else [],
		"generation": _input_generation, "params": {"p_room": _room, "p_id": id,
		"p_version": int(_snapshot.version), "p_action": action.duplicate(true),
		"p_ballot": _ballot_id if kind == "travel" and not _ballot_id.is_empty() else null}}
	_due = 0.0


func reconnect() -> void:
	if _room.is_empty() and _enter.is_empty():
		notice.emit("没有可恢复的联机房间。")
		return
	_blocked = false
	_backoff = 0.5
	_lost("正在重新连接联机房间…")
	_due = 0.0


func leave() -> void:
	if _room.is_empty() and _enter.is_empty():
		return
	_leaving = true
	_due = 0.0
	_set_pause(true, "正在离开房间…")


func _begin(parameters: Dictionary) -> void:
	if not _room.is_empty() or not _enter.is_empty() or _busy:
		notice.emit("请先离开当前房间。")
		return
	if not _valid_url(_url) or not _public_key(_key):
		notice.emit("联机未配置：请设置 MANALAB_SUPABASE_URL 与 MANALAB_SUPABASE_PUBLISHABLE_KEY。")
		room_changed.emit("", false)
		return
	if _rules == null:
		notice.emit("联机缺少游戏规则 game/rules.gd。")
		room_changed.emit("", false)
		return
	_enter = parameters
	_blocked = false
	_due = 0.0
	_set_pause(true, "正在连接联机服务…")


func _process(_delta: float) -> void:
	var now := _now()
	if _realtime.peer != null and not _realtime.poll(now):
		_lost("实时频道不可用，正在重连；游戏暂停。")
	if _realtime.invalidated:
		_realtime.invalidated = false
		_due = minf(_due, now)
	if _busy or _blocked or (_room.is_empty() and _enter.is_empty()) or now < maxf(_due, _earliest):
		return
	_busy = true
	_due = now + _period
	_earliest = now + 0.08
	_run_cycle()


func _run_cycle() -> void:
	await _step()
	_busy = false


func _step() -> void:
	if not await _authenticate():
		return
	if not _enter.is_empty():
		var entered: Dictionary = await _rpc("ml_enter", _enter)
		if entered.has("transport"):
			return
		_enter.clear()
		if entered.has("error"):
			_report(str(entered.error))
			_clear_room()
			room_changed.emit("", false)
			return
		_room = entered.id
		_host = entered.host
		_realtime.watch_requests = _host
		room_changed.emit(entered.code, _host)
	if _leaving:
		var left: Dictionary = await _rpc("ml_leave", {"p_room": _room})
		if not left.has("transport") and not left.has("error"):
			_clear_room()
			room_changed.emit("", false)
		return
	if _realtime.peer == null:
		if not _realtime.start(_url, _key, _token, _room, _now(), _timeout):
			_lost("无法打开实时频道，正在重连；游戏暂停。")
		return
	if not _realtime.ready:
		return
	if not await _pull_snapshot():
		return
	_backoff = 0.5
	if _host and not _pending_commit.is_empty():
		await _commit()
		return
	if not _paused:
		var sent := await _send_action()
		if sent < 0 or not _realtime.ready or _leaving:
			return
		# The first read predates our enqueue; use the authoritative order returned by Postgres.
		if _host and sent > 0 and not await _pull_snapshot():
			return
	if not _host or not _host_online() or _leaving:
		return
	var now := _now()
	var elapsed := 0.0
	# Let queue traffic run at the configured interval without a competing tick-only commit on every poll.
	var tick_period := maxf(_period, 0.5)
	if _tick_at == 0.0:
		_tick_at = now
	elif now - _tick_at >= tick_period - 0.01:
		if now - _tick_at <= 1.0:
			elapsed = now - _tick_at
		_tick_at = now
	_pending_commit = Authority.prepare(_rules, _snapshot, elapsed)
	if _pending_commit.is_empty():
		return
	_pending_commit["p_room"] = _room
	_pending_commit["p_id"] = _uuid()
	await _commit()


func _pull_snapshot() -> bool:
	var fresh: Dictionary = await _rpc("ml_pulse", {"p_room": _room, "p_waiting": _outbox.keys()})
	if fresh.has("transport"):
		return false
	if fresh.has("error"):
		_report(str(fresh.error))
		_clear_room()
		room_changed.emit("", false)
		return false
	if not _realtime.ready or _leaving:
		return false
	_read_snapshot(fresh)
	return _realtime.ready and not _leaving


func _commit() -> void:
	var committed: Dictionary = await _rpc("ml_commit", _pending_commit)
	if committed.has("transport"):
		return
	var proposal := _pending_commit
	_pending_commit = {}
	if committed.has("error") and committed.error != "conflict":
		_lost(_describe(str(committed.error)))
	else:
		var context := Movement.context(_snapshot, _user)
		if committed.has("version") and _synced and not _leaving \
				and int(_snapshot.version) == proposal.p_version \
				and int(committed.version) > proposal.p_version \
				and not context.is_empty() and context == Movement.context(
					{"state": proposal.p_state, "ballot": _snapshot.ballot}, _user):
			# The receipt proves this same-context snapshot has been committed, not just proposed.
			_snapshot.version = int(committed.version)
			_snapshot.state = proposal.p_state
			_publish_snapshot()
		_due = 0.0


func _send_action() -> int:
	for id: String in _outbox.keys():
		var queued: Dictionary = _outbox[id]
		if queued.sent:
			continue
		if queued.params.p_action.kind == "move":
			if not _move_is_current(queued):
				_outbox.erase(id)
				continue
			if not queued.bound:
				queued.params.p_version = int(_snapshot.version)
		# An ambiguous network reply must be retried with exactly the same ID and version.
		queued.bound = true
		var reply: Dictionary = await _rpc("ml_enqueue", queued.params)
		if reply.has("transport"):
			return -1
		if reply.has("error"):
			_finish(id, str(reply.error))
		elif reply.get("result") != null:
			_finish(id, str(reply.result))
		else:
			queued.sent = true
			return 1
		return 0
	return 0


func _read_snapshot(fresh: Dictionary) -> void:
	_snapshot = fresh
	_synced = true
	var state: Variant = fresh.state
	var ballot: Variant = fresh.ballot
	var new_id := "" if ballot == null else str(ballot.id)
	var ballot_ended := new_id.is_empty() and not _ballot_id.is_empty()
	_ballot_id = new_id
	_publish_snapshot()
	if not _host_online():
		_tick_at = 0.0
		_set_pause(true, "房主离线，游戏暂停，等待原房主重连…")
	elif not (state is Dictionary) or not state.players.has(_user):
		_set_pause(true, "等待房主将角色加入共享快照…")
	else:
		_set_pause(false, "")
	for id: String in fresh.finished:
		_finish(id, str(fresh.finished[id]))
	if ballot_ended:
		notice.emit("切区确认已结束。")
		_ballot_prompt = ""
	if not new_id.is_empty() and not ballot.expired and not _paused:
		var prompt := new_id + ":" + str(_user in ballot.votes)
		if prompt != _ballot_prompt:
			_ballot_prompt = prompt
			if _user in ballot.votes:
				notice.emit("切区已确认，等待其他在线玩家。")
			else:
				notice.emit("房主请求切换区域：请再次提交切区行动以确认。")


func _publish_snapshot() -> void:
	var state: Variant = _snapshot.state
	var version := int(_snapshot.version)
	if state is Dictionary and version > _rendered_version and state.players.has(_user):
		_rendered_version = version
		updated.emit(state.duplicate(true), _user)


func _host_online() -> bool:
	for member: Dictionary in _snapshot.get("members", []):
		if member.id == _snapshot.host:
			return member.online
	return false


func _finish(id: String, result: String) -> void:
	if not _outbox.has(id):
		return
	var queued: Dictionary = _outbox[id]
	_outbox.erase(id)
	if queued.params.p_action.kind == "move" and result in ["conflict", "move_context", "travel_pending"]:
		if result == "conflict" and queued.retries < MOVE_RETRIES and _move_is_current(queued):
			# Explicit rejection proves the previous move had no effect; a new ID can safely be used.
			var retry := _uuid()
			queued.params.p_id = retry
			queued.sent = false
			queued.bound = false
			queued.retries += 1
			_outbox[retry] = queued
			_due = 0.0
	elif not result.is_empty():
		_report(result)


func _move_is_current(queued: Dictionary) -> bool:
	return _synced and not _paused and not _leaving and queued.generation == _input_generation \
		and not queued.context.is_empty() and queued.context == Movement.context(_snapshot, _user)


func _authenticate() -> bool:
	if not _token.is_empty() and _now() + 30.0 < _token_until:
		return true
	var refreshing := not _refresh.is_empty()
	var path := "/auth/v1/token?grant_type=refresh_token" if refreshing else "/auth/v1/signup"
	var body := {"refresh_token": _refresh} if refreshing else {"data": {}}
	var reply: Dictionary = await _post(path, body, false)
	var status: int = reply.status
	if status == 0 or status == 429 or status >= 500:
		_lost("联机认证暂不可用，正在重连。")
		return false
	var payload: Variant = reply.body
	if status < 200 or status >= 300 or not (payload is Dictionary) or not payload.has("access_token"):
		notice.emit("匿名认证不可用，请检查 Supabase 配置；现有房间不会更换身份。")
		if _room.is_empty():
			_clear_room()
			room_changed.emit("", false)
		else:
			_lost("身份暂无法恢复，游戏暂停。")
			_blocked = true
		return false
	var id: String = payload.get("user", {}).get("id", "")
	if id.is_empty() or (not _user.is_empty() and id != _user):
		_lost("认证身份已变化，无法安全恢复房间。")
		_blocked = true
		return false
	_user = id
	_token = payload.access_token
	_refresh = payload.get("refresh_token", "")
	_token_until = _now() + float(payload.get("expires_in", 3600.0))
	_realtime.renew(_token)
	return true


func _rpc(name: String, body: Dictionary) -> Dictionary:
	var reply: Dictionary = await _post("/rest/v1/rpc/" + name, body, true)
	var status: int = reply.status
	var payload: Variant = reply.body
	if status == 409:
		return {"error": "conflict"}
	if status < 200 or status >= 300 or not (payload is Dictionary):
		if status == 401:
			_token_until = 0.0
		var message := "后端不可用，正在重连；游戏暂停。"
		if status in [403, 404]:
			message = "后端未授权或未安装联机迁移；游戏暂停。"
		_lost(message)
		return {"transport": true}
	return payload


func _post(path: String, body: Dictionary, authenticated: bool) -> Dictionary:
	var headers := PackedStringArray(["apikey: " + _key, "Content-Type: application/json"])
	if authenticated:
		headers.append("Authorization: Bearer " + _token)
	if _http.request(_url + path, headers, HTTPClient.METHOD_POST, JSON.stringify(body)) != OK:
		return {"status": 0, "body": null}
	var reply: Array = await _http.request_completed
	if reply[0] != HTTPRequest.RESULT_SUCCESS:
		return {"status": 0, "body": null}
	var bytes: PackedByteArray = reply[3]
	return {"status": int(reply[1]), "body": JSON.parse_string(bytes.get_string_from_utf8())}


func _lost(reason: String) -> void:
	_realtime.stop()
	_synced = false
	_tick_at = 0.0
	_due = _now() + _backoff
	_backoff = minf(_backoff * 2.0, _timeout)
	_set_pause(true, reason)


func _clear_room() -> void:
	_realtime.stop()
	_enter.clear()
	_room = ""
	_host = false
	_leaving = false
	_blocked = false
	_synced = false
	_tick_at = 0.0
	_backoff = 0.5
	_snapshot.clear()
	_pending_commit.clear()
	_outbox.clear()
	_ballot_id = ""
	_ballot_prompt = ""
	_rendered_version = -1
	_set_pause(false, "")


func _set_pause(value: bool, reason: String) -> void:
	if _paused != value:
		_paused = value
		if value:
			_input_generation += 1
		paused.emit(value)
	if value and _pause_reason != reason:
		notice.emit(reason)
	_pause_reason = reason


func _report(code: String) -> void:
	notice.emit(_describe(code))


static func _describe(code: String) -> String:
	return MESSAGES.get(code, code)


static func _number_env(key: String, fallback: float, minimum: float, maximum: float) -> float:
	var value := OS.get_environment(key)
	return clampf(value.to_float(), minimum, maximum) if value.is_valid_float() else fallback


static func _valid_url(url: String) -> bool:
	if url.contains("?") or url.contains("#") or url.contains("@"):
		return false
	if url.begins_with("https://"):
		return url.length() > 8
	var loopback := RegEx.new()
	loopback.compile("^http://(localhost|127\\.0\\.0\\.1)(:[0-9]+)?$")
	return loopback.search(url) != null


static func _public_key(key: String) -> bool:
	if key.begins_with("sb_publishable_"):
		return key.length() > 15 and not key.contains("\n") and not key.contains("\r")
	var parts := key.split(".")
	if parts.size() != 3 or key.contains("\n") or key.contains("\r"):
		return false
	var base64 := parts[1].replace("-", "+").replace("_", "/")
	base64 += "=".repeat((4 - base64.length() % 4) % 4)
	var claims: Variant = JSON.parse_string(Marshalls.base64_to_raw(base64).get_string_from_utf8())
	return claims is Dictionary and claims.get("role") == "anon"


static func _uuid() -> String:
	var bytes := Crypto.new().generate_random_bytes(16)
	bytes[6] = (bytes[6] & 15) | 64
	bytes[8] = (bytes[8] & 63) | 128
	var hex := bytes.hex_encode()
	return "%s-%s-%s-%s-%s" % [hex.substr(0, 8), hex.substr(8, 4), hex.substr(12, 4),
		hex.substr(16, 4), hex.substr(20)]


static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0
