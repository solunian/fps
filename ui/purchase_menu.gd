class_name PurchaseMenu
extends Control

signal buy_weapon_requested(weapon_id: String)
signal buy_armor_requested(armor_type: int)
signal buy_utility_requested(utility_type: int)
signal refund_requested
signal close_requested
signal team_buy_ping(weapon_name: String)

# Valorant tactical palette constants (translucent glass so 3D world reads behind)
const COL_BACKDROP: Color = Color(0.032, 0.050, 0.075, 0.52)
const COL_PANEL: Color = Color(0.052, 0.078, 0.114, 0.58)
const COL_CARD: Color = Color(0.082, 0.118, 0.164, 0.62)
const COL_CARD_HOVER: Color = Color(0.130, 0.186, 0.252, 0.78)
const COL_CARD_OWNED: Color = Color(0.058, 0.172, 0.172, 0.72)
const COL_CARD_DIM: Color = Color(0.048, 0.068, 0.096, 0.44)
const COL_BORDER: Color = Color(0.28, 0.37, 0.46, 0.56)
const COL_BORDER_SOFT: Color = Color(0.22, 0.30, 0.39, 0.40)
const COL_TEAL: Color = Color(0.14, 0.91, 0.74)
const COL_RED: Color = Color(1.0, 0.275, 0.333)
const COL_IVORY: Color = Color(0.925, 0.910, 0.882)
const COL_MUTED: Color = Color(0.56, 0.64, 0.72)
const COL_AMBER: Color = Color(1.0, 0.78, 0.26)
const COL_CREDS: Color = Color(0.32, 0.93, 0.72)

# Atmospheric subtle tactical grid backdrop
class BuyBackdrop extends Control:
	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		resized.connect(queue_redraw)

	func _draw() -> void:
		if size.x <= 1.0 or size.y <= 1.0:
			return
		# Clean, quiet translucent backdrop matching Valorant buy menu reference
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.068, 0.060, 0.62), true)

# Header labels
var _phase_badge_lbl: Label
var _timer_lbl: Label
var _credits_lbl: Label
var _min_next_lbl: Label
var _refund_btn: Button
var _status_lbl: Label
var _status_pill: PanelContainer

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

func _sync_full_rect() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if _backdrop != null:
		_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_backdrop.queue_redraw()
	if _margin != null:
		_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _style_box(bg: Color, border_col: Color, top_w: int = 1, side_w: int = 1, pad_h: int = 10, pad_v: int = 6, radius: int = 2, left_w: int = -1) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border_col
	s.border_width_top = top_w
	s.border_width_bottom = side_w
	s.border_width_left = left_w if left_w >= 0 else side_w
	s.border_width_right = side_w
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad_h
	s.content_margin_right = pad_h
	s.content_margin_top = pad_v
	s.content_margin_bottom = pad_v
	return s

