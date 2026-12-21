class_name WebSocketRelayPeer
extends MultiplayerPeerExtension

signal relay_disconnected(reason: String)

# Binary relay frame opcodes (must match cloud/lobby-worker/src/index.ts).
const OP_DATA: int = 0x01
const OP_ASSIGN_ID: int = 0x02
const OP_PEER_JOINED: int = 0x03
const OP_PEER_LEFT: int = 0x04
const OP_DISCONNECT_PEER: int = 0x05
const OP_ROOM_CLOSED: int = 0x06
const OP_PING: int = 0x07
const OP_PONG: int = 0x08
const DATA_HEADER_SIZE: int = 7 # opcode:u8 + peer_id:s32(LE) + channel:u8 + mode:u8
const MAX_PACKET_SIZE: int = 65536
const OUTBOUND_BUFFER_SIZE: int = 262144
const OUTBOUND_SNAPSHOT_SOFT_LIMIT: int = 196608
const PING_INTERVAL_MSEC: int = 1000

var socket: WebSocketPeer = null
var _status: MultiplayerPeer.ConnectionStatus = MultiplayerPeer.CONNECTION_DISCONNECTED
var _is_server_role: bool = false
var _unique_id: int = 0
var _target_peer: int = 0
var _transfer_channel: int = 0
var _transfer_mode: MultiplayerPeer.TransferMode = MultiplayerPeer.TRANSFER_MODE_RELIABLE
var _refuse_new: bool = false
var _connected_peers: Dictionary = {} # peer_id -> true
var _incoming_queue: Array[Dictionary] = [] # {"peer": int, "channel": int, "mode": int, "data": PackedByteArray}
var _last_ping_sent_msec: int = 0
var _last_rtt_ms: int = 0
var _room_closed_reason: String = ""

static func encode_data_frame(peer_id: int, channel: int, mode: int, payload: PackedByteArray) -> PackedByteArray:
	var frame: PackedByteArray = PackedByteArray()
	frame.resize(DATA_HEADER_SIZE)
	frame[0] = OP_DATA
	frame.encode_s32(1, peer_id)
	frame[5] = clampi(channel, 0, 255)
	frame[6] = clampi(mode, 0, 2)
	frame.append_array(payload)
	return frame

static func decode_data_frame(raw: PackedByteArray) -> Dictionary:
	if raw.size() < DATA_HEADER_SIZE or raw[0] != OP_DATA:
		return {}
	var peer_id: int = raw.decode_s32(1)
	var channel: int = raw[5]
	var mode_val: int = clampi(raw[6], 0, 2)
	var payload: PackedByteArray = raw.slice(DATA_HEADER_SIZE)
	return {
		"peer": peer_id,
		"channel": channel,
		"mode": mode_val,
		"data": payload,
	}

static func encode_ctrl_frame(opcode: int, value: int) -> PackedByteArray:
	var frame: PackedByteArray = PackedByteArray()
	frame.resize(5)
	frame[0] = opcode & 0xFF
	frame.encode_u32(1, maxi(0, value))
	return frame

func connect_as_host(ws_url: String, host_token: String) -> Error:
	_reset_state()
	_is_server_role = true
	_unique_id = 1
	var sep: String = "&" if "?" in ws_url else "?"
	var full_url: String = "%s%srole=host&token=%s" % [ws_url, sep, host_token.uri_encode()]
	return _open_socket(full_url)

func connect_as_client(ws_url: String) -> Error:
	_reset_state()
	_is_server_role = false
	_unique_id = 0
	var sep: String = "&" if "?" in ws_url else "?"
	var full_url: String = "%s%srole=client" % [ws_url, sep]
	return _open_socket(full_url)

func get_rtt_ms() -> int:
	return _last_rtt_ms

func get_close_reason() -> String:
	return _room_closed_reason

