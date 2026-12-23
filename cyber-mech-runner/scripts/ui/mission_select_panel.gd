class_name MissionSelectPanel
extends Control

signal closed
signal launch_endless_requested(sector: int, mutator: int)
signal launch_boss_rush_requested(mutator: int)
signal launch_daily_requested

const SECTOR_INFOS: Array[Dictionary] = [
	{ "sec": 1, "name": "NEON OUTSKIRTS", "boss": "APEX LASER-MECH", "sub": "Shattered freeway perimeter & security laser grids." },
	{ "sec": 2, "name": "SHIELD FOUNDRY", "boss": "AEGIS SKY-LANCER", "sub": "Smelting gantries & aerial interceptor drones." },
	{ "sec": 3, "name": "PLASMA REACTOR", "boss": "CRIMSON WYRM", "sub": "High-voltage coil canyons & wyrm pursuit." },
	{ "sec": 4, "name": "ORBITAL GAUNTLET", "boss": "VOID HARVESTER", "sub": "Stratospheric platforms, snipers & stalkers." },
	{ "sec": 5, "name": "TITAN CITADEL", "boss": "MEGA-WARDEN", "sub": "AEGIS core stronghold -> Loop 2 Junk Colossus at 3000m!" },
]

var _selected_mutator: int = RunModesConfig.Mutator.NONE
var _mut_btns: Array[Button] = []
var _mut_desc_lbl: Label
var _sector_cards: Array[Dictionary] = []
var _boss_rush_sub_lbl: Label
var _daily_sub_lbl: Label

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	visible = false

func open_menu() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	refresh_ui()
	visible = true

func close_menu() -> void:
	visible = false
	closed.emit()