func _make_col_header(title: String) -> Control:
	var bar: PanelContainer = PanelContainer.new()
	bar.custom_minimum_size = Vector2(0, 20)
	bar.add_theme_stylebox_override("panel", _style_box(Color(0.24, 0.36, 0.30, 0.78), Color(0, 0, 0, 0), 0, 0, 6, 2, 0))
	var lbl: Label = UITheme.make_label(title.to_upper(), 10, Color(0.95, 0.96, 0.94, 0.96), HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_BOLD, 2)
	bar.add_child(lbl)
	return bar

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
	root.add_theme_constant_override("separation", 7)
	_margin.add_child(root)

	# ===================== TOP HEADER BAR (MINIMAL) =====================
	var header: HBoxContainer = HBoxContainer.new()
	header.custom_minimum_size = Vector2(0, 38)
	header.add_theme_constant_override("separation", 12)
	root.add_child(header)

	var h_left: HBoxContainer = HBoxContainer.new()
	h_left.add_theme_constant_override("separation", 10)
	h_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(h_left)
	_phase_badge_lbl = UITheme.make_label("BUY PHASE", 13, Color(0.94, 0.94, 0.90, 0.85), HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 2)
	_phase_badge_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h_left.add_child(_phase_badge_lbl)
	_timer_lbl = UITheme.make_label("0:25", 20, COL_AMBER, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.DISPLAY_SEMI, 1)
	_timer_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h_left.add_child(_timer_lbl)

	var h_mid: HBoxContainer = HBoxContainer.new()
	h_mid.alignment = BoxContainer.ALIGNMENT_CENTER
	h_mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h_mid.add_theme_constant_override("separation", 14)
	_credits_lbl = UITheme.make_label("¤ 800", 26, Color(0.98, 0.96, 0.90), HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.DISPLAY, 1)
	_min_next_lbl = UITheme.make_label("MIN NEXT ROUND  ¤ 2,700", 10, COL_MUTED, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_SEMI, 1)
	_min_next_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h_mid.add_child(_credits_lbl)
	h_mid.add_child(_min_next_lbl)
	header.add_child(h_mid)

	var h_right: HBoxContainer = HBoxContainer.new()
	h_right.alignment = BoxContainer.ALIGNMENT_END
	h_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h_right.add_theme_constant_override("separation", 8)
	header.add_child(h_right)

	_refund_btn = _make_tactical_button("UNDO", false, 30)
	_refund_btn.custom_minimum_size = Vector2(104, 30)
	_refund_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_refund_btn.pressed.connect(func() -> void: refund_requested.emit())
	h_right.add_child(_refund_btn)

	var close_btn: Button = Button.new()
	close_btn.text = "×"
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.custom_minimum_size = Vector2(34, 30)
	close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UITheme.apply_font(close_btn, UITheme.FontRole.UI_BOLD, 22, 0)
	close_btn.add_theme_color_override("font_color", Color(0.96, 0.96, 0.94, 0.92))
	close_btn.add_theme_color_override("font_hover_color", Color.WHITE)
	close_btn.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	close_btn.add_theme_stylebox_override("hover", _style_box(Color(1.0, 1.0, 1.0, 0.12), Color(0, 0, 0, 0), 0, 0, 4, 2, 2))
	close_btn.add_theme_stylebox_override("pressed", _style_box(Color(1.0, 1.0, 1.0, 0.20), Color(0, 0, 0, 0), 0, 0, 4, 2, 2))
	close_btn.pressed.connect(func() -> void: close_requested.emit())
	h_right.add_child(close_btn)

	# ===================== MAIN BODY (3-PANE FULL SCREEN) =====================
	var body: HBoxContainer = HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	root.add_child(body)

	# ---------- LEFT: COMPACT TEAM ECONOMY SIDEBAR ----------
	var team_panel: PanelContainer = PanelContainer.new()
	team_panel.custom_minimum_size = Vector2(158, 0)
	team_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	team_panel.add_theme_stylebox_override("panel", _style_box(Color(0.06, 0.055, 0.05, 0.42), Color(0.9, 0.9, 0.85, 0.10), 1, 1, 8, 8, 0))
	body.add_child(team_panel)

	var team_vb: VBoxContainer = VBoxContainer.new()
	team_vb.add_theme_constant_override("separation", 6)
	team_panel.add_child(team_vb)

	team_vb.add_child(_make_col_header("TEAM"))

	var team_scroll: ScrollContainer = ScrollContainer.new()
	team_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	team_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	team_vb.add_child(team_scroll)

	_teammates_box = VBoxContainer.new()
	_teammates_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_teammates_box.add_theme_constant_override("separation", 6)
	team_scroll.add_child(_teammates_box)

	# ---------- CENTER: 5-COLUMN WEAPONS/SHIELDS + BOTTOM UTILITY ----------
	var center_col: VBoxContainer = VBoxContainer.new()
	center_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_col.add_theme_constant_override("separation", 7)
	body.add_child(center_col)

	var grid_row: HBoxContainer = HBoxContainer.new()
	grid_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid_row.add_theme_constant_override("separation", 8)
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
	gap_cqc.custom_minimum_size = Vector2(0, 2)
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
	gap_hvy.custom_minimum_size = Vector2(0, 2)
	col_hvy.add_child(gap_hvy)
	col_hvy.add_child(_make_col_header("MACHINE GUNS"))
	for wid: String in ["ares", "odin"]:
		_add_weapon_card(col_hvy, wid)

	# Col 5: SHIELDS (2 tall cards)
	var col_shd: VBoxContainer = _make_armory_column(0.86)
	grid_row.add_child(col_shd)
	col_shd.add_child(_make_col_header("SHIELDS"))
	_add_shield_card(col_shd, GameEnums.ArmorType.LIGHT, "LIGHT SHIELDS", 25, 400)
	_add_shield_card(col_shd, GameEnums.ArmorType.HEAVY, "HEAVY SHIELDS", 50, 1000)

	# Bottom Row: UTILITY / ABILITIES (spanning all 5 columns — slightly larger for visibility)
	var util_wrap: VBoxContainer = VBoxContainer.new()
	util_wrap.custom_minimum_size = Vector2(0, 88)
	util_wrap.add_theme_constant_override("separation", 4)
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

	# ---------- RIGHT: CLEAN FIXED-WIDTH WEAPON / ITEM DETAILS INSPECTOR ----------
	var insp_panel: PanelContainer = PanelContainer.new()
	insp_panel.custom_minimum_size = Vector2(248, 0)
	insp_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	insp_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	insp_panel.clip_contents = true
	insp_panel.add_theme_stylebox_override("panel", _style_box(Color(0.06, 0.055, 0.05, 0.50), Color(0.9, 0.9, 0.85, 0.10), 1, 1, 10, 8, 0))
	body.add_child(insp_panel)

	var ivb: VBoxContainer = VBoxContainer.new()
	ivb.add_theme_constant_override("separation", 6)
	insp_panel.add_child(ivb)

	# Sage-teal header bar: Name on left, Category on right (matches Image 2)
	var insp_hdr: PanelContainer = PanelContainer.new()
	insp_hdr.add_theme_stylebox_override("panel", _style_box(Color(0.24, 0.36, 0.30, 0.84), Color(0, 0, 0, 0), 0, 0, 10, 5, 0))
	ivb.add_child(insp_hdr)
	var name_row: HBoxContainer = HBoxContainer.new()
	_insp_name = UITheme.make_label("VANDAL", 16, Color(0.98, 0.98, 0.96), HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.HEADING_BOLD, 1)
	_insp_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_insp_name.clip_text = true
	_insp_cat = UITheme.make_label("RIFLE", 10, Color(0.86, 0.94, 0.90), HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_BOLD, 1)
	_insp_cat.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_insp_cat.clip_text = true
	name_row.add_child(_insp_name)
	name_row.add_child(_insp_cat)
	insp_hdr.add_child(name_row)

	# Compact price row + hidden icon ref for backwards compatibility
	var price_row: HBoxContainer = HBoxContainer.new()
	_insp_price = UITheme.make_label("¤ 2,900", 15, Color(0.96, 0.95, 0.90), HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 1)
	_insp_price.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	price_row.add_child(_insp_price)
	_insp_icon = BuyIcon.new()
	_insp_icon.setup("vandal", COL_IVORY, 2.0, 2.0)
	_insp_icon.custom_minimum_size = Vector2(54, 22)
	price_row.add_child(_insp_icon)
	ivb.add_child(price_row)

	_insp_traits = HBoxContainer.new()
	_insp_traits.add_theme_constant_override("separation", 4)
	ivb.add_child(_insp_traits)

	# Stat bars grid
	_insp_stats_box = VBoxContainer.new()
	_insp_stats_box.add_theme_constant_override("separation", 5)
	_insp_stats_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ivb.add_child(_insp_stats_box)

	# Damage by range table
	_insp_dmg_box = VBoxContainer.new()
	_insp_dmg_box.add_theme_constant_override("separation", 3)
	ivb.add_child(_insp_dmg_box)

	# Bottom inspector quick-action button
	_insp_action_btn = _make_tactical_button("BUY  —  ¤ 2,900", true, 32)
	_insp_action_btn.pressed.connect(_on_inspector_action_pressed)
	ivb.add_child(_insp_action_btn)

	_insp_sub_hint = UITheme.make_label("", 9, COL_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_insp_sub_hint.visible = false
	ivb.add_child(_insp_sub_hint)

	# ===================== MINIMAL BOTTOM STATUS BAR =====================
	var footer: HBoxContainer = HBoxContainer.new()
	footer.custom_minimum_size = Vector2(0, 20)
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(footer)

	_status_pill = PanelContainer.new()
	_status_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_status_pill.add_theme_stylebox_override("panel", _style_box(Color(0.06, 0.09, 0.13, 0.0), Color(0, 0, 0, 0), 0, 0, 10, 2, 2))
	_status_lbl = UITheme.make_label("", 11, COL_TEAL, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.BODY_MEDIUM)
	_status_pill.add_child(_status_lbl)
	footer.add_child(_status_pill)

	_inspect_weapon("vandal")

func _make_armory_column(stretch: float) -> VBoxContainer:
	var vb: VBoxContainer = VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.size_flags_stretch_ratio = stretch
	vb.add_theme_constant_override("separation", 5)
	return vb

func _make_tactical_button(text: String, accent: bool, min_h: int) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, min_h)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UITheme.apply_font(b, UITheme.FontRole.UI_BOLD if accent else UITheme.FontRole.UI_SEMI, 12, 1)
	b.add_theme_color_override("font_color", Color.WHITE if accent else COL_IVORY)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(0.45, 0.50, 0.56))
	var n: StyleBoxFlat = _style_box(
		Color(0.92, 0.24, 0.30, 0.96) if accent else Color(0.11, 0.16, 0.22, 0.94),
		Color(1.0, 0.45, 0.49, 0.90) if accent else COL_BORDER,
		1, 1, 12, 5, 2
	)
	var h: StyleBoxFlat = _style_box(
		Color(1.0, 0.33, 0.39, 1.0) if accent else Color(0.17, 0.24, 0.32, 1.0),
		Color(1.0, 0.65, 0.68, 1.0) if accent else COL_TEAL,
		1, 1, 12, 5, 2
	)
	var p: StyleBoxFlat = _style_box(
		Color(0.75, 0.17, 0.22, 1.0) if accent else Color(0.08, 0.12, 0.17, 1.0),
		COL_RED if accent else COL_TEAL,
		1, 1, 12, 5, 2
	)
	var d: StyleBoxFlat = _style_box(
		Color(0.06, 0.085, 0.115, 0.68),
		Color(0.18, 0.23, 0.29, 0.45),
		1, 1, 12, 5, 2
	)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", p)
	b.add_theme_stylebox_override("focus", h)
	b.add_theme_stylebox_override("disabled", d)
	return b

