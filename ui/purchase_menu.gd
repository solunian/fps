class_name PurchaseMenu
extends Control

signal buy_weapon_requested(weapon_id: String)
signal buy_armor_requested(armor_type: int)
signal buy_utility_requested(utility_type: int)
signal refund_requested
signal close_requested
signal team_buy_ping(weapon_name: String)

# Carbon & Chalk palette (matte obsidian translucent surfaces — keeps 3D world visible behind)
const COL_BACKDROP: Color = Color(0.030, 0.036, 0.044, 0.56)
const COL_PANEL: Color = Color(0.052, 0.060, 0.072, 0.64)
const COL_CARD: Color = Color(0.076, 0.088, 0.104, 0.68)
const COL_CARD_HOVER: Color = Color(0.118, 0.132, 0.152, 0.84)
const COL_CARD_OWNED: Color = Color(0.058, 0.150, 0.126, 0.76)
const COL_CARD_DIM: Color = Color(0.042, 0.048, 0.056, 0.44)
const COL_BORDER: Color = Color(0.941, 0.929, 0.902, 0.24)
const COL_BORDER_SOFT: Color = Color(0.941, 0.929, 0.902, 0.12)
const COL_TEAL: Color = Color(0.196, 0.831, 0.612) # Mint-jade (#32D49C)
const COL_RED: Color = Color(1.0, 0.275, 0.333) # Signal coral-red (#FF4655)
const COL_IVORY: Color = Color(0.941, 0.929, 0.902) # Warm chalk (#F0EDE6)
const COL_MUTED: Color = Color(0.557, 0.588, 0.627) # Muted ash (#8E96A0)
const COL_DIM: Color = Color(0.329, 0.361, 0.400) # Dim graphite (#545C66)
const COL_AMBER: Color = Color(0.910, 0.722, 0.294) # Brass-amber (#E8B84B)
const COL_CREDS: Color = Color(0.196, 0.831, 0.612) # Mint-jade (#32D49C)
const COL_STEEL: Color = Color(0.561, 0.639, 0.722) # Cool steel (#8FA3B8)

# Clean matte obsidian translucent backdrop with hairline architectural framing
class BuyBackdrop extends Control:
	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		resized.connect(queue_redraw)

	func _draw() -> void:
		if size.x <= 1.0 or size.y <= 1.0:
			return
		draw_rect(Rect2(Vector2.ZERO, size), COL_BACKDROP, true)
		# Subtle header & footer matte bands for crisp typographic contrast
		draw_rect(Rect2(0.0, 0.0, size.x, 54.0), Color(0.024, 0.028, 0.036, 0.48), true)
		draw_rect(Rect2(0.0, size.y - 30.0, size.x, 30.0), Color(0.024, 0.028, 0.036, 0.40), true)
		# Razor coral top accent bar + clean 1px chalk hairline beneath header
		draw_rect(Rect2(0.0, 0.0, size.x, 2.0), Color(COL_RED.r, COL_RED.g, COL_RED.b, 0.90), true)
		draw_line(Vector2(20.0, 53.5), Vector2(size.x - 20.0, 53.5), Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.14), 1.0)
		draw_line(Vector2(20.0, size.y - 30.5), Vector2(size.x - 20.0, size.y - 30.5), Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.08), 1.0)

# Header labels & actions
var _phase_badge_lbl: Label
var _timer_pill: PanelContainer
var _timer_lbl: Label
var _credits_lbl: Label
var _min_next_lbl: Label
var _refund_btn: Button
var _status_lbl: Label
var _status_pill: PanelContainer

# Quick-buy buttons (FOCUS_NONE)
var _qbuy_full_btn: Button
var _qbuy_half_btn: Button
var _qbuy_eco_btn: Button

# Dynamic containers
var _teammates_box: VBoxContainer
var _weapon_cards: Dictionary = {} # weapon_id -> Dictionary of refs
var _shield_cards: Dictionary = {} # armor_type -> Dictionary of refs
var _util_cards: Dictionary = {} # utility_type -> Dictionary of refs

# Inspector widgets
var _insp_icon: BuyIcon
var _insp_name: Label
var _insp_cat: Label
var _insp_price: Label
var _insp_traits: HBoxContainer
var _insp_dmg_box: VBoxContainer
var _insp_stats_box: VBoxContainer
var _insp_action_btn: Button
var _insp_sub_hint: Label
var _insp_state: Dictionary = {"kind": "weapon", "id": "vandal"}

# Runtime state
var _free_mode: bool = false
var _current_credits: int = 800
var _can_buy: bool = true
var _min_next_round: int = 2700
var _primary_id: String = ""
var _secondary_id: String = "classic"
var _armor_type: int = GameEnums.ArmorType.NONE
var _armor_val: float = 0.0
var _util_counts: Dictionary = {
	GameEnums.UtilityType.SMOKE: 0,
	GameEnums.UtilityType.FLASH: 0,
	GameEnums.UtilityType.MOLLY: 0,
	GameEnums.UtilityType.HEAL: 0,
}
var _refundable_count: int = 0
var _refundable_last_cost: int = 0
var _refundable_weapon_ids: Dictionary = {}
var _refundable_armor: bool = false
var _refundable_utils: Dictionary = {}
var _hovered_key: String = ""
var _last_timer_sec: int = -1
var _last_teammates: Array[Dictionary] = []

var _backdrop: BuyBackdrop
var _margin: MarginContainer

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UITheme.build_app_theme()
	visible = false
	_build_ui()
	_sync_full_rect()
	if get_viewport() != null:
		get_viewport().size_changed.connect(_sync_full_rect)

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo and ke.keycode == KEY_BACKSPACE:
			if not _free_mode and _can_buy and _refundable_count > 0:
				refund_requested.emit()
				var vp: Viewport = get_viewport()
				if vp != null:
					vp.set_input_as_handled()
			elif not _free_mode and _can_buy:
				_set_status("Nothing to undo.")
				var vp: Viewport = get_viewport()
				if vp != null:
					vp.set_input_as_handled()

func _sync_full_rect() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if _backdrop != null:
		_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_backdrop.queue_redraw()
	if _margin != null:
		_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _style_box(bg: Color, border_col: Color, top_w: int = 1, side_w: int = 1, pad_h: int = 10, pad_v: int = 6, radius: int = 0, left_w: int = -1, bottom_w: int = -1) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border_col
	s.border_width_top = top_w
	s.border_width_bottom = bottom_w if bottom_w >= 0 else side_w
	s.border_width_left = left_w if left_w >= 0 else side_w
	s.border_width_right = side_w
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad_h
	s.content_margin_right = pad_h
	s.content_margin_top = pad_v
	s.content_margin_bottom = pad_v
	return s

func _make_col_header(title: String, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Control:
	var bar: PanelContainer = PanelContainer.new()
	bar.custom_minimum_size = Vector2(0, 20)
	bar.add_theme_stylebox_override("panel", _style_box(
		Color(0, 0, 0, 0),
		Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.18),
		0, 0, 2, 2, 0, 0, 1
	))
	var lbl: Label = UITheme.make_label(title.to_upper(), 10, COL_MUTED, align, UITheme.FontRole.UI_BOLD, 2)
	bar.add_child(lbl)
	return bar

func _style_flat_bar(pb: ProgressBar, fill_col: Color, bg_col: Color) -> void:
	var bg_s: StyleBoxFlat = StyleBoxFlat.new()
	bg_s.bg_color = bg_col
	bg_s.set_corner_radius_all(0)
	var fg_s: StyleBoxFlat = StyleBoxFlat.new()
	fg_s.bg_color = fill_col
	fg_s.set_corner_radius_all(0)
	pb.add_theme_stylebox_override("background", bg_s)
	pb.add_theme_stylebox_override("fill", fg_s)

