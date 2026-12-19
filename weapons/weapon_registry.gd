class_name WeaponRegistry
extends RefCounted

const WEAPON_PATHS: Array[String] = [
	# Sidearms
	"res://resources/weapons/classic.tres",
	"res://resources/weapons/shorty.tres",
	"res://resources/weapons/frenzy.tres",
	"res://resources/weapons/ghost.tres",
	"res://resources/weapons/sheriff.tres",
	# SMGs
	"res://resources/weapons/stinger.tres",
	"res://resources/weapons/spectre.tres",
	# Shotguns
	"res://resources/weapons/bucky.tres",
	"res://resources/weapons/judge.tres",
	# Rifles
	"res://resources/weapons/bulldog.tres",
	"res://resources/weapons/guardian.tres",
	"res://resources/weapons/phantom.tres",
	"res://resources/weapons/vandal.tres",
	# Snipers
	"res://resources/weapons/marshal.tres",
	"res://resources/weapons/outlaw.tres",
	"res://resources/weapons/operator.tres",
	# Machine Guns
	"res://resources/weapons/ares.tres",
	"res://resources/weapons/odin.tres",
	# Melee
	"res://resources/weapons/knife.tres",
]

static var _cache: Dictionary = {}
static var _ordered: Array[WeaponResource] = []

static func ensure_loaded() -> void:
	if not _cache.is_empty():
		return
	for p: String in WEAPON_PATHS:
		if ResourceLoader.exists(p):
			var res: WeaponResource = load(p) as WeaponResource
			if res != null:
				_cache[res.id] = res
				_ordered.append(res)

static func reload_all() -> void:
	_cache.clear()
	_ordered.clear()
	ensure_loaded()

static func get_weapon(weapon_id: String) -> WeaponResource:
	ensure_loaded()
	return _cache.get(weapon_id, null) as WeaponResource

static func get_all_weapons() -> Array[WeaponResource]:
	ensure_loaded()
	return _ordered.duplicate()

static func get_by_category(category: int) -> Array[WeaponResource]:
	ensure_loaded()
	var out: Array[WeaponResource] = []
	for w: WeaponResource in _ordered:
		if w.category == category:
			out.append(w)
	return out

static func get_purchasable() -> Array[WeaponResource]:
	ensure_loaded()
	var out: Array[WeaponResource] = []
	for w: WeaponResource in _ordered:
		if w.slot != GameEnums.WeaponSlot.MELEE:
			out.append(w)
	return out

static func get_default_secondary() -> String:
	return "classic"

static func get_default_melee() -> String:
	return "knife"

static func get_deathmatch_weapons() -> Array[WeaponResource]:
	ensure_loaded()
	var out: Array[WeaponResource] = []
	for w: WeaponResource in _ordered:
		if w.slot == GameEnums.WeaponSlot.PRIMARY or w.slot == GameEnums.WeaponSlot.SECONDARY:
			out.append(w)
	return out
