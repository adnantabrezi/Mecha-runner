class_name MenusUI
extends CanvasLayer

signal start_endless_clicked
signal start_endless_configured(sector: int, mutator: int)
signal start_boss_rush_clicked(mutator: int)
signal start_daily_clicked
signal start_local_coop_clicked
signal start_coop_configured(endless_coop: bool)
signal start_training_clicked
signal replay_intro_clicked
signal resume_clicked
signal restart_clicked
signal main_menu_clicked
signal revive_clicked
signal host_lan_clicked
signal join_lan_clicked(ip: String)
signal host_ws_clicked
signal join_ws_clicked(url: String)
signal launch_online_clicked
signal launch_online_configured(endless_coop: bool)
signal customize_touch_layout_requested

var _title_panel: Control
var _title_stats_lbl: Label

var _hangar_panel: Control
var _hangar_vault_lbl: Label
var _hangar_cards: Array[Dictionary] = []
var _weapon_cards: Array[Dictionary] = []

var _coop_panel: Control
var _coop_status_lbl: Label
var _coop_ip_edit: LineEdit
var _coop_launch_btn: Button
var _coop_mode_btn: Button
var _coop_endless_selected: bool = false

var _pause_panel: Control
var _pause_hint_lbl: Label
var _settings_panel: Control
var _graphics_panel: GraphicsMenuPanel
var _touch_panel: TouchSettingsPanel
var _input_panel: InputRemapPanel
var _store_panel: VehicleStorePanel
var _mission_panel: MissionSelectPanel
var _codex_panel: CodexPanel
var _achievements_panel: AchievementsPanel
var _store_return_target: String = "title"
var _settings_sub_return: String = "settings"
var _music_btn: Button
var _sfx_btn: Button
var _touch_btn: Button

var _credits_panel: Control
var _tutorial_offer_panel: Control

var _end_panel: Control
var _end_title_lbl: Label
var _end_mode_lbl: Label
var _end_summary_lbl: Label
var _end_revive_btn: Button

func _ready() -> void:
	layer = 80
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_title_hub()
	_build_hangar_modal()
	_build_coop_modal()
	_build_pause_modal()
	_build_settings_modal()
	_build_graphics_modal()
	_build_touch_modal()
	_build_input_modal()
	_build_store_modal()
	_build_mission_modal()
	_build_codex_modal()
	_build_achievements_modal()
	_build_credits_modal()
	_build_tutorial_offer_modal()
	_build_end_modal()
	hide_all()

func hide_all() -> void:
	for p in [_title_panel, _hangar_panel, _coop_panel, _pause_panel, _settings_panel, _graphics_panel, _touch_panel, _input_panel, _store_panel, _mission_panel, _codex_panel, _achievements_panel, _credits_panel, _tutorial_offer_panel, _end_panel]:
		if p: p.visible = false
	if _store_panel and _store_panel._viewport:
		_store_panel._viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if _codex_panel and _codex_panel._vp:
		_codex_panel._vp.render_target_update_mode = SubViewport.UPDATE_DISABLED

func _open_settings_submodal(panel: Node) -> void:
	if _title_panel != null and _title_panel.visible and (_settings_panel == null or not _settings_panel.visible):
		_settings_sub_return = "title"
	elif _settings_panel != null and _settings_panel.visible:
		_settings_sub_return = "settings"
	if _title_panel:
		_title_panel.visible = false
	if _settings_panel:
		_settings_panel.visible = false
	if panel and panel.has_method("open_menu"):
		panel.call("open_menu")

func open_graphics_settings() -> void:
	if _touch_panel:
		_touch_panel.visible = false
	_open_settings_submodal(_graphics_panel)

func get_graphics_panel() -> GraphicsMenuPanel:
	return _graphics_panel

func open_touch_settings() -> void:
	if _graphics_panel:
		_graphics_panel.visible = false
	_open_settings_submodal(_touch_panel)

func open_input_settings() -> void:
	_open_settings_submodal(_input_panel)

func open_missions() -> void:
	hide_all()
	if _mission_panel:
		_mission_panel.open_menu()

func open_codex() -> void:
	hide_all()
	if _codex_panel:
		_codex_panel.open_menu()

func open_achievements() -> void:
	hide_all()
	if _achievements_panel:
		_achievements_panel.open_menu()

func get_mission_panel() -> MissionSelectPanel:
	return _mission_panel

func get_codex_panel() -> CodexPanel:
	return _codex_panel

func get_achievements_panel() -> AchievementsPanel:
	return _achievements_panel

func get_input_panel() -> InputRemapPanel:
	return _input_panel

func get_touch_panel() -> TouchSettingsPanel:
	return _touch_panel

func open_store(return_to: String = "title") -> void:
	_store_return_target = return_to
	if _title_panel:
		_title_panel.visible = false
	if _hangar_panel:
		_hangar_panel.visible = false
	if _store_panel:
		_store_panel.open_menu(1)

func get_store_panel() -> VehicleStorePanel:
	return _store_panel

func has_open_submodal() -> bool:
	return (_store_panel != null and _store_panel.visible) or (_graphics_panel != null and _graphics_panel.visible) or (_touch_panel != null and _touch_panel.visible) or (_input_panel != null and _input_panel.visible) or (_settings_panel != null and _settings_panel.visible) or (_mission_panel != null and _mission_panel.visible) or (_codex_panel != null and _codex_panel.visible) or (_achievements_panel != null and _achievements_panel.visible) or (_hangar_panel != null and _hangar_panel.visible) or (_coop_panel != null and _coop_panel.visible) or (_credits_panel != null and _credits_panel.visible)

