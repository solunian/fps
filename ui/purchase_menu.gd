class_name PurchaseMenu
extends Control

signal buy_weapon_requested(weapon_id: String)
signal buy_armor_requested(armor_type: int)
signal buy_utility_requested(utility_type: int)
signal refund_requested
signal close_requested
signal team_buy_ping(weapon_name: String)

var _credits_label: Label
var _status_label: Label
var _grid: GridContainer
var _teammates_box: VBoxContainer
var _free_mode: bool = false
var _selected_cat: int = -1

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()

func _build_ui() -> void:
	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.05, 0.72)
	add_child(dim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(960, 560)
	panel.add_theme_stylebox_override("panel", UITheme.panel_style(UITheme.BG_PANEL, UITheme.BORDER, 6, 1))
	center.add_child(panel)

	var root: VBoxContainer = VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	panel.add_child(root)

	# Header
	var header: HBoxContainer = HBoxContainer.new()
	root.add_child(header)
	var title: Label = UITheme.make_label("ARMORY / BUY MENU", 22, UITheme.TEXT_MAIN)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	_credits_label = UITheme.make_label("$800", 22, UITheme.ACCENT_GREEN)
	header.add_child(_credits_label)
	var refund_btn: Button = UITheme.make_button("REFUND LAST", false, 34)
	refund_btn.custom_minimum_size = Vector2(126, 34)
	refund_btn.pressed.connect(func() -> void: refund_requested.emit())
	header.add_child(refund_btn)
	var close_btn: Button = UITheme.make_button("CLOSE (B)", false, 34)
	close_btn.custom_minimum_size = Vector2(105, 34)
	close_btn.pressed.connect(func() -> void: close_requested.emit())
	header.add_child(close_btn)

	# Category tabs
	var cats: HBoxContainer = HBoxContainer.new()
	cats.add_theme_constant_override("separation", 6)
	root.add_child(cats)
	var cat_defs: Array[Array] = [
		[-1, "ALL"],
		[GameEnums.WeaponCategory.SIDEARM, "SIDEARMS"],
		[GameEnums.WeaponCategory.SMG, "SMGs"],
		[GameEnums.WeaponCategory.SHOTGUN, "SHOTGUNS"],
		[GameEnums.WeaponCategory.RIFLE, "RIFLES"],
		[GameEnums.WeaponCategory.SNIPER, "SNIPERS"],
		[GameEnums.WeaponCategory.HEAVY, "HEAVY"],
	]
	for cd: Array in cat_defs:
		var cid: int = int(cd[0])
		var cb: Button = UITheme.make_button(str(cd[1]), false, 30)
		cb.custom_minimum_size = Vector2(96, 30)
		cb.pressed.connect(func() -> void:
			_selected_cat = cid
			_populate_weapons()
		)
		cats.add_child(cb)

	# Body split: left weapons grid, right armor/utility + teammates
	var body: HBoxContainer = HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	root.add_child(body)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(scroll)

	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_grid)

	# Right sidebar
	var side: VBoxContainer = VBoxContainer.new()
	side.custom_minimum_size = Vector2(240, 0)
	side.add_theme_constant_override("separation", 8)
	body.add_child(side)

	side.add_child(UITheme.make_label("SHIELDS", 13, UITheme.TEXT_MUTED))
	var light_btn: Button = UITheme.make_button("Light Shields (+25) — $400", false, 34)
	light_btn.pressed.connect(func() -> void: buy_armor_requested.emit(GameEnums.ArmorType.LIGHT))
	side.add_child(light_btn)
	var heavy_btn: Button = UITheme.make_button("Heavy Shields (+50) — $1000", false, 34)
	heavy_btn.pressed.connect(func() -> void: buy_armor_requested.emit(GameEnums.ArmorType.HEAVY))
	side.add_child(heavy_btn)

	side.add_child(UITheme.make_label("TEAMMATES", 13, UITheme.TEXT_MUTED))
	_teammates_box = VBoxContainer.new()
	_teammates_box.add_theme_constant_override("separation", 4)
	side.add_child(_teammates_box)

	_status_label = UITheme.make_label("", 13, UITheme.ACCENT)
	root.add_child(_status_label)

func open_menu(free_mode: bool, credits: int, teammates_info: Array[Dictionary], message: String = "") -> void:
	_free_mode = free_mode
	_credits_label.text = "FREE LOADOUT" if free_mode else "$%d" % credits
	_status_label.text = message
	_populate_weapons()
	_populate_teammates(teammates_info)
	visible = true

func refresh(credits: int, teammates_info: Array[Dictionary], message: String = "") -> void:
	if not visible:
		return
	_credits_label.text = "FREE LOADOUT" if _free_mode else "$%d" % credits
	if not message.is_empty():
		_status_label.text = message
	_populate_teammates(teammates_info)

func _populate_weapons() -> void:
	for c: Node in _grid.get_children():
		c.queue_free()
	var list: Array[WeaponResource] = WeaponRegistry.get_purchasable()
	for w: WeaponResource in list:
		if _selected_cat >= 0 and w.category != _selected_cat:
			continue
		var card: PanelContainer = PanelContainer.new()
		card.custom_minimum_size = Vector2(210, 102)
		card.add_theme_stylebox_override("panel", UITheme.panel_style(UITheme.BG_CARD, UITheme.BORDER, 4, 1))
		var vb: VBoxContainer = VBoxContainer.new()
		vb.add_theme_constant_override("separation", 3)
		card.add_child(vb)

		var top: HBoxContainer = HBoxContainer.new()
		var n_lbl: Label = UITheme.make_label(w.display_name, 14, UITheme.TEXT_MAIN)
		n_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(n_lbl)
		var price_txt: String = "FREE" if (_free_mode or w.cost == 0) else "$%d" % w.cost
		top.add_child(UITheme.make_label(price_txt, 13, UITheme.ACCENT_GREEN))
		vb.add_child(top)

		var rps: float = w.fire_rate_rpm / 60.0
		var hs_d: int = int(w.head_dmg_near if w.head_dmg_near > 0.0 else w.damage * w.headshot_multiplier)
		var bd_d: int = int(w.body_dmg_near if w.body_dmg_near > 0.0 else w.damage)
		var stats: String = "H %d / B %d | %.2f rps | MAG %d" % [hs_d, bd_d, rps, w.magazine_size]
		vb.add_child(UITheme.make_label(stats, 11, UITheme.TEXT_MUTED))

		var btns: HBoxContainer = HBoxContainer.new()
		var buy_b: Button = UITheme.make_button("EQUIP" if _free_mode else "BUY", true, 26)
		buy_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var wid: String = w.id
		buy_b.pressed.connect(func() -> void:
			AudioManager.play_2d("ui_click", -8.0)
			buy_weapon_requested.emit(wid)
		)
		btns.add_child(buy_b)
		if not _free_mode and w.cost > 0:
			var req_b: Button = UITheme.make_button("REQ", false, 26)
			req_b.custom_minimum_size = Vector2(44, 26)
			var wname: String = w.display_name
			req_b.pressed.connect(func() -> void: team_buy_ping.emit(wname))
			btns.add_child(req_b)
		vb.add_child(btns)
		_grid.add_child(card)

func _populate_teammates(infos: Array[Dictionary]) -> void:
	for c: Node in _teammates_box.get_children():
		c.queue_free()
	for info: Dictionary in infos:
		var lbl: Label = UITheme.make_label(
			"%s — $%d  [%s]" % [str(info.get("name", "")), int(info.get("credits", 0)), str(info.get("weapon", "Pistol"))],
			11, UITheme.TEXT_MUTED
		)
		_teammates_box.add_child(lbl)
