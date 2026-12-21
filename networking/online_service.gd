class_name OnlineService
extends Node

signal rooms_fetched(rooms: Array, error_msg: String)
signal room_registered(room: Dictionary, host_token: String, error_msg: String)
signal room_resolved(room: Dictionary, error_msg: String)
signal heartbeat_completed(ok: bool, error_msg: String)
signal upnp_completed(ok: bool, external_ip: String, status_msg: String)

const ROOM_CODE_ALPHABET: String = "23456789ABCDEFGHJKMNPQRSTUVWXYZ"
const ROOM_CODE_LENGTH: int = 6
const HTTP_TIMEOUT_SEC: float = 10.0

var registry_url_override: String = ""
var _active_upnp_port: int = -1
var _upnp_thread: Thread = null
var _upnp_busy: bool = false
var _upnp_result_ready: bool = false
var _upnp_result: Dictionary = {}

func _ready() -> void:
	var env_url: String = OS.get_environment("FPS_REGISTRY_URL").strip_edges()
	if not env_url.is_empty():
		registry_url_override = normalize_registry_url(env_url)

func _process(_delta: float) -> void:
	if _upnp_result_ready:
		_upnp_result_ready = false
		if _upnp_thread != null and _upnp_thread.is_started():
			_upnp_thread.wait_to_finish()
			_upnp_thread = null
		_upnp_busy = false
		var ok: bool = bool(_upnp_result.get("ok", false))
		var ext_ip: String = str(_upnp_result.get("external_ip", ""))
		var msg: String = str(_upnp_result.get("message", ""))
		if ok:
			_active_upnp_port = int(_upnp_result.get("port", -1))
		upnp_completed.emit(ok, ext_ip, msg)

func _exit_tree() -> void:
	if _upnp_thread != null and _upnp_thread.is_started():
		_upnp_thread.wait_to_finish()
		_upnp_thread = null
	clear_upnp_mapping()

static func normalize_registry_url(raw: String) -> String:
	var s: String = raw.strip_edges()
	while s.ends_with("/"):
		s = s.substr(0, s.length() - 1)
	if s.is_empty():
		return ""
	if not s.begins_with("http://") and not s.begins_with("https://"):
		if s.begins_with("127.0.0.1") or s.begins_with("localhost"):
			s = "http://" + s
		else:
			s = "https://" + s
	return s

static func normalize_room_code(raw: String) -> String:
	var cleaned: String = raw.strip_edges().to_upper().replace(" ", "").replace("-", "")
	return cleaned

static func is_valid_room_code(raw: String) -> bool:
	var code: String = normalize_room_code(raw)
	if code.length() != ROOM_CODE_LENGTH:
		return false
	for i: int in range(code.length()):
		if not (code[i] in ROOM_CODE_ALPHABET):
			return false
	return true

static func registry_to_ws_origin(registry_http_url: String) -> String:
	var base: String = normalize_registry_url(registry_http_url)
	if base.begins_with("https://"):
		return "wss://" + base.substr(8)
	if base.begins_with("http://"):
		return "ws://" + base.substr(7)
	return base

static func build_relay_url(registry_http_url: String, code: String) -> String:
	var ws_origin: String = registry_to_ws_origin(registry_http_url)
	if ws_origin.is_empty():
		return ""
	return "%s/api/relay/%s" % [ws_origin, normalize_room_code(code)]

func get_registry_url() -> String:
	if not registry_url_override.is_empty():
		return normalize_registry_url(registry_url_override)
	if SettingsManager != null and "online_registry_url" in SettingsManager:
		return normalize_registry_url(str(SettingsManager.online_registry_url))
	return ""

func has_registry_url() -> bool:
	return not get_registry_url().is_empty()

func _make_http() -> HTTPRequest:
	var req: HTTPRequest = HTTPRequest.new()
	req.timeout = HTTP_TIMEOUT_SEC
	add_child(req)
	return req