func handle_cancel_if_submodal() -> bool:
	if _input_panel and _input_panel.visible:
		if _input_panel.is_capturing():
			return true
		RetroAudio.play_ui_click()
		_input_panel.close_menu()
		return true
	if _mission_panel and _mission_panel.visible:
		RetroAudio.play_ui_click()
		_mission_panel.close_menu()
		return true
	if _codex_panel and _codex_panel.visible:
		RetroAudio.play_ui_click()
		_codex_panel.close_menu()
		return true
	if _achievements_panel and _achievements_panel.visible:
		RetroAudio.play_ui_click()
		_achievements_panel.close_menu()
		return true
	if _store_panel and _store_panel.visible:
		RetroAudio.play_ui_click()
		if _store_panel.is_checkout_open():
			_store_panel.close_checkout()
		else:
			_store_panel.close_menu()
		return true
	if _graphics_panel and _graphics_panel.visible:
		RetroAudio.play_ui_click()
		_graphics_panel.close_menu()
		return true
	if _touch_panel and _touch_panel.visible:
		RetroAudio.play_ui_click()
		_touch_panel.close_menu()
		return true
	if _settings_panel and _settings_panel.visible:
		RetroAudio.play_ui_click()
		_settings_panel.visible = false
		if get_tree().paused:
			_pause_panel.visible = true
		else:
			_title_panel.visible = true
		return true
	if (_hangar_panel and _hangar_panel.visible) or (_coop_panel and _coop_panel.visible) or (_credits_panel and _credits_panel.visible):
		RetroAudio.play_ui_click()
		show_title()
		return true
	return false

func show_title() -> void:
	hide_all()
	_refresh_title_stats()
	_title_panel.visible = true

func show_pause() -> void:
	hide_all()
	if _pause_hint_lbl:
		if GraphicsSettings.is_mobile_profile():
			_pause_hint_lbl.text = "Touch Controls Active • Adjust layout in Settings -> Touch & Mobile"
		elif GraphicsSettings.is_web_profile():
			_pause_hint_lbl.text = "A/D Move • W/Space Jump • F/Click Fire • E/C/R-Click Dash  (Touch Supported)"
		else:
			_pause_hint_lbl.text = "A/D Move • W/Space Jump • F/Click Fire • E/C/R-Click Dash"
	_pause_panel.visible = true

func set_end_mode_subtitle(msg: String) -> void:
	if _end_mode_lbl:
		_end_mode_lbl.text = msg
		_end_mode_lbl.visible = msg != ""

func show_end_screen(won: bool, dist: int, best_dist: int, score: int, high_score: int, new_rec: bool, can_revive: bool, revive_cost: int) -> void:
	var saved_sub := _end_mode_lbl.text if _end_mode_lbl else ""
	hide_all()
	if _end_mode_lbl:
		_end_mode_lbl.text = saved_sub
		_end_mode_lbl.visible = saved_sub != ""
	if won:
		_end_title_lbl.text = "2P CO-OP VICTORY!" if CoopSessionConfig.is_coop else "SECTOR CLEARED!"
		_end_title_lbl.add_theme_color_override("font_color", CyberUIStyle.GOLD_RIM)
	else:
		_end_title_lbl.text = "SYSTEM OFFLINE"
		_end_title_lbl.add_theme_color_override("font_color", CyberUIStyle.CRIMSON_RIM)

	var rec_tag := "  [NEW RECORD!]" if new_rec else ""
	var cells_line := ("LOST CARGO: %d CELLS  |  " % UpgradeState.lost_cells_on_crash) if not won else ("BANKED: +%d CELLS  |  " % UpgradeState.banked_this_run)
	_end_summary_lbl.text = "DISTANCE: %dm  (BEST: %dm)%s\nSCORE: %06d  (HIGH: %06d)\n%sVAULT TOTAL: %d CELLS" % [
		dist, best_dist, rec_tag, score, high_score, cells_line, UpgradeState.active_vault_cells
	]

	_end_revive_btn.visible = (not won) and can_revive
	_end_revive_btn.text = "REVIVE NOW (-%d CELLS)" % revive_cost

	_end_panel.visible = true

func update_coop_status(msg: String, show_launch: bool = false) -> void:
	if _coop_status_lbl:
		_coop_status_lbl.text = msg
	if _coop_launch_btn:
		_coop_launch_btn.visible = show_launch

func set_discovered_lan_ip(ip: String, host_name: String) -> void:
	if _coop_ip_edit and _coop_ip_edit.text.strip_edges() == "":
		_coop_ip_edit.text = ip
	if _coop_status_lbl:
		_coop_status_lbl.text = "LAN HOST FOUND: %s (%s)" % [host_name, ip]

func _make_backdrop() -> ColorRect:
	var bg := ColorRect.new()
	bg.color = CyberUIStyle.BACKDROP_SCRIM
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	return bg

func _make_card(w: float, h: float) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", CyberUIStyle.make_panel_box())
	pc.set_anchors_preset(Control.PRESET_CENTER)
	pc.offset_left = -w * 0.5; pc.offset_right = w * 0.5
	pc.offset_top = -h * 0.5; pc.offset_bottom = h * 0.5
	return pc