func _build_ui() -> void:
	_backdrop = BuyBackdrop.new()
	add_child(_backdrop)

	_margin = MarginContainer.new()
	_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_margin.add_theme_constant_override("margin_left", 20)
	_margin.add_theme_constant_override("margin_right", 20)
	_margin.add_theme_constant_override("margin_top", 8)
	_margin.add_theme_constant_override("margin_bottom", 6)
	add_child(_margin)

	var root: VBoxContainer = VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	_margin.add_child(root)

	# ===================== TOP HEADER BAR =====================
	var header: HBoxContainer = HBoxContainer.new()
	header.custom_minimum_size = Vector2(0, 42)
	header.add_theme_constant_override("separation", 14)
	root.add_child(header)

	var h_left: HBoxContainer = HBoxContainer.new()
	h_left.add_theme_constant_override("separation", 10)
	h_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(h_left)

	var phase_mark: ColorRect = ColorRect.new()
	phase_mark.custom_minimum_size = Vector2(3, 16)
	phase_mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	phase_mark.color = COL_RED
	h_left.add_child(phase_mark)

	_phase_badge_lbl = UITheme.make_label("BUY PHASE", 12, COL_IVORY, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 2)
	_phase_badge_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h_left.add_child(_phase_badge_lbl)

	_timer_pill = PanelContainer.new()
	_timer_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_timer_pill.add_theme_stylebox_override("panel", _style_box(
		Color(0.056, 0.064, 0.076, 0.72),
		Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.65),
		0, 0, 10, 2, 0, 0, 2
	))
	_timer_lbl = UITheme.make_label("0:25", 19, COL_AMBER, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.DISPLAY_SEMI, 1)
	_timer_pill.add_child(_timer_lbl)
	h_left.add_child(_timer_pill)

	var h_mid: HBoxContainer = HBoxContainer.new()
	h_mid.alignment = BoxContainer.ALIGNMENT_CENTER
	h_mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h_mid.size_flags_stretch_ratio = 1.4
	h_mid.add_theme_constant_override("separation", 16)
	_credits_lbl = UITheme.make_label("¤ 800", 28, COL_CREDS, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.DISPLAY, 1)
	_min_next_lbl = UITheme.make_label("MIN NEXT ¤ 2,700   ·   WIN ¤ 3,800", 10, COL_MUTED, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_SEMI, 1)
	_min_next_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h_mid.add_child(_credits_lbl)
	h_mid.add_child(_min_next_lbl)
	header.add_child(h_mid)

	var h_right: HBoxContainer = HBoxContainer.new()
	h_right.alignment = BoxContainer.ALIGNMENT_END
	h_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h_right.add_theme_constant_override("separation", 8)
	header.add_child(h_right)

	_refund_btn = _make_tactical_button("UNDO LAST", false, 28)
	_refund_btn.custom_minimum_size = Vector2(118, 28)
	_refund_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_refund_btn.pressed.connect(func() -> void: refund_requested.emit())
	h_right.add_child(_refund_btn)

	var close_btn: Button = Button.new()
	close_btn.text = "×"
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.custom_minimum_size = Vector2(30, 28)
	close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UITheme.apply_font(close_btn, UITheme.FontRole.UI_BOLD, 18, 0)
	close_btn.add_theme_color_override("font_color", COL_IVORY)
	close_btn.add_theme_color_override("font_hover_color", Color.WHITE)
	close_btn.add_theme_stylebox_override("normal", _style_box(Color(0.068, 0.078, 0.092, 0.65), COL_BORDER_SOFT, 1, 1, 2, 0, 0))
	close_btn.add_theme_stylebox_override("hover", _style_box(COL_RED, COL_RED, 1, 1, 2, 0, 0))
	close_btn.add_theme_stylebox_override("pressed", _style_box(Color(0.76, 0.18, 0.24, 1.0), COL_RED, 1, 1, 2, 0, 0))
	close_btn.pressed.connect(func() -> void: close_requested.emit())
	h_right.add_child(close_btn)

	# ===================== MAIN BODY (3-PANE FULL SCREEN) =====================
	var body: HBoxContainer = HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	root.add_child(body)

	# ---------- LEFT: TEAM ECONOMY & QUICK BUY SIDEBAR ----------
	var team_panel: PanelContainer = PanelContainer.new()
	team_panel.custom_minimum_size = Vector2(166, 0)
	team_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	team_panel.add_theme_stylebox_override("panel", _style_box(COL_PANEL, COL_BORDER_SOFT, 1, 1, 10, 8, 0))
	body.add_child(team_panel)

	var team_vb: VBoxContainer = VBoxContainer.new()
	team_vb.add_theme_constant_override("separation", 8)
	team_panel.add_child(team_vb)

	team_vb.add_child(_make_col_header("TEAM"))

	var team_scroll: ScrollContainer = ScrollContainer.new()
	team_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	team_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	team_vb.add_child(team_scroll)

	_teammates_box = VBoxContainer.new()
	_teammates_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_teammates_box.add_theme_constant_override("separation", 0)
	team_scroll.add_child(_teammates_box)

	# Smart Quick-Buy hairline action stack
	var qbuy_vb: VBoxContainer = VBoxContainer.new()
	qbuy_vb.add_theme_constant_override("separation", 5)
	team_vb.add_child(qbuy_vb)

	qbuy_vb.add_child(_make_col_header("QUICK BUY"))

	_qbuy_full_btn = _make_quick_buy_button("FULL BUY", true)
	_qbuy_full_btn.tooltip_text = "Heavy shields + best affordable rifle + balanced utility"
	_qbuy_full_btn.pressed.connect(func() -> void: _on_quick_buy("full"))
	qbuy_vb.add_child(_qbuy_full_btn)

	_qbuy_half_btn = _make_quick_buy_button("HALF BUY", false)
	_qbuy_half_btn.tooltip_text = "Guardian / Bulldog / Spectre + Light or Heavy shields"
	_qbuy_half_btn.pressed.connect(func() -> void: _on_quick_buy("half"))
	qbuy_vb.add_child(_qbuy_half_btn)

	_qbuy_eco_btn = _make_quick_buy_button("ECO / PISTOL", false)
	_qbuy_eco_btn.tooltip_text = "Save credits; optional Sheriff / Ghost or Light shields"
	_qbuy_eco_btn.pressed.connect(func() -> void: _on_quick_buy("eco"))
	qbuy_vb.add_child(_qbuy_eco_btn)

	# ---------- CENTER: 5-COLUMN WEAPONS/SHIELDS + BOTTOM ABILITIES ----------
	var center_col: VBoxContainer = VBoxContainer.new()
	center_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_col.add_theme_constant_override("separation", 10)
	body.add_child(center_col)

	var grid_row: HBoxContainer = HBoxContainer.new()
	grid_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid_row.add_theme_constant_override("separation", 10)
	center_col.add_child(grid_row)

	# Col 1: SIDEARMS (5)
	var col_side: VBoxContainer = _make_armory_column(1.06)
	grid_row.add_child(col_side)
	col_side.add_child(_make_col_header("SIDEARMS"))
	for wid: String in ["classic", "shorty", "frenzy", "ghost", "sheriff"]:
		_add_weapon_card(col_side, wid)

	# Col 2: SMGs (2) + SHOTGUNS (2)
	var col_cqc: VBoxContainer = _make_armory_column(1.05)
	grid_row.add_child(col_cqc)
	col_cqc.add_child(_make_col_header("SMGs"))
	for wid: String in ["stinger", "spectre"]:
		_add_weapon_card(col_cqc, wid)
	var gap_cqc: Control = Control.new()
	gap_cqc.custom_minimum_size = Vector2(0, 6)
	col_cqc.add_child(gap_cqc)
	col_cqc.add_child(_make_col_header("SHOTGUNS"))
	for wid: String in ["bucky", "judge"]:
		_add_weapon_card(col_cqc, wid)

	# Col 3: RIFLES (4)
	var col_rif: VBoxContainer = _make_armory_column(1.18)
	grid_row.add_child(col_rif)
	col_rif.add_child(_make_col_header("RIFLES"))
	for wid: String in ["bulldog", "guardian", "phantom", "vandal"]:
		_add_weapon_card(col_rif, wid)

	# Col 4: SNIPER RIFLES (3) + MACHINE GUNS (2)
	var col_hvy: VBoxContainer = _make_armory_column(1.18)
	grid_row.add_child(col_hvy)
	col_hvy.add_child(_make_col_header("SNIPER RIFLES"))
	for wid: String in ["marshal", "outlaw", "operator"]:
		_add_weapon_card(col_hvy, wid)
	var gap_hvy: Control = Control.new()
	gap_hvy.custom_minimum_size = Vector2(0, 6)
	col_hvy.add_child(gap_hvy)
	col_hvy.add_child(_make_col_header("MACHINE GUNS"))
	for wid: String in ["ares", "odin"]:
		_add_weapon_card(col_hvy, wid)

	# Col 5: SHIELDS (2 tall cards)
	var col_shd: VBoxContainer = _make_armory_column(0.88)
	grid_row.add_child(col_shd)
	col_shd.add_child(_make_col_header("SHIELDS"))
	_add_shield_card(col_shd, GameEnums.ArmorType.LIGHT, "LIGHT SHIELDS", 25, 400)
	_add_shield_card(col_shd, GameEnums.ArmorType.HEAVY, "HEAVY SHIELDS", 50, 1000)

	# Bottom Row: ABILITIES
	var util_wrap: VBoxContainer = VBoxContainer.new()
	util_wrap.custom_minimum_size = Vector2(0, 90)
	util_wrap.add_theme_constant_override("separation", 6)
	center_col.add_child(util_wrap)

	util_wrap.add_child(_make_col_header("ABILITIES"))
	var util_row: HBoxContainer = HBoxContainer.new()
	util_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	util_row.add_theme_constant_override("separation", 8)
	util_wrap.add_child(util_row)
	_add_utility_card(util_row, GameEnums.UtilityType.SMOKE, "SKY SMOKE", GameEnums.utility_key_label(GameEnums.UtilityType.SMOKE), "util_smoke", "LMB: Mark up to 3 orbital sky smokes. RMB: Launch (or cancel).")
	_add_utility_card(util_row, GameEnums.UtilityType.FLASH, "CURVEBALL", GameEnums.utility_key_label(GameEnums.UtilityType.FLASH), "util_flash", "Flare that curves around corners. LMB curves left, RMB curves right.")
	_add_utility_card(util_row, GameEnums.UtilityType.MOLLY, "HOT HANDS", GameEnums.utility_key_label(GameEnums.UtilityType.MOLLY), "util_molly", "Fire pool that burns foes and heals you. LMB throws far, RMB lobs close.")
	_add_utility_card(util_row, GameEnums.UtilityType.HEAL, "HEALING ORB", GameEnums.utility_key_label(GameEnums.UtilityType.HEAL), "util_heal", "Heals a wounded teammate (LMB) or yourself (RMB) up to 100 HP.")

	# ---------- RIGHT: MINIMALIST ITEM INSPECTOR ----------
	var insp_panel: PanelContainer = PanelContainer.new()
	insp_panel.custom_minimum_size = Vector2(248, 0)
	insp_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	insp_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	insp_panel.clip_contents = true
	insp_panel.add_theme_stylebox_override("panel", _style_box(COL_PANEL, COL_BORDER_SOFT, 1, 1, 12, 10, 0))
	body.add_child(insp_panel)

	var ivb: VBoxContainer = VBoxContainer.new()
	ivb.add_theme_constant_override("separation", 9)
	insp_panel.add_child(ivb)

	# Clean unboxed inspector header with razor hairline underline
	var insp_hdr: PanelContainer = PanelContainer.new()
	insp_hdr.add_theme_stylebox_override("panel", _style_box(
		Color(0, 0, 0, 0),
		Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.22),
		0, 0, 0, 5, 0, 0, 1
	))
	ivb.add_child(insp_hdr)
	var name_row: HBoxContainer = HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	_insp_name = UITheme.make_label("VANDAL", 18, COL_IVORY, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.HEADING_BOLD, 1)
	_insp_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_insp_name.clip_text = true
	_insp_cat = UITheme.make_label("RIFLE", 9, COL_MUTED, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_BOLD, 2)
	_insp_cat.size_flags_horizontal = Control.SIZE_SHRINK_END
	_insp_cat.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_row.add_child(_insp_name)
	name_row.add_child(_insp_cat)
	insp_hdr.add_child(name_row)

	# Flat recessed matte preview frame
	var preview_frame: PanelContainer = PanelContainer.new()
	preview_frame.custom_minimum_size = Vector2(0, 76)
	preview_frame.add_theme_stylebox_override("panel", _style_box(
		Color(0.032, 0.038, 0.046, 0.72),
		Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.10),
		1, 1, 10, 6, 0
	))
	_insp_icon = BuyIcon.new()
	_insp_icon.setup("vandal", COL_IVORY, 6.0, 4.0)
	_insp_icon.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_insp_icon.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_frame.add_child(_insp_icon)
	ivb.add_child(preview_frame)

	# Price & trait badges row
	var price_row: HBoxContainer = HBoxContainer.new()
	price_row.add_theme_constant_override("separation", 8)
	_insp_price = UITheme.make_label("¤ 2,900", 19, COL_CREDS, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.DISPLAY_SEMI, 1)
	_insp_price.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	price_row.add_child(_insp_price)
	_insp_traits = HBoxContainer.new()
	_insp_traits.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_insp_traits.alignment = BoxContainer.ALIGNMENT_END
	_insp_traits.add_theme_constant_override("separation", 4)
	price_row.add_child(_insp_traits)
	ivb.add_child(price_row)

	var sep1: ColorRect = ColorRect.new()
	sep1.custom_minimum_size = Vector2(0, 1)
	sep1.color = Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.10)
	ivb.add_child(sep1)

	# Stat bars grid
	_insp_stats_box = VBoxContainer.new()
	_insp_stats_box.add_theme_constant_override("separation", 8)
	ivb.add_child(_insp_stats_box)

	var sep2: ColorRect = ColorRect.new()
	sep2.custom_minimum_size = Vector2(0, 1)
	sep2.color = Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.10)
	ivb.add_child(sep2)

	# Damage by range table
	_insp_dmg_box = VBoxContainer.new()
	_insp_dmg_box.add_theme_constant_override("separation", 4)
	ivb.add_child(_insp_dmg_box)

	var insp_spacer: Control = Control.new()
	insp_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ivb.add_child(insp_spacer)

	# Action button + quiet hint
	_insp_action_btn = _make_tactical_button("BUY  —  ¤ 2,900", true, 34)
	_insp_action_btn.pressed.connect(_on_inspector_action_pressed)
	ivb.add_child(_insp_action_btn)

	_insp_sub_hint = UITheme.make_label("LMB Buy   ·   RMB Refund / Req", 10, COL_MUTED, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.BODY)
	_insp_sub_hint.visible = true
	ivb.add_child(_insp_sub_hint)

	# ===================== MINIMAL FOOTER (KEY HINTS + INLINE STATUS) =====================
	var footer: HBoxContainer = HBoxContainer.new()
	footer.custom_minimum_size = Vector2(0, 20)
	footer.add_theme_constant_override("separation", 12)
	root.add_child(footer)

	var key_hints: Label = UITheme.make_label("B Close   ·   BACKSPACE Undo   ·   RMB Request", 10, COL_MUTED, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_SEMI, 1)
	key_hints.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	key_hints.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	footer.add_child(key_hints)

	_status_pill = PanelContainer.new()
	_status_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_status_pill.add_theme_stylebox_override("panel", _style_box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0, 6, 1, 0))
	_status_lbl = UITheme.make_label("", 10, COL_TEAL, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_SEMI, 1)
	_status_pill.add_child(_status_lbl)
	footer.add_child(_status_pill)

	_inspect_weapon("vandal")

