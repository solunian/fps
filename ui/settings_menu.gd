class_name SettingsMenu
extends Control

signal closed

var _rebinding_action: String = ""
var _rebind_buttons: Dictionary = {}
var _status_label: Label

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_ui()

func _build_ui() -> void:
	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.04, 0.06, 0.86)
	add_child(dim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(780, 560)
	panel.add_theme_stylebox_override("panel", UITheme.panel_style(UITheme.BG_PANEL, UITheme.BORDER, 6, 1))
	center.add_child(panel)

	var root: VBoxContainer = VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	panel.add_child(root)

	var header: HBoxContainer = HBoxContainer.new()
	var title: Label = UITheme.make_label("SETTINGS", 22, UITheme.TEXT_MAIN)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var save_btn: Button = UITheme.make_button("SAVE & CLOSE", true, 34)
	save_btn.custom_minimum_size = Vector2(140, 34)
	save_btn.pressed.connect(func() -> void:
		SettingsManager.apply_all()
		SettingsManager.save_settings()
		closed.emit()
		queue_free()
	)
	header.add_child(save_btn)
	root.add_child(header)

	var tabs: TabContainer = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(tabs)

	tabs.add_child(_build_gameplay_tab())
	tabs.add_child(_build_crosshair_tab())
	tabs.add_child(_build_audio_video_tab())
	tabs.add_child(_build_keybinds_tab())

	_status_label = UITheme.make_label("Changes persist in user://settings.cfg", 12, UITheme.TEXT_MUTED)
	root.add_child(_status_label)

func _build_gameplay_tab() -> Control:
	var vb: VBoxContainer = VBoxContainer.new()
	vb.name = "Gameplay"
	vb.add_theme_constant_override("separation", 10)

	# Player name
	var name_row: HBoxContainer = HBoxContainer.new()
	var n_lbl: Label = UITheme.make_label("Player Name", 14)
	n_lbl.custom_minimum_size = Vector2(220, 0)
	name_row.add_child(n_lbl)
	var name_edit: LineEdit = LineEdit.new()
	name_edit.text = SettingsManager.player_name
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_edit.max_length = 20
	name_edit.text_changed.connect(func(t: String) -> void: SettingsManager.player_name = t.strip_edges())
	name_row.add_child(name_edit)
	vb.add_child(name_row)

	vb.add_child(_slider_row("Mouse Sensitivity", 0.0005, 0.008, 0.0001, SettingsManager.mouse_sensitivity,
		func(v: float) -> void: SettingsManager.mouse_sensitivity = v))
	vb.add_child(_slider_row("ADS Sensitivity Mult", 0.2, 1.2, 0.05, SettingsManager.ads_sensitivity_multiplier,
		func(v: float) -> void: SettingsManager.ads_sensitivity_multiplier = v))
	vb.add_child(_slider_row("Field of View (FOV)", 70.0, 110.0, 1.0, SettingsManager.fov,
		func(v: float) -> void: SettingsManager.fov = v))

	var net_cb: CheckBox = CheckBox.new()
	net_cb.text = "Show Network Diagnostics Overlay (F3)"
	net_cb.button_pressed = SettingsManager.show_net_stats
	net_cb.toggled.connect(func(on: bool) -> void: SettingsManager.show_net_stats = on)
	vb.add_child(net_cb)
	return vb

func _build_crosshair_tab() -> Control:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "Crosshair"
	var vb: VBoxContainer = VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 8)
	scroll.add_child(vb)

	# Live Crosshair Preview (Valorant-style dark grey backdrop)
	var preview_box: PanelContainer = PanelContainer.new()
	preview_box.custom_minimum_size = Vector2(0, 96)
	preview_box.add_theme_stylebox_override("panel", UITheme.panel_style(Color(0.24, 0.27, 0.31, 1.0), UITheme.BORDER, 4, 1))
	var preview_ch: CrosshairUI = CrosshairUI.new()
	preview_ch.is_preview = true
	preview_ch.custom_minimum_size = Vector2(0, 82)
	preview_box.add_child(preview_ch)
	vb.add_child(preview_box)

	var refresh_preview: Callable = func() -> void: preview_ch.queue_redraw()

	vb.add_child(_slider_row("Inner Line Length", 0.0, 20.0, 1.0, SettingsManager.crosshair_size,
		func(v: float) -> void:
			SettingsManager.crosshair_size = v
			refresh_preview.call()
	))
	vb.add_child(_slider_row("Inner Line Thickness", 1.0, 8.0, 1.0, SettingsManager.crosshair_thickness,
		func(v: float) -> void:
			SettingsManager.crosshair_thickness = v
			refresh_preview.call()
	))
	vb.add_child(_slider_row("Inner Line Offset (Gap)", 0.0, 20.0, 1.0, SettingsManager.crosshair_gap,
		func(v: float) -> void:
			SettingsManager.crosshair_gap = v
			refresh_preview.call()
	))
	vb.add_child(_slider_row("Inner Line Opacity", 0.1, 1.0, 0.05, SettingsManager.crosshair_inner_opacity,
		func(v: float) -> void:
			SettingsManager.crosshair_inner_opacity = v
			refresh_preview.call()
	))

	var out_cb: CheckBox = CheckBox.new()
	out_cb.text = "Outlines"
	out_cb.button_pressed = SettingsManager.crosshair_outline
	out_cb.toggled.connect(func(on: bool) -> void:
		SettingsManager.crosshair_outline = on
		refresh_preview.call()
	)
	vb.add_child(out_cb)
	vb.add_child(_slider_row("Outline Opacity", 0.0, 1.0, 0.05, SettingsManager.crosshair_outline_opacity,
		func(v: float) -> void:
			SettingsManager.crosshair_outline_opacity = v
			refresh_preview.call()
	))

	var dot_cb: CheckBox = CheckBox.new()
	dot_cb.text = "Center Dot"
	dot_cb.button_pressed = SettingsManager.crosshair_center_dot
	dot_cb.toggled.connect(func(on: bool) -> void:
		SettingsManager.crosshair_center_dot = on
		refresh_preview.call()
	)
	vb.add_child(dot_cb)
	vb.add_child(_slider_row("Center Dot Thickness", 1.0, 6.0, 1.0, SettingsManager.crosshair_center_dot_size,
		func(v: float) -> void:
			SettingsManager.crosshair_center_dot_size = v
			refresh_preview.call()
	))

	var move_err_cb: CheckBox = CheckBox.new()
	move_err_cb.text = "Movement Error (Valorant)"
	move_err_cb.button_pressed = SettingsManager.crosshair_movement_error
	move_err_cb.toggled.connect(func(on: bool) -> void:
		SettingsManager.crosshair_movement_error = on
		refresh_preview.call()
	)
	vb.add_child(move_err_cb)
	vb.add_child(_slider_row("Movement Error Mult", 0.0, 2.5, 0.1, SettingsManager.crosshair_movement_error_mult,
		func(v: float) -> void: SettingsManager.crosshair_movement_error_mult = v))

	var fire_err_cb: CheckBox = CheckBox.new()
	fire_err_cb.text = "Firing Error (Valorant)"
	fire_err_cb.button_pressed = SettingsManager.crosshair_firing_error
	fire_err_cb.toggled.connect(func(on: bool) -> void:
		SettingsManager.crosshair_firing_error = on
		refresh_preview.call()
	)
	vb.add_child(fire_err_cb)
	vb.add_child(_slider_row("Firing Error Mult", 0.0, 2.5, 0.1, SettingsManager.crosshair_firing_error_mult,
		func(v: float) -> void: SettingsManager.crosshair_firing_error_mult = v))

	var col_row: HBoxContainer = HBoxContainer.new()
	col_row.add_child(UITheme.make_label("Crosshair Color  ", 14))
	var picker: ColorPickerButton = ColorPickerButton.new()
	picker.color = SettingsManager.crosshair_color
	picker.custom_minimum_size = Vector2(90, 30)
	picker.color_changed.connect(func(c: Color) -> void:
		SettingsManager.crosshair_color = c
		refresh_preview.call()
	)
	col_row.add_child(picker)
	vb.add_child(col_row)
	return scroll