func _build_title_hub() -> void:
	_title_panel = Control.new()
	_title_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_title_panel)
	_title_panel.add_child(_make_backdrop())

	var card := _make_card(1060, 566)
	_title_panel.add_child(card)
	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 12)
	root_v.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(root_v)

	root_v.add_child(CyberUIStyle.make_label("THE LAST SIGNAL // PROJECT MECHA-01 DEPLOYMENT HUB", 13, Color(0.65, 0.88, 1.0), true, HORIZONTAL_ALIGNMENT_CENTER))
	root_v.add_child(CyberUIStyle.make_label("MECHA-RUNNER", 42, CyberUIStyle.CYAN_BRIGHT, true, HORIZONTAL_ALIGNMENT_CENTER))

	_title_stats_lbl = CyberUIStyle.make_label("", 15, Color(0.90, 0.96, 1.0), true, HORIZONTAL_ALIGNMENT_CENTER)
	root_v.add_child(_title_stats_lbl)

	var cards_row := HBoxContainer.new()
	cards_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cards_row.add_theme_constant_override("separation", 22)
	root_v.add_child(cards_row)

	cards_row.add_child(_make_mode_card("MODE 01 // STORY & ENDLESS", "ENDLESS RUN", "5 story sectors, Loop 2+ Junk Colossus & infinite chase.", "PLAY ENDLESS", CyberUIStyle.EMERALD_FILL, CyberUIStyle.EMERALD_RIM, func():
		if not UpgradeState.has_completed_tutorial:
			_title_panel.visible = false
			_tutorial_offer_panel.visible = true
		else:
			start_endless_clicked.emit()
	, 316.0))
	cards_row.add_child(_make_mode_card("MODE 02 // OPERATIONS", "MISSIONS & RUSH", "Sector Select, 6-Boss Gauntlet, Daily Seed & Mutators.", "OPEN MISSIONS", Color(0.28, 0.10, 0.20, 0.92), CyberUIStyle.CRIMSON_RIM, func():
		open_missions()
	, 316.0))
	cards_row.add_child(_make_mode_card("MODE 03 // 2P CO-OP", "CO-OP MODE", "Vault Raid or Endless Chase • Giga-Fusion • LAN & WS.", "OPEN CO-OP", CyberUIStyle.GOLD_FILL, CyberUIStyle.GOLD_RIM, func():
		_title_panel.visible = false
		_coop_panel.visible = true
	, 316.0))

	var util_row1 := HBoxContainer.new()
	util_row1.alignment = BoxContainer.ALIGNMENT_CENTER
	util_row1.add_theme_constant_override("separation", 12)
	root_v.add_child(util_row1)

	for spec in [
		["HANGAR", func(): _refresh_hangar(); _title_panel.visible = false; _hangar_panel.visible = true, false],
		["SKIN STORE", func(): open_store("title"), true],
		["3D CODEX", func(): open_codex(), false],
		["ACHIEVEMENTS", func(): open_achievements(), false],
	]:
		var b := Button.new()
		b.text = spec[0]
		b.custom_minimum_size = Vector2(218, 42)
		if spec[2]:
			CyberUIStyle.style_button(b, CyberUIStyle.GOLD_FILL, CyberUIStyle.GOLD_RIM, 14)
		else:
			CyberUIStyle.style_button(b, CyberUIStyle.TEAL_CARD_FILL, CyberUIStyle.CYAN_BORDER, 14)
		b.pressed.connect(spec[1])
		util_row1.add_child(b)

	var util_row2 := HBoxContainer.new()
	util_row2.alignment = BoxContainer.ALIGNMENT_CENTER
	util_row2.add_theme_constant_override("separation", 12)
	root_v.add_child(util_row2)

	for spec in [
		["TRAINING", func(): start_training_clicked.emit()],
		["REPLAY INTRO", func(): replay_intro_clicked.emit()],
		["SETTINGS", func(): _refresh_settings(); _title_panel.visible = false; _settings_panel.visible = true],
		["CREDITS", func(): _title_panel.visible = false; _credits_panel.visible = true],
	]:
		var b := Button.new()
		b.text = spec[0]
		b.custom_minimum_size = Vector2(218, 40)
		CyberUIStyle.style_button(b, CyberUIStyle.STEEL_FILL, CyberUIStyle.STEEL_RIM, 13)
		b.pressed.connect(spec[1])
		util_row2.add_child(b)

