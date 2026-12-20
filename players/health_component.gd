class_name HealthComponent
extends Node

signal health_changed(hp: float, armor: float, max_hp: float, max_armor: float)
signal damaged(amount: float, attacker_id: int, weapon_id: String, hit_zone: int, fatal: bool)
signal died(attacker_id: int, weapon_id: String, hit_zone: int)

@export var max_health: float = 100.0
@export var light_armor_value: float = 25.0
@export var heavy_armor_value: float = 50.0
@export var armor_absorption: float = 0.66

var health: float = 100.0
var armor: float = 0.0
var armor_type: int = GameEnums.ArmorType.NONE
var is_alive: bool = true

# Damage ledger for post-death report (attacker_id -> {dmg, hits, hs})
var received_from: Dictionary = {}
var dealt_to: Dictionary = {}

func _ready() -> void:
	if GameState != null:
		armor_absorption = GameState.armor_absorption

func reset(keep_armor: bool = false) -> void:
	health = max_health
	is_alive = true
	if not keep_armor:
		armor = 0.0
		armor_type = GameEnums.ArmorType.NONE
	received_from.clear()
	dealt_to.clear()
	health_changed.emit(health, armor, max_health, get_max_armor())

func set_armor(kind: int) -> void:
	armor_type = kind
	match kind:
		GameEnums.ArmorType.LIGHT:
			armor = light_armor_value
		GameEnums.ArmorType.HEAVY:
			armor = heavy_armor_value
		_:
			armor = 0.0
	health_changed.emit(health, armor, max_health, get_max_armor())

func get_max_armor() -> float:
	match armor_type:
		GameEnums.ArmorType.LIGHT:
			return light_armor_value
		GameEnums.ArmorType.HEAVY:
			return heavy_armor_value
		_:
			return 0.0

func apply_damage(raw_amount: float, attacker_id: int, weapon_id: String, hit_zone: int) -> Dictionary:
	if not is_alive or raw_amount <= 0.0:
		return {"applied": 0.0, "hp_dmg": 0.0, "armor_dmg": 0.0, "killed": false}

	var dmg_to_armor: float = 0.0
	var dmg_to_hp: float = raw_amount
	if armor > 0.0 and armor_absorption > 0.0:
		var absorb_wanted: float = raw_amount * armor_absorption
		dmg_to_armor = minf(armor, absorb_wanted)
		armor = maxf(0.0, armor - dmg_to_armor)
		dmg_to_hp = raw_amount - dmg_to_armor
		if armor <= 0.01:
			armor = 0.0
			armor_type = GameEnums.ArmorType.NONE

	health = maxf(0.0, health - dmg_to_hp)
	var total_applied: float = dmg_to_hp + dmg_to_armor
	var killed: bool = health <= 0.0
	if killed:
		health = 0.0
		is_alive = false

	# Track received report
	var entry: Dictionary = received_from.get(attacker_id, {"dmg": 0.0, "hits": 0, "hs": 0, "weapon": weapon_id})
	entry["dmg"] = float(entry["dmg"]) + total_applied
	entry["hits"] = int(entry["hits"]) + 1
	if hit_zone == GameEnums.HitZone.HEAD:
		entry["hs"] = int(entry["hs"]) + 1
	entry["weapon"] = weapon_id
	received_from[attacker_id] = entry

	health_changed.emit(health, armor, max_health, get_max_armor())
	damaged.emit(total_applied, attacker_id, weapon_id, hit_zone, killed)
	if killed:
		died.emit(attacker_id, weapon_id, hit_zone)

	return {
		"applied": total_applied,
		"hp_dmg": dmg_to_hp,
		"armor_dmg": dmg_to_armor,
		"killed": killed,
	}

func record_damage_dealt(victim_id: int, amount: float, hit_zone: int) -> void:
	var entry: Dictionary = dealt_to.get(victim_id, {"dmg": 0.0, "hits": 0, "hs": 0})
	entry["dmg"] = float(entry["dmg"]) + amount
	entry["hits"] = int(entry["hits"]) + 1
	if hit_zone == GameEnums.HitZone.HEAD:
		entry["hs"] = int(entry["hs"]) + 1
	dealt_to[victim_id] = entry

func heal(amount: float) -> float:
	if not is_alive or amount <= 0.0 or health >= max_health:
		return 0.0
	var old_hp: float = health
	health = minf(max_health, health + amount)
	var gained: float = health - old_hp
	if gained > 0.001:
		health_changed.emit(health, armor, max_health, get_max_armor())
	return gained

func sync_state(new_hp: float, new_armor: float, new_armor_type: int, new_alive: bool) -> void:
	var was_alive: bool = is_alive
	health = new_hp
	armor = new_armor
	armor_type = new_armor_type
	is_alive = new_alive
	health_changed.emit(health, armor, max_health, get_max_armor())
	if was_alive and not new_alive:
		died.emit(-1, "", GameEnums.HitZone.BODY)