func _make_armory_column(stretch: float) -> VBoxContainer:
	var vb: VBoxContainer = VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.size_flags_stretch_ratio = stretch
	vb.add_theme_constant_override("separation", 6)
	return vb

func _make_quick_buy_button(text: String, accent: bool) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 26)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UITheme.apply_font(b, UITheme.FontRole.UI_BOLD, 10, 2)
	b.add_theme_color_override("font_color", COL_IVORY if not accent else Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", COL_DIM)
	var n: StyleBoxFlat = _style_box(
		Color(COL_RED.r, COL_RED.g, COL_RED.b, 0.22) if accent else Color(0.068, 0.078, 0.092, 0.62),
		Color(COL_RED.r, COL_RED.g, COL_RED.b, 0.68) if accent else COL_BORDER_SOFT,
		1, 1, 8, 3, 0
	)
	var h: StyleBoxFlat = _style_box(
		Color(COL_RED.r, COL_RED.g, COL_RED.b, 0.88) if accent else Color(0.118, 0.132, 0.152, 0.88),
		COL_RED if accent else COL_BORDER,
		1, 1, 8, 3, 0
	)
	var p: StyleBoxFlat = _style_box(
		Color(0.76, 0.18, 0.24, 1.0) if accent else Color(0.056, 0.064, 0.076, 0.96),
		COL_RED if accent else COL_IVORY,
		1, 1, 8, 3, 0
	)
	var d: StyleBoxFlat = _style_box(
		Color(0.042, 0.048, 0.056, 0.42),
		Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.07),
		1, 1, 8, 3, 0
	)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", p)
	b.add_theme_stylebox_override("focus", h)
	b.add_theme_stylebox_override("disabled", d)
	return b

func _make_tactical_button(text: String, accent: bool, min_h: int) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, min_h)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UITheme.apply_font(b, UITheme.FontRole.UI_BOLD if accent else UITheme.FontRole.UI_SEMI, 11, 2)
	b.add_theme_color_override("font_color", Color.WHITE if accent else COL_IVORY)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", COL_DIM)
	var n: StyleBoxFlat = _style_box(
		Color(COL_RED.r, COL_RED.g, COL_RED.b, 0.94) if accent else Color(0.072, 0.082, 0.096, 0.80),
		COL_RED if accent else COL_BORDER,
		1, 1, 12, 4, 0
	)
	var h: StyleBoxFlat = _style_box(
		Color(1.0, 0.36, 0.41, 1.0) if accent else Color(0.124, 0.140, 0.162, 0.96),
		Color(1.0, 0.56, 0.60, 1.0) if accent else COL_IVORY,
		1, 1, 12, 4, 0
	)
	var p: StyleBoxFlat = _style_box(
		Color(0.76, 0.18, 0.24, 1.0) if accent else Color(0.056, 0.064, 0.076, 1.0),
		COL_RED if accent else COL_TEAL,
		1, 1, 12, 4, 0
	)
	var d: StyleBoxFlat = _style_box(
		Color(0.048, 0.056, 0.066, 0.62),
		Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.10),
		1, 1, 12, 4, 0
	)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", p)
	b.add_theme_stylebox_override("focus", h)
	b.add_theme_stylebox_override("disabled", d)
	return b

# ===================== SMART QUICK-BUY =====================