func _make_mode_card(eyebrow: String, title: String, desc: String, btn_txt: String, fill: Color, rim: Color, cb: Callable, card_w: float = 314.0) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(card_w, 224)
	pc.add_theme_stylebox_override("panel", CyberUIStyle.make_panel_box(Color(0.05, 0.11, 0.21, 0.52), rim, 8, 2))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	pc.add_child(v)
	v.add_child(CyberUIStyle.make_label(eyebrow, 12, rim, true, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(CyberUIStyle.make_label(title, 22, Color.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER))
	var d := CyberUIStyle.make_label(desc, 13, Color(0.75, 0.85, 0.96), false, HORIZONTAL_ALIGNMENT_CENTER)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(card_w - 48.0, 56)
	v.add_child(d)
	var b := Button.new()
	b.text = btn_txt
	b.custom_minimum_size = Vector2(240, 46)
	CyberUIStyle.style_button(b, fill, rim, 16)
	b.pressed.connect(cb)
	v.add_child(b)
	return pc

func _refresh_title_stats() -> void:
	_title_stats_lbl.text = "VAULT: %d CELLS  •  BEST DIST: %dm  •  HIGH SCORE: %06d  •  BEST SECTOR: %d" % [
		UpgradeState.vault_cells, UpgradeState.best_distance, UpgradeState.high_score, UpgradeState.highest_sector
	]

func _build_hangar_modal() -> void:
	_hangar_panel = Control.new()
	_hangar_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_hangar_panel)
	_hangar_panel.add_child(_make_backdrop())
	var card := _make_card(960, 610)
	_hangar_panel.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(v)
	v.add_child(CyberUIStyle.make_label("MECH HANGAR // LOADOUT & WEAPON MODULES", 26, CyberUIStyle.CYAN_BRIGHT, true, HORIZONTAL_ALIGNMENT_CENTER))
	_hangar_vault_lbl = CyberUIStyle.make_label("", 15, CyberUIStyle.GOLD_RIM, true, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(_hangar_vault_lbl)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 10)
	v.add_child(grid)

	for kind in 4:
		var box := PanelContainer.new()
		box.custom_minimum_size = Vector2(436, 94)
		box.add_theme_stylebox_override("panel", CyberUIStyle.make_panel_box(CyberUIStyle.TEAL_CARD_FILL, CyberUIStyle.CYAN_BORDER, 6, 2))
		grid.add_child(box)

		var hv := VBoxContainer.new()
		box.add_child(hv)
		var title := CyberUIStyle.make_label("%s (%s)" % [UpgradeState.get_upgrade_title(kind), UpgradeState.get_upgrade_subtitle(kind)], 14, Color.WHITE, true)
		hv.add_child(title)
		var lv_lbl := CyberUIStyle.make_label("LV 0 / 3", 12, CyberUIStyle.CYAN_BRIGHT, false)
		hv.add_child(lv_lbl)
		var buy_btn := Button.new()
		buy_btn.custom_minimum_size = Vector2(180, 30)
		CyberUIStyle.style_button(buy_btn, CyberUIStyle.EMERALD_FILL, CyberUIStyle.EMERALD_RIM, 12)
		var k := kind
		buy_btn.pressed.connect(func():
			if UpgradeState.try_buy_upgrade(k):
				RetroAudio.play_powerup()
			else:
				RetroAudio.play_bump()
			_refresh_hangar()
		)
		hv.add_child(buy_btn)
		_hangar_cards.append({ "kind": kind, "lv": lv_lbl, "btn": buy_btn })

	v.add_child(CyberUIStyle.make_label("PRIMARY WEAPON MODULES (CYCLE IN-RUN WITH [Q])", 13, CyberUIStyle.GOLD_RIM, true, HORIZONTAL_ALIGNMENT_CENTER))
	var wrow := HBoxContainer.new()
	wrow.alignment = BoxContainer.ALIGNMENT_CENTER
	wrow.add_theme_constant_override("separation", 10)
	v.add_child(wrow)

	_weapon_cards.clear()
	for wspec in WeaponModules.CATALOG:
		var wk := int(wspec["kind"])
		var wbox := PanelContainer.new()
		wbox.custom_minimum_size = Vector2(214, 134)
		wbox.add_theme_stylebox_override("panel", CyberUIStyle.make_panel_box(CyberUIStyle.TEAL_CARD_FILL, CyberUIStyle.CYAN_BORDER, 6, 2))
		wrow.add_child(wbox)

		var wv := VBoxContainer.new()
		wv.add_theme_constant_override("separation", 4)
		wbox.add_child(wv)
		wv.add_child(CyberUIStyle.make_label(str(wspec["name"]), 13, Color.WHITE, true))
		wv.add_child(CyberUIStyle.make_label(str(wspec["short"]), 11, wspec["tint"] as Color, true))
		var wd := CyberUIStyle.make_label(str(wspec["desc"]), 10, Color(0.76, 0.86, 0.96), false)
		wd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		wd.size_flags_vertical = Control.SIZE_EXPAND_FILL
		wv.add_child(wd)
		var wbtn := Button.new()
		wbtn.custom_minimum_size = Vector2(0, 30)
		wbtn.pressed.connect(func():
			if UpgradeState.try_buy_weapon(wk):
				RetroAudio.play_powerup()
			else:
				RetroAudio.play_bump()
			_refresh_hangar()
		)
		wv.add_child(wbtn)
		_weapon_cards.append({ "kind": wk, "cost": int(wspec["cost"]), "panel": wbox, "btn": wbtn })

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 16)
	v.add_child(btn_row)

	var store_btn := Button.new()
	store_btn.text = "CUSTOMIZE SKINS"
	store_btn.custom_minimum_size = Vector2(220, 42)
	CyberUIStyle.style_button(store_btn, CyberUIStyle.GOLD_FILL, CyberUIStyle.GOLD_RIM, 14)
	store_btn.pressed.connect(func(): open_store("hangar"))
	btn_row.add_child(store_btn)

	var back := Button.new()
	back.text = "BACK"
	back.custom_minimum_size = Vector2(200, 42)
	CyberUIStyle.style_button(back, CyberUIStyle.STEEL_FILL, CyberUIStyle.STEEL_RIM, 14)
	back.pressed.connect(show_title)
	btn_row.add_child(back)

