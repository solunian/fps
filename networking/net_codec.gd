class_name NetCodec
extends RefCounted

# Compact binary wire formats for high-frequency unreliable LAN/Wi-Fi traffic.
# Reduces packet size by ~5-8x compared to Godot Variant Dictionaries, lowering
# Wi-Fi airtime contention, MTU fragmentation risk, and serialization overhead.

const INPUT_PROTOCOL_VERSION: int = 1
const INPUT_MAX_COUNT: int = 16
const INPUT_RECORD_SIZE: int = 14 # seq:u32 + mx:i8 + my:i8 + yaw:i16 + pitch:i16 + btn:u32

const SNAP_PROTOCOL_VERSION: int = 1
const SNAP_HEADER_SIZE: int = 15 # ver:u8 + srv_time:f32 + r_timer:f32 + dm_timer:f32 + obj_flags:u8 + pcount:u8
const SNAP_OBJ_SIZE: int = 26 # flags:u8 + cid:s32 + iactor:s32 + pos:3xf32 + cd:f32 + iprog:u8
const SNAP_PLAYER_SIZE: int = 38 # pid:s32 + pos:3xf32 + vel:3xf32 + yaw:i16 + pitch:i16 + flags:u8 + wid:u8 + seq:u32
const SNAP_MAX_PLAYERS: int = 32

const SHOT_PROTOCOL_VERSION: int = 1
const SHOT_MAX_COUNT: int = 4
const SHOT_MAX_DIRS: int = 24
const SHOT_FIXED_SIZE: int = 23 # seq:u32 + wid:u8 + flags:u8 + view_time:f32 + origin:3xf32 + dir_count:u8
const SHOT_DEDUP_WINDOW: int = 64

const SITE_NAMES: Array[String] = ["", "A", "B", "C"]

static func _encode_i8_unit(v: float) -> int:
	if is_nan(v) or is_inf(v):
		return 0
	return clampi(roundi(clampf(v, -1.0, 1.0) * 127.0), -127, 127)

static func _decode_i8_unit(raw_u8: int) -> float:
	var s: int = raw_u8 if raw_u8 < 128 else raw_u8 - 256
	return clampf(float(s) / 127.0, -1.0, 1.0)

static func _encode_angle_rad(rad: float, max_abs: float) -> int:
	if is_nan(rad) or is_inf(rad):
		return 0
	var norm: float = clampf(rad / max_abs, -1.0, 1.0)
	return clampi(roundi(norm * 32767.0), -32767, 32767)

static func _decode_angle_rad(raw_s16: int, max_abs: float) -> float:
	return clampf((float(raw_s16) / 32767.0) * max_abs, -max_abs, max_abs)

static func _site_to_idx(site: String) -> int:
	match site:
		"A":
			return 1
		"B":
			return 2
		"C":
			return 3
		_:
			return 0

static func encode_inputs(inputs: Array) -> PackedByteArray:
	var count: int = mini(inputs.size(), INPUT_MAX_COUNT)
	var spb: StreamPeerBuffer = StreamPeerBuffer.new()
	spb.resize(2 + count * INPUT_RECORD_SIZE)
	spb.put_u8(INPUT_PROTOCOL_VERSION)
	spb.put_u8(count)
	var start: int = inputs.size() - count
	for i: int in range(start, inputs.size()):
		var inp: Dictionary = inputs[i] as Dictionary
		var yaw: float = wrapf(float(inp.get("yaw", 0.0)), -PI, PI)
		var pitch: float = clampf(float(inp.get("pitch", 0.0)), deg_to_rad(-89.0), deg_to_rad(89.0))
		spb.put_u32(maxi(0, int(inp.get("seq", 0))))
		spb.put_u8(_encode_i8_unit(float(inp.get("mx", 0.0))) & 0xFF)
		spb.put_u8(_encode_i8_unit(float(inp.get("my", 0.0))) & 0xFF)
		spb.put_16(_encode_angle_rad(yaw, PI))
		spb.put_16(_encode_angle_rad(pitch, PI * 0.5))
		spb.put_u32(int(inp.get("btn", 0)) & 0x3FFFFF)
	return spb.data_array

