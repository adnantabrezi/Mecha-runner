class_name TouchSettingsPanel
extends Control

## Comprehensive Touch & Mobile Controls customization modal styled with CyberUIStyle.
## Allows tuning visibility, movement stick/D-pad mode, scale, opacity, deadzone,
## aim/haptics behavior, layout presets, and opening the live Drag & Resize Layout Editor.

signal closed
signal customize_layout_requested

var _backdrop: ColorRect
var _card: PanelContainer
var _subtitle_lbl: Label
var _preset_btns: Array[Button] = []
var _custom_badge: PanelContainer
var _desc_title_lbl: Label
var _desc_body_lbl: Label

var _row_controls: Dictionary = {}
var _built_platform_profile: String = ""
var _suppress_ui_events: bool = false

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	TouchControlsConfig.add_changed_callback(Callable(self, "_on_external_changed"))
	refresh_from_config()

func _exit_tree() -> void:
	TouchControlsConfig.remove_changed_callback(Callable(self, "_on_external_changed"))

func open_menu() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	TouchControlsConfig.ensure_loaded()
	if GraphicsSettings.get_platform_profile() != _built_platform_profile:
		_rebuild_ui()
	refresh_from_config()
	visible = true

func _rebuild_ui() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_build_ui()

func close_menu() -> void:
	visible = false
	closed.emit()

func _make_compact_box(bg: Color, border: Color, radius: int = 8, border_w: int = 1) -> StyleBoxFlat:
	var sb := CyberUIStyle.make_panel_box(bg, border, radius, border_w)
	sb.content_margin_left = 0
	sb.content_margin_right = 0
	sb.content_margin_top = 0
	sb.content_margin_bottom = 0
	return sb

