class_name GraphicsMenuPanel
extends Control

## Comprehensive tabbed Graphics Settings modal styled with CyberUIStyle.
## Edits apply immediately to live engine/viewport/environment targets and auto-save.

signal closed

var _backdrop: ColorRect
var _card: PanelContainer
var _fps_badge_lbl: Label
var _preset_btns: Array[Button] = []
var _custom_badge: PanelContainer
var _tab_btns: Array[Button] = []
var _tab_containers: Array[VBoxContainer] = []
var _scroll: ScrollContainer
var _desc_title_lbl: Label
var _desc_impact_lbl: Label
var _desc_body_lbl: Label

var _row_controls: Dictionary = {} # key -> Dictionary of widgets
var _active_tab: int = 0
var _built_platform_profile: String = ""
var _suppress_ui_events: bool = false
var _fps_accum: float = 0.0
var _fps_frames: int = 0
var _last_fps_str: String = "60 FPS (16.7 ms)"

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	GraphicsSettings.add_changed_callback(Callable(self, "_on_external_settings_changed"))
	refresh_from_settings()

func _exit_tree() -> void:
	GraphicsSettings.remove_changed_callback(Callable(self, "_on_external_settings_changed"))

func open_menu() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	GraphicsSettings.ensure_loaded()
	if GraphicsSettings.get_platform_profile() != _built_platform_profile:
		_rebuild_ui()
	if _fps_badge_lbl:
		var fps := maxf(1.0, Engine.get_frames_per_second())
		_last_fps_str = "%d FPS (%.1f ms)" % [int(fps), 1000.0 / fps]
	refresh_from_settings()
	visible = true

func close_menu() -> void:
	visible = false
	closed.emit()

func _rebuild_ui() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_active_tab = 0
	_build_ui()

func select_tab(tab_idx: int) -> void:
	var tabs := GraphicsSettings.get_tabs()
	_active_tab = clampi(tab_idx, 0, maxi(0, tabs.size() - 1))
	for i in _tab_containers.size():
		_tab_containers[i].visible = (i == _active_tab)
		var tb := _tab_btns[i]
		if i == _active_tab:
			CyberUIStyle.style_button(tb, CyberUIStyle.TEAL_CARD_FILL, CyberUIStyle.CYAN_BRIGHT, 13)
		else:
			CyberUIStyle.style_button(tb, CyberUIStyle.STEEL_FILL, CyberUIStyle.STEEL_RIM, 13)
	if _scroll:
		_scroll.scroll_vertical = 0
	var specs := GraphicsSettings.get_specs_for_tab(_active_tab)
	if specs.size() > 0:
		_show_description(specs[0])

func get_active_tab() -> int:
	return _active_tab