func _make_econ_row(label_txt: String, val_txt: String, col: Color) -> HBoxContainer:
	var hb: HBoxContainer = HBoxContainer.new()
	var l: Label = UITheme.make_label(label_txt, 10, COL_MUTED, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(l)
	hb.add_child(UITheme.make_label(val_txt, 10, col, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_SEMI))
	return hb

func _make_key_hint(key_txt: String, desc_txt: String) -> HBoxContainer:
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 5)
	var cap: PanelContainer = PanelContainer.new()
	cap.add_theme_stylebox_override("panel", _style_box(Color(0.13, 0.18, 0.24, 0.92), COL_BORDER, 1, 1, 6, 1, 2))
	cap.add_child(UITheme.make_label(key_txt, 9, COL_IVORY, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_BOLD, 0))
	hb.add_child(cap)
	var dl: Label = UITheme.make_label(desc_txt, 10, COL_MUTED, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.BODY)
	dl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(dl)
	return hb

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
	vb.add_theme_constant_override("separation", 0)
	card.add_child(vb)

	# Minimal hidden top row kept for compatibility (no visual clutter on cards)
	var top_row: HBoxContainer = HBoxContainer.new()
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.visible = false
	vb.add_child(top_row)

	var tag_lbl: Label = UITheme.make_label("", 8, COL_TEAL)
	top_row.add_child(tag_lbl)

	var req_btn: Button = Button.new()
	req_btn.visible = false
	top_row.add_child(req_btn)

	# Weapon silhouette icon (clean, centered)
	var icon: BuyIcon = BuyIcon.new()
	icon.setup(wid, COL_IVORY, 8.0, 4.0)
	icon.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	icon.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(icon)

	# Bottom-left stacked Price + Name (matches Image 2)
	var bot_vb: VBoxContainer = VBoxContainer.new()
	bot_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_vb.add_theme_constant_override("separation", 0)
	vb.add_child(bot_vb)

	var price_lbl: Label = UITheme.make_label("", 9, Color(0.92, 0.91, 0.88, 0.90), HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_SEMI, 0)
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
	vb.add_theme_constant_override("separation", 6)
	card.add_child(vb)

	var state_lbl: Label = UITheme.make_label("", 9, COL_TEAL, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_BOLD, 1)
	state_lbl.custom_minimum_size = Vector2(0, 14)
	state_lbl.clip_text = true
	vb.add_child(state_lbl)

	var icon: BuyIcon = BuyIcon.new()
	icon.setup("shield_heavy" if armor_type == GameEnums.ArmorType.HEAVY else "shield_light", COL_IVORY, 12.0, 4.0)
	icon.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	icon.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(icon)

	var amt_lbl: Label = UITheme.make_label("+%d" % amount, 28, COL_IVORY, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.DISPLAY, 1)
	vb.add_child(amt_lbl)

	var bar: ProgressBar = ProgressBar.new()
	bar.max_value = 50.0
	bar.value = float(amount)
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 5)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.style_progress_bar(bar, UITheme.ACCENT_BLUE if armor_type == GameEnums.ArmorType.LIGHT else COL_TEAL, Color(0.05, 0.08, 0.12, 0.85))
	vb.add_child(bar)

	var title_lbl: Label = UITheme.make_label(title, 10, COL_IVORY, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_BOLD, 1)
	title_lbl.clip_text = true
	vb.add_child(title_lbl)

	var price_lbl: Label = UITheme.make_label("", 12, COL_CREDS, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_SEMI)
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
	parent.add_child(card)

	var hb: HBoxContainer = HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 8)
	card.add_child(hb)

	# Keycap badge
	var kcap: PanelContainer = PanelContainer.new()
	kcap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kcap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	kcap.custom_minimum_size = Vector2(26, 26)
	kcap.add_theme_stylebox_override("panel", _style_box(Color(0.05, 0.08, 0.12, 0.82), Color(0.92, 0.91, 0.88, 0.45), 1, 1, 4, 2, 2))
	kcap.add_child(UITheme.make_label(key_str, 12, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_BOLD, 0))
	hb.add_child(kcap)

	var icon: BuyIcon = BuyIcon.new()
	icon.setup(icon_id, Color.WHITE, 2.0, 2.0)
	icon.custom_minimum_size = Vector2(38, 38)
	hb.add_child(icon)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 3)
	hb.add_child(vb)

	var name_lbl: Label = UITheme.make_label(title, 12, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 1)
	name_lbl.clip_text = true
	vb.add_child(name_lbl)

	# Dynamic charge pips (1..max_charges)
	var pips_hb: HBoxContainer = HBoxContainer.new()
	pips_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pips_hb.add_theme_constant_override("separation", 4)
	var pips: Array[ColorRect] = []
	var pip_w: float = 15.0 if max_charges >= 3 else (22.0 if max_charges == 2 else 36.0)
	for _pi: int in range(max_charges):
		var pr: ColorRect = ColorRect.new()
		pr.custom_minimum_size = Vector2(pip_w, 6)
		pr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pips_hb.add_child(pr)
		pips.append(pr)
	var count_lbl: Label = UITheme.make_label("0/%d" % max_charges, 10, Color(0.92, 0.91, 0.88, 0.85), HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_SEMI)
	pips_hb.add_child(count_lbl)
	vb.add_child(pips_hb)

	var price_lbl: Label = UITheme.make_label("", 11, COL_CREDS, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_SEMI)
	price_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(price_lbl)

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
	# Default inspector to player's currently owned primary or secondary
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
	_timer_lbl.add_theme_color_override("font_color", COL_RED if urgent else COL_AMBER)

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
	var u: Dictionary = state.get("utility", {}) as Dictionary
	_util_counts = {
		GameEnums.UtilityType.SMOKE: int(u.get(GameEnums.UtilityType.SMOKE, u.get(str(GameEnums.UtilityType.SMOKE), 0))),
		GameEnums.UtilityType.FLASH: int(u.get(GameEnums.UtilityType.FLASH, u.get(str(GameEnums.UtilityType.FLASH), 0))),
		GameEnums.UtilityType.MOLLY: int(u.get(GameEnums.UtilityType.MOLLY, u.get(str(GameEnums.UtilityType.MOLLY), 0))),
		GameEnums.UtilityType.HEAL: int(u.get(GameEnums.UtilityType.HEAL, u.get(str(GameEnums.UtilityType.HEAL), 0))),
	}
	_refundable_count = int(state.get("refundable_count", 0))
	_refundable_last_cost = int(state.get("refundable_last_cost", 0))
	_refundable_weapon_ids = (state.get("refundable_weapons", {}) as Dictionary).duplicate()
	_refundable_armor = bool(state.get("refundable_armor", false))
	_refundable_utils = (state.get("refundable_utils", {}) as Dictionary).duplicate()

