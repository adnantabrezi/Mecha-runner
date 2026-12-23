class_name AchievementsPanel
extends Control

signal closed

var _stats_lbl: Label
var _cards: Array[Dictionary] = []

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

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = CyberUIStyle.BACKDROP_SCRIM
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(1020, 600)
	card.add_theme_stylebox_override("panel", CyberUIStyle.make_panel_box(Color(0.03, 0.06, 0.14, 0.94), CyberUIStyle.GOLD_RIM, 10, 2))
	center.add_child(card)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 10)
	card.add_child(root_v)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	root_v.add_child(hdr)
	var tb := VBoxContainer.new()
	tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tb.add_theme_constant_override("separation", 2)
	hdr.add_child(tb)
	tb.add_child(CyberUIStyle.make_label("CAREER TELEMETRY & MILESTONES", 24, CyberUIStyle.GOLD_RIM, true))
	tb.add_child(CyberUIStyle.make_label("COMPLETE FIELD OPERATIONS TO EARN BONUS VAULT ENERGY CELLS", 12, Color(0.76, 0.88, 0.98), false))

	var back_btn := Button.new()
	back_btn.text = "BACK"
	back_btn.custom_minimum_size = Vector2(120, 40)
	CyberUIStyle.style_button(back_btn, CyberUIStyle.STEEL_FILL, CyberUIStyle.STEEL_RIM, 14)
	back_btn.pressed.connect(func():
		RetroAudio.play_ui_click()
		close_menu()
	)
	hdr.add_child(back_btn)

	var stats_box := PanelContainer.new()
	stats_box.add_theme_stylebox_override("panel", CyberUIStyle.make_panel_box(CyberUIStyle.TEAL_CARD_FILL, CyberUIStyle.CYAN_BORDER, 8, 1))
	root_v.add_child(stats_box)
	_stats_lbl = CyberUIStyle.make_label("", 13, Color(0.92, 0.97, 1.0), true, HORIZONTAL_ALIGNMENT_CENTER)
	stats_box.add_child(_stats_lbl)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_v.add_child(scroll)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(grid)

	_cards.clear()
	for ach in AchievementsCatalog.CATALOG:
		var aid := str(ach["id"])
		var box := PanelContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.custom_minimum_size = Vector2(0, 82)
		grid.add_child(box)

		var hv := HBoxContainer.new()
		hv.add_theme_constant_override("separation", 10)
		box.add_child(hv)

		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_theme_constant_override("separation", 3)
		hv.add_child(tv)
		var t_lbl := CyberUIStyle.make_label(str(ach["title"]), 15, Color.WHITE, true)
		var d_lbl := CyberUIStyle.make_label(str(ach["desc"]), 12, Color(0.78, 0.88, 0.96), false)
		d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tv.add_child(t_lbl)
		tv.add_child(d_lbl)

		var badge := CyberUIStyle.make_label("+%d CELLS" % int(ach["reward"]), 13, CyberUIStyle.GOLD_RIM, true, HORIZONTAL_ALIGNMENT_RIGHT)
		badge.custom_minimum_size = Vector2(140, 0)
		hv.add_child(badge)

		_cards.append({ "id": aid, "reward": int(ach["reward"]), "panel": box, "title": t_lbl, "badge": badge })

func refresh_ui() -> void:
	UpgradeState.check_achievements()
	var br_str := ("%.1fs" % UpgradeState.boss_rush_best_time) if UpgradeState.boss_rush_best_time > 0.0 else "--"
	_stats_lbl.text = "KILLS: %d   •   BOSSES: %d   •   SHATTERS: %d   •   MAX COMBO: %d   •   TOTAL DIST: %dm\nCO-OP WINS: %d   •   BOSS RUSH WINS: %d (BEST %s)   •   MILESTONES: %d / %d" % [
		UpgradeState.total_kills,
		UpgradeState.total_bosses_defeated,
		UpgradeState.total_shield_shatters,
		UpgradeState.max_combo_ever,
		UpgradeState.total_distance,
		UpgradeState.coop_wins,
		UpgradeState.boss_rush_wins,
		br_str,
		UpgradeState.unlocked_achievements.size(),
		AchievementsCatalog.CATALOG.size(),
	]

	for c in _cards:
		var aid := str(c["id"])
		var ok := UpgradeState.is_achievement_unlocked(aid)
		var pc := c["panel"] as PanelContainer
		var badge := c["badge"] as Label
		var tl := c["title"] as Label
		if ok:
			pc.add_theme_stylebox_override("panel", CyberUIStyle.make_panel_box(Color(0.06, 0.18, 0.14, 0.88), CyberUIStyle.EMERALD_RIM, 8, 2))
			tl.add_theme_color_override("font_color", CyberUIStyle.EMERALD_RIM)
			badge.text = "UNLOCKED (+%d)" % int(c["reward"])
			badge.add_theme_color_override("font_color", CyberUIStyle.EMERALD_RIM)
		else:
			pc.add_theme_stylebox_override("panel", CyberUIStyle.make_panel_box(Color(0.04, 0.06, 0.12, 0.75), CyberUIStyle.STEEL_RIM, 8, 1))
			tl.add_theme_color_override("font_color", Color.WHITE)
			badge.text = "REWARD +%d CELLS" % int(c["reward"])
			badge.add_theme_color_override("font_color", CyberUIStyle.GOLD_RIM)