func _parse_json_dict(body: PackedByteArray) -> Dictionary:
	var txt: String = body.get_string_from_utf8()
	if txt.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(txt)
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}

func fetch_rooms() -> void:
	var base: String = get_registry_url()
	if base.is_empty():
		rooms_fetched.emit([], "Set a Registry URL first (see cloud/lobby-worker/README.md).")
		return
	var req: HTTPRequest = _make_http()
	req.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
		req.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS:
			rooms_fetched.emit([], "Network error reaching registry (code %d)." % result)
			return
		var data: Dictionary = _parse_json_dict(body)
		if code < 200 or code >= 300:
			rooms_fetched.emit([], str(data.get("error", "Registry HTTP %d" % code)))
			return
		var rooms_var: Variant = data.get("rooms", [])
		var out: Array = rooms_var as Array if rooms_var is Array else []
		rooms_fetched.emit(out, "")
	)
	var err: Error = req.request(base + "/api/rooms", PackedStringArray(["Accept: application/json"]), HTTPClient.METHOD_GET)
	if err != OK:
		req.queue_free()
		rooms_fetched.emit([], "Failed to start request (err %d)." % err)

func register_room(payload: Dictionary) -> void:
	var base: String = get_registry_url()
	if base.is_empty():
		room_registered.emit({}, "", "Set a Registry URL first (see cloud/lobby-worker/README.md).")
		return
	var req: HTTPRequest = _make_http()
	req.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
		req.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS:
			room_registered.emit({}, "", "Could not reach registry (code %d)." % result)
			return
		var data: Dictionary = _parse_json_dict(body)
		if code < 200 or code >= 300:
			room_registered.emit({}, "", str(data.get("error", "Registry HTTP %d" % code)))
			return
		var room: Dictionary = data.get("room", {}) as Dictionary if data.get("room") is Dictionary else {}
		var token: String = str(data.get("host_token", ""))
		if room.is_empty() or token.is_empty():
			room_registered.emit({}, "", "Malformed registry response.")
			return
		room_registered.emit(room, token, "")
	)
	var headers: PackedStringArray = PackedStringArray(["Content-Type: application/json", "Accept: application/json"])
	var err: Error = req.request(base + "/api/rooms", headers, HTTPClient.METHOD_POST, JSON.stringify(payload))
	if err != OK:
		req.queue_free()
		room_registered.emit({}, "", "Failed to start register request (err %d)." % err)