# ===================== REFRESH HELPERS =====================

func _fmt_credits(val: int) -> String:
	var s: String = str(absi(val))
	if s.length() > 3:
		s = s.substr(0, s.length() - 3) + "," + s.substr(s.length() - 3)
	return "¤ " + s

func _update_header() -> void:
	if _free_mode:
		_phase_badge_lbl.text = "FREE ARMORY"
		_credits_lbl.text = "FREE LOADOUT"
		_credits_lbl.add_theme_color_override("font_color", COL_TEAL)
		_min_next_lbl.text = "ALL WEAPONS & GEAR UNLOCKED"
		_timer_lbl.text = "FREE"
		_timer_lbl.add_theme_color_override("font_color", COL_TEAL)
		_refund_btn.visible = false
	else:
		_phase_badge_lbl.text = "BUY PHASE" if _can_buy else "SHOP LOCKED"
		_phase_badge_lbl.add_theme_color_override("font_color", COL_IVORY if _can_buy else COL_MUTED)
		_credits_lbl.text = _fmt_credits(_current_credits)
		_credits_lbl.add_theme_color_override("font_color", COL_CREDS)
		_min_next_lbl.text = "MIN NEXT ROUND  %s" % _fmt_credits(_min_next_round)
		_refund_btn.visible = true
		if _refundable_count > 0 and _can_buy:
			_refund_btn.disabled = false
			_refund_btn.text = "UNDO (+%s)" % _fmt_credits(_refundable_last_cost)
		else:
			_refund_btn.disabled = true
			_refund_btn.text = "UNDO LAST"