func _on_quick_buy(preset: String) -> void:
	if not _free_mode and not _can_buy:
		return
	var budget: int = 999999 if _free_mode else _current_credits
	var actions: int = 0
	var sim_primary: String = _primary_id
	var sim_secondary: String = _secondary_id
	var sim_armor_type: int = _armor_type
	var sim_armor_val: float = _armor_val
	var sim_utils: Dictionary = _util_counts.duplicate()

	if preset == "full":
		if _free_mode:
			if sim_armor_type != GameEnums.ArmorType.HEAVY or sim_armor_val < 49.9:
				buy_armor_requested.emit(GameEnums.ArmorType.HEAVY)
				actions += 1
			if sim_primary != "vandal":
				buy_weapon_requested.emit("vandal")
				actions += 1
			for ut: int in [GameEnums.UtilityType.SMOKE, GameEnums.UtilityType.FLASH, GameEnums.UtilityType.MOLLY, GameEnums.UtilityType.HEAL]:
				var max_c: int = GameEnums.utility_max_charges(ut)
				var have_c: int = int(sim_utils.get(ut, 0))
				while have_c < max_c:
					buy_utility_requested.emit(ut)
					have_c += 1
					actions += 1
		else:
			# 1. Heavy armor first (or upgrade from Light)
			if sim_armor_type != GameEnums.ArmorType.HEAVY or sim_armor_val < 49.9:
				var a_cost: int = 600 if sim_armor_type == GameEnums.ArmorType.LIGHT else 1000
				if budget >= a_cost:
					buy_armor_requested.emit(GameEnums.ArmorType.HEAVY)
					budget -= a_cost
					sim_armor_type = GameEnums.ArmorType.HEAVY
					sim_armor_val = 50.0
					actions += 1
			# 2. Best affordable rifle if primary slot is empty
			if sim_primary.is_empty():
				for wid: String in ["vandal", "phantom", "bulldog"]:
					var w: WeaponResource = WeaponRegistry.get_weapon(wid)
					if w != null and budget >= w.cost:
						buy_weapon_requested.emit(wid)
						budget -= w.cost
						sim_primary = wid
						actions += 1
						break
			# 3. Balanced utility kit: 1 of each first, then top up smoke/flash
			for _pass: int in range(3):
				var bought_any: bool = false
				for ut: int in [GameEnums.UtilityType.SMOKE, GameEnums.UtilityType.FLASH, GameEnums.UtilityType.MOLLY, GameEnums.UtilityType.HEAL]:
					var max_c: int = GameEnums.utility_max_charges(ut)
					var have_c: int = int(sim_utils.get(ut, 0))
					var u_cost: int = GameEnums.utility_cost(ut)
					if have_c < max_c and budget >= u_cost:
						buy_utility_requested.emit(ut)
						budget -= u_cost
						sim_utils[ut] = have_c + 1
						actions += 1
						bought_any = true
				if not bought_any:
					break
		_set_status("Quick Buy: Full Buy." if actions > 0 else "Full Buy: already stocked or low credits.")

	elif preset == "half":
		if _free_mode:
			if sim_armor_type == GameEnums.ArmorType.NONE:
				buy_armor_requested.emit(GameEnums.ArmorType.LIGHT)
				actions += 1
			if sim_primary != "spectre":
				buy_weapon_requested.emit("spectre")
				actions += 1
			if int(sim_utils.get(GameEnums.UtilityType.SMOKE, 0)) < 1:
				buy_utility_requested.emit(GameEnums.UtilityType.SMOKE)
				actions += 1
		else:
			# Pick best half-buy gun that still leaves room for Light armor when unarmored
			var need_armor_reserve: int = 400 if sim_armor_type == GameEnums.ArmorType.NONE else 0
			if sim_primary.is_empty():
				var picked: bool = false
				for wid: String in ["guardian", "bulldog", "spectre"]:
					var w: WeaponResource = WeaponRegistry.get_weapon(wid)
					if w != null and budget >= w.cost + need_armor_reserve:
						buy_weapon_requested.emit(wid)
						budget -= w.cost
						sim_primary = wid
						actions += 1
						picked = true
						break
				if not picked:
					var sp: WeaponResource = WeaponRegistry.get_weapon("spectre")
					if sp != null and budget >= sp.cost:
						buy_weapon_requested.emit("spectre")
						budget -= sp.cost
						sim_primary = "spectre"
						actions += 1
			# Armor: Heavy if affordable, else Light if unarmored
			if sim_armor_type != GameEnums.ArmorType.HEAVY or sim_armor_val < 49.9:
				var h_cost: int = 600 if sim_armor_type == GameEnums.ArmorType.LIGHT else 1000
				if budget >= h_cost:
					buy_armor_requested.emit(GameEnums.ArmorType.HEAVY)
					budget -= h_cost
					sim_armor_type = GameEnums.ArmorType.HEAVY
					actions += 1
				elif sim_armor_type == GameEnums.ArmorType.NONE and budget >= 400:
					buy_armor_requested.emit(GameEnums.ArmorType.LIGHT)
					budget -= 400
					sim_armor_type = GameEnums.ArmorType.LIGHT
					actions += 1
			# Top up 1 smoke if spare credits remain
			var s_cost: int = GameEnums.utility_cost(GameEnums.UtilityType.SMOKE)
			if int(sim_utils.get(GameEnums.UtilityType.SMOKE, 0)) < 1 and budget >= s_cost:
				buy_utility_requested.emit(GameEnums.UtilityType.SMOKE)
				budget -= s_cost
				actions += 1
		_set_status("Quick Buy: Half Buy." if actions > 0 else "Half Buy: already equipped or low credits.")

	elif preset == "eco":
		if _free_mode:
			if sim_armor_type == GameEnums.ArmorType.NONE:
				buy_armor_requested.emit(GameEnums.ArmorType.LIGHT)
				actions += 1
			if sim_secondary != "ghost":
				buy_weapon_requested.emit("ghost")
				actions += 1
		else:
			# Protect economy (> 1900 left after purchase), or buy Ghost on pistol round (<= 900 start)
			if sim_armor_type == GameEnums.ArmorType.NONE and budget - 400 > 1900:
				buy_armor_requested.emit(GameEnums.ArmorType.LIGHT)
				budget -= 400
				sim_armor_type = GameEnums.ArmorType.LIGHT
				actions += 1
			if sim_secondary == "classic":
				var sh: WeaponResource = WeaponRegistry.get_weapon("sheriff")
				var gh: WeaponResource = WeaponRegistry.get_weapon("ghost")
				if sh != null and budget >= sh.cost and budget - sh.cost >= 1900:
					buy_weapon_requested.emit("sheriff")
					budget -= sh.cost
					actions += 1
				elif gh != null and budget >= gh.cost and (budget - gh.cost >= 1900 or _current_credits <= 900):
					buy_weapon_requested.emit("ghost")
					budget -= gh.cost
					actions += 1
		_set_status("Quick Buy: Eco / Pistol." if actions > 0 else "Eco: saving credits.")

	if actions == 0:
		AudioManager.play_2d("ui_click", -10.0)

# ===================== CARD BUILDERS =====================

func _add_weapon_card(parent: Control, wid: String) -> void:
	var w: WeaponResource = WeaponRegistry.get_weapon(wid)
	if w == null:
		return
	var card: PanelContainer = PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.clip_contents = true
	parent.add_child(card)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 1)
	card.add_child(vb)

	# Hidden compatibility nodes
	var top_row: HBoxContainer = HBoxContainer.new()
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.visible = false
	vb.add_child(top_row)

	var tag_lbl: Label = UITheme.make_label("", 8, COL_TEAL)
	top_row.add_child(tag_lbl)

	var req_btn: Button = Button.new()
	req_btn.visible = false
	top_row.add_child(req_btn)

	# Centered vector silhouette icon
	var icon: BuyIcon = BuyIcon.new()
	icon.setup(wid, COL_IVORY, 6.0, 3.0)
	icon.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	icon.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(icon)

	# Bottom-left stacked Price + Weapon Name
	var bot_vb: VBoxContainer = VBoxContainer.new()
	bot_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_vb.add_theme_constant_override("separation", 0)
	vb.add_child(bot_vb)

	var price_lbl: Label = UITheme.make_label("", 9, COL_MUTED, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_SEMI, 0)
	bot_vb.add_child(price_lbl)

	var name_lbl: Label = UITheme.make_label(w.display_name.to_upper(), 10, COL_IVORY, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 1)
	name_lbl.clip_text = true
	bot_vb.add_child(name_lbl)

	var key: String = "w:" + wid
	card.mouse_entered.connect(func() -> void:
		_on_card_hover(key)
		_inspect_weapon(wid)
	)
	card.mouse_exited.connect(func() -> void:
		if Rect2(Vector2.ZERO, card.size).has_point(card.get_local_mouse_position()):
			return
		if _hovered_key == key:
			_hovered_key = ""
			_refresh_all_cards()
	)
	card.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton:
			var mb: InputEventMouseButton = ev as InputEventMouseButton
			if mb.pressed:
				card.accept_event()
				if mb.button_index == MOUSE_BUTTON_LEFT:
					buy_weapon_requested.emit(wid)
				elif mb.button_index == MOUSE_BUTTON_RIGHT:
					if _refundable_weapon_ids.has(wid):
						refund_requested.emit()
					elif not _free_mode and w.cost > 0:
						AudioManager.play_2d("buy_request", -7.0)
						team_buy_ping.emit(w.display_name)
	)

	_weapon_cards[wid] = {
		"card": card,
		"weapon": w,
		"icon": icon,
		"tag": tag_lbl,
		"req": req_btn,
		"name": name_lbl,
		"price": price_lbl,
	}

func _add_shield_card(parent: Control, armor_type: int, title: String, amount: int, cost: int) -> void:
	var card: PanelContainer = PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.clip_contents = true
	parent.add_child(card)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 6)
	card.add_child(vb)

	var state_lbl: Label = UITheme.make_label("", 9, COL_TEAL, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_BOLD, 1)
	state_lbl.custom_minimum_size = Vector2(0, 14)
	state_lbl.clip_text = true
	vb.add_child(state_lbl)

	var icon: BuyIcon = BuyIcon.new()
	icon.setup("shield_heavy" if armor_type == GameEnums.ArmorType.HEAVY else "shield_light", COL_IVORY, 8.0, 4.0)
	icon.custom_minimum_size = Vector2(0, 84)
	icon.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(icon)

	var amt_lbl: Label = UITheme.make_label("+%d" % amount, 30, COL_IVORY, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.DISPLAY, 1)
	vb.add_child(amt_lbl)

	var bar_wrap: MarginContainer = MarginContainer.new()
	bar_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_wrap.add_theme_constant_override("margin_left", 8)
	bar_wrap.add_theme_constant_override("margin_right", 8)
	var bar: ProgressBar = ProgressBar.new()
	bar.max_value = 50.0
	bar.value = float(amount)
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 3)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_flat_bar(bar, COL_STEEL if armor_type == GameEnums.ArmorType.LIGHT else COL_TEAL, Color(0.036, 0.042, 0.050, 0.85))
	bar_wrap.add_child(bar)
	vb.add_child(bar_wrap)

	var title_lbl: Label = UITheme.make_label(title, 10, COL_IVORY, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_BOLD, 1)
	title_lbl.clip_text = true
	vb.add_child(title_lbl)

	var price_lbl: Label = UITheme.make_label("", 11, COL_CREDS, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_SEMI)
	vb.add_child(price_lbl)

	var key: String = "a:%d" % armor_type
	card.mouse_entered.connect(func() -> void:
		_on_card_hover(key)
		_inspect_shield(armor_type, title, amount, cost)
	)
	card.mouse_exited.connect(func() -> void:
		if _hovered_key == key:
			_hovered_key = ""
			_refresh_all_cards()
	)
	card.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton:
			var mb: InputEventMouseButton = ev as InputEventMouseButton
			if mb.pressed:
				card.accept_event()
				if mb.button_index == MOUSE_BUTTON_LEFT:
					buy_armor_requested.emit(armor_type)
				elif mb.button_index == MOUSE_BUTTON_RIGHT and _refundable_armor and _armor_type == armor_type:
					refund_requested.emit()
	)

	_shield_cards[armor_type] = {
		"card": card,
		"icon": icon,
		"state": state_lbl,
		"amount": amt_lbl,
		"title": title_lbl,
		"price": price_lbl,
		"cost": cost,
		"bar": bar,
	}