func _process(delta: float) -> void:
	if not visible or _fps_badge_lbl == null:
		return
	_fps_accum += delta
	_fps_frames += 1
	if _fps_accum >= 0.30:
		var fps := int(round(float(_fps_frames) / maxf(0.001, _fps_accum)))
		var ms := (_fps_accum / float(maxi(1, _fps_frames))) * 1000.0
		_last_fps_str = "%d FPS (%.1f ms)" % [fps, ms]
		var scale_pct := int(round(float(GraphicsSettings.get_value("render_scale")) * 100.0))
		_fps_badge_lbl.text = "%s  |  3D %d%%" % [_last_fps_str, scale_pct]
		_fps_accum = 0.0
		_fps_frames = 0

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
	_backdrop.color = Color(0.02, 0.04, 0.09, 0.44)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_backdrop)

	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel", _make_compact_box(Color(0.03, 0.055, 0.115, 0.90), CyberUIStyle.CYAN_BORDER, 14, 2))
	_card.set_anchors_preset(Control.PRESET_CENTER)
	_card.offset_left = -500.0
	_card.offset_right = 500.0
	_card.offset_top = -312.0
	_card.offset_bottom = 312.0
	add_child(_card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	_card.add_child(margin)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 10)
	margin.add_child(root_v)

	# 1. Header row (Title + FPS Pill + Quality Presets + Reset)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	root_v.add_child(header)

	var title_box := VBoxContainer.new()
	title_box.add_theme_constant_override("separation", 2)
	header.add_child(title_box)
	title_box.add_child(CyberUIStyle.make_label("GRAPHICS SETTINGS", 22, CyberUIStyle.CYAN_BRIGHT, true))
	_fps_badge_lbl = CyberUIStyle.make_label("60 FPS (16.7 ms)  |  3D 100%", 11, Color(0.45, 0.96, 0.82), true)
	title_box.add_child(_fps_badge_lbl)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)

	var preset_lbl := CyberUIStyle.make_label("PRESET", 12, Color(0.75, 0.86, 0.96), true)
	header.add_child(preset_lbl)

	_preset_btns.clear()
	for pid in GraphicsSettings.PRESET_NAMES.size():
		var pb := Button.new()
		pb.text = GraphicsSettings.PRESET_NAMES[pid]
		pb.custom_minimum_size = Vector2(78, 34)
		CyberUIStyle.style_button(pb, CyberUIStyle.STEEL_FILL, CyberUIStyle.STEEL_RIM, 12)
		var captured_pid: int = pid
		pb.pressed.connect(func():
			RetroAudio.play_ui_click()
			GraphicsSettings.apply_preset(captured_pid)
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
	reset_btn.custom_minimum_size = Vector2(82, 34)
	CyberUIStyle.style_button(reset_btn, CyberUIStyle.CRIMSON_FILL, CyberUIStyle.CRIMSON_RIM, 12)
	reset_btn.pressed.connect(func():
		RetroAudio.play_ui_click()
		GraphicsSettings.reset_defaults()
	)
	header.add_child(reset_btn)

	# 2. Category Tabs
	var tabs := GraphicsSettings.get_tabs()
	var tab_bar := HBoxContainer.new()
	tab_bar.add_theme_constant_override("separation", 8)
	root_v.add_child(tab_bar)

	_tab_btns.clear()
	for tidx in tabs.size():
		var tb := Button.new()
		tb.text = tabs[tidx]
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0, 36)
		var captured_t: int = tidx
		tb.pressed.connect(func():
			RetroAudio.play_ui_click()
			select_tab(captured_t)
		)
		tab_bar.add_child(tb)
		_tab_btns.append(tb)

	# 3. Scrollable Options Body
	var body_panel := PanelContainer.new()
	body_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_panel.add_theme_stylebox_override("panel", _make_compact_box(Color(0.018, 0.032, 0.070, 0.72), Color(0.16, 0.42, 0.62, 0.55), 10, 1))
	root_v.add_child(body_panel)

	var body_margin := MarginContainer.new()
	body_margin.add_theme_constant_override("margin_left", 10)
	body_margin.add_theme_constant_override("margin_right", 10)
	body_margin.add_theme_constant_override("margin_top", 8)
	body_margin.add_theme_constant_override("margin_bottom", 8)
	body_panel.add_child(body_margin)

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_margin.add_child(_scroll)

	var pages_holder := VBoxContainer.new()
	pages_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pages_holder.add_theme_constant_override("separation", 0)
	_scroll.add_child(pages_holder)

	_tab_containers.clear()
	for tidx in tabs.size():
		var page := VBoxContainer.new()
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		page.add_theme_constant_override("separation", 6)
		page.visible = (tidx == 0)
		pages_holder.add_child(page)
		_tab_containers.append(page)

		for spec in GraphicsSettings.get_specs_for_tab(tidx):
			page.add_child(_build_option_row(spec))

	# 4. Option Description Inspector Strip
	var desc_box := PanelContainer.new()
	desc_box.add_theme_stylebox_override("panel", _make_compact_box(Color(0.02, 0.045, 0.095, 0.85), Color(0.20, 0.65, 0.90, 0.55), 8, 1))
	desc_box.custom_minimum_size = Vector2(0, 52)
	root_v.add_child(desc_box)

	var dm := MarginContainer.new()
	dm.add_theme_constant_override("margin_left", 12)
	dm.add_theme_constant_override("margin_right", 12)
	dm.add_theme_constant_override("margin_top", 6)
	dm.add_theme_constant_override("margin_bottom", 6)
	desc_box.add_child(dm)

	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 2)
	dm.add_child(dv)

	var dh := HBoxContainer.new()
	dh.add_theme_constant_override("separation", 10)
	dv.add_child(dh)
	_desc_title_lbl = CyberUIStyle.make_label("SELECT AN OPTION", 13, CyberUIStyle.CYAN_BRIGHT, true)
	dh.add_child(_desc_title_lbl)
	var d_spacer := Control.new()
	d_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dh.add_child(d_spacer)
	_desc_impact_lbl = CyberUIStyle.make_label("IMPACT: LOW GPU", 11, CyberUIStyle.GOLD_RIM, true)
	dh.add_child(_desc_impact_lbl)

	_desc_body_lbl = CyberUIStyle.make_label("Hover or adjust any option to inspect its visual effect and GPU cost.", 12, Color(0.84, 0.91, 0.98), false)
	_desc_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dv.add_child(_desc_body_lbl)

	# 5. Footer Bar
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	root_v.add_child(footer)

	var hint_lbl := CyberUIStyle.make_label("ALL CHANGES APPLY LIVE & AUTO-SAVE TO USER CONFIG", 11, Color(0.62, 0.76, 0.90), true)
	hint_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(hint_lbl)

	var back_btn := Button.new()
	back_btn.text = "BACK"
	back_btn.custom_minimum_size = Vector2(180, 38)
	CyberUIStyle.style_button(back_btn, CyberUIStyle.EMERALD_FILL, CyberUIStyle.EMERALD_RIM, 14)
	back_btn.pressed.connect(func():
		RetroAudio.play_ui_click()
		close_menu()
	)
	footer.add_child(back_btn)

	select_tab(0)