func _set_status(msg: String) -> void:
	_status_lbl.text = msg
	if msg.is_empty():
		_status_pill.add_theme_stylebox_override("panel", _style_box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0, 10, 3, 2))
		return
	var low: String = msg.to_lower()
	var col: Color = COL_MUTED
	var bg: Color = Color(0.08, 0.11, 0.16, 0.85)
	if low.contains("insufficient") or low.contains("cannot") or low.contains("ended") or low.contains("return") or low.contains("invalid") or low.contains("already") or low.contains("maximum") or low.contains("move back") or low.contains("only allowed") or low.contains("heavy shields"):
		col = COL_RED
		bg = Color(0.24, 0.06, 0.08, 0.88)
	elif low.contains("equipped") or low.contains("bought") or low.contains("upgraded"):
		col = COL_TEAL
		bg = Color(0.05, 0.18, 0.16, 0.88)
	elif low.contains("refunded"):
		col = COL_AMBER
		bg = Color(0.22, 0.16, 0.05, 0.88)
	_status_lbl.add_theme_color_override("font_color", col)
	_status_pill.add_theme_stylebox_override("panel", _style_box(bg, Color(col.r, col.g, col.b, 0.55), 1, 1, 12, 3, 2, 3))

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

		var bg: Color = Color(0.16, 0.125, 0.105, 0.62)
		var border_col: Color = Color(0.86, 0.82, 0.76, 0.14)
		var top_w: int = 1
		var left_w: int = 1
		var icon_col: Color = Color(0.95, 0.94, 0.92, 0.92)
		var text_col: Color = Color(0.95, 0.94, 0.92)
		var price_col: Color = Color(0.92, 0.90, 0.86, 0.90)

		if is_owned:
			bg = Color(0.15, 0.36, 0.30, 0.78) if is_hovered else Color(0.13, 0.30, 0.25, 0.68)
			border_col = Color(0.32, 0.92, 0.74, 0.92)
			left_w = 2
			icon_col = Color(0.98, 1.0, 0.99)
			text_col = Color.WHITE
			price_col = Color(0.86, 0.98, 0.94)
		elif is_hovered:
			bg = Color(0.24, 0.20, 0.17, 0.78)
			border_col = Color(0.95, 0.92, 0.88, 0.65) if (affordable and not locked) else COL_RED
			top_w = 1
			icon_col = Color.WHITE if affordable else Color(0.76, 0.78, 0.80)
			text_col = Color.WHITE
			price_col = Color.WHITE if (affordable and not locked) else COL_RED
		elif not affordable or locked:
			bg = Color(0.10, 0.085, 0.075, 0.45)
			border_col = Color(0.70, 0.66, 0.62, 0.08)
			icon_col = Color(0.62, 0.60, 0.58, 0.52)
			text_col = Color(0.68, 0.66, 0.64, 0.68)
			price_col = COL_RED if not affordable else Color(0.62, 0.60, 0.58, 0.62)

		card.add_theme_stylebox_override("panel", _style_box(bg, border_col, top_w, 1, 8, 4, 0, left_w))
		icon.set_tint(icon_col)
		name_lbl.add_theme_color_override("font_color", text_col)

		if is_owned:
			tag.text = ""
			price_lbl.text = "OWNED • RMB" if can_sell else "OWNED"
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
		var top_w: int = 1
		var icon_col: Color = COL_IVORY
		var price_col: Color = COL_CREDS

		if is_equipped:
			bg = Color(0.09, 0.24, 0.23, 0.96) if is_hovered else COL_CARD_OWNED
			border_col = COL_TEAL
			top_w = 2
			icon_col = COL_TEAL
			state_lbl.text = "RMB SELL" if (_refundable_armor and not locked) else "EQUIPPED"
			state_lbl.add_theme_color_override("font_color", COL_TEAL)
			price_lbl.text = "OWNED"
			price_col = COL_TEAL
		elif is_downgrade:
			bg = COL_CARD_DIM
			border_col = Color(0.18, 0.23, 0.29, 0.32)
			icon_col = Color(0.40, 0.45, 0.52, 0.65)
			state_lbl.text = "HEAVY ACTIVE"
			state_lbl.add_theme_color_override("font_color", COL_MUTED)
			price_lbl.text = _fmt_credits(base_cost)
			price_col = COL_MUTED
		elif is_hovered:
			bg = COL_CARD_HOVER
			border_col = COL_RED if (affordable and not locked) else COL_AMBER
			top_w = 2
			icon_col = Color.WHITE if affordable else COL_MUTED
			state_lbl.text = "UPGRADE" if is_upgrade else "CLICK TO BUY"
			state_lbl.add_theme_color_override("font_color", COL_AMBER if is_upgrade else COL_IVORY)
			price_lbl.text = "FREE" if _free_mode else _fmt_credits(eff_cost)
			price_col = COL_CREDS if (affordable and not locked) else COL_RED
		elif not affordable or locked:
			bg = COL_CARD_DIM
			icon_col = Color(0.45, 0.50, 0.56, 0.72)
			state_lbl.text = ""
			price_lbl.text = _fmt_credits(eff_cost)
			price_col = COL_RED if not affordable else COL_MUTED
		else:
			state_lbl.text = "UPGRADE" if is_upgrade else ""
			state_lbl.add_theme_color_override("font_color", COL_AMBER)
			price_lbl.text = "FREE" if _free_mode else _fmt_credits(eff_cost)

		card.add_theme_stylebox_override("panel", _style_box(bg, border_col, top_w, 1, 8, 8, 2))
		icon.set_tint(icon_col, UITheme.ACCENT_BLUE if at == GameEnums.ArmorType.LIGHT else COL_TEAL)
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
			pr.color = COL_TEAL if cnt > pi else Color(0.22, 0.28, 0.36, 0.65)
		count_lbl.text = "%d/%d" % [cnt, max_charges]
		count_lbl.add_theme_color_override("font_color", COL_TEAL if is_full else (COL_IVORY if cnt > 0 else COL_MUTED))

		var bg: Color = COL_CARD
		var border_col: Color = COL_BORDER_SOFT
		var top_w: int = 1
		var icon_col: Color = COL_IVORY
		var price_col: Color = COL_CREDS

		if is_full:
			bg = Color(0.09, 0.24, 0.23, 0.80) if is_hovered else COL_CARD_OWNED
			border_col = COL_TEAL
			icon_col = COL_TEAL
			price_lbl.text = "FULL"
			price_col = COL_TEAL
		elif is_hovered:
			bg = COL_CARD_HOVER
			border_col = COL_RED if (affordable and not locked) else COL_AMBER
			top_w = 2
			icon_col = Color.WHITE if affordable else COL_MUTED
			price_lbl.text = "FREE" if _free_mode else _fmt_credits(cost)
			price_col = COL_CREDS if (affordable and not locked) else COL_RED
		elif not affordable or locked:
			bg = COL_CARD_DIM
			icon_col = Color(0.45, 0.50, 0.56, 0.72)
			price_lbl.text = _fmt_credits(cost)
			price_col = COL_RED if not affordable else COL_MUTED
		else:
			if cnt > 0:
				border_col = Color(COL_TEAL.r, COL_TEAL.g, COL_TEAL.b, 0.55)
			price_lbl.text = "FREE" if _free_mode else _fmt_credits(cost)

		card.add_theme_stylebox_override("panel", _style_box(bg, border_col, top_w, 1, 8, 5, 2))
		icon.set_tint(icon_col)
		name_lbl.add_theme_color_override("font_color", COL_IVORY if (cnt > 0 or affordable) else COL_MUTED)
		price_lbl.add_theme_color_override("font_color", price_col)

