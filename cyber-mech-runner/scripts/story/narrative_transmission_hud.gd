class_name NarrativeTransmissionHUD
extends CanvasLayer

var _panel: PanelContainer
var _stylebox: StyleBoxFlat
var _accent_bar: ColorRect
var _header_lbl: Label
var _body_lbl: Label
var _queue: Array[Dictionary] = []
var _timer: float = 0.0
var _active: bool = false
var _training_mode: bool = false
var _boss_alert_layout: bool = false
var _fade_t: float = 0.0

func _ready() -> void:
	layer = 58
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()

func _build_ui() -> void:
	_panel = PanelContainer.new()
	_stylebox = CyberUIStyle.make_panel_box(Color(0.03, 0.07, 0.15, 0.86), CyberUIStyle.CYAN_BORDER, 8, 2)
	_stylebox.content_margin_left = 18
	_stylebox.content_margin_right = 18
	_stylebox.content_margin_top = 10
	_stylebox.content_margin_bottom = 10
	_panel.add_theme_stylebox_override("panel", _stylebox)
	_panel.custom_minimum_size = Vector2(640, 74)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.visible = false
	add_child(_panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	_panel.add_child(hbox)

	_accent_bar = ColorRect.new()
	_accent_bar.custom_minimum_size = Vector2(4, 48)
	_accent_bar.color = CyberUIStyle.CYAN_BRIGHT
	hbox.add_child(_accent_bar)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 4)
	hbox.add_child(vbox)

	_header_lbl = CyberUIStyle.make_label("", 15, CyberUIStyle.CYAN_BRIGHT, true)
	vbox.add_child(_header_lbl)

	_body_lbl = CyberUIStyle.make_label("", 16, Color(0.94, 0.97, 1.0), false)
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_body_lbl)
	_apply_anchor()

func _apply_anchor() -> void:
	if _training_mode:
		_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_panel.offset_left = -310
		_panel.offset_right = 310
		_panel.offset_top = 128
		_panel.offset_bottom = 204
	elif _boss_alert_layout:
		_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		_panel.offset_left = -330
		_panel.offset_right = 330
		_panel.offset_top = -108
		_panel.offset_bottom = -22
	else:
		_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_panel.offset_left = -320
		_panel.offset_right = 320
		_panel.offset_top = 84
		_panel.offset_bottom = 162

func set_training_layout(enabled: bool) -> void:
	_training_mode = enabled
	_apply_anchor()

func show_transmission(header: String, body: String, duration: float = 3.2) -> void:
	_queue.clear()
	_display_item(header, body, duration)

func show_sequence(items: Array[Dictionary]) -> void:
	_queue.clear()
	for it in items:
		_queue.append(it)
	if not _queue.is_empty():
		var first: Dictionary = _queue.pop_front()
		_display_item(first.get("header", ""), first.get("body", ""), float(first.get("duration", 3.0)))

func hide_immediately() -> void:
	_queue.clear()
	_active = false
	_panel.visible = false

func show_sector_transmission(sector: int) -> void:
	match sector:
		1: show_transmission("MECHA-01 // MISSION BRIEF", "AEGIS surface units are hostile. Recover Energy Cells and activate the Sector Vaults.", 3.6)
		2: show_transmission("MECHA-01 // SENSOR SCAN", "Entering Shield Foundry. AEGIS automated factories are still producing combat units.", 3.6)
		3: show_transmission("MECHA-01 // GRID TRACE", "Plasma Reactor detected. Deep reactor lines are feeding power to the corrupted network.", 3.6)
		4: show_transmission("MECHA-01 // ORBITAL UPLINK", "Orbital Gauntlet reached. Heavy shielded Vanguards and Void Stalkers patrolling ahead.", 3.6)
		_: show_transmission("MECHA-01 // FINAL APPROACH", "Titan Citadel perimeter breached. Apex Snipers and elite AEGIS hunters active!", 3.8)

func show_boss_intro(sector: int, is_mega_warden: bool) -> void:
	RetroAudio.play_alarm_pulse()
	if is_mega_warden:
		show_transmission("ALERT // SECTOR %d BOSS" % sector, "MEGA-WARDEN DETECTED — Heavy AEGIS quadruped blocking the Extraction Vault!", 3.6)
	else:
		show_transmission("WARNING // SECTOR %d GUARDIAN" % sector, "Hostile AEGIS vanguard blocking the Sector Extraction Vault!", 3.2)

func _apply_tone(header: String) -> void:
	var col := CyberUIStyle.CYAN_BRIGHT
	var rim := CyberUIStyle.CYAN_BORDER
	if header.begins_with("ALERT"):
		col = CyberUIStyle.CRIMSON_RIM
		rim = CyberUIStyle.CRIMSON_RIM
	elif header.begins_with("WARNING"):
		col = CyberUIStyle.GOLD_RIM
		rim = CyberUIStyle.GOLD_RIM
	elif header.begins_with("VICTORY") or header.begins_with("TRAINING COMPLETE") or header.begins_with("SQUAD"):
		col = CyberUIStyle.EMERALD_RIM
		rim = CyberUIStyle.EMERALD_RIM
	_header_lbl.add_theme_color_override("font_color", col)
	if _accent_bar: _accent_bar.color = col
	if _stylebox: _stylebox.border_color = rim

func _display_item(header: String, body: String, dur: float) -> void:
	_boss_alert_layout = (not _training_mode) and header.begins_with("ALERT")
	_apply_anchor()
	_header_lbl.text = header
	_body_lbl.text = body
	_apply_tone(header)
	_timer = dur
	_fade_t = 0.0
	_active = true
	_panel.modulate.a = 0.0
	_panel.visible = true
	RetroAudio.play_transmission()

func _process(delta: float) -> void:
	if not _active or (get_tree() and get_tree().paused):
		return
	_timer -= delta
	_fade_t = minf(1.0, _fade_t + delta * 6.0)
	var fade_out := clampf(_timer / 0.25, 0.0, 1.0)
	_panel.modulate.a = minf(_fade_t, fade_out)
	if _timer <= 0.0:
		if not _queue.is_empty():
			var nxt: Dictionary = _queue.pop_front()
			_display_item(nxt.get("header", ""), nxt.get("body", ""), float(nxt.get("duration", 3.0)))
		else:
			_active = false
			_panel.visible = false