func select_mutator(mut_id: int) -> void:
	_selected_mutator = mut_id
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
	card.custom_minimum_size = Vector2(1060, 610)
	card.add_theme_stylebox_override("panel", CyberUIStyle.make_panel_box(Color(0.03, 0.06, 0.14, 0.94), CyberUIStyle.CYAN_BORDER, 10, 2))
	center.add_child(card)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 10)
	card.add_child(root_v)

	# Header
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	root_v.add_child(hdr)
	var tb := VBoxContainer.new()
	tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tb.add_theme_constant_override("separation", 2)
	hdr.add_child(tb)
	tb.add_child(CyberUIStyle.make_label("MISSION COMMAND // SECTORS, BOSS RUSH & DAILY RUN", 22, CyberUIStyle.CYAN_BRIGHT, true))
	tb.add_child(CyberUIStyle.make_label("SELECT STARTING SECTOR, ACTIVE MUTATOR, OR SPECIAL GAUNTLET OPERATION", 12, Color(0.75, 0.88, 0.98), false))

	var back_btn := Button.new()
	back_btn.text = "BACK"
	back_btn.custom_minimum_size = Vector2(120, 40)
	CyberUIStyle.style_button(back_btn, CyberUIStyle.STEEL_FILL, CyberUIStyle.STEEL_RIM, 14)
	back_btn.pressed.connect(func():
		RetroAudio.play_ui_click()
		close_menu()
	)
	hdr.add_child(back_btn)

	# Mutator bar
	var mut_panel := PanelContainer.new()
	mut_panel.add_theme_stylebox_override("panel", CyberUIStyle.make_panel_box(Color(0.04, 0.08, 0.17, 0.85), CyberUIStyle.CYAN_BORDER, 8, 1))
	root_v.add_child(mut_panel)
	var mut_v := VBoxContainer.new()
	mut_v.add_theme_constant_override("separation", 6)
	mut_panel.add_child(mut_v)

	var mut_row := HBoxContainer.new()
	mut_row.add_theme_constant_override("separation", 8)
	mut_v.add_child(mut_row)
	mut_row.add_child(CyberUIStyle.make_label("RUN MUTATOR:", 13, CyberUIStyle.GOLD_RIM, true))
	_mut_btns.clear()
	for spec in RunModesConfig.MUTATOR_SPECS:
		var mid := int(spec["id"])
		var mb := Button.new()
		mb.text = str(spec["name"])
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mb.custom_minimum_size = Vector2(0, 32)
		mb.pressed.connect(func():
			RetroAudio.play_ui_click()
			select_mutator(mid)
		)
		mut_row.add_child(mb)
		_mut_btns.append(mb)
	_mut_desc_lbl = CyberUIStyle.make_label("", 12, Color(0.84, 0.94, 1.0), false)
	mut_v.add_child(_mut_desc_lbl)

	# Sector Select Grid (5 cards)
	root_v.add_child(CyberUIStyle.make_label("SECTOR DEPLOYMENT (UNLOCKED BY PROGRESS)", 13, CyberUIStyle.CYAN_BRIGHT, true))
	var sec_grid := HBoxContainer.new()
	sec_grid.add_theme_constant_override("separation", 10)
	sec_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_v.add_child(sec_grid)

	_sector_cards.clear()
	for info in SECTOR_INFOS:
		var snum := int(info["sec"])
		var pc := PanelContainer.new()
		pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pc.add_theme_stylebox_override("panel", CyberUIStyle.make_panel_box(CyberUIStyle.TEAL_CARD_FILL, CyberUIStyle.CYAN_BORDER, 8, 2))
		sec_grid.add_child(pc)

		var sv := VBoxContainer.new()
		sv.add_theme_constant_override("separation", 6)
		pc.add_child(sv)
		sv.add_child(CyberUIStyle.make_label("SECTOR 0%d" % snum, 12, CyberUIStyle.CYAN_BRIGHT, true))
		sv.add_child(CyberUIStyle.make_label(str(info["name"]), 15, Color.WHITE, true))
		var b_lbl := CyberUIStyle.make_label("BOSS: " + str(info["boss"]), 11, CyberUIStyle.GOLD_RIM, true)
		sv.add_child(b_lbl)
		var d_lbl := CyberUIStyle.make_label(str(info["sub"]), 11, Color(0.76, 0.86, 0.96), false)
		d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sv.add_child(d_lbl)

		var btn := Button.new()
		btn.text = "DEPLOY"
		btn.custom_minimum_size = Vector2(0, 38)
		btn.pressed.connect(func():
			RetroAudio.play_ui_click()
			visible = false
			launch_endless_requested.emit(snum, _selected_mutator)
		)
		sv.add_child(btn)
		_sector_cards.append({ "sec": snum, "panel": pc, "btn": btn })

	# Special Operations Row: Boss Rush + Daily Overdrive
	var spec_row := HBoxContainer.new()
	spec_row.add_theme_constant_override("separation", 14)
	root_v.add_child(spec_row)

	var br_card := PanelContainer.new()
	br_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	br_card.custom_minimum_size = Vector2(0, 138)
	br_card.add_theme_stylebox_override("panel", CyberUIStyle.make_panel_box(Color(0.16, 0.05, 0.09, 0.85), CyberUIStyle.CRIMSON_RIM, 8, 2))
	spec_row.add_child(br_card)
	var br_h := HBoxContainer.new()
	br_h.add_theme_constant_override("separation", 12)
	br_card.add_child(br_h)
	var br_v := VBoxContainer.new()
	br_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	br_v.add_theme_constant_override("separation", 4)
	br_h.add_child(br_v)
	br_v.add_child(CyberUIStyle.make_label("OPERATION // BOSS RUSH (6-BOSS GAUNTLET)", 16, CyberUIStyle.CRIMSON_RIM, true))
	_boss_rush_sub_lbl = CyberUIStyle.make_label("", 12, Color(0.92, 0.90, 0.96), false)
	_boss_rush_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	br_v.add_child(_boss_rush_sub_lbl)
	var br_btn := Button.new()
	br_btn.text = "START BOSS RUSH"
	br_btn.custom_minimum_size = Vector2(180, 48)
	CyberUIStyle.style_button(br_btn, CyberUIStyle.CRIMSON_FILL, CyberUIStyle.CRIMSON_RIM, 14)
	br_btn.pressed.connect(func():
		RetroAudio.play_ui_click()
		visible = false
		launch_boss_rush_requested.emit(_selected_mutator)
	)
	br_h.add_child(br_btn)

	var dy_card := PanelContainer.new()
	dy_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dy_card.custom_minimum_size = Vector2(0, 138)
	dy_card.add_theme_stylebox_override("panel", CyberUIStyle.make_panel_box(Color(0.14, 0.11, 0.03, 0.88), CyberUIStyle.GOLD_RIM, 8, 2))
	spec_row.add_child(dy_card)
	var dy_h := HBoxContainer.new()
	dy_h.add_theme_constant_override("separation", 12)
	dy_card.add_child(dy_h)
	var dy_v := VBoxContainer.new()
	dy_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dy_v.add_theme_constant_override("separation", 4)
	dy_h.add_child(dy_v)
	dy_v.add_child(CyberUIStyle.make_label("OPERATION // DAILY OVERDRIVE SEED", 16, CyberUIStyle.GOLD_RIM, true))
	_daily_sub_lbl = CyberUIStyle.make_label("", 12, Color(0.94, 0.95, 0.98), false)
	_daily_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dy_v.add_child(_daily_sub_lbl)
	var dy_btn := Button.new()
	dy_btn.text = "LAUNCH DAILY"
	dy_btn.custom_minimum_size = Vector2(180, 48)
	CyberUIStyle.style_button(dy_btn, CyberUIStyle.GOLD_FILL, CyberUIStyle.GOLD_RIM, 14)
	dy_btn.pressed.connect(func():
		RetroAudio.play_ui_click()
		visible = false
		launch_daily_requested.emit()
	)
	dy_h.add_child(dy_btn)

