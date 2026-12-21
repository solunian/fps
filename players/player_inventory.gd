class_name PlayerInventory
extends Node

signal inventory_changed

# Slot -> weapon dict: {"id": String, "mag": int, "reserve": int}
var primary: Dictionary = {}
var secondary: Dictionary = {}
var melee: Dictionary = {}
var utility: Dictionary = {
	GameEnums.UtilityType.SMOKE: 0,
	GameEnums.UtilityType.FLASH: 0,
	GameEnums.UtilityType.DISRUPT: 0,
	GameEnums.UtilityType.MOLLY: 0,
	GameEnums.UtilityType.HEAL: 0,
}
var has_objective: bool = false
var active_slot: int = GameEnums.WeaponSlot.SECONDARY

# Track purchases made during the current prep phase for refund support
var prep_purchases: Array[Dictionary] = []

func reset_default() -> void:
	primary = {}
	secondary = _make_weapon_entry(WeaponRegistry.get_default_secondary())
	melee = _make_weapon_entry(WeaponRegistry.get_default_melee())
	utility = {
		GameEnums.UtilityType.SMOKE: 0,
		GameEnums.UtilityType.FLASH: 0,
		GameEnums.UtilityType.DISRUPT: 0,
		GameEnums.UtilityType.MOLLY: 0,
		GameEnums.UtilityType.HEAL: 0,
	}
	has_objective = false
	active_slot = GameEnums.WeaponSlot.SECONDARY
	prep_purchases.clear()
	inventory_changed.emit()

func refill_for_new_round(retain_weapons: bool) -> void:
	prep_purchases.clear()
	if not retain_weapons:
		reset_default()
		return
	# Retained weapons keep their type and get topped up reserve
	if not primary.is_empty():
		var w: WeaponResource = WeaponRegistry.get_weapon(str(primary.get("id", "")))
		if w != null:
			primary["mag"] = w.magazine_size
			primary["reserve"] = w.reserve_ammo
	if secondary.is_empty():
		secondary = _make_weapon_entry(WeaponRegistry.get_default_secondary())
	else:
		var ws: WeaponResource = WeaponRegistry.get_weapon(str(secondary.get("id", "")))
		if ws != null:
			secondary["mag"] = ws.magazine_size
			secondary["reserve"] = ws.reserve_ammo
	if melee.is_empty():
		melee = _make_weapon_entry(WeaponRegistry.get_default_melee())
	if not primary.is_empty():
		active_slot = GameEnums.WeaponSlot.PRIMARY
	else:
		active_slot = GameEnums.WeaponSlot.SECONDARY
	inventory_changed.emit()

static func _make_weapon_entry(weapon_id: String) -> Dictionary:
	var w: WeaponResource = WeaponRegistry.get_weapon(weapon_id)
	if w == null:
		return {}
	return {
		"id": w.id,
		"mag": w.magazine_size,
		"reserve": w.reserve_ammo,
	}

func equip_weapon_id(weapon_id: String, mag_override: int = -1, reserve_override: int = -1, auto_switch: bool = true) -> Dictionary:
	var w: WeaponResource = WeaponRegistry.get_weapon(weapon_id)
	if w == null:
		return {}
	var entry: Dictionary = {
		"id": w.id,
		"mag": mag_override if mag_override >= 0 else w.magazine_size,
		"reserve": reserve_override if reserve_override >= 0 else w.reserve_ammo,
	}
	var previous: Dictionary = {}
	match w.slot:
		GameEnums.WeaponSlot.PRIMARY:
			previous = primary
			primary = entry
			if auto_switch:
				active_slot = GameEnums.WeaponSlot.PRIMARY
		GameEnums.WeaponSlot.SECONDARY:
			previous = secondary
			secondary = entry
			if auto_switch:
				active_slot = GameEnums.WeaponSlot.SECONDARY
		GameEnums.WeaponSlot.MELEE:
			melee = entry
			if auto_switch:
				active_slot = GameEnums.WeaponSlot.MELEE
	inventory_changed.emit()
	return previous

func get_slot_entry(slot: int) -> Dictionary:
	match slot:
		GameEnums.WeaponSlot.PRIMARY:
			return primary
		GameEnums.WeaponSlot.SECONDARY:
			return secondary
		GameEnums.WeaponSlot.MELEE:
			return melee
		_:
			return {}

func get_active_entry() -> Dictionary:
	return get_slot_entry(active_slot)

func get_active_weapon_id() -> String:
	var e: Dictionary = get_active_entry()
	return str(e.get("id", ""))

func get_active_weapon() -> WeaponResource:
	var wid: String = get_active_weapon_id()
	if wid.is_empty():
		return null
	return WeaponRegistry.get_weapon(wid)