func _add_utility_card(parent: Control, utype: int, title: String, key_str: String, icon_id: String, desc: String) -> void:
	var cost: int = GameEnums.utility_cost(utype)
	var max_charges: int = GameEnums.utility_max_charges(utype)
	var card: PanelContainer = PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.clip_contents = true
	parent.add_child(card)

	var hb: HBoxContainer = HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 8)
	card.add_child(hb)

	# Flat 1px hairline key indicator (no 3D lip)
	var kcap: PanelContainer = PanelContainer.new()
	kcap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kcap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	kcap.custom_minimum_size = Vector2(21, 21)
	kcap.add_theme_stylebox_override("panel", _style_box(Color(0.036, 0.042, 0.050, 0.72), Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.26), 1, 1, 2, 0, 0))
	kcap.add_child(UITheme.make_label(key_str, 10, COL_IVORY, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_BOLD, 0))
	hb.add_child(kcap)

	var icon: BuyIcon = BuyIcon.new()
	icon.setup(icon_id, COL_IVORY, 1.0, 1.0)
	icon.custom_minimum_size = Vector2(28, 28)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(icon)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 4)
	hb.add_child(vb)

	var name_lbl: Label = UITheme.make_label(title, 11, COL_IVORY, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 1)
	name_lbl.clip_text = false
	vb.add_child(name_lbl)

	var meta_hb: HBoxContainer = HBoxContainer.new()
	meta_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meta_hb.add_theme_constant_override("separation", 5)
	vb.add_child(meta_hb)

	var pips_hb: HBoxContainer = HBoxContainer.new()
	pips_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pips_hb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pips_hb.add_theme_constant_override("separation", 3)
	var pips: Array[ColorRect] = []
	var pip_w: float = 12.0 if max_charges >= 3 else (18.0 if max_charges == 2 else 28.0)
	for _pi: int in range(max_charges):
		var pr: ColorRect = ColorRect.new()
		pr.custom_minimum_size = Vector2(pip_w, 3)
		pr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pips_hb.add_child(pr)
		pips.append(pr)
	meta_hb.add_child(pips_hb)

	var count_lbl: Label = UITheme.make_label("0/%d" % max_charges, 9, COL_MUTED, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_SEMI, 0)
	count_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta_hb.add_child(count_lbl)

	var price_lbl: Label = UITheme.make_label("", 10, COL_CREDS, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_BOLD, 0)
	price_lbl.size_flags_horizontal = Control.SIZE_SHRINK_END
	meta_hb.add_child(price_lbl)

	var key: String = "u:%d" % utype
	card.mouse_entered.connect(func() -> void:
		_on_card_hover(key)
		_inspect_utility(utype, title, key_str, icon_id, cost, desc)
	)
	card.mouse_exited.connect(func() -> void:
		if _hovered_key == key:
			_hovered_key = ""
			_refresh_all_cards()
	)
	card.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton:
			var mb: InputEventMouseButton = ev as InputEventMouseButton
			if mb.pressed:
				card.accept_event()
				if mb.button_index == MOUSE_BUTTON_LEFT:
					buy_utility_requested.emit(utype)
				elif mb.button_index == MOUSE_BUTTON_RIGHT and int(_refundable_utils.get(utype, 0)) > 0:
					refund_requested.emit()
	)

	_util_cards[utype] = {
		"card": card,
		"icon": icon,
		"name": name_lbl,
		"price": price_lbl,
		"pips": pips,
		"max_charges": max_charges,
		"count": count_lbl,
		"cost": cost,
		"title": title,
		"key_str": key_str,
		"icon_id": icon_id,
		"desc": desc,
	}

func _on_card_hover(key: String) -> void:
	if _hovered_key != key:
		_hovered_key = key
		AudioManager.play_2d("buy_hover", -17.0, randf_range(0.96, 1.05))
		_refresh_all_cards()

# ===================== PUBLIC API =====================

func open_menu(free_mode: bool, credits: int, teammates_info: Array[Dictionary], message: String = "", loadout_state: Dictionary = {}) -> void:
	_free_mode = free_mode
	_current_credits = credits
	_last_teammates = teammates_info
	_apply_loadout_state(loadout_state)
	_update_header()
	_set_status(message)
	_refresh_all_cards()
	_populate_teammates(teammates_info)
	var default_wid: String = _primary_id if not _primary_id.is_empty() else (_secondary_id if not _secondary_id.is_empty() else "vandal")
	if WeaponRegistry.get_weapon(default_wid) == null:
		default_wid = "vandal"
	_inspect_weapon(default_wid)
	_sync_full_rect()
	visible = true
	AudioManager.play_2d("buy_open", -9.0)

func close_menu() -> void:
	if not visible:
		return
	var vp: Viewport = get_viewport()
	if vp != null:
		vp.gui_release_focus()
	visible = false
	_hovered_key = ""
	AudioManager.play_2d("buy_close", -11.0)

func refresh(credits: int, teammates_info: Array[Dictionary], message: String = "", loadout_state: Dictionary = {}, sound_kind: String = "") -> void:
	if not visible:
		return
	_current_credits = credits
	_last_teammates = teammates_info
	if not loadout_state.is_empty():
		_apply_loadout_state(loadout_state)
	_update_header()
	if not message.is_empty():
		_set_status(message)
	_refresh_all_cards()
	_populate_teammates(teammates_info)
	_refresh_inspector_action()
	if not sound_kind.is_empty():
		play_feedback_sound(sound_kind)

func update_phase_timer(seconds: float) -> void:
	if _free_mode:
		_timer_lbl.text = "FREE"
		_timer_lbl.add_theme_color_override("font_color", COL_TEAL)
		return
	var s: int = maxi(0, int(ceilf(seconds)))
	if s == _last_timer_sec:
		return
	_last_timer_sec = s
	_timer_lbl.text = "%d:%02d" % [s / 60, s % 60]
	var urgent: bool = (s <= 5 and s > 0)
	var col: Color = COL_RED if urgent else COL_AMBER
	_timer_lbl.add_theme_color_override("font_color", col)
	if _timer_pill != null:
		_timer_pill.add_theme_stylebox_override("panel", _style_box(
			Color(0.18, 0.05, 0.06, 0.78) if urgent else Color(0.056, 0.064, 0.076, 0.72),
			Color(col.r, col.g, col.b, 0.75),
			0, 0, 10, 2, 0, 0, 2
		))

func play_feedback_sound(kind: String) -> void:
	match kind:
		"weapon":
			AudioManager.play_2d("buy_weapon", -5.5)
		"armor":
			AudioManager.play_2d("buy_armor", -5.5)
		"utility":
			AudioManager.play_2d("buy_utility", -5.5)
		"refund":
			AudioManager.play_2d("buy_refund", -6.5)
		"error":
			AudioManager.play_2d("buy_error", -7.0)
		"request":
			AudioManager.play_2d("buy_request", -6.5)

func _apply_loadout_state(state: Dictionary) -> void:
	if state.is_empty():
		_can_buy = true
		return
	_can_buy = bool(state.get("can_buy", true))
	_min_next_round = int(state.get("min_next_round", _current_credits + 1900))
	_primary_id = str(state.get("primary_id", ""))
	_secondary_id = str(state.get("secondary_id", "classic"))
	_armor_type = int(state.get("armor_type", GameEnums.ArmorType.NONE))
	_armor_val = float(state.get("armor", 0.0))
	var raw_u: Variant = state.get("utility", {})
	var u: Dictionary = raw_u as Dictionary if raw_u is Dictionary else {}
	_util_counts = {
		GameEnums.UtilityType.SMOKE: int(u.get(GameEnums.UtilityType.SMOKE, u.get(str(GameEnums.UtilityType.SMOKE), 0))),
		GameEnums.UtilityType.FLASH: int(u.get(GameEnums.UtilityType.FLASH, u.get(str(GameEnums.UtilityType.FLASH), 0))),
		GameEnums.UtilityType.MOLLY: int(u.get(GameEnums.UtilityType.MOLLY, u.get(str(GameEnums.UtilityType.MOLLY), 0))),
		GameEnums.UtilityType.HEAL: int(u.get(GameEnums.UtilityType.HEAL, u.get(str(GameEnums.UtilityType.HEAL), 0))),
	}
	_refundable_count = int(state.get("refundable_count", 0))
	_refundable_last_cost = int(state.get("refundable_last_cost", 0))
	var raw_rw: Variant = state.get("refundable_weapons", {})
	_refundable_weapon_ids = (raw_rw as Dictionary).duplicate() if raw_rw is Dictionary else {}
	_refundable_armor = bool(state.get("refundable_armor", false))
	var raw_ru: Variant = state.get("refundable_utils", {})
	_refundable_utils = (raw_ru as Dictionary).duplicate() if raw_ru is Dictionary else {}

# ===================== REFRESH HELPERS =====================

func _fmt_credits(val: int) -> String:
	var s: String = str(absi(val))
	if s.length() > 3:
		s = s.substr(0, s.length() - 3) + "," + s.substr(s.length() - 3)
	return "¤ " + s

func _update_header() -> void:
	var q_enabled: bool = _free_mode or _can_buy
	if _qbuy_full_btn != null:
		_qbuy_full_btn.disabled = not q_enabled
	if _qbuy_half_btn != null:
		_qbuy_half_btn.disabled = not q_enabled
	if _qbuy_eco_btn != null:
		_qbuy_eco_btn.disabled = not q_enabled

	if _free_mode:
		_phase_badge_lbl.text = "PRACTICE ARMORY"
		_phase_badge_lbl.add_theme_color_override("font_color", COL_IVORY)
		_credits_lbl.text = "FREE LOADOUT"
		_credits_lbl.add_theme_color_override("font_color", COL_TEAL)
		_min_next_lbl.text = "ALL GEAR UNLOCKED"
		_timer_lbl.text = "FREE"
		_timer_lbl.add_theme_color_override("font_color", COL_TEAL)
		if _timer_pill != null:
			_timer_pill.add_theme_stylebox_override("panel", _style_box(
				Color(0.052, 0.140, 0.118, 0.72),
				Color(COL_TEAL.r, COL_TEAL.g, COL_TEAL.b, 0.70),
				0, 0, 10, 2, 0, 0, 2
			))
		_refund_btn.visible = false
	else:
		_phase_badge_lbl.text = "BUY PHASE" if _can_buy else "SHOP LOCKED"
		_phase_badge_lbl.add_theme_color_override("font_color", COL_IVORY if _can_buy else COL_MUTED)
		_credits_lbl.text = _fmt_credits(_current_credits)
		_credits_lbl.add_theme_color_override("font_color", COL_CREDS)
		var win_bonus: int = GameState.win_reward if GameState != null else 3000
		var max_cap: int = GameState.max_credits if GameState != null else 9000
		var next_win: int = mini(max_cap, _current_credits + win_bonus)
		_min_next_lbl.text = "MIN NEXT %s   ·   NEXT WIN %s" % [_fmt_credits(_min_next_round), _fmt_credits(next_win)]
		_refund_btn.visible = true
		if _refundable_count > 0 and _can_buy:
			_refund_btn.disabled = false
			_refund_btn.text = "UNDO +%s" % _fmt_credits(_refundable_last_cost)
		else:
			_refund_btn.disabled = true
			_refund_btn.text = "UNDO LAST"