# ===================== INSPECTOR =====================

func _inspect_weapon(wid: String) -> void:
	var w: WeaponResource = WeaponRegistry.get_weapon(wid)
	if w == null:
		return
	_insp_state = {"kind": "weapon", "id": wid}
	_insp_icon.setup(wid, COL_IVORY, 6.0, 6.0)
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
	_insp_traits.add_child(UITheme.make_badge(mode_str, COL_MUTED))
	if w.is_silenced:
		_insp_traits.add_child(UITheme.make_badge("SILENCED", UITheme.ACCENT_BLUE))
	if w.has_scope:
		_insp_traits.add_child(UITheme.make_badge("DUAL ZOOM" if w.secondary_zoom_fov > 0.0 else "SCOPED", COL_AMBER))
	elif w.can_ads:
		_insp_traits.add_child(UITheme.make_badge("ADS", COL_MUTED))
	if w.pellets > 1:
		_insp_traits.add_child(UITheme.make_badge("%d PELLETS" % w.pellets, COL_TEAL))

	# Damage bands table
	for c: Node in _insp_dmg_box.get_children():
		c.queue_free()
	_insp_dmg_box.add_child(UITheme.make_label("DAMAGE BY RANGE", 9, COL_TEAL, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 1))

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

	# Table header
	var th: HBoxContainer = HBoxContainer.new()
	var rh: Label = UITheme.make_label("RANGE", 9, COL_MUTED, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 1)
	rh.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	th.add_child(rh)
	for htxt: String in ["HEAD", "BODY", "LEG"]:
		var hl: Label = UITheme.make_label(htxt, 9, COL_MUTED, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_BOLD, 1)
		hl.custom_minimum_size = Vector2(36, 0)
		th.add_child(hl)
	_insp_dmg_box.add_child(th)

	for b: Array in bands:
		var row: PanelContainer = PanelContainer.new()
		row.add_theme_stylebox_override("panel", _style_box(Color(0.05, 0.08, 0.115, 0.72), Color(0, 0, 0, 0), 0, 0, 6, 3, 2))
		var hb: HBoxContainer = HBoxContainer.new()
		var rl: Label = UITheme.make_label(str(b[0]), 10, COL_MUTED, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI)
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
	_add_stat_bar(_insp_stats_box, "RUN SPEED", "%.0f%%" % (w.move_speed_multiplier * 100.0), clampf(w.move_speed_multiplier, 0.2, 1.0), UITheme.ACCENT_BLUE)
	_add_stat_bar(_insp_stats_box, "RELOAD", "%.2f s" % w.reload_time, clampf(1.0 - (w.reload_time - 1.0) / 4.2, 0.1, 1.0), COL_AMBER)
	_add_stat_bar(_insp_stats_box, "EQUIP", "%.2f s" % w.equip_time, clampf(1.0 - (w.equip_time - 0.5) / 1.2, 0.1, 1.0), COL_IVORY)
	_add_stat_bar(_insp_stats_box, "MAGAZINE", "%d / %d" % [w.magazine_size, w.reserve_ammo], clampf(float(w.magazine_size) / 50.0, 0.05, 1.0), COL_CREDS)

	_refresh_inspector_action()