func switch_slot(slot: int) -> bool:
	if slot == active_slot:
		return false
	if slot == GameEnums.WeaponSlot.PRIMARY and primary.is_empty():
		return false
	if slot == GameEnums.WeaponSlot.SECONDARY and secondary.is_empty():
		return false
	if slot == GameEnums.WeaponSlot.MELEE and melee.is_empty():
		return false
	if slot == GameEnums.WeaponSlot.OBJECTIVE and not has_objective:
		return false
	if slot == GameEnums.WeaponSlot.UTILITY:
		return false
	active_slot = slot
	inventory_changed.emit()
	return true

func cycle_slot(direction: int) -> bool:
	var valid_slots: Array[int] = []
	if not primary.is_empty():
		valid_slots.append(GameEnums.WeaponSlot.PRIMARY)
	if not secondary.is_empty():
		valid_slots.append(GameEnums.WeaponSlot.SECONDARY)
	if not melee.is_empty():
		valid_slots.append(GameEnums.WeaponSlot.MELEE)
	if has_objective:
		valid_slots.append(GameEnums.WeaponSlot.OBJECTIVE)
	if valid_slots.size() <= 1:
		return false
	var step: int = 1 if direction >= 0 else -1
	var idx: int = valid_slots.find(active_slot)
	if idx < 0:
		return switch_slot(valid_slots[0])
	var next_idx: int = posmod(idx + step, valid_slots.size())
	return switch_slot(valid_slots[next_idx])

func drop_active_weapon() -> Dictionary:
	if active_slot == GameEnums.WeaponSlot.PRIMARY and not primary.is_empty():
		var dropped: Dictionary = primary.duplicate()
		primary = {}
		active_slot = GameEnums.WeaponSlot.SECONDARY if not secondary.is_empty() else GameEnums.WeaponSlot.MELEE
		inventory_changed.emit()
		return dropped
	if active_slot == GameEnums.WeaponSlot.SECONDARY and not secondary.is_empty():
		# Allow dropping any sidearm; if empty slot left, switch to primary/melee
		var dropped: Dictionary = secondary.duplicate()
		secondary = {}
		active_slot = GameEnums.WeaponSlot.PRIMARY if not primary.is_empty() else GameEnums.WeaponSlot.MELEE
		inventory_changed.emit()
		return dropped
	return {}

func add_utility(kind: int, amount: int = 1) -> bool:
	var max_c: int = GameEnums.utility_max_charges(kind)
	if max_c <= 0:
		return false
	var cur: int = int(utility.get(kind, 0))
	if cur >= max_c:
		return false
	utility[kind] = mini(max_c, cur + amount)
	inventory_changed.emit()
	return true

func consume_utility(kind: int) -> bool:
	var cur: int = int(utility.get(kind, 0))
	if cur <= 0:
		return false
	utility[kind] = cur - 1
	inventory_changed.emit()
	return true

func get_utility_count(kind: int) -> int:
	return int(utility.get(kind, 0))

func to_dict() -> Dictionary:
	return {
		"primary": primary.duplicate(),
		"secondary": secondary.duplicate(),
		"melee": melee.duplicate(),
		"utility": utility.duplicate(),
		"has_objective": has_objective,
		"active_slot": active_slot,
		"prep_purchases": prep_purchases.duplicate(true),
	}

func from_dict(d: Dictionary) -> void:
	var p_var: Variant = d.get("primary", {})
	primary = (p_var as Dictionary).duplicate() if p_var is Dictionary else {}
	var s_var: Variant = d.get("secondary", {})
	secondary = (s_var as Dictionary).duplicate() if s_var is Dictionary else {}
	var m_var: Variant = d.get("melee", {})
	melee = (m_var as Dictionary).duplicate() if m_var is Dictionary else {}
	var u_var: Variant = d.get("utility", {})
	var u: Dictionary = (u_var as Dictionary) if u_var is Dictionary else {}
	utility = {
		GameEnums.UtilityType.SMOKE: int(u.get(GameEnums.UtilityType.SMOKE, u.get(str(GameEnums.UtilityType.SMOKE), 0))),
		GameEnums.UtilityType.FLASH: int(u.get(GameEnums.UtilityType.FLASH, u.get(str(GameEnums.UtilityType.FLASH), 0))),
		GameEnums.UtilityType.DISRUPT: int(u.get(GameEnums.UtilityType.DISRUPT, u.get(str(GameEnums.UtilityType.DISRUPT), 0))),
		GameEnums.UtilityType.MOLLY: int(u.get(GameEnums.UtilityType.MOLLY, u.get(str(GameEnums.UtilityType.MOLLY), 0))),
		GameEnums.UtilityType.HEAL: int(u.get(GameEnums.UtilityType.HEAL, u.get(str(GameEnums.UtilityType.HEAL), 0))),
	}
	has_objective = bool(d.get("has_objective", false))
	active_slot = int(d.get("active_slot", GameEnums.WeaponSlot.SECONDARY))
	prep_purchases.clear()
	var pp_var: Variant = d.get("prep_purchases", [])
	if pp_var is Array:
		for entry_v: Variant in pp_var as Array:
			if entry_v is Dictionary:
				prep_purchases.append((entry_v as Dictionary).duplicate())
	inventory_changed.emit()