func _refresh_hangar() -> void:
	_hangar_vault_lbl.text = "BANKED VAULT: %d CELLS  |  BEST SECTOR: %d" % [UpgradeState.vault_cells, UpgradeState.highest_sector]
	for c in _hangar_cards:
		var k: int = c["kind"]
		var lv := UpgradeState.get_upgrade_level(k)
		var cost := UpgradeState.get_next_cost(k)
		(c["lv"] as Label).text = "LEVEL %d / 3" % lv
		var btn: Button = c["btn"]
		if cost < 0:
			btn.text = "MAXED OUT"
			btn.disabled = true
		else:
			btn.text = "UPGRADE (%d CELLS)" % cost
			btn.disabled = UpgradeState.vault_cells < cost

	for wc in _weapon_cards:
		var wk := int(wc["kind"])
		var cost := int(wc["cost"])
		var pc := wc["panel"] as PanelContainer
		var btn := wc["btn"] as Button
		var unlocked := UpgradeState.is_weapon_unlocked(wk)
		var eq := UpgradeState.equipped_weapon == wk
		if eq:
			btn.text = "EQUIPPED"
			btn.disabled = true
			CyberUIStyle.style_button(btn, CyberUIStyle.GOLD_FILL, CyberUIStyle.GOLD_RIM, 11)
			pc.add_theme_stylebox_override("panel", CyberUIStyle.make_panel_box(Color(0.08, 0.22, 0.26, 0.90), CyberUIStyle.GOLD_RIM, 6, 2))
		elif unlocked:
			btn.text = "EQUIP"
			btn.disabled = false
			CyberUIStyle.style_button(btn, CyberUIStyle.EMERALD_FILL, CyberUIStyle.EMERALD_RIM, 11)
			pc.add_theme_stylebox_override("panel", CyberUIStyle.make_panel_box(CyberUIStyle.TEAL_CARD_FILL, CyberUIStyle.CYAN_BORDER, 6, 2))
		else:
			btn.text = "UNLOCK (%d)" % cost
			btn.disabled = UpgradeState.vault_cells < cost
			CyberUIStyle.style_button(btn, CyberUIStyle.STEEL_FILL, CyberUIStyle.STEEL_RIM, 11)
			pc.add_theme_stylebox_override("panel", CyberUIStyle.make_panel_box(Color(0.04, 0.08, 0.15, 0.78), CyberUIStyle.STEEL_RIM, 6, 1))