static func decode_inputs(bytes: PackedByteArray) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if bytes.size() < 2:
		return out
	var spb: StreamPeerBuffer = StreamPeerBuffer.new()
	spb.data_array = bytes
	var ver: int = spb.get_u8()
	if ver != INPUT_PROTOCOL_VERSION:
		return out
	var count: int = spb.get_u8()
	if count <= 0 or count > INPUT_MAX_COUNT:
		return out
	if bytes.size() < 2 + count * INPUT_RECORD_SIZE:
		return out
	for _i: int in range(count):
		var seq: int = spb.get_u32()
		var mx: float = _decode_i8_unit(spb.get_u8())
		var my: float = _decode_i8_unit(spb.get_u8())
		var yaw: float = wrapf(_decode_angle_rad(spb.get_16(), PI), -PI, PI)
		var pitch: float = clampf(_decode_angle_rad(spb.get_16(), PI * 0.5), deg_to_rad(-89.0), deg_to_rad(89.0))
		var btn: int = spb.get_u32() & 0x3FFFFF
		out.append({
			"seq": seq,
			"mx": mx,
			"my": my,
			"yaw": yaw,
			"pitch": pitch,
			"btn": btn,
		})
	return out

static func encode_snapshot(
	srv_time: float,
	players_dict: Dictionary,
	obj_s: Dictionary,
	r_timer: float,
	dm_t: float
) -> PackedByteArray:
	var pids: Array = players_dict.keys()
	var pcount: int = mini(pids.size(), SNAP_MAX_PLAYERS)
	var spb: StreamPeerBuffer = StreamPeerBuffer.new()
	spb.resize(SNAP_HEADER_SIZE + SNAP_OBJ_SIZE + pcount * SNAP_PLAYER_SIZE)

	spb.put_u8(SNAP_PROTOCOL_VERSION)
	spb.put_float(srv_time)
	spb.put_float(r_timer)
	spb.put_float(dm_t)
	spb.put_u8(1) # obj_flags: bit 0 = obj block present
	spb.put_u8(pcount)

	# Objective state block (26 bytes)
	var obj_st: int = clampi(int(obj_s.get("st", 0)), 0, 7)
	var obj_half: int = 1 if bool(obj_s.get("half", false)) else 0
	var obj_site_idx: int = _site_to_idx(str(obj_s.get("site", "")))
	var packed_obj_flags: int = obj_st | (obj_half << 3) | (obj_site_idx << 4)
	var obj_pos: Vector3 = obj_s.get("pos", Vector3.ZERO) as Vector3
	var obj_iprog: int = clampi(roundi(clampf(float(obj_s.get("iprog", 0.0)), 0.0, 1.0) * 255.0), 0, 255)
	spb.put_u8(packed_obj_flags)
	spb.put_32(int(obj_s.get("cid", -1)))
	spb.put_32(int(obj_s.get("iactor", -1)))
	spb.put_float(obj_pos.x)
	spb.put_float(obj_pos.y)
	spb.put_float(obj_pos.z)
	spb.put_float(float(obj_s.get("cd", 0.0)))
	spb.put_u8(obj_iprog)

	# Player state blocks (38 bytes each)
	for i: int in range(pcount):
		var pid: int = int(pids[i])
		var d: Dictionary = players_dict[pids[i]] as Dictionary
		var pos: Vector3 = d["p"] as Vector3
		var vel: Vector3 = d["v"] as Vector3
		var yaw: float = wrapf(float(d["y"]), -PI, PI)
		var pitch: float = clampf(float(d["pi"]), deg_to_rad(-89.0), deg_to_rad(89.0))
		var pflags: int = 0
		if bool(d["c"]):
			pflags |= 1 << 0
		if bool(d["g"]):
			pflags |= 1 << 1
		if bool(d["a"]):
			pflags |= 1 << 2
		var wid_idx: int = clampi(WeaponRegistry.get_weapon_net_index(str(d["w"])), 0, 255)
		spb.put_32(pid)
		spb.put_float(pos.x)
		spb.put_float(pos.y)
		spb.put_float(pos.z)
		spb.put_float(vel.x)
		spb.put_float(vel.y)
		spb.put_float(vel.z)
		spb.put_16(_encode_angle_rad(yaw, PI))
		spb.put_16(_encode_angle_rad(pitch, PI * 0.5))
		spb.put_u8(pflags)
		spb.put_u8(wid_idx)
		spb.put_u32(maxi(0, int(d["seq"])))

	return spb.data_array

