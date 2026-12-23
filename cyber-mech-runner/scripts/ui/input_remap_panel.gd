class_name InputRemapPanel
extends Control

signal closed

var _rows: Dictionary = {} # action_id -> { key_btn, joy_btn }
var _capturing_action: String = ""
var _capturing_kind: String = "" # "key" | "joy"
var _hint_lbl: Label

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	visible = false

func open_menu() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	InputBindingsConfig.ensure_loaded()
	_capturing_action = ""
	_capturing_kind = ""
	refresh_ui()
	visible = true

func close_menu() -> void:
	_capturing_action = ""
	_capturing_kind = ""
	visible = false
	closed.emit()

func is_capturing() -> bool:
	return _capturing_action != ""

func _input(event: InputEvent) -> void:
	if not visible or _capturing_action == "":
		return
	if _capturing_kind == "key" and event is InputEventKey:
		var ke := event as InputEventKey
		if not ke.pressed or ke.echo:
			return
		get_viewport().set_input_as_handled()
		if ke.keycode == KEY_ESCAPE:
			_capturing_action = ""
			_capturing_kind = ""
			refresh_ui()
			return
		InputBindingsConfig.set_key_binding(_capturing_action, ke.keycode)
		RetroAudio.play_powerup()
		_capturing_action = ""
		_capturing_kind = ""
		refresh_ui()
	elif _capturing_kind == "joy" and event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if not jb.pressed:
			return
		get_viewport().set_input_as_handled()
		InputBindingsConfig.set_joy_binding(_capturing_action, jb.button_index)
		RetroAudio.play_powerup()
		_capturing_action = ""
		_capturing_kind = ""
		refresh_ui()

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = CyberUIStyle.BACKDROP_SCRIM
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(980, 600)
	card.add_theme_stylebox_override("panel", CyberUIStyle.make_panel_box(Color(0.03, 0.055, 0.12, 0.94), CyberUIStyle.CYAN_BORDER, 12, 2))
	center.add_child(card)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 8)
	card.add_child(root_v)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	root_v.add_child(hdr)
	var tb := VBoxContainer.new()
	tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(tb)
	tb.add_child(CyberUIStyle.make_label("KEYBOARD & GAMEPAD KEYBINDS", 22, CyberUIStyle.CYAN_BRIGHT, true))
	_hint_lbl = CyberUIStyle.make_label("CLICK ANY KEY OR PAD BUTTON TO REBIND (ESC CANCELS CAPTURE)", 12, Color(0.65, 0.94, 0.85), true)
	tb.add_child(_hint_lbl)

	var reset_btn := Button.new()
	reset_btn.text = "RESET DEFAULTS"
	reset_btn.custom_minimum_size = Vector2(160, 38)
	CyberUIStyle.style_button(reset_btn, CyberUIStyle.CRIMSON_FILL, CyberUIStyle.CRIMSON_RIM, 12)
	reset_btn.pressed.connect(func():
		RetroAudio.play_ui_click()
		_capturing_action = ""
		InputBindingsConfig.reset_defaults()
		refresh_ui()
	)
	hdr.add_child(reset_btn)

	var back_btn := Button.new()
	back_btn.text = "BACK"
	back_btn.custom_minimum_size = Vector2(120, 38)
	CyberUIStyle.style_button(back_btn, CyberUIStyle.EMERALD_FILL, CyberUIStyle.EMERALD_RIM, 13)
	back_btn.pressed.connect(func():
		RetroAudio.play_ui_click()
		close_menu()
	)
	hdr.add_child(back_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_v.add_child(scroll)

	var list_v := VBoxContainer.new()
	list_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_v.add_theme_constant_override("separation", 5)
	scroll.add_child(list_v)

	_rows.clear()
	var last_group := ""
	for spec in InputBindingsConfig.ACTION_SPECS:
		var grp := str(spec["group"])
		if grp != last_group:
			last_group = grp
			list_v.add_child(CyberUIStyle.make_label("— %s —" % grp, 12, CyberUIStyle.GOLD_RIM, true))

		var aid := str(spec["id"])
		var row := PanelContainer.new()
		row.custom_minimum_size = Vector2(0, 38)
		row.add_theme_stylebox_override("panel", CyberUIStyle.make_panel_box(Color(0.04, 0.08, 0.15, 0.80), Color(0.18, 0.44, 0.66, 0.55), 6, 1))
		list_v.add_child(row)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		row.add_child(hb)

		var lbl := CyberUIStyle.make_label(str(spec["label"]), 13, Color.WHITE, true)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(lbl)

		var key_btn := Button.new()
		key_btn.custom_minimum_size = Vector2(230, 30)
		key_btn.pressed.connect(func():
			RetroAudio.play_ui_click()
			_capturing_action = aid
			_capturing_kind = "key"
			refresh_ui()
		)
		hb.add_child(key_btn)

		var joy_btn := Button.new()
		joy_btn.custom_minimum_size = Vector2(180, 30)
		joy_btn.pressed.connect(func():
			RetroAudio.play_ui_click()
			_capturing_action = aid
			_capturing_kind = "joy"
			refresh_ui()
		)
		hb.add_child(joy_btn)

		var clr_btn := Button.new()
		clr_btn.text = "CLR"
		clr_btn.custom_minimum_size = Vector2(60, 30)
		CyberUIStyle.style_button(clr_btn, CyberUIStyle.STEEL_FILL, CyberUIStyle.STEEL_RIM, 11)
		clr_btn.pressed.connect(func():
			RetroAudio.play_ui_click()
			_capturing_action = ""
			InputBindingsConfig.clear_action_custom(aid)
			refresh_ui()
		)
		hb.add_child(clr_btn)

		_rows[aid] = { "key_btn": key_btn, "joy_btn": joy_btn }

func refresh_ui() -> void:
	if _capturing_action != "":
		_hint_lbl.text = "LISTENING FOR %s INPUT FOR [%s]... (PRESS ESC TO CANCEL)" % [_capturing_kind.to_upper(), _capturing_action.to_upper()]
		_hint_lbl.add_theme_color_override("font_color", CyberUIStyle.GOLD_RIM)
	else:
		_hint_lbl.text = "CLICK ANY KEY OR PAD BUTTON TO REBIND • CHANGES APPLY IMMEDIATELY"
		_hint_lbl.add_theme_color_override("font_color", Color(0.65, 0.94, 0.85))

	for aid_var in _rows:
		var aid := str(aid_var)
		var r: Dictionary = _rows[aid]
		var kb := r["key_btn"] as Button
		var jb := r["joy_btn"] as Button
		var cap_k: bool = (_capturing_action == aid and _capturing_kind == "key")
		var cap_j: bool = (_capturing_action == aid and _capturing_kind == "joy")
		kb.text = "PRESS A KEY..." if cap_k else ("KEY: " + InputBindingsConfig.format_keys(aid))
		jb.text = "PRESS PAD BTN..." if cap_j else ("PAD: " + InputBindingsConfig.format_joy(aid))
		CyberUIStyle.style_button(kb, CyberUIStyle.GOLD_FILL if cap_k else CyberUIStyle.TEAL_CARD_FILL, CyberUIStyle.GOLD_RIM if cap_k else CyberUIStyle.CYAN_BORDER, 11)
		CyberUIStyle.style_button(jb, CyberUIStyle.GOLD_FILL if cap_j else CyberUIStyle.STEEL_FILL, CyberUIStyle.GOLD_RIM if cap_j else CyberUIStyle.STEEL_RIM, 11)