func _build_option_row(spec: Dictionary) -> Control:
	var key := str(spec["key"])
	var kind := str(spec["kind"])
	var impact := str(spec.get("impact", "NONE"))

	var row_panel := PanelContainer.new()
	row_panel.custom_minimum_size = Vector2(0, 44)
	row_panel.add_theme_stylebox_override("panel", _make_compact_box(Color(0.04, 0.075, 0.14, 0.78), Color(0.18, 0.40, 0.62, 0.45), 8, 1))
	row_panel.mouse_entered.connect(func(): _show_description(spec))

	var rm := MarginContainer.new()
	rm.add_theme_constant_override("margin_left", 12)
	rm.add_theme_constant_override("margin_right", 10)
	rm.add_theme_constant_override("margin_top", 5)
	rm.add_theme_constant_override("margin_bottom", 5)
	row_panel.add_child(rm)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	rm.add_child(hb)

	var lbl := CyberUIStyle.make_label(str(spec["label"]), 14, Color.WHITE, true)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(lbl)

	var imp_col := _impact_color(impact)
	var imp_lbl := CyberUIStyle.make_label(impact, 10, imp_col, true, HORIZONTAL_ALIGNMENT_RIGHT)
	imp_lbl.custom_minimum_size = Vector2(106, 0)
	hb.add_child(imp_lbl)

	var ctrl_box := HBoxContainer.new()
	ctrl_box.custom_minimum_size = Vector2(360, 32)
	ctrl_box.add_theme_constant_override("separation", 6)
	hb.add_child(ctrl_box)

	var refs: Dictionary = { "kind": kind, "row": row_panel }

	match kind:
		"enum":
			var opts: Array = spec["options"]
			var prev_btn := Button.new()
			prev_btn.text = "<"
			prev_btn.custom_minimum_size = Vector2(36, 30)
			CyberUIStyle.style_button(prev_btn, CyberUIStyle.STEEL_FILL, CyberUIStyle.STEEL_RIM, 14)

			var val_btn := Button.new()
			val_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			val_btn.custom_minimum_size = Vector2(0, 30)
			CyberUIStyle.style_button(val_btn, Color(0.06, 0.14, 0.25, 0.95), CyberUIStyle.CYAN_BORDER, 13)

			var next_btn := Button.new()
			next_btn.text = ">"
			next_btn.custom_minimum_size = Vector2(36, 30)
			CyberUIStyle.style_button(next_btn, CyberUIStyle.STEEL_FILL, CyberUIStyle.STEEL_RIM, 14)

			var step_fn := func(delta_idx: int):
				RetroAudio.play_ui_click()
				_show_description(spec)
				var cur := int(GraphicsSettings.get_value(key))
				var nxt := posmod(cur + delta_idx, opts.size())
				GraphicsSettings.set_setting(key, nxt)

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
			off_btn.custom_minimum_size = Vector2(0, 30)

			var on_btn := Button.new()
			on_btn.text = "ON"
			on_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			on_btn.custom_minimum_size = Vector2(0, 30)

			off_btn.pressed.connect(func():
				RetroAudio.play_ui_click()
				_show_description(spec)
				GraphicsSettings.set_setting(key, false)
			)
			on_btn.pressed.connect(func():
				RetroAudio.play_ui_click()
				_show_description(spec)
				GraphicsSettings.set_setting(key, true)
			)

			ctrl_box.add_child(off_btn)
			ctrl_box.add_child(on_btn)
			refs["off_btn"] = off_btn
			refs["on_btn"] = on_btn

		"float":
			var dec_btn := Button.new()
			dec_btn.text = "-"
			dec_btn.custom_minimum_size = Vector2(32, 30)
			CyberUIStyle.style_button(dec_btn, CyberUIStyle.STEEL_FILL, CyberUIStyle.STEEL_RIM, 14)

			var slider := HSlider.new()
			slider.min_value = float(spec["min"])
			slider.max_value = float(spec["max"])
			slider.step = float(spec["step"])
			slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			slider.custom_minimum_size = Vector2(180, 24)
			_style_slider(slider)

			var inc_btn := Button.new()
			inc_btn.text = "+"
			inc_btn.custom_minimum_size = Vector2(32, 30)
			CyberUIStyle.style_button(inc_btn, CyberUIStyle.STEEL_FILL, CyberUIStyle.STEEL_RIM, 14)

			var val_lbl := CyberUIStyle.make_label("100%", 13, CyberUIStyle.CYAN_BRIGHT, true, HORIZONTAL_ALIGNMENT_RIGHT)
			val_lbl.custom_minimum_size = Vector2(64, 0)

			slider.value_changed.connect(func(v: float):
				if _suppress_ui_events:
					return
				_show_description(spec)
				GraphicsSettings.set_setting(key, v, false)
				val_lbl.text = GraphicsSettings.format_value(key)
			)
			slider.drag_ended.connect(func(_changed: bool):
				GraphicsSettings.save_settings()
			)
			dec_btn.pressed.connect(func():
				RetroAudio.play_ui_click()
				_show_description(spec)
				GraphicsSettings.set_setting(key, float(GraphicsSettings.get_value(key)) - float(spec["step"]))
			)
			inc_btn.pressed.connect(func():
				RetroAudio.play_ui_click()
				_show_description(spec)
				GraphicsSettings.set_setting(key, float(GraphicsSettings.get_value(key)) + float(spec["step"]))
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

func _impact_color(impact: String) -> Color:
	if "HIGH" in impact:
		return Color(1.0, 0.48, 0.36)
	if "MED" in impact or "FILLRATE" in impact:
		return CyberUIStyle.GOLD_RIM
	if "LOW" in impact or "LATENCY" in impact or "THERMAL" in impact:
		return CyberUIStyle.CYAN_BRIGHT
	return Color(0.45, 0.95, 0.68)

func _show_description(spec: Dictionary) -> void:
	if _desc_title_lbl == null:
		return
	var impact := str(spec.get("impact", "NONE"))
	_desc_title_lbl.text = str(spec["label"])
	_desc_impact_lbl.text = "GPU IMPACT: %s" % impact
	_desc_impact_lbl.add_theme_color_override("font_color", _impact_color(impact))
	var extra := ""
	var skey := str(spec["key"])
	if skey == "window_resolution" and int(GraphicsSettings.get_value("window_mode")) != 0:
		extra = "  (Switch Window Mode to WINDOWED to resize interactively.)"
	elif skey == "shadow_quality" and GraphicsSettings.is_mobile_profile():
		extra = "  (On mobile, OFF/LOW disables shadows for speed; MEDIUM+ enables lightweight shadows.)"
	_desc_body_lbl.text = str(spec["desc"]) + extra

func _on_external_settings_changed() -> void:
	refresh_from_settings()

func refresh_from_settings() -> void:
	GraphicsSettings.ensure_loaded()
	_suppress_ui_events = true

	var active_preset := GraphicsSettings.detect_preset()
	for pid in _preset_btns.size():
		var pb := _preset_btns[pid]
		if pid == active_preset:
			CyberUIStyle.style_button(pb, CyberUIStyle.EMERALD_FILL, CyberUIStyle.EMERALD_RIM, 12)
		else:
			CyberUIStyle.style_button(pb, CyberUIStyle.STEEL_FILL, CyberUIStyle.STEEL_RIM, 12)
	if _custom_badge:
		_custom_badge.visible = (active_preset == GraphicsSettings.Preset.CUSTOM)
	if _fps_badge_lbl:
		var scale_pct := int(round(float(GraphicsSettings.get_value("render_scale")) * 100.0))
		_fps_badge_lbl.text = "%s  |  3D %d%%" % [_last_fps_str, scale_pct]

	var win_mode := int(GraphicsSettings.get_value("window_mode"))
	for key in _row_controls:
		var refs: Dictionary = _row_controls[key]
		match str(refs["kind"]):
			"enum":
				var val_btn: Button = refs["val_btn"]
				val_btn.text = GraphicsSettings.format_value(key)
				if key == "window_resolution":
					val_btn.modulate = Color.WHITE if win_mode == 0 else Color(0.65, 0.72, 0.80, 0.85)
			"bool":
				var bval := bool(GraphicsSettings.get_value(key))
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
				slider.value = float(GraphicsSettings.get_value(key))
				val_lbl.text = GraphicsSettings.format_value(key)

	_suppress_ui_events = false