func _build_coop_modal() -> void:
	_coop_panel = Control.new()
	_coop_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_coop_panel)
	_coop_panel.add_child(_make_backdrop())
	var card := _make_card(900, 560)
	_coop_panel.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(v)

	v.add_child(CyberUIStyle.make_label("2-PLAYER CO-OP LOBBY", 28, CyberUIStyle.GOLD_RIM, true, HORIZONTAL_ALIGNMENT_CENTER))

	_coop_mode_btn = Button.new()
	_coop_mode_btn.text = "MISSION: SECTOR 1 VAULT RAID (400 COINS)"
	_coop_mode_btn.custom_minimum_size = Vector2(640, 40)
	CyberUIStyle.style_button(_coop_mode_btn, CyberUIStyle.TEAL_CARD_FILL, CyberUIStyle.CYAN_BRIGHT, 14)
	_coop_mode_btn.pressed.connect(func():
		RetroAudio.play_ui_click()
		_coop_endless_selected = not _coop_endless_selected
		_coop_mode_btn.text = "MISSION: ENDLESS CO-OP CHASE (ALL SECTORS)" if _coop_endless_selected else "MISSION: SECTOR 1 VAULT RAID (400 COINS)"
	)
	v.add_child(_coop_mode_btn)

	var local_btn := Button.new()
	local_btn.text = "LOCAL CO-OP (2 PLAYERS • SAME SCREEN)"
	local_btn.custom_minimum_size = Vector2(640, 50)
	CyberUIStyle.style_button(local_btn, CyberUIStyle.EMERALD_FILL, CyberUIStyle.EMERALD_RIM, 17)
	local_btn.pressed.connect(func():
		if _coop_endless_selected:
			start_coop_configured.emit(true)
		else:
			start_local_coop_clicked.emit()
	)
	v.add_child(local_btn)

	v.add_child(CyberUIStyle.make_label("ONLINE / LAN MULTIPLAYER (ENET PORT 7777 OR WEBSOCKET WS://)", 14, CyberUIStyle.CYAN_BRIGHT, true, HORIZONTAL_ALIGNMENT_CENTER))

	var lan_row := HBoxContainer.new()
	lan_row.alignment = BoxContainer.ALIGNMENT_CENTER
	lan_row.add_theme_constant_override("separation", 10)
	v.add_child(lan_row)

	var host_btn := Button.new()
	host_btn.text = "HOST LAN"
	host_btn.custom_minimum_size = Vector2(140, 42)
	CyberUIStyle.style_button(host_btn, CyberUIStyle.STEEL_FILL, CyberUIStyle.STEEL_RIM, 14)
	host_btn.pressed.connect(func(): host_lan_clicked.emit())
	lan_row.add_child(host_btn)

	var host_ws_btn := Button.new()
	host_ws_btn.text = "WS ROOM"
	host_ws_btn.custom_minimum_size = Vector2(130, 42)
	CyberUIStyle.style_button(host_ws_btn, CyberUIStyle.STEEL_FILL, CyberUIStyle.CYAN_BORDER, 14)
	host_ws_btn.pressed.connect(func():
		var ip := _coop_ip_edit.text.strip_edges() if _coop_ip_edit else ""
		if OS.has_feature("web") or ip.begins_with("ws://") or ip.begins_with("wss://"):
			if ip == "":
				ip = "ws://127.0.0.1:7778/cyber-room"
				if _coop_ip_edit:
					_coop_ip_edit.text = ip
			join_ws_clicked.emit(ip)
		else:
			host_ws_clicked.emit()
	)
	lan_row.add_child(host_ws_btn)

	_coop_ip_edit = LineEdit.new()
	_coop_ip_edit.placeholder_text = "IP or ws://host:7778/room"
	_coop_ip_edit.custom_minimum_size = Vector2(270, 42)
	lan_row.add_child(_coop_ip_edit)

	var join_btn := Button.new()
	join_btn.text = "JOIN"
	join_btn.custom_minimum_size = Vector2(140, 42)
	CyberUIStyle.style_button(join_btn, CyberUIStyle.STEEL_FILL, CyberUIStyle.STEEL_RIM, 14)
	join_btn.pressed.connect(func():
		var ip := _coop_ip_edit.text.strip_edges()
		if ip == "": ip = "127.0.0.1"
		if ip.begins_with("ws://") or ip.begins_with("wss://"):
			join_ws_clicked.emit(ip)
		else:
			join_lan_clicked.emit(ip)
	)
	lan_row.add_child(join_btn)

	_coop_status_lbl = CyberUIStyle.make_label("IDLE — HOST OR JOIN LAN / WS, OR LAUNCH LOCAL CO-OP", 14, Color(0.85, 0.94, 1.0), false, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(_coop_status_lbl)

	_coop_launch_btn = Button.new()
	_coop_launch_btn.text = "LAUNCH 2P ONLINE MATCH"
	_coop_launch_btn.custom_minimum_size = Vector2(320, 46)
	_coop_launch_btn.visible = false
	CyberUIStyle.style_button(_coop_launch_btn, CyberUIStyle.GOLD_FILL, CyberUIStyle.GOLD_RIM, 15)
	_coop_launch_btn.pressed.connect(func():
		if _coop_endless_selected:
			launch_online_configured.emit(true)
		else:
			launch_online_clicked.emit()
	)
	v.add_child(_coop_launch_btn)

	var back := Button.new()
	back.text = "BACK"
	back.custom_minimum_size = Vector2(200, 42)
	CyberUIStyle.style_button(back, CyberUIStyle.TEAL_CARD_FILL, CyberUIStyle.CYAN_BORDER, 15)
	back.pressed.connect(show_title)
	v.add_child(back)

func _build_pause_modal() -> void:
	_pause_panel = Control.new()
	_pause_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_pause_panel)
	_pause_panel.add_child(_make_backdrop())
	var card := _make_card(640, 386)
	_pause_panel.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(v)

	v.add_child(CyberUIStyle.make_label("SYSTEM PAUSED", 30, CyberUIStyle.CYAN_BRIGHT, true, HORIZONTAL_ALIGNMENT_CENTER))
	_pause_hint_lbl = CyberUIStyle.make_label("", 13, Color(0.75, 0.86, 0.96), false, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(_pause_hint_lbl)

	for spec in [
		["RESUME", CyberUIStyle.EMERALD_FILL, CyberUIStyle.EMERALD_RIM, func(): resume_clicked.emit()],
		["RESTART", CyberUIStyle.STEEL_FILL, CyberUIStyle.STEEL_RIM, func(): restart_clicked.emit()],
		["SETTINGS", CyberUIStyle.TEAL_CARD_FILL, CyberUIStyle.CYAN_BORDER, func(): _refresh_settings(); _pause_panel.visible = false; _settings_panel.visible = true],
		["MAIN MENU", CyberUIStyle.CRIMSON_FILL, CyberUIStyle.CRIMSON_RIM, func(): main_menu_clicked.emit()],
	]:
		var b := Button.new()
		b.text = spec[0]
		b.custom_minimum_size = Vector2(280, 44)
		CyberUIStyle.style_button(b, spec[1], spec[2], 16)
		b.pressed.connect(spec[3])
		v.add_child(b)

func _build_settings_modal() -> void:
	_settings_panel = Control.new()
	_settings_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_settings_panel)
	_settings_panel.add_child(_make_backdrop())
	var card := _make_card(680, 560)
	_settings_panel.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(v)

	v.add_child(CyberUIStyle.make_label("SETTINGS", 28, CyberUIStyle.CYAN_BRIGHT, true, HORIZONTAL_ALIGNMENT_CENTER))

	var gfx_b := Button.new()
	gfx_b.text = "GRAPHICS SETTINGS"
	gfx_b.custom_minimum_size = Vector2(360, 44)
	CyberUIStyle.style_button(gfx_b, CyberUIStyle.TEAL_CARD_FILL, CyberUIStyle.CYAN_BRIGHT, 15)
	gfx_b.pressed.connect(func():
		RetroAudio.play_ui_click()
		open_graphics_settings()
	)
	v.add_child(gfx_b)

	_music_btn = Button.new(); _music_btn.custom_minimum_size = Vector2(360, 44)
	CyberUIStyle.style_button(_music_btn, CyberUIStyle.STEEL_FILL, CyberUIStyle.STEEL_RIM, 15)
	_music_btn.pressed.connect(func():
		var steps := [1.0, 0.75, 0.50, 0.25, 0.0]
		var idx := 0
		for i in steps.size():
			if absf(UpgradeState.music_volume - steps[i]) < 0.08: idx = i; break
		UpgradeState.music_volume = steps[(idx + 1) % steps.size()]
		UpgradeState.save_all()
		_refresh_settings()
	)
	v.add_child(_music_btn)

	_sfx_btn = Button.new(); _sfx_btn.custom_minimum_size = Vector2(360, 44)
	CyberUIStyle.style_button(_sfx_btn, CyberUIStyle.STEEL_FILL, CyberUIStyle.STEEL_RIM, 15)
	_sfx_btn.pressed.connect(func():
		var steps := [1.0, 0.75, 0.50, 0.25, 0.0]
		var idx := 0
		for i in steps.size():
			if absf(UpgradeState.sfx_volume - steps[i]) < 0.08: idx = i; break
		UpgradeState.sfx_volume = steps[(idx + 1) % steps.size()]
		UpgradeState.save_all()
		_refresh_settings()
		RetroAudio.play_ui_click()
	)
	v.add_child(_sfx_btn)

	_touch_btn = Button.new(); _touch_btn.custom_minimum_size = Vector2(360, 44)
	CyberUIStyle.style_button(_touch_btn, CyberUIStyle.TEAL_CARD_FILL, CyberUIStyle.CYAN_BRIGHT, 15)
	_touch_btn.pressed.connect(func():
		RetroAudio.play_ui_click()
		open_touch_settings()
	)
	v.add_child(_touch_btn)

	var keys_b := Button.new(); keys_b.text = "KEYBOARD & GAMEPAD KEYBINDS"; keys_b.custom_minimum_size = Vector2(360, 44)
	CyberUIStyle.style_button(keys_b, CyberUIStyle.TEAL_CARD_FILL, CyberUIStyle.CYAN_BRIGHT, 15)
	keys_b.pressed.connect(func():
		RetroAudio.play_ui_click()
		open_input_settings()
	)
	v.add_child(keys_b)

	var train_b := Button.new(); train_b.text = "REPLAY TRAINING PROTOCOL"; train_b.custom_minimum_size = Vector2(360, 44)
	CyberUIStyle.style_button(train_b, CyberUIStyle.TEAL_CARD_FILL, CyberUIStyle.CYAN_BORDER, 15)
	train_b.pressed.connect(func(): start_training_clicked.emit())
	v.add_child(train_b)

	var intro_b := Button.new(); intro_b.text = "REPLAY OPENING INTRO"; intro_b.custom_minimum_size = Vector2(360, 44)
	CyberUIStyle.style_button(intro_b, CyberUIStyle.TEAL_CARD_FILL, CyberUIStyle.CYAN_BORDER, 15)
	intro_b.pressed.connect(func(): replay_intro_clicked.emit())
	v.add_child(intro_b)

	var back := Button.new(); back.text = "BACK"; back.custom_minimum_size = Vector2(200, 42)
	CyberUIStyle.style_button(back, CyberUIStyle.EMERALD_FILL, CyberUIStyle.EMERALD_RIM, 15)
	back.pressed.connect(func():
		_settings_panel.visible = false
		if get_tree().paused: _pause_panel.visible = true
		else: _title_panel.visible = true
	)
	v.add_child(back)