func _build_ui() -> void:
	_built_platform_profile = GraphicsSettings.get_platform_profile()
	_row_controls.clear()
	_backdrop = ColorRect.new()
	_backdrop.color = Color(0.02, 0.04, 0.09, 0.46)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_backdrop)

	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel", _make_compact_box(Color(0.03, 0.055, 0.115, 0.92), CyberUIStyle.CYAN_BORDER, 14, 2))
	_card.set_anchors_preset(Control.PRESET_CENTER)
	_card.offset_left = -500.0
	_card.offset_right = 500.0
	_card.offset_top = -298.0
	_card.offset_bottom = 298.0
	add_child(_card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	_card.add_child(margin)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 8)
	margin.add_child(root_v)

	# 1. Header Row
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	root_v.add_child(header)

	var title_box := VBoxContainer.new()
	title_box.add_theme_constant_override("separation", 2)
	header.add_child(title_box)
	title_box.add_child(CyberUIStyle.make_label("TOUCH & MOBILE CONTROLS", 22, CyberUIStyle.CYAN_BRIGHT, true))
	_subtitle_lbl = CyberUIStyle.make_label("LAYOUT: STANDARD  |  SCALE 100%", 11, Color(0.45, 0.96, 0.82), true)
	title_box.add_child(_subtitle_lbl)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)

	header.add_child(CyberUIStyle.make_label("LAYOUT", 12, Color(0.75, 0.86, 0.96), true))

	_preset_btns.clear()
	for pid in TouchControlsConfig.PRESET_NAMES.size():
		var pb := Button.new()
		pb.text = TouchControlsConfig.PRESET_NAMES[pid]
		pb.custom_minimum_size = Vector2(84, 34)
		var captured_pid: int = pid
		pb.pressed.connect(func():
			RetroAudio.play_ui_click()
			TouchControlsConfig.apply_preset(captured_pid, true)
		)
		header.add_child(pb)
		_preset_btns.append(pb)

	_custom_badge = PanelContainer.new()
	_custom_badge.add_theme_stylebox_override("panel", _make_compact_box(Color(0.24, 0.18, 0.04, 0.92), CyberUIStyle.GOLD_RIM, 6, 1))
	_custom_badge.custom_minimum_size = Vector2(76, 34)
	var cbm := MarginContainer.new()
	cbm.add_theme_constant_override("margin_left", 8)
	cbm.add_theme_constant_override("margin_right", 8)
	cbm.add_theme_constant_override("margin_top", 6)
	cbm.add_theme_constant_override("margin_bottom", 6)
	_custom_badge.add_child(cbm)
	cbm.add_child(CyberUIStyle.make_label("CUSTOM", 11, CyberUIStyle.GOLD_RIM, true, HORIZONTAL_ALIGNMENT_CENTER))
	_custom_badge.visible = false
	header.add_child(_custom_badge)

	var reset_btn := Button.new()
	reset_btn.text = "RESET"
	reset_btn.custom_minimum_size = Vector2(80, 34)
	CyberUIStyle.style_button(reset_btn, CyberUIStyle.CRIMSON_FILL, CyberUIStyle.CRIMSON_RIM, 12)
	reset_btn.pressed.connect(func():
		RetroAudio.play_ui_click()
		TouchControlsConfig.reset_defaults(true)
	)
	header.add_child(reset_btn)

	# 2. Options List Container
	var body_panel := PanelContainer.new()
	body_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_panel.add_theme_stylebox_override("panel", _make_compact_box(Color(0.018, 0.032, 0.070, 0.72), Color(0.16, 0.42, 0.62, 0.55), 10, 1))
	root_v.add_child(body_panel)

	var body_m := MarginContainer.new()
	body_m.add_theme_constant_override("margin_left", 10)
	body_m.add_theme_constant_override("margin_right", 10)
	body_m.add_theme_constant_override("margin_top", 8)
	body_m.add_theme_constant_override("margin_bottom", 8)
	body_panel.add_child(body_m)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_m.add_child(scroll)

	var list_v := VBoxContainer.new()
	list_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_v.add_theme_constant_override("separation", 4)
	scroll.add_child(list_v)

	var specs: Array[Dictionary] = [
		{
			"key": "enabled_mode", "kind": "enum", "label": "ON-SCREEN TOUCH UI",
			"options": ["AUTO (MOBILE / TOUCH)", "ALWAYS ON", "ALWAYS OFF"],
			"desc": "Controls when mobile buttons appear. AUTO enables automatically on Android or upon screen touch.",
		},
		{
			"key": "stick_mode", "kind": "enum", "label": "LEFT JOYSTICK MODE",
			"options": ["FLOATING JOYSTICK", "FIXED JOYSTICK", "FOLLOW JOYSTICK", "D-PAD ARROWS"],
			"desc": "Floating snaps on touch; Fixed stays anchored; Follow glides with your thumb; D-Pad uses L/R buttons.",
		},
		{
			"key": "fire_mode", "kind": "enum", "label": "FIRE / AIM JOYSTICK",
			"options": ["TAP BUTTON", "FIXED JOYSTICK", "FOLLOW JOYSTICK"],
			"desc": "Use a classic Tap Button (with optional drag-aim) or a full Fixed / Follow 360-degree Aim Joystick.",
		},
		{
			"key": "global_scale", "kind": "float", "label": "OVERALL BUTTON SCALE",
			"min": 0.70, "max": 1.40, "step": 0.05, "unit": "%", "scale": 100.0,
			"desc": "Scales all mobile touch buttons and movement pad together while preserving custom positions.",
		},
		{
			"key": "button_opacity", "kind": "float", "label": "BUTTON OPACITY",
			"min": 0.25, "max": 1.00, "step": 0.05, "unit": "%", "scale": 100.0,
			"desc": "Adjusts glass transparency of on-screen controls during gameplay.",
		},
		{
			"key": "stick_deadzone", "kind": "float", "label": "JOYSTICK DEADZONE",
			"min": 0.06, "max": 0.30, "step": 0.02, "unit": "%", "scale": 100.0,
			"desc": "Inner neutral zone before thumb stick movement engages (ignored in D-Pad mode).",
		},
		{
			"key": "drag_fire_aim", "kind": "bool", "label": "DRAG FIRE TO AIM",
			"desc": "Allows sliding your thumb on the FIRE pad to aim plasma shots 360 degrees.",
		},
	]
	if GraphicsSettings.is_mobile_profile():
		specs.append({
			"key": "haptic_feedback", "kind": "bool", "label": "HAPTIC VIBRATION (ANDROID)",
			"desc": "Triggers subtle tactile pulse feedback when tapping Jump, Dash, or Fire on Android.",
		})

	for spec in specs:
		list_v.add_child(_build_row(spec))

	# 3. Description Strip
	var desc_box := PanelContainer.new()
	desc_box.add_theme_stylebox_override("panel", _make_compact_box(Color(0.02, 0.045, 0.095, 0.85), Color(0.20, 0.65, 0.90, 0.55), 8, 1))
	desc_box.custom_minimum_size = Vector2(0, 48)
	root_v.add_child(desc_box)

	var dm := MarginContainer.new()
	dm.add_theme_constant_override("margin_left", 12)
	dm.add_theme_constant_override("margin_right", 12)
	dm.add_theme_constant_override("margin_top", 5)
	dm.add_theme_constant_override("margin_bottom", 5)
	desc_box.add_child(dm)

	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 2)
	dm.add_child(dv)
	_desc_title_lbl = CyberUIStyle.make_label("ON-SCREEN TOUCH UI", 12, CyberUIStyle.CYAN_BRIGHT, true)
	dv.add_child(_desc_title_lbl)
	_desc_body_lbl = CyberUIStyle.make_label(str(specs[0]["desc"]), 12, Color(0.84, 0.91, 0.98), false)
	_desc_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dv.add_child(_desc_body_lbl)

	# 4. Customize Layout CTA + Footer
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	root_v.add_child(footer)

	var edit_layout_btn := Button.new()
	edit_layout_btn.text = "CUSTOMIZE BUTTON LAYOUT (DRAG & RESIZE)"
	edit_layout_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit_layout_btn.custom_minimum_size = Vector2(0, 40)
	CyberUIStyle.style_button(edit_layout_btn, CyberUIStyle.GOLD_FILL, CyberUIStyle.GOLD_RIM, 14)
	edit_layout_btn.pressed.connect(func():
		RetroAudio.play_ui_click()
		customize_layout_requested.emit()
	)
	footer.add_child(edit_layout_btn)

	var back_btn := Button.new()
	back_btn.text = "BACK"
	back_btn.custom_minimum_size = Vector2(180, 40)
	CyberUIStyle.style_button(back_btn, CyberUIStyle.EMERALD_FILL, CyberUIStyle.EMERALD_RIM, 14)
	back_btn.pressed.connect(func():
		RetroAudio.play_ui_click()
		close_menu()
	)
	footer.add_child(back_btn)