func _open_socket(full_url: String) -> Error:
	socket = WebSocketPeer.new()
	socket.outbound_buffer_size = OUTBOUND_BUFFER_SIZE
	socket.inbound_buffer_size = OUTBOUND_BUFFER_SIZE
	var err: Error = socket.connect_to_url(full_url)
	if err != OK:
		socket = null
		_status = MultiplayerPeer.CONNECTION_DISCONNECTED
		return err
	_status = MultiplayerPeer.CONNECTION_CONNECTING
	_last_ping_sent_msec = Time.get_ticks_msec()
	return OK

func _reset_state() -> void:
	if socket != null:
		socket.close(1000, "Reset")
		socket = null
	_status = MultiplayerPeer.CONNECTION_DISCONNECTED
	_is_server_role = false
	_unique_id = 0
	_target_peer = 0
	_connected_peers.clear()
	_incoming_queue.clear()
	_last_rtt_ms = 0
	_room_closed_reason = ""

func _get_packet_script() -> PackedByteArray:
	if _incoming_queue.is_empty():
		return PackedByteArray()
	var pkt: Dictionary = _incoming_queue.pop_front() as Dictionary
	return pkt["data"] as PackedByteArray

func _put_packet_script(p_buffer: PackedByteArray) -> Error:
	if socket == null or _status != MultiplayerPeer.CONNECTION_CONNECTED:
		return ERR_UNCONFIGURED
	if p_buffer.size() > MAX_PACKET_SIZE:
		return ERR_PARAMETER_RANGE_ERROR
	var frame: PackedByteArray = encode_data_frame(_target_peer, _transfer_channel, int(_transfer_mode), p_buffer)
	if _transfer_mode != MultiplayerPeer.TRANSFER_MODE_RELIABLE:
		var buffered: int = socket.get_current_outbound_buffered_amount()
		var limit: int = OUTBOUND_SNAPSHOT_SOFT_LIMIT if _transfer_channel == 1 else OUTBOUND_BUFFER_SIZE
		if buffered + frame.size() > limit:
			return ERR_BUSY
	return socket.send(frame, WebSocketPeer.WRITE_MODE_BINARY)

func _get_available_packet_count() -> int:
	return _incoming_queue.size()

func _get_max_packet_size() -> int:
	return MAX_PACKET_SIZE

func _get_packet_peer() -> int:
	if _incoming_queue.is_empty():
		return 0
	return int((_incoming_queue[0] as Dictionary)["peer"])

func _get_packet_channel() -> int:
	if _incoming_queue.is_empty():
		return 0
	return int((_incoming_queue[0] as Dictionary)["channel"])

func _get_packet_mode() -> MultiplayerPeer.TransferMode:
	if _incoming_queue.is_empty():
		return MultiplayerPeer.TRANSFER_MODE_RELIABLE
	return int((_incoming_queue[0] as Dictionary)["mode"]) as MultiplayerPeer.TransferMode

func _set_transfer_channel(p_channel: int) -> void:
	_transfer_channel = clampi(p_channel, 0, 255)

func _get_transfer_channel() -> int:
	return _transfer_channel

func _set_transfer_mode(p_mode: MultiplayerPeer.TransferMode) -> void:
	_transfer_mode = p_mode

func _get_transfer_mode() -> MultiplayerPeer.TransferMode:
	return _transfer_mode

func _set_target_peer(p_peer: int) -> void:
	_target_peer = p_peer

func _get_unique_id() -> int:
	return _unique_id

func _is_server() -> bool:
	return _is_server_role

func _is_refusing_new_connections() -> bool:
	return _refuse_new

func _set_refuse_new_connections(p_enable: bool) -> void:
	_refuse_new = p_enable

func _is_server_relay_supported() -> bool:
	return true

func _get_connection_status() -> MultiplayerPeer.ConnectionStatus:
	return _status

func _close() -> void:
	if socket != null:
		socket.close(1000, "Closed")
		socket = null
	var was_connected: bool = _status == MultiplayerPeer.CONNECTION_CONNECTED
	_status = MultiplayerPeer.CONNECTION_DISCONNECTED
	if was_connected and _is_server_role:
		for pid_v: Variant in _connected_peers.keys():
			peer_disconnected.emit(int(pid_v))
	_connected_peers.clear()
	_incoming_queue.clear()