func _set_status(msg: String) -> void:
	_status_lbl.text = msg
	if msg.is_empty():
		_status_pill.add_theme_stylebox_override("panel", _style_box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0, 6, 1, 0))
		return
	var low: String = msg.to_lower()
	var col: Color = COL_MUTED
	if low.contains("insufficient") or low.contains("cannot") or low.contains("ended") or low.contains("return") or low.contains("invalid") or low.contains("already") or low.contains("maximum") or low.contains("move back") or low.contains("only allowed") or low.contains("heavy shields"):
		col = COL_RED
	elif low.contains("equipped") or low.contains("bought") or low.contains("upgraded") or low.contains("quick buy"):
		col = COL_TEAL
	elif low.contains("refunded") or low.contains("saving"):
		col = COL_AMBER
	_status_lbl.add_theme_color_override("font_color", col)
	_status_pill.add_theme_stylebox_override("panel", _style_box(Color(0, 0, 0, 0), Color(col.r, col.g, col.b, 0.72), 0, 0, 8, 1, 0, 0, 1))

func _refresh_all_cards() -> void:
	# Weapons
	for wid_v: Variant in _weapon_cards.keys():
		var wid: String = str(wid_v)
		var d: Dictionary = _weapon_cards[wid] as Dictionary
		var w: WeaponResource = d["weapon"] as WeaponResource
		var card: PanelContainer = d["card"] as PanelContainer
		var icon: BuyIcon = d["icon"] as BuyIcon
		var tag: Label = d["tag"] as Label
		var req: Button = d["req"] as Button
		var name_lbl: Label = d["name"] as Label
		var price_lbl: Label = d["price"] as Label

		var is_owned: bool = (wid == _primary_id or wid == _secondary_id)
		var is_hovered: bool = (_hovered_key == "w:" + wid)
		var affordable: bool = _free_mode or (w.cost <= _current_credits)
		var locked: bool = (not _free_mode and not _can_buy)
		var can_sell: bool = is_owned and _refundable_weapon_ids.has(wid) and not locked

		var bg: Color = COL_CARD
		var border_col: Color = COL_BORDER_SOFT
		var bottom_w: int = 1
		var icon_col: Color = Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.92)
		var text_col: Color = COL_IVORY
		var price_col: Color = COL_MUTED

		if is_owned:
			bg = Color(0.072, 0.188, 0.156, 0.84) if is_hovered else COL_CARD_OWNED
			border_col = COL_TEAL
			bottom_w = 2
			icon_col = Color.WHITE
			text_col = Color.WHITE
			price_col = COL_TEAL
		elif is_hovered:
			bg = COL_CARD_HOVER
			border_col = COL_IVORY if (affordable and not locked) else COL_RED
			bottom_w = 2
			icon_col = Color.WHITE if affordable else COL_MUTED
			text_col = Color.WHITE
			price_col = COL_CREDS if (affordable and not locked) else COL_RED
		elif not affordable or locked:
			bg = COL_CARD_DIM
			border_col = Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.06)
			icon_col = Color(COL_MUTED.r, COL_MUTED.g, COL_MUTED.b, 0.42)
			text_col = Color(COL_MUTED.r, COL_MUTED.g, COL_MUTED.b, 0.58)
			price_col = Color(COL_RED.r, COL_RED.g, COL_RED.b, 0.82) if not affordable else COL_DIM

		card.add_theme_stylebox_override("panel", _style_box(bg, border_col, 1, 1, 8, 5, 0, -1, bottom_w))
		icon.set_tint(icon_col)
		name_lbl.add_theme_color_override("font_color", text_col)

		if is_owned:
			tag.text = ""
			price_lbl.text = "OWNED · RMB" if can_sell else "OWNED"
			price_lbl.add_theme_color_override("font_color", price_col)
		else:
			tag.text = ""
			price_lbl.text = "FREE" if (_free_mode or w.cost == 0) else _fmt_credits(w.cost)
			price_lbl.add_theme_color_override("font_color", price_col)

		req.visible = false

	# Shields
	for at_v: Variant in _shield_cards.keys():
		var at: int = int(at_v)
		var d: Dictionary = _shield_cards[at] as Dictionary
		var card: PanelContainer = d["card"] as PanelContainer
		var icon: BuyIcon = d["icon"] as BuyIcon
		var state_lbl: Label = d["state"] as Label
		var amt_lbl: Label = d["amount"] as Label
		var title_lbl: Label = d["title"] as Label
		var price_lbl: Label = d["price"] as Label
		var base_cost: int = int(d["cost"])

		var max_val: float = 50.0 if at == GameEnums.ArmorType.HEAVY else 25.0
		var is_equipped: bool = (_armor_type == at and _armor_val >= max_val - 0.1)
		var is_upgrade: bool = (at == GameEnums.ArmorType.HEAVY and _armor_type == GameEnums.ArmorType.LIGHT and not _free_mode)
		var eff_cost: int = 600 if is_upgrade else base_cost
		var is_downgrade: bool = (at == GameEnums.ArmorType.LIGHT and _armor_type == GameEnums.ArmorType.HEAVY and not _free_mode)
		var affordable: bool = _free_mode or (eff_cost <= _current_credits)
		var locked: bool = (not _free_mode and not _can_buy)
		var is_hovered: bool = (_hovered_key == "a:%d" % at)

		var bg: Color = COL_CARD
		var border_col: Color = COL_BORDER_SOFT
		var bottom_w: int = 1
		var icon_col: Color = COL_IVORY
		var price_col: Color = COL_CREDS

		if is_equipped:
			bg = Color(0.072, 0.188, 0.156, 0.84) if is_hovered else COL_CARD_OWNED
			border_col = COL_TEAL
			bottom_w = 2
			icon_col = COL_TEAL
			state_lbl.text = "RMB SELL" if (_refundable_armor and not locked) else "EQUIPPED"
			state_lbl.add_theme_color_override("font_color", COL_TEAL)
			price_lbl.text = "OWNED"
			price_col = COL_TEAL
		elif is_downgrade:
			bg = COL_CARD_DIM
			border_col = Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.06)
			icon_col = Color(COL_MUTED.r, COL_MUTED.g, COL_MUTED.b, 0.50)
			state_lbl.text = "HEAVY ACTIVE"
			state_lbl.add_theme_color_override("font_color", COL_MUTED)
			price_lbl.text = _fmt_credits(base_cost)
			price_col = COL_DIM
		elif is_hovered:
			bg = COL_CARD_HOVER
			border_col = COL_IVORY if (affordable and not locked) else COL_RED
			bottom_w = 2
			icon_col = Color.WHITE if affordable else COL_MUTED
			state_lbl.text = "UPGRADE" if is_upgrade else "BUY"
			state_lbl.add_theme_color_override("font_color", COL_AMBER if is_upgrade else COL_IVORY)
			price_lbl.text = "FREE" if _free_mode else _fmt_credits(eff_cost)
			price_col = COL_CREDS if (affordable and not locked) else COL_RED
		elif not affordable or locked:
			bg = COL_CARD_DIM
			border_col = Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.06)
			icon_col = Color(COL_MUTED.r, COL_MUTED.g, COL_MUTED.b, 0.45)
			state_lbl.text = ""
			price_lbl.text = _fmt_credits(eff_cost)
			price_col = Color(COL_RED.r, COL_RED.g, COL_RED.b, 0.82) if not affordable else COL_DIM
		else:
			state_lbl.text = "UPGRADE" if is_upgrade else ""
			state_lbl.add_theme_color_override("font_color", COL_AMBER)
			price_lbl.text = "FREE" if _free_mode else _fmt_credits(eff_cost)

		card.add_theme_stylebox_override("panel", _style_box(bg, border_col, 1, 1, 8, 8, 0, -1, bottom_w))
		icon.set_tint(icon_col, COL_STEEL if at == GameEnums.ArmorType.LIGHT else COL_TEAL)
		amt_lbl.add_theme_color_override("font_color", icon_col)
		title_lbl.add_theme_color_override("font_color", COL_IVORY if (is_equipped or (affordable and not is_downgrade)) else COL_MUTED)
		price_lbl.add_theme_color_override("font_color", price_col)

	# Utilities
	for ut_v: Variant in _util_cards.keys():
		var ut: int = int(ut_v)
		var d: Dictionary = _util_cards[ut] as Dictionary
		var card: PanelContainer = d["card"] as PanelContainer
		var icon: BuyIcon = d["icon"] as BuyIcon
		var name_lbl: Label = d["name"] as Label
		var price_lbl: Label = d["price"] as Label
		var pips: Array = d["pips"] as Array
		var max_charges: int = int(d["max_charges"])
		var count_lbl: Label = d["count"] as Label
		var cost: int = int(d["cost"])

		var cnt: int = int(_util_counts.get(ut, 0))
		var is_full: bool = (cnt >= max_charges)
		var affordable: bool = _free_mode or (cost <= _current_credits)
		var locked: bool = (not _free_mode and not _can_buy)
		var is_hovered: bool = (_hovered_key == "u:%d" % ut)

		for pi: int in range(pips.size()):
			var pr: ColorRect = pips[pi] as ColorRect
			pr.color = COL_TEAL if cnt > pi else Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.16)
		count_lbl.text = "%d/%d" % [cnt, max_charges]
		count_lbl.add_theme_color_override("font_color", COL_TEAL if is_full else (COL_IVORY if cnt > 0 else COL_MUTED))

		var bg: Color = COL_CARD
		var border_col: Color = COL_BORDER_SOFT
		var bottom_w: int = 1
		var icon_col: Color = COL_IVORY
		var price_col: Color = COL_CREDS

		if is_full:
			bg = Color(0.072, 0.188, 0.156, 0.84) if is_hovered else COL_CARD_OWNED
			border_col = COL_TEAL
			bottom_w = 2
			icon_col = COL_TEAL
			price_lbl.text = "FULL"
			price_col = COL_TEAL
		elif is_hovered:
			bg = COL_CARD_HOVER
			border_col = COL_IVORY if (affordable and not locked) else COL_RED
			bottom_w = 2
			icon_col = Color.WHITE if affordable else COL_MUTED
			price_lbl.text = "FREE" if _free_mode else _fmt_credits(cost)
			price_col = COL_CREDS if (affordable and not locked) else COL_RED
		elif not affordable or locked:
			bg = COL_CARD_DIM
			border_col = Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.06)
			icon_col = Color(COL_MUTED.r, COL_MUTED.g, COL_MUTED.b, 0.45)
			price_lbl.text = _fmt_credits(cost)
			price_col = Color(COL_RED.r, COL_RED.g, COL_RED.b, 0.82) if not affordable else COL_DIM
		else:
			if cnt > 0:
				border_col = Color(COL_TEAL.r, COL_TEAL.g, COL_TEAL.b, 0.50)
				bottom_w = 2
			price_lbl.text = "FREE" if _free_mode else _fmt_credits(cost)

		card.add_theme_stylebox_override("panel", _style_box(bg, border_col, 1, 1, 8, 6, 0, -1, bottom_w))
		icon.set_tint(icon_col)
		name_lbl.add_theme_color_override("font_color", COL_IVORY if (cnt > 0 or affordable) else COL_MUTED)
		price_lbl.add_theme_color_override("font_color", price_col)