func _close_settings_submodal() -> void:
	if _settings_sub_return == "title" and _title_panel:
		_title_panel.visible = true
	elif _settings_sub_return == "pause" and _pause_panel:
		_pause_panel.visible = true
	elif _settings_panel:
		_refresh_settings()
		_settings_panel.visible = true

func _build_graphics_modal() -> void:
	_graphics_panel = GraphicsMenuPanel.new()
	_graphics_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_graphics_panel.closed.connect(_close_settings_submodal)
	add_child(_graphics_panel)

func _build_touch_modal() -> void:
	_touch_panel = TouchSettingsPanel.new()
	_touch_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_touch_panel.closed.connect(_close_settings_submodal)
	_touch_panel.customize_layout_requested.connect(func():
		customize_touch_layout_requested.emit()
	)
	add_child(_touch_panel)

func _build_input_modal() -> void:
	_input_panel = InputRemapPanel.new()
	_input_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_input_panel.closed.connect(_close_settings_submodal)
	add_child(_input_panel)

func _build_mission_modal() -> void:
	_mission_panel = MissionSelectPanel.new()
	_mission_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mission_panel.closed.connect(show_title)
	_mission_panel.launch_endless_requested.connect(func(sec: int, mut: int):
		start_endless_configured.emit(sec, mut)
	)
	_mission_panel.launch_boss_rush_requested.connect(func(mut: int):
		start_boss_rush_clicked.emit(mut)
	)
	_mission_panel.launch_daily_requested.connect(func():
		start_daily_clicked.emit()
	)
	add_child(_mission_panel)

func _build_codex_modal() -> void:
	_codex_panel = CodexPanel.new()
	_codex_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_codex_panel.closed.connect(show_title)
	add_child(_codex_panel)

func _build_achievements_modal() -> void:
	_achievements_panel = AchievementsPanel.new()
	_achievements_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_achievements_panel.closed.connect(show_title)
	add_child(_achievements_panel)

func _build_store_modal() -> void:
	_store_panel = VehicleStorePanel.new()
	_store_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_store_panel.closed.connect(func():
		if _store_return_target == "hangar" and _hangar_panel:
			_refresh_hangar()
			_hangar_panel.visible = true
		else:
			show_title()
	)
	add_child(_store_panel)