func lookup_room_code(raw_code: String) -> void:
	var base: String = get_registry_url()
	if base.is_empty():
		room_resolved.emit({}, "Set a Registry URL first (see cloud/lobby-worker/README.md).")
		return
	var code: String = normalize_room_code(raw_code)
	if not is_valid_room_code(code):
		room_resolved.emit({}, "Enter a valid 6-character room code.")
		return
	var req: HTTPRequest = _make_http()
	req.request_completed.connect(func(result: int, status_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
		req.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS:
			room_resolved.emit({}, "Could not reach registry (code %d)." % result)
			return
		var data: Dictionary = _parse_json_dict(body)
		if status_code < 200 or status_code >= 300:
			room_resolved.emit({}, str(data.get("error", "Room not found (HTTP %d)." % status_code)))
			return
		var room: Dictionary = data.get("room", {}) as Dictionary if data.get("room") is Dictionary else {}
		if room.is_empty():
			room_resolved.emit({}, "Room not found or expired.")
			return
		room_resolved.emit(room, "")
	)
	var err: Error = req.request(base + "/api/rooms/" + code, PackedStringArray(["Accept: application/json"]), HTTPClient.METHOD_GET)
	if err != OK:
		req.queue_free()
		room_resolved.emit({}, "Failed to lookup room (err %d)." % err)

func send_heartbeat(code: String, host_token: String, payload: Dictionary) -> void:
	var base: String = get_registry_url()
	if base.is_empty() or code.is_empty() or host_token.is_empty():
		return
	var req: HTTPRequest = _make_http()
	req.request_completed.connect(func(result: int, status_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
		req.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS:
			heartbeat_completed.emit(false, "Heartbeat network error (%d)" % result)
			return
		if status_code >= 200 and status_code < 300:
			heartbeat_completed.emit(true, "")
		else:
			var data: Dictionary = _parse_json_dict(body)
			heartbeat_completed.emit(false, str(data.get("error", "HTTP %d" % status_code)))
	)
	var headers: PackedStringArray = PackedStringArray([
		"Content-Type: application/json",
		"X-Host-Token: " + host_token,
	])
	var err: Error = req.request(base + "/api/rooms/" + normalize_room_code(code) + "/heartbeat", headers, HTTPClient.METHOD_POST, JSON.stringify(payload))
	if err != OK:
		req.queue_free()
		heartbeat_completed.emit(false, "Heartbeat start error (%d)" % err)

func unregister_room(code: String, host_token: String) -> void:
	var base: String = get_registry_url()
	if base.is_empty() or code.is_empty() or host_token.is_empty():
		return
	var req: HTTPRequest = _make_http()
	req.request_completed.connect(func(_r: int, _c: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
		req.queue_free()
	)
	var headers: PackedStringArray = PackedStringArray(["X-Host-Token: " + host_token])
	var err: Error = req.request(base + "/api/rooms/" + normalize_room_code(code), headers, HTTPClient.METHOD_DELETE)
	if err != OK:
		req.queue_free()

func start_upnp_mapping(port: int) -> void:
	if OS.has_feature("web") or _upnp_busy:
		return
	_upnp_busy = true
	_upnp_result_ready = false
	_upnp_thread = Thread.new()
	var err: Error = _upnp_thread.start(_upnp_worker.bind(port))
	if err != OK:
		_upnp_busy = false
		_upnp_thread = null
		upnp_completed.emit(false, "", "Could not start UPnP worker thread.")

func _upnp_worker(port: int) -> void:
	var upnp: UPNP = UPNP.new()
	var disc: int = upnp.discover(2000, 2, "InternetGatewayDevice")
	if disc != UPNP.UPNP_RESULT_SUCCESS:
		_upnp_result = {"ok": false, "port": port, "external_ip": "", "message": "UPnP unavailable on router (err %d). Use Cloud Relay or port-forward UDP %d." % [disc, port]}
		_upnp_result_ready = true
		return
	var gw: UPNPDevice = upnp.get_gateway()
	if gw == null or not gw.is_valid_gateway():
		_upnp_result = {"ok": false, "port": port, "external_ip": "", "message": "No valid UPnP gateway found. Use Cloud Relay or port-forward UDP %d." % port}
		_upnp_result_ready = true
		return
	var map_err: int = upnp.add_port_mapping(port, port, "FPS Tactical Multiplayer", "UDP", 0)
	if map_err != UPNP.UPNP_RESULT_SUCCESS:
		_upnp_result = {"ok": false, "port": port, "external_ip": "", "message": "UPnP port map failed (err %d). Use Cloud Relay or port-forward UDP %d." % [map_err, port]}
		_upnp_result_ready = true
		return
	var ext_ip: String = upnp.query_external_address()
	_upnp_result = {
		"ok": true,
		"port": port,
		"external_ip": ext_ip,
		"message": "UPnP opened UDP %d" % port,
	}
	_upnp_result_ready = true

func clear_upnp_mapping() -> void:
	if OS.has_feature("web") or _active_upnp_port <= 0:
		return
	var port: int = _active_upnp_port
	_active_upnp_port = -1
	var upnp: UPNP = UPNP.new()
	if upnp.discover(1000, 1, "InternetGatewayDevice") == UPNP.UPNP_RESULT_SUCCESS:
		var gw: UPNPDevice = upnp.get_gateway()
		if gw != null and gw.is_valid_gateway():
			upnp.delete_port_mapping(port, "UDP")