# ===================== INSPECTOR =====================

func _inspect_weapon(wid: String) -> void:
	var w: WeaponResource = WeaponRegistry.get_weapon(wid)
	if w == null:
		return
	_insp_state = {"kind": "weapon", "id": wid}
	_insp_icon.setup(wid, COL_IVORY, 6.0, 4.0)
	_insp_name.text = w.display_name.to_upper()
	_insp_cat.text = _category_name(w.category)
	_insp_price.text = "FREE" if (_free_mode or w.cost == 0) else _fmt_credits(w.cost)
	_insp_price.add_theme_color_override("font_color", COL_CREDS if (_free_mode or w.cost <= _current_credits) else COL_RED)

	# Trait badges
	for c: Node in _insp_traits.get_children():
		c.queue_free()
	var mode_str: String = "AUTO"
	match w.fire_mode:
		GameEnums.FireMode.SEMI:
			mode_str = "SEMI"
		GameEnums.FireMode.BURST:
			mode_str = "BURST"
	_insp_traits.add_child(_make_flat_tag(mode_str, COL_MUTED))
	if w.is_silenced:
		_insp_traits.add_child(_make_flat_tag("SILENCED", COL_STEEL))
	if w.has_scope:
		_insp_traits.add_child(_make_flat_tag("2× ZOOM" if w.secondary_zoom_fov > 0.0 else "SCOPED", COL_AMBER))
	elif w.can_ads:
		_insp_traits.add_child(_make_flat_tag("ADS", COL_MUTED))
	if w.pellets > 1:
		_insp_traits.add_child(_make_flat_tag("%dP" % w.pellets, COL_TEAL))

	# Damage bands table (flat hairline rows)
	for c: Node in _insp_dmg_box.get_children():
		c.queue_free()
	_insp_dmg_box.add_child(UITheme.make_label("DAMAGE BY RANGE", 9, COL_MUTED, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 2))

	var bands: Array[Array] = []
	if w.body_dmg_near > 0.0:
		var flat: bool = is_equal_approx(w.head_dmg_near, w.head_dmg_mid) and is_equal_approx(w.head_dmg_mid, w.head_dmg_far) and is_equal_approx(w.body_dmg_near, w.body_dmg_far)
		if flat:
			bands.append(["ALL RANGE", int(w.head_dmg_near), int(w.body_dmg_near), int(w.leg_dmg_near)])
		else:
			bands.append(["0–%dm" % int(w.range_mid_m), int(w.head_dmg_near), int(w.body_dmg_near), int(w.leg_dmg_near)])
			if is_equal_approx(w.head_dmg_mid, w.head_dmg_far) and is_equal_approx(w.body_dmg_mid, w.body_dmg_far):
				bands.append(["%dm+" % int(w.range_mid_m), int(w.head_dmg_mid), int(w.body_dmg_mid), int(w.leg_dmg_mid)])
			else:
				bands.append(["%d–%dm" % [int(w.range_mid_m), int(w.range_far_m)], int(w.head_dmg_mid), int(w.body_dmg_mid), int(w.leg_dmg_mid)])
				bands.append(["%dm+" % int(w.range_far_m), int(w.head_dmg_far), int(w.body_dmg_far), int(w.leg_dmg_far)])
	else:
		bands.append(["ALL RANGE", int(w.damage * w.headshot_multiplier), int(w.damage), int(w.damage * w.limb_multiplier)])

	var th: HBoxContainer = HBoxContainer.new()
	var rh: Label = UITheme.make_label("RANGE", 9, COL_DIM, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 1)
	rh.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	th.add_child(rh)
	for htxt: String in ["HEAD", "BODY", "LEG"]:
		var hl: Label = UITheme.make_label(htxt, 9, COL_DIM, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_BOLD, 1)
		hl.custom_minimum_size = Vector2(36, 0)
		th.add_child(hl)
	_insp_dmg_box.add_child(th)

	for bi: int in range(bands.size()):
		var b: Array = bands[bi]
		var row: PanelContainer = PanelContainer.new()
		row.add_theme_stylebox_override("panel", _style_box(
			Color(0, 0, 0, 0),
			Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.08),
			0, 0, 2, 4, 0, 0, 1
		))
		var hb: HBoxContainer = HBoxContainer.new()
		var rl: Label = UITheme.make_label(str(b[0]), 10, COL_MUTED, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_SEMI)
		rl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(rl)
		for idx: int in [1, 2, 3]:
			var dv: int = int(b[idx])
			var dcol: Color = COL_RED if dv >= 150 else (COL_TEAL if idx == 1 and dv >= 100 else COL_IVORY)
			var dl: Label = UITheme.make_label(str(dv), 11, dcol, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_BOLD, 0)
			dl.custom_minimum_size = Vector2(36, 0)
			hb.add_child(dl)
		row.add_child(hb)
		_insp_dmg_box.add_child(row)

	# Stat bars
	for c: Node in _insp_stats_box.get_children():
		c.queue_free()
	var rps: float = w.fire_rate_rpm / 60.0
	_add_stat_bar(_insp_stats_box, "FIRE RATE", "%.1f / s" % rps, clampf(rps / 16.0, 0.05, 1.0), COL_TEAL)
	_add_stat_bar(_insp_stats_box, "RUN SPEED", "%.0f%%" % (w.move_speed_multiplier * 100.0), clampf(w.move_speed_multiplier, 0.2, 1.0), COL_STEEL)
	_add_stat_bar(_insp_stats_box, "RELOAD", "%.2f s" % w.reload_time, clampf(1.0 - (w.reload_time - 1.0) / 4.2, 0.1, 1.0), COL_AMBER)
	_add_stat_bar(_insp_stats_box, "EQUIP", "%.2f s" % w.equip_time, clampf(1.0 - (w.equip_time - 0.5) / 1.2, 0.1, 1.0), COL_IVORY)
	_add_stat_bar(_insp_stats_box, "MAGAZINE", "%d / %d" % [w.magazine_size, w.reserve_ammo], clampf(float(w.magazine_size) / 50.0, 0.05, 1.0), COL_CREDS)

	_refresh_inspector_action()

func _make_flat_tag(txt: String, col: Color) -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _style_box(
		Color(col.r, col.g, col.b, 0.10),
		Color(col.r, col.g, col.b, 0.40),
		1, 1, 5, 1, 0
	))
	pc.add_child(UITheme.make_label(txt, 8, col, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_BOLD, 1))
	return pc

func _inspect_shield(armor_type: int, title: String, amount: int, cost: int) -> void:
	_insp_state = {"kind": "armor", "id": armor_type}
	_insp_icon.setup("shield_heavy" if armor_type == GameEnums.ArmorType.HEAVY else "shield_light", COL_TEAL if armor_type == GameEnums.ArmorType.HEAVY else COL_STEEL, 10.0, 6.0)
	_insp_name.text = title
	_insp_cat.text = "ARMOR"
	var is_upgrade: bool = (armor_type == GameEnums.ArmorType.HEAVY and _armor_type == GameEnums.ArmorType.LIGHT and not _free_mode)
	var eff_cost: int = 600 if is_upgrade else cost
	_insp_price.text = "FREE" if _free_mode else _fmt_credits(eff_cost)
	_insp_price.add_theme_color_override("font_color", COL_CREDS if (_free_mode or eff_cost <= _current_credits) else COL_RED)

	for c: Node in _insp_traits.get_children():
		c.queue_free()
	_insp_traits.add_child(_make_flat_tag("+%d AP" % amount, COL_STEEL if armor_type == GameEnums.ArmorType.LIGHT else COL_TEAL))
	_insp_traits.add_child(_make_flat_tag("66% ABS", COL_MUTED))

	for c: Node in _insp_dmg_box.get_children():
		c.queue_free()
	_insp_dmg_box.add_child(UITheme.make_label("SURVIVABILITY", 9, COL_MUTED, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 2))
	var ehp: int = 100 + amount
	var lbl: Label = UITheme.make_label("Effective HP: %d\nAbsorbs 66%% of incoming damage until depleted." % ehp, 11, COL_IVORY)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_insp_dmg_box.add_child(lbl)

	for c: Node in _insp_stats_box.get_children():
		c.queue_free()
	_add_stat_bar(_insp_stats_box, "EFFECTIVE HP", "%d HP" % ehp, float(ehp) / 150.0, COL_TEAL)
	_add_stat_bar(_insp_stats_box, "SHIELD POOL", "%d AP" % amount, float(amount) / 50.0, COL_STEEL)
	_refresh_inspector_action()