func _disconnect_peer(p_peer: int, _p_force: bool) -> void:
	if not _is_server_role or socket == null or _status != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	if _connected_peers.has(p_peer):
		socket.send(encode_ctrl_frame(OP_DISCONNECT_PEER, p_peer), WebSocketPeer.WRITE_MODE_BINARY)

func _poll() -> void:
	if socket == null:
		return
	socket.poll()
	var ws_state: WebSocketPeer.State = socket.get_ready_state()

	if ws_state == WebSocketPeer.STATE_CLOSED:
		var reason: String = socket.get_close_reason()
		if _room_closed_reason.is_empty() and not reason.is_empty():
			_room_closed_reason = reason
		socket = null
		var was_connected: bool = _status == MultiplayerPeer.CONNECTION_CONNECTED
		var was_connecting: bool = _status == MultiplayerPeer.CONNECTION_CONNECTING
		_status = MultiplayerPeer.CONNECTION_DISCONNECTED
		_incoming_queue.clear()
		if was_connected:
			if _is_server_role:
				for pid_v: Variant in _connected_peers.keys():
					peer_disconnected.emit(int(pid_v))
			else:
				peer_disconnected.emit(1)
		_connected_peers.clear()
		if was_connected or was_connecting:
			relay_disconnected.emit(_room_closed_reason)
		return

	if ws_state != WebSocketPeer.STATE_OPEN:
		return

	# Periodically measure edge RTT via lightweight opcode ping.
	var now_ms: int = Time.get_ticks_msec()
	if now_ms - _last_ping_sent_msec >= PING_INTERVAL_MSEC:
		_last_ping_sent_msec = now_ms
		socket.send(encode_ctrl_frame(OP_PING, now_ms & 0xFFFFFFFF), WebSocketPeer.WRITE_MODE_BINARY)

	while socket != null and socket.get_available_packet_count() > 0:
		var raw: PackedByteArray = socket.get_packet()
		if raw.is_empty():
			continue
		var opcode: int = raw[0]
		match opcode:
			OP_DATA:
				var decoded: Dictionary = decode_data_frame(raw)
				if not decoded.is_empty():
					_incoming_queue.append(decoded)
			OP_ASSIGN_ID:
				if raw.size() >= 5:
					var assigned_id: int = int(raw.decode_u32(1))
					if _is_server_role:
						_unique_id = 1
						_status = MultiplayerPeer.CONNECTION_CONNECTED
					elif _status == MultiplayerPeer.CONNECTION_CONNECTING and assigned_id >= 2:
						_unique_id = assigned_id
						_status = MultiplayerPeer.CONNECTION_CONNECTED
						peer_connected.emit(1)
			OP_PEER_JOINED:
				if _is_server_role and raw.size() >= 5:
					var pid: int = int(raw.decode_u32(1))
					if pid >= 2:
						if _refuse_new:
							socket.send(encode_ctrl_frame(OP_DISCONNECT_PEER, pid), WebSocketPeer.WRITE_MODE_BINARY)
						elif not _connected_peers.has(pid):
							_connected_peers[pid] = true
							peer_connected.emit(pid)
			OP_PEER_LEFT:
				if _is_server_role and raw.size() >= 5:
					var pid: int = int(raw.decode_u32(1))
					if _connected_peers.erase(pid):
						peer_disconnected.emit(pid)
			OP_ROOM_CLOSED:
				var was_conn: bool = _status == MultiplayerPeer.CONNECTION_CONNECTED
				var was_server: bool = _is_server_role
				_room_closed_reason = "Host closed the relay room."
				if was_conn and not was_server:
					peer_disconnected.emit(1)
				_close()
				relay_disconnected.emit(_room_closed_reason)
				return
			OP_PONG:
				if raw.size() >= 5:
					var sent_ms: int = int(raw.decode_u32(1))
					var rtt: int = (Time.get_ticks_msec() & 0xFFFFFFFF) - sent_ms
					if rtt >= 0 and rtt < 10000:
						_last_rtt_ms = rtt