func refresh_ui() -> void:
	for i in _mut_btns.size():
		var spec := RunModesConfig.MUTATOR_SPECS[i]
		var active := int(spec["id"]) == _selected_mutator
		if active:
			CyberUIStyle.style_button(_mut_btns[i], CyberUIStyle.GOLD_FILL, CyberUIStyle.GOLD_RIM, 11)
		else:
			CyberUIStyle.style_button(_mut_btns[i], CyberUIStyle.STEEL_FILL, CyberUIStyle.STEEL_RIM, 11)
	var mspec := RunModesConfig.get_mutator_spec(_selected_mutator)
	_mut_desc_lbl.text = "%s — %s" % [str(mspec["short"]), str(mspec["desc"])]

	var unlocked_max := maxi(1, UpgradeState.highest_sector)
	for c in _sector_cards:
		var snum := int(c["sec"])
		var btn := c["btn"] as Button
		var pc := c["panel"] as PanelContainer
		var ok := snum <= unlocked_max
		btn.disabled = not ok
		if ok:
			btn.text = "DEPLOY SEC 0%d" % snum
			CyberUIStyle.style_button(btn, CyberUIStyle.EMERALD_FILL, CyberUIStyle.EMERALD_RIM, 13)
			pc.add_theme_stylebox_override("panel", CyberUIStyle.make_panel_box(CyberUIStyle.TEAL_CARD_FILL, CyberUIStyle.CYAN_BORDER, 8, 2))
		else:
			btn.text = "LOCKED (REACH S%d)" % snum
			CyberUIStyle.style_button(btn, CyberUIStyle.STEEL_FILL, CyberUIStyle.STEEL_RIM, 11)
			pc.add_theme_stylebox_override("panel", CyberUIStyle.make_panel_box(Color(0.04, 0.06, 0.11, 0.65), CyberUIStyle.STEEL_RIM, 8, 1))

	var best_t := UpgradeState.boss_rush_best_time
	var t_txt := ("BEST TIME: %.1fs  •  WINS: %d" % [best_t, UpgradeState.boss_rush_wins]) if best_t > 0.0 else "NO CLEAR RECORD YET"
	_boss_rush_sub_lbl.text = "Conquer all 6 bosses back-to-back ending with Junk Colossus!\n%s" % t_txt

	var dinfo := RunModesConfig.get_daily_seed_info()
	var today_rec := "TODAY BEST: --"
	if UpgradeState.daily_best_date == str(dinfo["date_str"]):
		today_rec = "TODAY BEST: %dm  •  SCORE %06d" % [UpgradeState.daily_best_distance, UpgradeState.daily_best_score]
	_daily_sub_lbl.text = "DATE %s • SECTOR 0%d • MUTATOR: %s\n%s" % [
		str(dinfo["date_str"]), int(dinfo["sector"]), str(dinfo["mutator_name"]), today_rec
	]