func _inspect_utility(utype: int, title: String, key_str: String, icon_id: String, cost: int, desc: String) -> void:
	var max_c: int = GameEnums.utility_max_charges(utype)
	_insp_state = {"kind": "utility", "id": utype}
	_insp_icon.setup(icon_id, COL_TEAL, 10.0, 6.0)
	_insp_name.text = title
	_insp_cat.text = "KEY %s" % key_str
	_insp_price.text = "FREE" if _free_mode else _fmt_credits(cost)
	_insp_price.add_theme_color_override("font_color", COL_CREDS if (_free_mode or cost <= _current_credits) else COL_RED)

	for c: Node in _insp_traits.get_children():
		c.queue_free()
	_insp_traits.add_child(_make_flat_tag("ABILITY", COL_TEAL))
	_insp_traits.add_child(_make_flat_tag("MAX %d" % max_c, COL_MUTED))

	for c: Node in _insp_dmg_box.get_children():
		c.queue_free()
	_insp_dmg_box.add_child(UITheme.make_label("EFFECT", 9, COL_MUTED, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 2))
	var dl: Label = UITheme.make_label(desc, 11, COL_IVORY)
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_insp_dmg_box.add_child(dl)

	for c: Node in _insp_stats_box.get_children():
		c.queue_free()
	var cnt: int = int(_util_counts.get(utype, 0))
	_add_stat_bar(_insp_stats_box, "CHARGES", "%d / %d" % [cnt, max_c], float(cnt) / maxf(1.0, float(max_c)), COL_TEAL)
	_refresh_inspector_action()

func _add_stat_bar(parent: Control, label_txt: String, val_txt: String, ratio: float, col: Color) -> void:
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	var row: HBoxContainer = HBoxContainer.new()
	var l: Label = UITheme.make_label(label_txt, 9, COL_MUTED, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 1)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	row.add_child(UITheme.make_label(val_txt, 10, COL_IVORY, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_SEMI))
	vb.add_child(row)
	var pb: ProgressBar = ProgressBar.new()
	pb.max_value = 1.0
	pb.value = clampf(ratio, 0.0, 1.0)
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(0, 3)
	_style_flat_bar(pb, col, Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.10))
	vb.add_child(pb)
	parent.add_child(vb)

func _refresh_inspector_action() -> void:
	var kind: String = str(_insp_state.get("kind", "weapon"))
	if kind == "weapon":
		var wid: String = str(_insp_state.get("id", "vandal"))
		var w: WeaponResource = WeaponRegistry.get_weapon(wid)
		if w == null:
			return
		var owned: bool = (wid == _primary_id or wid == _secondary_id)
		var locked: bool = (not _free_mode and not _can_buy)
		if owned:
			_insp_action_btn.text = "EQUIPPED"
			_insp_action_btn.disabled = true
			_insp_sub_hint.text = "RMB on card to refund" if _refundable_weapon_ids.has(wid) else "Currently equipped"
		elif locked:
			_insp_action_btn.text = "SHOP LOCKED"
			_insp_action_btn.disabled = true
			_insp_sub_hint.text = "Return to spawn during Buy Phase"
		elif not _free_mode and w.cost > _current_credits:
			_insp_action_btn.text = "REQUEST  %s" % w.display_name.to_upper()
			_insp_action_btn.disabled = false
			_insp_sub_hint.text = "Insufficient credits (%s)" % _fmt_credits(w.cost)
		else:
			_insp_action_btn.text = "EQUIP" if _free_mode else ("BUY  —  %s" % _fmt_credits(w.cost))
			_insp_action_btn.disabled = false
			_insp_sub_hint.text = "LMB Buy   ·   RMB Refund / Req"
	elif kind == "armor":
		var at: int = int(_insp_state.get("id", GameEnums.ArmorType.LIGHT))
		var max_v: float = 50.0 if at == GameEnums.ArmorType.HEAVY else 25.0
		var is_eq: bool = (_armor_type == at and _armor_val >= max_v - 0.1)
		var is_up: bool = (at == GameEnums.ArmorType.HEAVY and _armor_type == GameEnums.ArmorType.LIGHT and not _free_mode)
		var is_down: bool = (at == GameEnums.ArmorType.LIGHT and _armor_type == GameEnums.ArmorType.HEAVY and not _free_mode)
		var eff_cost: int = 600 if is_up else EconomyManager.get_armor_cost(at)
		if is_eq:
			_insp_action_btn.text = "EQUIPPED"
			_insp_action_btn.disabled = true
			_insp_sub_hint.text = "Shields are full"
		elif is_down:
			_insp_action_btn.text = "HEAVY ACTIVE"
			_insp_action_btn.disabled = true
			_insp_sub_hint.text = "Heavy Shields already equipped"
		elif not _free_mode and not _can_buy:
			_insp_action_btn.text = "SHOP LOCKED"
			_insp_action_btn.disabled = true
			_insp_sub_hint.text = "Buy phase ended / outside spawn"
		elif not _free_mode and eff_cost > _current_credits:
			_insp_action_btn.text = "INSUFFICIENT CREDITS"
			_insp_action_btn.disabled = true
			_insp_sub_hint.text = "%s needed" % _fmt_credits(eff_cost)
		else:
			_insp_action_btn.text = "EQUIP" if _free_mode else (("UPGRADE  —  %s" if is_up else "BUY  —  %s") % _fmt_credits(eff_cost))
			_insp_action_btn.disabled = false
			_insp_sub_hint.text = "LMB Purchase shield"
	elif kind == "utility":
		var ut: int = int(_insp_state.get("id", GameEnums.UtilityType.SMOKE))
		var max_c: int = GameEnums.utility_max_charges(ut)
		var cnt: int = int(_util_counts.get(ut, 0))
		var cost: int = GameEnums.utility_cost(ut)
		if cnt >= max_c:
			_insp_action_btn.text = "MAX CHARGES (%d/%d)" % [cnt, max_c]
			_insp_action_btn.disabled = true
			_insp_sub_hint.text = "RMB on card to refund" if int(_refundable_utils.get(ut, 0)) > 0 else "Fully stocked"
		elif not _free_mode and not _can_buy:
			_insp_action_btn.text = "SHOP LOCKED"
			_insp_action_btn.disabled = true
			_insp_sub_hint.text = "Buy phase ended / outside spawn"
		elif not _free_mode and cost > _current_credits:
			_insp_action_btn.text = "INSUFFICIENT CREDITS"
			_insp_action_btn.disabled = true
			_insp_sub_hint.text = "%s needed" % _fmt_credits(cost)
		else:
			_insp_action_btn.text = "EQUIP" if _free_mode else ("BUY CHARGE  —  %s" % _fmt_credits(cost))
			_insp_action_btn.disabled = false
			_insp_sub_hint.text = "Adds 1 charge (max %d)" % max_c

func _on_inspector_action_pressed() -> void:
	var kind: String = str(_insp_state.get("kind", "weapon"))
	if kind == "weapon":
		var wid: String = str(_insp_state.get("id", ""))
		var w: WeaponResource = WeaponRegistry.get_weapon(wid)
		if w == null:
			return
		if not _free_mode and w.cost > _current_credits:
			AudioManager.play_2d("buy_request", -7.0)
			team_buy_ping.emit(w.display_name)
		else:
			buy_weapon_requested.emit(wid)
	elif kind == "armor":
		buy_armor_requested.emit(int(_insp_state.get("id", GameEnums.ArmorType.LIGHT)))
	elif kind == "utility":
		buy_utility_requested.emit(int(_insp_state.get("id", GameEnums.UtilityType.SMOKE)))

func _category_name(cat: int) -> String:
	match cat:
		GameEnums.WeaponCategory.SIDEARM:
			return "SIDEARM"
		GameEnums.WeaponCategory.SMG:
			return "SMG"
		GameEnums.WeaponCategory.SHOTGUN:
			return "SHOTGUN"
		GameEnums.WeaponCategory.RIFLE:
			return "RIFLE"
		GameEnums.WeaponCategory.SNIPER:
			return "SNIPER"
		GameEnums.WeaponCategory.HEAVY:
			return "LMG"
		_:
			return "WEAPON"

# ===================== TEAMMATES SIDEBAR =====================

func _populate_teammates(infos: Array[Dictionary]) -> void:
	for c: Node in _teammates_box.get_children():
		c.queue_free()
	for info: Dictionary in infos:
		var is_me: bool = bool(info.get("is_local", false))
		var row: PanelContainer = PanelContainer.new()
		row.add_theme_stylebox_override("panel", _style_box(
			Color(COL_TEAL.r, COL_TEAL.g, COL_TEAL.b, 0.08) if is_me else Color(0, 0, 0, 0),
			Color(COL_TEAL.r, COL_TEAL.g, COL_TEAL.b, 0.55) if is_me else Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.08),
			0, 0, 6, 7, 0, 2 if is_me else 0, 1
		))
		var vb: VBoxContainer = VBoxContainer.new()
		vb.add_theme_constant_override("separation", 2)
		row.add_child(vb)

		var top: HBoxContainer = HBoxContainer.new()
		var nm: String = str(info.get("name", ""))
		if is_me:
			nm = "YOU"
		var n_lbl: Label = UITheme.make_label(nm, 11, COL_TEAL if is_me else COL_IVORY, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.HEADING)
		n_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n_lbl.clip_text = true
		top.add_child(n_lbl)
		top.add_child(UITheme.make_label(_fmt_credits(int(info.get("credits", 0))), 10, COL_CREDS, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_SEMI))
		vb.add_child(top)

		var bot: HBoxContainer = HBoxContainer.new()
		bot.add_theme_constant_override("separation", 6)
		var w_lbl: Label = UITheme.make_label(str(info.get("weapon", "Classic")).to_upper(), 9, COL_MUTED, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_SEMI, 1)
		w_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		w_lbl.clip_text = true
		bot.add_child(w_lbl)
		var ap: int = int(info.get("armor", 0))
		if ap > 0:
			var ap_col: Color = COL_TEAL if ap > 25 else COL_STEEL
			bot.add_child(UITheme.make_label("AP %d" % ap, 9, ap_col, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_BOLD, 0))
		vb.add_child(bot)

		_teammates_box.add_child(row)