func _refresh_settings() -> void:
	_music_btn.text = "MUSIC VOLUME: %d%%" % int(round(UpgradeState.music_volume * 100.0))
	_sfx_btn.text = "SFX VOLUME: %d%%" % int(round(UpgradeState.sfx_volume * 100.0))
	_touch_btn.text = "TOUCH & MOBILE: %s (%s)" % [TouchControlsConfig.get_enabled_label(), TouchControlsConfig.get_preset_label()]

func _build_credits_modal() -> void:
	_credits_panel = Control.new()
	_credits_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_credits_panel)
	_credits_panel.add_child(_make_backdrop())
	var card := _make_card(720, 400)
	_credits_panel.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(v)
	v.add_child(CyberUIStyle.make_label("CYBER-MECH RUN // GODOT 4 PORT", 26, CyberUIStyle.CYAN_BRIGHT, true, HORIZONTAL_ALIGNMENT_CENTER))
	var txt := CyberUIStyle.make_label("Original Game & Blender 3D Assets: Cyber-Mech-Run\nBuilt in Godot 4 with Jolt Physics, GLB Rigs, Shaders, Endless Story Run, Training Bay & LAN 2P Co-Op.", 16, Color(0.9, 0.96, 1.0), false, HORIZONTAL_ALIGNMENT_CENTER)
	txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(txt)
	var back := Button.new(); back.text = "BACK"; back.custom_minimum_size = Vector2(200, 44)
	CyberUIStyle.style_button(back, CyberUIStyle.STEEL_FILL, CyberUIStyle.STEEL_RIM, 15)
	back.pressed.connect(show_title)
	v.add_child(back)

func _build_tutorial_offer_modal() -> void:
	_tutorial_offer_panel = Control.new()
	_tutorial_offer_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_tutorial_offer_panel)
	_tutorial_offer_panel.add_child(_make_backdrop())
	var card := _make_card(680, 300)
	_tutorial_offer_panel.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(v)
	v.add_child(CyberUIStyle.make_label("MECHA-01 TRAINING PROTOCOL", 24, CyberUIStyle.CYAN_BRIGHT, true, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(CyberUIStyle.make_label("Recommended for first deployment: learn Drive & Dash, Plasma Aim, Evolution & Vault Extraction.", 15, Color(0.88, 0.94, 1.0), false, HORIZONTAL_ALIGNMENT_CENTER))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	v.add_child(row)
	var b1 := Button.new(); b1.text = "START TRAINING"; b1.custom_minimum_size = Vector2(220, 46)
	CyberUIStyle.style_button(b1, CyberUIStyle.EMERALD_FILL, CyberUIStyle.EMERALD_RIM, 15)
	b1.pressed.connect(func(): start_training_clicked.emit())
	row.add_child(b1)
	var b2 := Button.new(); b2.text = "SKIP TO BATTLE"; b2.custom_minimum_size = Vector2(220, 46)
	CyberUIStyle.style_button(b2, CyberUIStyle.STEEL_FILL, CyberUIStyle.STEEL_RIM, 15)
	b2.pressed.connect(func(): UpgradeState.mark_tutorial_completed(); start_endless_clicked.emit())
	row.add_child(b2)

func _build_end_modal() -> void:
	_end_panel = Control.new()
	_end_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_end_panel)
	_end_panel.add_child(_make_backdrop())
	var card := _make_card(840, 470)
	_end_panel.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(v)

	_end_title_lbl = CyberUIStyle.make_label("SYSTEM OFFLINE", 36, CyberUIStyle.CRIMSON_RIM, true, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(_end_title_lbl)
	_end_mode_lbl = CyberUIStyle.make_label("", 13, CyberUIStyle.CYAN_BRIGHT, true, HORIZONTAL_ALIGNMENT_CENTER)
	_end_mode_lbl.visible = false
	v.add_child(_end_mode_lbl)
	_end_summary_lbl = CyberUIStyle.make_label("", 17, Color(0.92, 0.97, 1.0), true, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(_end_summary_lbl)

	_end_revive_btn = Button.new(); _end_revive_btn.custom_minimum_size = Vector2(430, 56)
	CyberUIStyle.style_button(_end_revive_btn, CyberUIStyle.GOLD_FILL, CyberUIStyle.GOLD_RIM, 18)
	_end_revive_btn.pressed.connect(func(): revive_clicked.emit())
	v.add_child(_end_revive_btn)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	v.add_child(row)
	var bh := Button.new(); bh.text = "HANGAR"; bh.custom_minimum_size = Vector2(200, 48)
	CyberUIStyle.style_button(bh, CyberUIStyle.TEAL_CARD_FILL, CyberUIStyle.CYAN_BORDER, 16)
	bh.pressed.connect(func(): _refresh_hangar(); _end_panel.visible = false; _hangar_panel.visible = true)
	row.add_child(bh)
	var br := Button.new(); br.text = "REDEPLOY"; br.custom_minimum_size = Vector2(200, 48)
	CyberUIStyle.style_button(br, CyberUIStyle.EMERALD_FILL, CyberUIStyle.EMERALD_RIM, 16)
	br.pressed.connect(func(): restart_clicked.emit())
	row.add_child(br)
	var bm := Button.new(); bm.text = "MAIN MENU"; bm.custom_minimum_size = Vector2(200, 48)
	CyberUIStyle.style_button(bm, CyberUIStyle.STEEL_FILL, CyberUIStyle.STEEL_RIM, 16)
	bm.pressed.connect(func(): main_menu_clicked.emit())
	row.add_child(bm)