func _build_audio_video_tab() -> Control:
	var vb: VBoxContainer = VBoxContainer.new()
	vb.name = "Audio & Video"
	vb.add_theme_constant_override("separation", 10)

	vb.add_child(_slider_row("Master Volume", 0.0, 1.0, 0.05, SettingsManager.master_volume,
		func(v: float) -> void:
			SettingsManager.master_volume = v
			SettingsManager.apply_audio()
	))
	vb.add_child(_slider_row("SFX Volume", 0.0, 1.0, 0.05, SettingsManager.sfx_volume,
		func(v: float) -> void:
			SettingsManager.sfx_volume = v
			SettingsManager.apply_audio()
	))

	var res_row: HBoxContainer = HBoxContainer.new()
	var rl: Label = UITheme.make_label("Resolution", 14)
	rl.custom_minimum_size = Vector2(220, 0)
	res_row.add_child(rl)
	var res_opt: OptionButton = OptionButton.new()
	var resolutions: Array[Vector2i] = [
		Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(1600, 900), Vector2i(1920, 1080)
	]
	for i: int in range(resolutions.size()):
		res_opt.add_item("%dx%d" % [resolutions[i].x, resolutions[i].y], i)
		if resolutions[i] == SettingsManager.resolution:
			res_opt.select(i)
	res_opt.item_selected.connect(func(idx: int) -> void: SettingsManager.resolution = resolutions[idx])
	res_row.add_child(res_opt)
	vb.add_child(res_row)

	var fs_cb: CheckBox = CheckBox.new()
	fs_cb.text = "Fullscreen"
	fs_cb.button_pressed = SettingsManager.fullscreen
	fs_cb.toggled.connect(func(on: bool) -> void: SettingsManager.fullscreen = on)
	vb.add_child(fs_cb)

	var vs_cb: CheckBox = CheckBox.new()
	vs_cb.text = "VSync"
	vs_cb.button_pressed = SettingsManager.vsync
	vs_cb.toggled.connect(func(on: bool) -> void: SettingsManager.vsync = on)
	vb.add_child(vs_cb)

	vb.add_child(_slider_row("Max FPS (0=Unlimited)", 0.0, 240.0, 30.0, float(SettingsManager.max_fps),
		func(v: float) -> void: SettingsManager.max_fps = int(v)))

	var q_row: HBoxContainer = HBoxContainer.new()
	var ql: Label = UITheme.make_label("Graphics Quality", 14)
	ql.custom_minimum_size = Vector2(220, 0)
	q_row.add_child(ql)
	var q_opt: OptionButton = OptionButton.new()
	q_opt.add_item("Low (Max FPS)", 0)
	q_opt.add_item("Medium (Balanced)", 1)
	q_opt.add_item("High", 2)
	q_opt.select(clampi(SettingsManager.graphics_quality, 0, 2))
	q_opt.item_selected.connect(func(idx: int) -> void: SettingsManager.graphics_quality = idx)
	q_row.add_child(q_opt)
	vb.add_child(q_row)
	return vb