static func decode_snapshot(bytes: PackedByteArray) -> Dictionary:
	if bytes.size() < SNAP_HEADER_SIZE:
		return {}
	var spb: StreamPeerBuffer = StreamPeerBuffer.new()
	spb.data_array = bytes
	var ver: int = spb.get_u8()
	if ver != SNAP_PROTOCOL_VERSION:
		return {}
	var srv_time: float = spb.get_float()
	var r_timer: float = spb.get_float()
	var dm_t: float = spb.get_float()
	if not is_finite(srv_time) or not is_finite(r_timer) or not is_finite(dm_t):
		return {}
	var obj_flags: int = spb.get_u8()
	var pcount: int = spb.get_u8()
	if pcount < 0 or pcount > SNAP_MAX_PLAYERS:
		return {}
	var expected_size: int = SNAP_HEADER_SIZE + (SNAP_OBJ_SIZE if (obj_flags & 1) != 0 else 0) + pcount * SNAP_PLAYER_SIZE
	if bytes.size() < expected_size:
		return {}

	var obj_s: Dictionary = {}
	if (obj_flags & 1) != 0:
		var packed_obj_flags: int = spb.get_u8()
		var cid: int = spb.get_32()
		var iactor: int = spb.get_32()
		var ox: float = spb.get_float()
		var oy: float = spb.get_float()
		var oz: float = spb.get_float()
		var cd: float = spb.get_float()
		var iprog_u8: int = spb.get_u8()
		var obj_pos: Vector3 = Vector3(ox, oy, oz)
		if not obj_pos.is_finite() or not is_finite(cd):
			return {}
		var site_idx: int = clampi((packed_obj_flags >> 4) & 0x3, 0, SITE_NAMES.size() - 1)
		obj_s = {
			"st": packed_obj_flags & 0x7,
			"half": ((packed_obj_flags >> 3) & 1) != 0,
			"site": SITE_NAMES[site_idx],
			"cid": cid,
			"iactor": iactor,
			"pos": obj_pos,
			"cd": cd,
			"iprog": float(iprog_u8) / 255.0,
		}

	var pstates: Dictionary = {}
	for _i: int in range(pcount):
		var pid: int = spb.get_32()
		var px: float = spb.get_float()
		var py: float = spb.get_float()
		var pz: float = spb.get_float()
		var vx: float = spb.get_float()
		var vy: float = spb.get_float()
		var vz: float = spb.get_float()
		var yaw: float = wrapf(_decode_angle_rad(spb.get_16(), PI), -PI, PI)
		var pitch: float = clampf(_decode_angle_rad(spb.get_16(), PI * 0.5), deg_to_rad(-89.0), deg_to_rad(89.0))
		var pflags: int = spb.get_u8()
		var wid_idx: int = spb.get_u8()
		var seq: int = spb.get_u32()
		var pos: Vector3 = Vector3(px, py, pz)
		var vel: Vector3 = Vector3(vx, vy, vz)
		if not pos.is_finite() or not vel.is_finite() or not is_finite(yaw) or not is_finite(pitch):
			continue
		pstates[pid] = {
			"p": pos,
			"v": vel,
			"y": yaw,
			"pi": pitch,
			"c": (pflags & (1 << 0)) != 0,
			"g": (pflags & (1 << 1)) != 0,
			"a": (pflags & (1 << 2)) != 0,
			"w": WeaponRegistry.get_weapon_id_by_net_index(wid_idx),
			"seq": seq,
		}

	return {
		"t": srv_time,
		"r_timer": r_timer,
		"dm_t": dm_t,
		"obj": obj_s,
		"players": pstates,
	}