func _inspect_shield(armor_type: int, title: String, amount: int, cost: int) -> void:
	_insp_state = {"kind": "armor", "id": armor_type}
	_insp_icon.setup("shield_heavy" if armor_type == GameEnums.ArmorType.HEAVY else "shield_light", COL_TEAL if armor_type == GameEnums.ArmorType.HEAVY else UITheme.ACCENT_BLUE, 18.0, 6.0)
	_insp_name.text = title
	_insp_cat.text = "ARMOR"
	var is_upgrade: bool = (armor_type == GameEnums.ArmorType.HEAVY and _armor_type == GameEnums.ArmorType.LIGHT and not _free_mode)
	var eff_cost: int = 600 if is_upgrade else cost
	_insp_price.text = "FREE" if _free_mode else _fmt_credits(eff_cost)
	_insp_price.add_theme_color_override("font_color", COL_CREDS if (_free_mode or eff_cost <= _current_credits) else COL_RED)

	for c: Node in _insp_traits.get_children():
		c.queue_free()
	_insp_traits.add_child(UITheme.make_badge("+%d ARMOR" % amount, UITheme.ACCENT_BLUE if armor_type == GameEnums.ArmorType.LIGHT else COL_TEAL))
	_insp_traits.add_child(UITheme.make_badge("66% ABSORB", COL_MUTED))

	for c: Node in _insp_dmg_box.get_children():
		c.queue_free()
	_insp_dmg_box.add_child(UITheme.make_label("SURVIVABILITY", 9, COL_TEAL, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 1))
	var ehp: int = 100 + amount
	var lbl: Label = UITheme.make_label("Effective HP: %d\nAbsorbs 66%% of incoming damage until depleted." % ehp, 11, COL_IVORY)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_insp_dmg_box.add_child(lbl)

	for c: Node in _insp_stats_box.get_children():
		c.queue_free()
	_add_stat_bar(_insp_stats_box, "EFFECTIVE HP", "%d HP" % ehp, float(ehp) / 150.0, COL_TEAL)
	_add_stat_bar(_insp_stats_box, "SHIELD POOL", "%d AP" % amount, float(amount) / 50.0, UITheme.ACCENT_BLUE)
	_refresh_inspector_action()

