class_name CoopBriefingOverlay
extends CanvasLayer

var _scrim: ColorRect
var _modal: PanelContainer
var _hint_pill: PanelContainer
var _hint_lbl: Label
var _hint_timer: float = 0.0
var _open_grace: float = 0.0
var _prev_confirm: bool = false
var _on_deploy: Callable = Callable()

func _ready() -> void:
	layer = 72
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()

func _build_ui() -> void:
	_scrim = ColorRect.new()
	_scrim.color = CyberUIStyle.BACKDROP_SCRIM
	_scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scrim.visible = false
	add_child(_scrim)

	_modal = PanelContainer.new()
	var sb := CyberUIStyle.make_panel_box(Color(0.03, 0.07, 0.15, 0.92), CyberUIStyle.CYAN_BORDER, 10, 2)
	sb.content_margin_left = 26; sb.content_margin_right = 26; sb.content_margin_top = 22; sb.content_margin_bottom = 22
	_modal.add_theme_stylebox_override("panel", sb)
	_modal.set_anchors_preset(Control.PRESET_CENTER)
	_modal.offset_left = -410; _modal.offset_right = 410; _modal.offset_top = -220; _modal.offset_bottom = 220
	_modal.visible = false
	add_child(_modal)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	_modal.add_child(v)

	v.add_child(CyberUIStyle.make_label("SQUAD DEPLOYMENT // SECTOR 1", 13, Color(0.60, 0.86, 1.0), true, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(CyberUIStyle.make_label("2-PLAYER CO-OP BRIEFING", 26, CyberUIStyle.CYAN_BRIGHT, true, HORIZONTAL_ALIGNMENT_CENTER))

	var cols := HBoxContainer.new()
	cols.alignment = BoxContainer.ALIGNMENT_CENTER
	cols.add_theme_constant_override("separation", 16)
	v.add_child(cols)

	cols.add_child(_make_pilot_card(
		"PLAYER 1 // MECHA-01 (CYAN)",
		"Move: A / D    Jump: W / Space\nFire: F    Dash: E",
		CyberUIStyle.CYAN_BORDER,
		CyberUIStyle.CYAN_BRIGHT
	))
	cols.add_child(_make_pilot_card(
		"PLAYER 2 // MECHA-02 (EMERALD)",
		"Move: Left / Right    Jump: Up\nFire: Enter / K    Dash: .",
		CyberUIStyle.EMERALD_RIM,
		CyberUIStyle.EMERALD_RIM
	))

	var obj := CyberUIStyle.make_label(
		"MISSION: Collect 400 Energy Cells, clear Dual-Switch & Bridge Puzzles, and defeat Apex Laser-Mech!\n" +
		"GIGA-FUSION [C]: At 100% Fusion Charge, combine into the Giant Combiner Mech (25s)!",
		14, Color(0.92, 0.96, 1.0), false, HORIZONTAL_ALIGNMENT_CENTER
	)
	obj.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(obj)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(btn_row)

	var btn := Button.new()
	btn.text = "DEPLOY SQUAD [SPACE / ENTER]"
	btn.custom_minimum_size = Vector2(320, 48)
	CyberUIStyle.style_button(btn, CyberUIStyle.EMERALD_FILL, CyberUIStyle.EMERALD_RIM, 16)
	btn.pressed.connect(_dismiss_modal.bind(false))
	btn_row.add_child(btn)

	# Hint pill
	_hint_pill = PanelContainer.new()
	var hsb := CyberUIStyle.make_panel_box(Color(0.03, 0.07, 0.15, 0.88), CyberUIStyle.GOLD_RIM, 8, 2)
	hsb.content_margin_left = 18; hsb.content_margin_right = 18; hsb.content_margin_top = 8; hsb.content_margin_bottom = 8
	_hint_pill.add_theme_stylebox_override("panel", hsb)
	_hint_pill.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_hint_pill.offset_left = -310; _hint_pill.offset_right = 310; _hint_pill.offset_top = 152; _hint_pill.offset_bottom = 204
	_hint_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_pill.visible = false
	add_child(_hint_pill)

	_hint_lbl = CyberUIStyle.make_label("", 15, Color(1.0, 0.88, 0.32), true, HORIZONTAL_ALIGNMENT_CENTER)
	_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_pill.add_child(_hint_lbl)

func _make_pilot_card(hdr_txt: String, body_txt: String, rim: Color, title_col: Color) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(364, 96)
	pc.add_theme_stylebox_override("panel", CyberUIStyle.make_panel_box(Color(0.05, 0.11, 0.21, 0.72), rim, 8, 2))
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 6)
	bv.alignment = BoxContainer.ALIGNMENT_CENTER
	pc.add_child(bv)
	bv.add_child(CyberUIStyle.make_label(hdr_txt, 14, title_col, true, HORIZONTAL_ALIGNMENT_CENTER))
	var bl := CyberUIStyle.make_label(body_txt, 13, Color(0.88, 0.94, 1.0), false, HORIZONTAL_ALIGNMENT_CENTER)
	bv.add_child(bl)
	return pc

func is_modal_visible() -> bool:
	return _modal != null and _modal.visible

func show_briefing(on_deploy: Callable) -> void:
	_on_deploy = on_deploy
	_open_grace = 0.35
	_prev_confirm = Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_ENTER)
	if _scrim: _scrim.visible = true
	_modal.visible = true

func push_hint(msg: String, dur: float = 4.2) -> void:
	_hint_lbl.text = msg
	_hint_pill.visible = true
	_hint_timer = dur

func _dismiss_modal(play_sfx: bool = true) -> void:
	if not _modal.visible:
		return
	if play_sfx:
		RetroAudio.play_ui_click()
	if _scrim: _scrim.visible = false
	_modal.visible = false
	if _on_deploy.is_valid():
		_on_deploy.call()

func _process(delta: float) -> void:
	if _modal.visible:
		if _open_grace > 0.0:
			_open_grace = maxf(0.0, _open_grace - delta)
		var confirm_held := Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_ENTER)
		if confirm_held and not _prev_confirm and _open_grace <= 0.0:
			_prev_confirm = true
			_dismiss_modal()
			return
		_prev_confirm = confirm_held
	if _hint_pill.visible:
		_hint_timer -= delta
		if _hint_timer <= 0.0:
			_hint_pill.visible = false