func _build_row(spec: Dictionary) -> Control:
	var key := str(spec["key"])
	var kind := str(spec["kind"])

	var row_panel := PanelContainer.new()
	row_panel.custom_minimum_size = Vector2(0, 38)
	row_panel.add_theme_stylebox_override("panel", _make_compact_box(Color(0.04, 0.075, 0.14, 0.78), Color(0.18, 0.40, 0.62, 0.45), 8, 1))
	row_panel.mouse_entered.connect(func(): _show_desc(spec))

	var rm := MarginContainer.new()
	rm.add_theme_constant_override("margin_left", 12)
	rm.add_theme_constant_override("margin_right", 10)
	rm.add_theme_constant_override("margin_top", 3)
	rm.add_theme_constant_override("margin_bottom", 3)
	row_panel.add_child(rm)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	rm.add_child(hb)

	var lbl := CyberUIStyle.make_label(str(spec["label"]), 14, Color.WHITE, true)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(lbl)

	var ctrl_box := HBoxContainer.new()
	ctrl_box.custom_minimum_size = Vector2(360, 30)
	ctrl_box.add_theme_constant_override("separation", 6)
	hb.add_child(ctrl_box)

	var refs: Dictionary = { "kind": kind, "spec": spec }

	match kind:
		"enum":
			var opts: Array = spec["options"]
			var prev_btn := Button.new()
			prev_btn.text = "<"
			prev_btn.custom_minimum_size = Vector2(36, 28)
			CyberUIStyle.style_button(prev_btn, CyberUIStyle.STEEL_FILL, CyberUIStyle.STEEL_RIM, 14)

			var val_btn := Button.new()
			val_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			val_btn.custom_minimum_size = Vector2(0, 28)
			CyberUIStyle.style_button(val_btn, Color(0.06, 0.14, 0.25, 0.95), CyberUIStyle.CYAN_BORDER, 13)

			var next_btn := Button.new()
			next_btn.text = ">"
			next_btn.custom_minimum_size = Vector2(36, 28)
			CyberUIStyle.style_button(next_btn, CyberUIStyle.STEEL_FILL, CyberUIStyle.STEEL_RIM, 14)

			var step_fn := func(delta_idx: int):
				RetroAudio.play_ui_click()
				_show_desc(spec)
				var cur_raw: Variant = _get_raw_value(key)
				if key == "enabled_mode":
					var order := [-1, 1, 0]
					var cur_i := maxi(0, order.find(int(cur_raw)))
					TouchControlsConfig.set_option(key, order[posmod(cur_i + delta_idx, order.size())])
				else:
					var nxt := posmod(int(cur_raw) + delta_idx, opts.size())
					TouchControlsConfig.set_option(key, nxt)

			prev_btn.pressed.connect(func(): step_fn.call(-1))
			next_btn.pressed.connect(func(): step_fn.call(1))
			val_btn.pressed.connect(func(): step_fn.call(1))

			ctrl_box.add_child(prev_btn)
			ctrl_box.add_child(val_btn)
			ctrl_box.add_child(next_btn)
			refs["val_btn"] = val_btn

		"bool":
			var off_btn := Button.new()
			off_btn.text = "OFF"
			off_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			off_btn.custom_minimum_size = Vector2(0, 28)

			var on_btn := Button.new()
			on_btn.text = "ON"
			on_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			on_btn.custom_minimum_size = Vector2(0, 28)

			off_btn.pressed.connect(func():
				RetroAudio.play_ui_click()
				_show_desc(spec)
				TouchControlsConfig.set_option(key, false)
			)
			on_btn.pressed.connect(func():
				RetroAudio.play_ui_click()
				_show_desc(spec)
				TouchControlsConfig.set_option(key, true)
			)

			ctrl_box.add_child(off_btn)
			ctrl_box.add_child(on_btn)
			refs["off_btn"] = off_btn
			refs["on_btn"] = on_btn

		"float":
			var dec_btn := Button.new()
			dec_btn.text = "-"
			dec_btn.custom_minimum_size = Vector2(32, 28)
			CyberUIStyle.style_button(dec_btn, CyberUIStyle.STEEL_FILL, CyberUIStyle.STEEL_RIM, 14)

			var slider := HSlider.new()
			slider.min_value = float(spec["min"])
			slider.max_value = float(spec["max"])
			slider.step = float(spec["step"])
			slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			slider.custom_minimum_size = Vector2(180, 22)
			_style_slider(slider)

			var inc_btn := Button.new()
			inc_btn.text = "+"
			inc_btn.custom_minimum_size = Vector2(32, 28)
			CyberUIStyle.style_button(inc_btn, CyberUIStyle.STEEL_FILL, CyberUIStyle.STEEL_RIM, 14)

			var val_lbl := CyberUIStyle.make_label("100%", 13, CyberUIStyle.CYAN_BRIGHT, true, HORIZONTAL_ALIGNMENT_RIGHT)
			val_lbl.custom_minimum_size = Vector2(64, 0)

			slider.value_changed.connect(func(v: float):
				if _suppress_ui_events:
					return
				_show_desc(spec)
				TouchControlsConfig.set_option(key, v, false)
				val_lbl.text = "%d%%" % int(round(v * 100.0))
			)
			slider.drag_ended.connect(func(_c: bool):
				TouchControlsConfig.save_settings()
			)
			dec_btn.pressed.connect(func():
				RetroAudio.play_ui_click()
				_show_desc(spec)
				TouchControlsConfig.set_option(key, float(_get_raw_value(key)) - float(spec["step"]))
			)
			inc_btn.pressed.connect(func():
				RetroAudio.play_ui_click()
				_show_desc(spec)
				TouchControlsConfig.set_option(key, float(_get_raw_value(key)) + float(spec["step"]))
			)

			ctrl_box.add_child(dec_btn)
			ctrl_box.add_child(slider)
			ctrl_box.add_child(inc_btn)
			ctrl_box.add_child(val_lbl)
			refs["slider"] = slider
			refs["val_lbl"] = val_lbl

	_row_controls[key] = refs
	return row_panel