func _inspect_utility(utype: int, title: String, key_str: String, icon_id: String, cost: int, desc: String) -> void:
	var max_c: int = GameEnums.utility_max_charges(utype)
	_insp_state = {"kind": "utility", "id": utype}
	_insp_icon.setup(icon_id, COL_TEAL, 18.0, 8.0)
	_insp_name.text = title
	_insp_cat.text = "ABILITY  •  KEY [%s]" % key_str
	_insp_price.text = "FREE" if _free_mode else _fmt_credits(cost)
	_insp_price.add_theme_color_override("font_color", COL_CREDS if (_free_mode or cost <= _current_credits) else COL_RED)

	for c: Node in _insp_traits.get_children():
		c.queue_free()
	_insp_traits.add_child(UITheme.make_badge("KEY %s" % key_str, COL_TEAL))
	_insp_traits.add_child(UITheme.make_badge("MAX %d" % max_c, COL_MUTED))

	for c: Node in _insp_dmg_box.get_children():
		c.queue_free()
	_insp_dmg_box.add_child(UITheme.make_label("EFFECT", 9, COL_TEAL, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 1))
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
	vb.add_theme_constant_override("separation", 2)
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
	pb.custom_minimum_size = Vector2(0, 4)
	UITheme.style_progress_bar(pb, col, Color(0.14, 0.19, 0.25, 0.85))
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
			_insp_sub_hint.text = "LMB: Buy   •   RMB: Refund / Req"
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
			_insp_sub_hint.text = "LMB: Purchase shield"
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
			return "SNIPER RIFLE"
		GameEnums.WeaponCategory.HEAVY:
			return "MACHINE GUN"
		_:
			return "WEAPON"

# ===================== TEAMMATES SIDEBAR =====================

func _populate_teammates(infos: Array[Dictionary]) -> void:
	for c: Node in _teammates_box.get_children():
		c.queue_free()
	for info: Dictionary in infos:
		var is_me: bool = bool(info.get("is_local", false))
		var card: PanelContainer = PanelContainer.new()
		card.add_theme_stylebox_override("panel", _style_box(
			Color(0.08, 0.17, 0.19, 0.66) if is_me else Color(0.085, 0.12, 0.165, 0.56),
			COL_TEAL if is_me else COL_BORDER_SOFT,
			1, 1, 8, 6, 2, 3 if is_me else 1
		))
		var vb: VBoxContainer = VBoxContainer.new()
		vb.add_theme_constant_override("separation", 3)
		card.add_child(vb)

		var top: HBoxContainer = HBoxContainer.new()
		var nm: String = str(info.get("name", ""))
		if is_me:
			nm = "YOU"
		var n_lbl: Label = UITheme.make_label(nm, 11, COL_TEAL if is_me else COL_IVORY, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.HEADING)
		n_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n_lbl.clip_text = true
		top.add_child(n_lbl)
		top.add_child(UITheme.make_label(_fmt_credits(int(info.get("credits", 0))), 11, COL_CREDS, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_SEMI))
		vb.add_child(top)

		var bot: HBoxContainer = HBoxContainer.new()
		bot.add_theme_constant_override("separation", 6)
		var w_lbl: Label = UITheme.make_label(str(info.get("weapon", "Classic")).to_upper(), 9, COL_MUTED, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_SEMI, 1)
		w_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		w_lbl.clip_text = true
		bot.add_child(w_lbl)
		var ap: int = int(info.get("armor", 0))
		if ap > 0:
			var ap_col: Color = COL_TEAL if ap > 25 else UITheme.ACCENT_BLUE
			bot.add_child(UITheme.make_label("AP %d" % ap, 9, ap_col, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_BOLD, 0))
		vb.add_child(bot)

		_teammates_box.add_child(card)
