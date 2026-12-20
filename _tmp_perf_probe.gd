extends Node

var _gw: GameWorld = null
var _frame: int = 0

func _ready() -> void:
	GameState.game_mode = GameEnums.GameModeType.COMPETITIVE
	GameState.map_name = "ascent"
	GameState.max_players = 10
	GameState.fill_with_bots = true
	GameState.is_offline_practice = false
	NetworkManager.players.clear()
	NetworkManager.players[1] = {"name": "Player", "team": GameEnums.Team.ATTACKERS, "ready": true, "ping": 0, "is_bot": false}
	for i in range(9):
		var bid: int = 9001 + i
		var t: int = GameEnums.Team.ATTACKERS if i < 4 else GameEnums.Team.DEFENDERS
		NetworkManager.players[bid] = {"name": "BOT %d" % i, "team": t, "ready": true, "ping": 0, "is_bot": true}
	var packed: PackedScene = load("res://scenes/game_world.tscn")
	_gw = packed.instantiate() as GameWorld
	add_child(_gw)

func _count_tree(n: Node, stats: Dictionary) -> void:
	stats["total"] = int(stats.get("total", 0)) + 1
	if n is MeshInstance3D:
		var mi: MeshInstance3D = n as MeshInstance3D
		stats["mi"] = int(stats.get("mi", 0)) + 1
		if mi.visible:
			stats["mi_vis"] = int(stats.get("mi_vis", 0)) + 1
		if mi.material_overlay != null:
			var ov: Material = mi.material_overlay
			var passes: int = 1
			while ov != null and ov.next_pass != null:
				passes += 1
				ov = ov.next_pass
			stats["overlay_passes"] = int(stats.get("overlay_passes", 0)) + passes
		if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and mi.visible:
			stats["shadow_casters"] = int(stats.get("shadow_casters", 0)) + 1
	elif n is Control:
		stats["ctrl"] = int(stats.get("ctrl", 0)) + 1
	elif n is Label3D:
		stats["lbl3d"] = int(stats.get("lbl3d", 0)) + 1
	for c: Node in n.get_children():
		_count_tree(c, stats)

func _process(_delta: float) -> void:
	_frame += 1
	if _frame == 5:
		print("--- NODE BREAKDOWN ---")
		for c: Node in _gw.get_children():
			var st: Dictionary = {}
			_count_tree(c, st)
			print("  %s: %s" % [c.name, str(st)])
		print("--- ENTITIES BREAKDOWN ---")
		for c: Node in _gw._entities_root.get_children():
			var st: Dictionary = {}
			_count_tree(c, st)
			print("  %s: %s" % [c.name, str(st)])
		var lp: PlayerController = _gw._get_local_player()
		if lp != null:
			var vm_st: Dictionary = {}
			_count_tree(lp.viewmodel, vm_st)
			print("  LocalViewmodel: %s" % str(vm_st))
			print("  Shadow casters in 1 player visual:")
			var pv_st: Dictionary = {}
			_count_tree(lp.visual, pv_st)
			print("    %s" % str(pv_st))
		print("  Viewport msaa=%d, shadow_atlas=%d, shadow_enabled=%s" % [
			int(get_viewport().msaa_3d),
			int(RenderingServer.viewport_get_measure_render_time(get_viewport().get_viewport_rid())),
			"check"
		])
		var map_counts: Dictionary = {}
		for map_name in ["ascent", "warehouse", "arena", "courtyard", "dockside"]:
			var m: MapBase = MapRegistry.create_map(map_name)
			var st: Dictionary = {}
			_count_tree(m, st)
			print("  Map[%s]: %s" % [map_name, str(st)])
			m.free()
		get_tree().quit(0)