func _style_slider(slider: HSlider) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.08, 0.14, 0.24, 0.95)
	track.border_color = Color(0.20, 0.50, 0.72, 0.75)
	track.set_border_width_all(1)
	track.set_corner_radius_all(4)
	track.content_margin_top = 4
	track.content_margin_bottom = 4

	var fill := StyleBoxFlat.new()
	fill.bg_color = CyberUIStyle.CYAN_BORDER
	fill.set_corner_radius_all(4)

	var fill_hl := StyleBoxFlat.new()
	fill_hl.bg_color = CyberUIStyle.CYAN_BRIGHT
	fill_hl.set_corner_radius_all(4)

	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill_hl)

func _show_desc(spec: Dictionary) -> void:
	if _desc_title_lbl:
		_desc_title_lbl.text = str(spec["label"])
	if _desc_body_lbl:
		_desc_body_lbl.text = str(spec["desc"])

func _get_raw_value(key: String) -> Variant:
	TouchControlsConfig.ensure_loaded()
	match key:
		"enabled_mode": return TouchControlsConfig.enabled_mode
		"stick_mode": return TouchControlsConfig.stick_mode
		"fire_mode": return TouchControlsConfig.fire_mode
		"global_scale": return TouchControlsConfig.global_scale
		"button_opacity": return TouchControlsConfig.button_opacity
		"stick_deadzone": return TouchControlsConfig.stick_deadzone
		"drag_fire_aim": return TouchControlsConfig.drag_fire_aim
		"haptic_feedback": return TouchControlsConfig.haptic_feedback
	return 0