func _build_keybinds_tab() -> Control:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "Keybinds"
	var vb: VBoxContainer = VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 5)
	scroll.add_child(vb)

	var reset_btn: Button = UITheme.make_button("Reset Keybinds to Defaults", false, 30)
	reset_btn.pressed.connect(func() -> void:
		SettingsManager.reset_keybinds()
		_refresh_keybind_labels()
	)
	vb.add_child(reset_btn)

	for action: String in SettingsManager.REBINDABLE_ACTIONS:
		var row: HBoxContainer = HBoxContainer.new()
		var lbl: Label = UITheme.make_label(action.replace("_", " ").capitalize(), 13)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)
		var btn: Button = UITheme.make_button(SettingsManager.get_keybind_label(action), false, 28)
		btn.custom_minimum_size = Vector2(150, 28)
		var act_name: String = action
		btn.pressed.connect(func() -> void:
			_rebinding_action = act_name
			btn.text = "Press key..."
			_status_label.text = "Press any key to bind '%s' (ESC cancels)" % act_name
		)
		_rebind_buttons[action] = btn
		row.add_child(btn)
		vb.add_child(row)
	return scroll

func _refresh_keybind_labels() -> void:
	for action: String in _rebind_buttons.keys():
		var btn: Button = _rebind_buttons[action] as Button
		if btn != null:
			btn.text = SettingsManager.get_keybind_label(action)

func _input(event: InputEvent) -> void:
	if _rebinding_action.is_empty():
		return
	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if kev.pressed:
			get_viewport().set_input_as_handled()
			if kev.keycode == KEY_ESCAPE:
				_rebinding_action = ""
				_refresh_keybind_labels()
				_status_label.text = "Rebind cancelled."
				return
			var code: int = kev.physical_keycode if kev.physical_keycode != 0 else kev.keycode
			SettingsManager.set_keybind(_rebinding_action, code)
			_rebinding_action = ""
			_refresh_keybind_labels()
			_status_label.text = "Keybind updated."

func _slider_row(label_txt: String, min_v: float, max_v: float, step_v: float, cur_v: float, cb: Callable) -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	var l: Label = UITheme.make_label(label_txt, 14)
	l.custom_minimum_size = Vector2(220, 0)
	row.add_child(l)
	var s: HSlider = HSlider.new()
	s.min_value = min_v
	s.max_value = max_v
	s.step = step_v
	s.value = cur_v
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(s)
	var vl: Label = UITheme.make_label("%.4f" % cur_v if step_v < 0.01 else "%.2f" % cur_v, 13, UITheme.TEXT_MUTED)
	vl.custom_minimum_size = Vector2(72, 0)
	vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(vl)
	s.value_changed.connect(func(v: float) -> void:
		vl.text = "%.4f" % v if step_v < 0.01 else "%.2f" % v
		cb.call(v)
	)
	return row