static func encode_shots(shots: Array) -> PackedByteArray:
	var count: int = mini(shots.size(), SHOT_MAX_COUNT)
	var spb: StreamPeerBuffer = StreamPeerBuffer.new()
	var total_bytes: int = 2
	var start: int = shots.size() - count
	for i: int in range(start, shots.size()):
		var sh: Dictionary = shots[i] as Dictionary
		var dirs: PackedVector3Array = sh.get("dirs", PackedVector3Array()) as PackedVector3Array
		total_bytes += SHOT_FIXED_SIZE + mini(dirs.size(), SHOT_MAX_DIRS) * 12
	spb.resize(total_bytes)
	spb.put_u8(SHOT_PROTOCOL_VERSION)
	spb.put_u8(count)
	for i: int in range(start, shots.size()):
		var sh: Dictionary = shots[i] as Dictionary
		var origin: Vector3 = sh.get("origin", Vector3.ZERO) as Vector3
		var dirs: PackedVector3Array = sh.get("dirs", PackedVector3Array()) as PackedVector3Array
		var dcount: int = mini(dirs.size(), SHOT_MAX_DIRS)
		var wid_idx: int = clampi(WeaponRegistry.get_weapon_net_index(str(sh.get("wid", ""))), 0, 255)
		var flags: int = 1 if bool(sh.get("is_alt", false)) else 0
		spb.put_u32(maxi(0, int(sh.get("seq", 0))))
		spb.put_u8(wid_idx)
		spb.put_u8(flags)
		spb.put_float(float(sh.get("view_time", -1.0)))
		spb.put_float(origin.x)
		spb.put_float(origin.y)
		spb.put_float(origin.z)
		spb.put_u8(dcount)
		for j: int in range(dcount):
			var d: Vector3 = dirs[j]
			spb.put_float(d.x)
			spb.put_float(d.y)
			spb.put_float(d.z)
	return spb.data_array

static func decode_shots(bytes: PackedByteArray) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if bytes.size() < 2:
		return out
	var spb: StreamPeerBuffer = StreamPeerBuffer.new()
	spb.data_array = bytes
	var ver: int = spb.get_u8()
	if ver != SHOT_PROTOCOL_VERSION:
		return out
	var count: int = spb.get_u8()
	if count <= 0 or count > SHOT_MAX_COUNT:
		return out
	for _i: int in range(count):
		if spb.get_available_bytes() < SHOT_FIXED_SIZE:
			return []
		var seq: int = spb.get_u32()
		var wid_idx: int = spb.get_u8()
		var flags: int = spb.get_u8()
		var view_time: float = spb.get_float()
		var ox: float = spb.get_float()
		var oy: float = spb.get_float()
		var oz: float = spb.get_float()
		var dcount: int = spb.get_u8()
		if dcount < 0 or dcount > SHOT_MAX_DIRS:
			return []
		if spb.get_available_bytes() < dcount * 12:
			return []
		var origin: Vector3 = Vector3(ox, oy, oz)
		var origin_valid: bool = origin.is_finite()
		var dirs: PackedVector3Array = PackedVector3Array()
		var dirs_valid: bool = true
		for _j: int in range(dcount):
			var d: Vector3 = Vector3(spb.get_float(), spb.get_float(), spb.get_float())
			if not d.is_finite() or d.length_squared() < 0.000001:
				dirs_valid = false
			elif origin_valid:
				dirs.append(d.normalized())
		if not origin_valid or not dirs_valid:
			continue
		if not is_finite(view_time):
			view_time = -1.0
		out.append({
			"seq": seq,
			"wid": WeaponRegistry.get_weapon_id_by_net_index(wid_idx),
			"is_alt": (flags & 1) != 0,
			"view_time": view_time,
			"origin": origin,
			"dirs": dirs,
		})
	return out

static func accept_shot_seq(state: Dictionary, seq: int) -> bool:
	if seq <= 0:
		return false
	var max_seq: int = int(state.get("max", 0))
	if seq + SHOT_DEDUP_WINDOW <= max_seq:
		return false
	var seen: Dictionary = state.get("seen", {}) as Dictionary
	if seen.has(seq):
		return false
	seen[seq] = true
	if seq > max_seq:
		max_seq = seq
		var cutoff: int = max_seq - SHOT_DEDUP_WINDOW
		for old_k: Variant in seen.keys():
			if int(old_k) <= cutoff:
				seen.erase(old_k)
	state["max"] = max_seq
	state["seen"] = seen
	return true