func _on_external_changed() -> void:
	refresh_from_config()

func refresh_from_config() -> void:
	TouchControlsConfig.ensure_loaded()
	_suppress_ui_events = true

	var active_p := TouchControlsConfig.detect_preset()
	for i in _preset_btns.size():
		if i == active_p:
			CyberUIStyle.style_button(_preset_btns[i], CyberUIStyle.EMERALD_FILL, CyberUIStyle.EMERALD_RIM, 12)
		else:
			CyberUIStyle.style_button(_preset_btns[i], CyberUIStyle.STEEL_FILL, CyberUIStyle.STEEL_RIM, 12)
	if _custom_badge:
		_custom_badge.visible = (active_p == TouchControlsConfig.LayoutPreset.CUSTOM)
	if _subtitle_lbl:
		_subtitle_lbl.text = "LAYOUT: %s  |  SCALE %d%%" % [TouchControlsConfig.get_preset_label(), int(round(TouchControlsConfig.global_scale * 100.0))]

	for key in _row_controls:
		var refs: Dictionary = _row_controls[key]
		var spec: Dictionary = refs["spec"]
		var raw: Variant = _get_raw_value(key)
		match str(refs["kind"]):
			"enum":
				var val_btn: Button = refs["val_btn"]
				var opts: Array = spec["options"]
				if key == "enabled_mode":
					var order := [-1, 1, 0]
					var idx := maxi(0, order.find(int(raw)))
					val_btn.text = str(opts[idx])
				else:
					val_btn.text = str(opts[clampi(int(raw), 0, opts.size() - 1)])
			"bool":
				var bval := bool(raw)
				var off_btn: Button = refs["off_btn"]
				var on_btn: Button = refs["on_btn"]
				if bval:
					CyberUIStyle.style_button(on_btn, CyberUIStyle.EMERALD_FILL, CyberUIStyle.EMERALD_RIM, 13)
					CyberUIStyle.style_button(off_btn, CyberUIStyle.STEEL_FILL, CyberUIStyle.STEEL_RIM, 13)
				else:
					CyberUIStyle.style_button(on_btn, CyberUIStyle.STEEL_FILL, CyberUIStyle.STEEL_RIM, 13)
					CyberUIStyle.style_button(off_btn, Color(0.20, 0.11, 0.14), CyberUIStyle.CRIMSON_RIM, 13)
			"float":
				var slider: HSlider = refs["slider"]
				var val_lbl: Label = refs["val_lbl"]
				slider.value = float(raw)
				val_lbl.text = "%d%%" % int(round(float(raw) * 100.0))

	_suppress_ui_events = false
