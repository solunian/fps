class_name PlayerInput
extends RefCounted

const BTN_JUMP: int = 1 << 0
const BTN_CROUCH: int = 1 << 1
const BTN_WALK: int = 1 << 2
const BTN_FIRE: int = 1 << 3
const BTN_ALT_FIRE: int = 1 << 4
const BTN_RELOAD: int = 1 << 5
const BTN_INTERACT: int = 1 << 6
const BTN_DROP: int = 1 << 7
const BTN_SLOT_1: int = 1 << 8
const BTN_SLOT_2: int = 1 << 9
const BTN_SLOT_3: int = 1 << 10
const BTN_SLOT_4: int = 1 << 11
const BTN_SLOT_5: int = 1 << 12
const BTN_UTIL_SMOKE: int = 1 << 13
const BTN_UTIL_FLASH: int = 1 << 14
const BTN_UTIL_DISRUPT: int = 1 << 15
const BTN_UTIL_MOLLY: int = 1 << 16
const BTN_UTIL_HEAL: int = 1 << 17
const BTN_NEXT_WEAPON: int = 1 << 18
const BTN_PREV_WEAPON: int = 1 << 19

static func make_empty(seq: int = 0) -> Dictionary:
	return {
		"seq": seq,
		"mx": 0.0,
		"my": 0.0,
		"yaw": 0.0,
		"pitch": 0.0,
		"btn": 0,
	}

static func has_btn(inp: Dictionary, flag: int) -> bool:
	return (int(inp.get("btn", 0)) & flag) != 0

static func sanitize(inp: Dictionary) -> Dictionary:
	var mx: float = clampf(float(inp.get("mx", 0.0)), -1.0, 1.0)
	var my: float = clampf(float(inp.get("my", 0.0)), -1.0, 1.0)
	if is_nan(mx) or is_inf(mx):
		mx = 0.0
	if is_nan(my) or is_inf(my):
		my = 0.0
	var yaw: float = float(inp.get("yaw", 0.0))
	var pitch: float = float(inp.get("pitch", 0.0))
	if is_nan(yaw) or is_inf(yaw):
		yaw = 0.0
	if is_nan(pitch) or is_inf(pitch):
		pitch = 0.0
	yaw = wrapf(yaw, -PI, PI)
	pitch = clampf(pitch, deg_to_rad(-89.0), deg_to_rad(89.0))
	var btn: int = int(inp.get("btn", 0)) & 0x3FFFFF
	return {
		"seq": int(inp.get("seq", 0)),
		"mx": mx,
		"my": my,
		"yaw": yaw,
		"pitch": pitch,
		"btn": btn,
	}

static func capture_local(seq: int, yaw: float, pitch: float, input_blocked: bool, queued_buttons: int = 0) -> Dictionary:
	if input_blocked:
		return {
			"seq": seq,
			"mx": 0.0,
			"my": 0.0,
			"yaw": yaw,
			"pitch": pitch,
			"btn": 0,
		}
	var mx: float = 0.0
	var my: float = 0.0
	if Input.is_action_pressed("move_right"):
		mx += 1.0
	if Input.is_action_pressed("move_left"):
		mx -= 1.0
	if Input.is_action_pressed("move_back"):
		my += 1.0
	if Input.is_action_pressed("move_forward"):
		my -= 1.0
	var btn: int = queued_buttons
	if Input.is_action_pressed("jump"):
		btn |= BTN_JUMP
	if Input.is_action_pressed("crouch"):
		btn |= BTN_CROUCH
	if Input.is_action_pressed("walk"):
		btn |= BTN_WALK
	if Input.is_action_pressed("fire"):
		btn |= BTN_FIRE
	if Input.is_action_pressed("alt_fire"):
		btn |= BTN_ALT_FIRE
	if Input.is_action_pressed("reload"):
		btn |= BTN_RELOAD
	if Input.is_action_pressed("interact"):
		btn |= BTN_INTERACT
	return {
		"seq": seq,
		"mx": mx,
		"my": my,
		"yaw": yaw,
		"pitch": pitch,
		"btn": btn,
	}
