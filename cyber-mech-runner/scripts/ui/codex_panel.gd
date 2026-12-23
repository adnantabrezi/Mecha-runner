class_name CodexPanel
extends Control

signal closed

const ENTRIES: Array[Dictionary] = [
	{
		"cat": "boss", "id": "laser_mecha", "name": "APEX LASER-MECH", "model": "LaserMechaBoss",
		"scale": 0.44, "cam_y": 1.6, "cam_z": 4.4, "target_y": 1.2,
		"stats": "SECTOR 1 BOSS  •  HP 150 (300 CO-OP)",
		"lore": "Heavy bipedal perimeter guardian wielding swept plasma beams and seismic shock-leaps.",
		"tactic": "TACTIC: Jump over its horizontal sweeping beam and punish its DISABLED knee-down phases with headshots or stomps!",
	},
	{
		"cat": "boss", "id": "sky_lancer", "name": "AEGIS SKY-LANCER", "model": "AegisSkyLancerBoss",
		"scale": 0.48, "cam_y": 1.8, "cam_z": 4.8, "target_y": 1.3,
		"stats": "SECTOR 2 BOSS  •  HP 180 (320 CO-OP)",
		"lore": "Supersonic gunship-mech dominating Shield Foundry airspace with carpet bombs and dive-lances.",
		"tactic": "TACTIC: Use wing JumpPads and BoostRings to match its altitude and catch its hover recovery windows.",
	},
	{
		"cat": "boss", "id": "crimson_wyrm", "name": "CRIMSON WYRM", "model": "CrimsonWyrmBoss",
		"scale": 0.45, "cam_y": 1.9, "cam_z": 5.5, "target_y": 1.35,
		"stats": "SECTOR 3 BOSS  •  HP 220 (380 CO-OP)",
		"lore": "Articulated plasma serpent defending the Reactor Core with coiled dashes and thermal volleys.",
		"tactic": "TACTIC: Watch its coil telegraph before horizontal lunges; aim for the glowing head crest for bonus damage.",
	},
	{
		"cat": "boss", "id": "void_harvester", "name": "AEGIS VOID HARVESTER", "model": "VoidHarvesterBoss",
		"scale": 0.62, "cam_y": 2.2, "cam_z": 5.8, "target_y": 1.75,
		"stats": "SECTOR 4 BOSS  •  HP 260 (440 CO-OP)",
		"lore": "Orbital biomech stalker utilizing phase-displacement warps, blade sweeps, and scorpion tail cannons.",
		"tactic": "TACTIC: Aim upward at its Head Crit Core and dash out of warp-ring drop zones before impact.",
	},
	{
		"cat": "boss", "id": "mega_warden", "name": "MEGA-WARDEN", "model": "MegaWardenBoss",
		"scale": 0.72, "cam_y": 1.9, "cam_z": 5.0, "target_y": 1.3,
		"stats": "SECTOR 5 BOSS  •  HP 160+ (275+ CO-OP)",
		"lore": "Quad-legged Titan Citadel walker armed with dual turrets, citadel beams, and seismic slams.",
		"tactic": "TACTIC: Stay mobile across aerial rings during Citadel Beam charges and watch leap-zone rings.",
	},
	{
		"cat": "boss", "id": "junk_colossus", "name": "JUNK COLOSSUS", "model": "JunkColossusBoss",
		"scale": 0.85, "cam_y": 1.85, "cam_z": 5.2, "target_y": 1.4,
		"stats": "LOOP 2+ / BOSS RUSH #6  •  HP 280 (480 CO-OP)",
		"lore": "Salvaged industrial juggernaut fused from wrecked war-mechs, firing scrap mortars and magnet beams.",
		"tactic": "TACTIC: Aim for its head crit core, jump over low Magnet Beams, and brace for double Seismic Crushes below 50% HP!",
	},
	{
		"cat": "enemy", "id": "crawler", "name": "CRAWLER DRONE", "model": "CrawlerDrone",
		"scale": 1.15, "cam_y": 0.9, "cam_z": 2.6, "target_y": 0.45,
		"stats": "STANDARD GROUND  •  HP 1  •  STOMPABLE",
		"lore": "Autonomous patrol drone sweeping highway lanes in tight formations.",
		"tactic": "TACTIC: Stomp from above, Combat Dash through it, or drop it with a single plasma bolt.",
	},
	{
		"cat": "enemy", "id": "shieldbot", "name": "SHIELD BOT", "model": "ShieldBot",
		"scale": 1.10, "cam_y": 0.95, "cam_z": 2.7, "target_y": 0.50,
		"stats": "ARMORED PATROL  •  HP 2  •  SHELL SLIDE",
		"lore": "Reinforced trooper unit that retracts into a sliding ricochet pod when stomped.",
		"tactic": "TACTIC: Stomp once to launch its sliding shell into nearby squads, or shred it with Rail Lance.",
	},
	{
		"cat": "enemy", "id": "spiny", "name": "SHOCK MINE-BOT", "model": "MineBot",
		"scale": 1.10, "cam_y": 0.95, "cam_z": 2.7, "target_y": 0.50,
		"stats": "HAZARD UNIT  •  HP 2  •  NON-STOMPABLE",
		"lore": "Electrified spiked walker designed to punish careless aerial landings.",
		"tactic": "TACTIC: Never stomp from above—destroy from range with plasma bolts or dash straight through!",
	},
	{
		"cat": "enemy", "id": "flyer", "name": "HUNTER DRONE", "model": "HunterDrone",
		"scale": 1.15, "cam_y": 1.0, "cam_z": 2.8, "target_y": 0.55,
		"stats": "AERIAL INTERCEPTOR  •  HP 1  •  STOMPABLE",
		"lore": "Hovering recon unit patrolling elevated catwalks and jump-pad corridors.",
		"tactic": "TACTIC: Chain aerial stomps to clear wide gaps or sweep with Tri-Scatter / Seeker Pod.",
	},
	{
		"cat": "enemy", "id": "bomber", "name": "BOMBER DRONE", "model": "BomberDrone",
		"scale": 1.10, "cam_y": 1.0, "cam_z": 2.9, "target_y": 0.55,
		"stats": "AERIAL ORDNANCE  •  HP 2  •  STOMPABLE",
		"lore": "Heavy airframe dropping timed shock payloads over congested bridges.",
		"tactic": "TACTIC: Shoot it down early or dash past before its dropped mine arms.",
	},
	{
		"cat": "enemy", "id": "turret", "name": "LASER TURRET", "model": "LaserTurret",
		"scale": 1.15, "cam_y": 1.0, "cam_z": 2.8, "target_y": 0.55,
		"stats": "STATIC SENTRY  •  HP 2  •  STOMPABLE",
		"lore": "Automated perimeter emplacement locking onto approaching chassis heat signatures.",
		"tactic": "TACTIC: Listen for its lock-on warning chirp and jump or dash across its firing line.",
	},
	{
		"cat": "enemy", "id": "heavy", "name": "HEAVY MECH", "model": "HeavyMech",
		"scale": 0.95, "cam_y": 1.15, "cam_z": 3.2, "target_y": 0.70,
		"stats": "ARMORED BRUTE  •  HP 3  •  STOMPABLE",
		"lore": "Thick-plated assault frame guarding Sector 2+ strongpoints.",
		"tactic": "TACTIC: Break armor faster with Combat Dash, Rail Lance, or Overdrive bolts.",
	},
	{
		"cat": "enemy", "id": "vanguard", "name": "AEGIS VANGUARD [ELITE]", "model": "HeavyMech",
		"scale": 1.0, "cam_y": 1.25, "cam_z": 3.4, "target_y": 0.75,
		"stats": "ENDGAME ELITE  •  HP 5+  •  FRONTAL SHIELD",
		"lore": "Sector 4+ Shielded Vanguard deflecting standard frontal bolts until shattered or flanked.",
		"tactic": "TACTIC: Combat Dash directly through its blue barrier for a SHIELD SHATTER, or flank from behind!",
	},
	{
		"cat": "enemy", "id": "stalker", "name": "PHANTOM STALKER [ELITE]", "model": "HunterDrone",
		"scale": 1.15, "cam_y": 1.1, "cam_z": 3.1, "target_y": 0.60,
		"stats": "ENDGAME ELITE  •  HP 3+  •  PHASE WARP",
		"lore": "Teleporting assassin drone that phase-blinks behind targets before lunging.",
		"tactic": "TACTIC: Watch for its warp flash and punish immediately with Seeker Pod or quick counter-fire.",
	},
	{
		"cat": "enemy", "id": "sniper", "name": "PLASMA SNIPER [ELITE]", "model": "LaserTurret",
		"scale": 1.15, "cam_y": 1.1, "cam_z": 3.1, "target_y": 0.60,
		"stats": "ENDGAME ELITE  •  HP 3+  •  LASER SIGHT",
		"lore": "Long-range precision rail turret projecting red targeting beams across platforms.",
		"tactic": "TACTIC: Leave the red laser line before the snap shot triggers and close in with Dash.",
	},
]

var _cat_filter: String = "boss"
var _selected_idx: int = 0
var _cat_boss_btn: Button
var _cat_enemy_btn: Button
var _list_box: VBoxContainer
var _name_lbl: Label
var _stats_lbl: Label
var _lore_lbl: Label
var _tactic_lbl: Label
var _status_lbl: Label

var _vp: SubViewport
var _cam: Camera3D
var _turntable: Node3D
var _model_holder: Node3D
var _yaw: float = -45.0
var _dragging: bool = false

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_build_3d()
	visible = false

func open_menu() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = true
	if _vp:
		_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_rebuild_list()
	_select_entry(_selected_idx)

func close_menu() -> void:
	visible = false
	if _vp:
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	closed.emit()

func _process(delta: float) -> void:
	if not visible or _turntable == null:
		return
	if not _dragging:
		_yaw = fmod(_yaw + clampf(delta, 0.0, 0.05) * 24.0, 360.0)
	_turntable.rotation_degrees.y = _yaw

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

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	root_v.add_child(hdr)
	var tb := VBoxContainer.new()
	tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(tb)
	tb.add_child(CyberUIStyle.make_label("AEGIS THREAT CODEX // 3D BESTIARY", 24, CyberUIStyle.CYAN_BRIGHT, true))
	tb.add_child(CyberUIStyle.make_label("INSPECT ALL 6 SECTOR BOSSES & 10 ENEMY CLASSES (DRAG MODEL TO ROTATE)", 12, Color(0.75, 0.88, 0.98), false))

	var back_btn := Button.new()
	back_btn.text = "BACK"
	back_btn.custom_minimum_size = Vector2(120, 40)
	CyberUIStyle.style_button(back_btn, CyberUIStyle.STEEL_FILL, CyberUIStyle.STEEL_RIM, 14)
	back_btn.pressed.connect(func():
		RetroAudio.play_ui_click()
		close_menu()
	)
	hdr.add_child(back_btn)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	root_v.add_child(body)

	# Left 3D Preview + Info
	var left_v := VBoxContainer.new()
	left_v.custom_minimum_size = Vector2(560, 0)
	left_v.add_theme_constant_override("separation", 8)
	body.add_child(left_v)

	var vp_frame := PanelContainer.new()
	vp_frame.custom_minimum_size = Vector2(560, 310)
	vp_frame.add_theme_stylebox_override("panel", CyberUIStyle.make_panel_box(Color(0.02, 0.04, 0.10, 0.96), CyberUIStyle.CYAN_BORDER, 8, 2))
	left_v.add_child(vp_frame)

	var vpc := SubViewportContainer.new()
	vpc.stretch = true
	vpc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vpc.gui_input.connect(_on_preview_input)
	vp_frame.add_child(vpc)

	_vp = SubViewport.new()
	_vp.size = Vector2i(560, 310)
	_vp.own_world_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vpc.add_child(_vp)

	var info_box := PanelContainer.new()
	info_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info_box.add_theme_stylebox_override("panel", CyberUIStyle.make_panel_box(CyberUIStyle.TEAL_CARD_FILL, CyberUIStyle.CYAN_BORDER, 8, 1))
	left_v.add_child(info_box)
	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", 4)
	info_box.add_child(iv)
	var top_line := HBoxContainer.new()
	iv.add_child(top_line)
	_name_lbl = CyberUIStyle.make_label("", 18, Color.WHITE, true)
	_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_line.add_child(_name_lbl)
	_status_lbl = CyberUIStyle.make_label("", 12, CyberUIStyle.GOLD_RIM, true)
	top_line.add_child(_status_lbl)
	_stats_lbl = CyberUIStyle.make_label("", 12, CyberUIStyle.CYAN_BRIGHT, true)
	iv.add_child(_stats_lbl)
	_lore_lbl = CyberUIStyle.make_label("", 12, Color(0.84, 0.92, 0.98), false)
	_lore_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	iv.add_child(_lore_lbl)
	_tactic_lbl = CyberUIStyle.make_label("", 12, Color(0.45, 1.0, 0.72), true)
	_tactic_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	iv.add_child(_tactic_lbl)

	# Right Category + Scroll List
	var right_v := VBoxContainer.new()
	right_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_v.add_theme_constant_override("separation", 8)
	body.add_child(right_v)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	right_v.add_child(tabs)
	_cat_boss_btn = Button.new()
	_cat_boss_btn.text = "SECTOR BOSSES (6)"
	_cat_boss_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cat_boss_btn.custom_minimum_size = Vector2(0, 36)
	_cat_boss_btn.pressed.connect(func():
		RetroAudio.play_ui_click()
		_cat_filter = "boss"
		_rebuild_list()
		_select_entry(0)
	)
	tabs.add_child(_cat_boss_btn)

	_cat_enemy_btn = Button.new()
	_cat_enemy_btn.text = "HOSTILE UNITS (10)"
	_cat_enemy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cat_enemy_btn.custom_minimum_size = Vector2(0, 36)
	_cat_enemy_btn.pressed.connect(func():
		RetroAudio.play_ui_click()
		_cat_filter = "enemy"
		_rebuild_list()
		_select_entry(6)
	)
	tabs.add_child(_cat_enemy_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_v.add_child(scroll)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 6)
	scroll.add_child(_list_box)

func _build_3d() -> void:
	var root := Node3D.new()
	_vp.add_child(root)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.03, 0.05, 0.11)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.86, 1.0)
	e.ambient_light_energy = 0.95
	env.environment = e
	root.add_child(env)

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-38.0, 30.0, 0.0)
	key.light_energy = 1.6
	root.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(18.0, -140.0, 0.0)
	rim.light_color = Color(0.35, 0.85, 1.0)
	rim.light_energy = 0.85
	root.add_child(rim)

	_cam = Camera3D.new()
	_cam.fov = 38.0
	root.add_child(_cam)
	_cam.make_current()

	_turntable = Node3D.new()
	root.add_child(_turntable)
	var ped := SciFiVisual3D.make_cylinder(1.12, 0.08, SciFiVisual3D.get_mat("codex_ped", Color(0.06, 0.11, 0.19), 0.72, 0.35, Color(0.04, 0.20, 0.32)), false)
	ped.position = Vector3(0.0, -0.04, 0.0)
	_turntable.add_child(ped)
	var ring := SciFiVisual3D.make_torus(1.06, 1.13, SciFiVisual3D.create_unlit_mat(Color(0.22, 0.88, 1.0, 0.85), true, false, 1.3), 32)
	ring.position = Vector3(0.0, 0.01, 0.0)
	_turntable.add_child(ring)

	_model_holder = Node3D.new()
	_turntable.add_child(_model_holder)

func _on_preview_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
	elif event is InputEventMouseMotion and _dragging:
		_yaw = fmod(_yaw + (event as InputEventMouseMotion).relative.x * 0.65, 360.0)
	elif event is InputEventScreenDrag:
		_yaw = fmod(_yaw + (event as InputEventScreenDrag).relative.x * 0.65, 360.0)

func _rebuild_list() -> void:
	CyberUIStyle.style_button(_cat_boss_btn, CyberUIStyle.CRIMSON_FILL if _cat_filter == "boss" else CyberUIStyle.STEEL_FILL, CyberUIStyle.CRIMSON_RIM if _cat_filter == "boss" else CyberUIStyle.STEEL_RIM, 12)
	CyberUIStyle.style_button(_cat_enemy_btn, CyberUIStyle.EMERALD_FILL if _cat_filter == "enemy" else CyberUIStyle.STEEL_FILL, CyberUIStyle.EMERALD_RIM if _cat_filter == "enemy" else CyberUIStyle.STEEL_RIM, 12)
	for c in _list_box.get_children():
		c.queue_free()
	for i in ENTRIES.size():
		var ent := ENTRIES[i]
		if str(ent["cat"]) != _cat_filter:
			continue
		var idx := i
		var b := Button.new()
		b.text = str(ent["name"])
		b.custom_minimum_size = Vector2(0, 40)
		var sel := (idx == _selected_idx)
		CyberUIStyle.style_button(b, CyberUIStyle.TEAL_CARD_FILL if sel else CyberUIStyle.STEEL_FILL, CyberUIStyle.CYAN_BRIGHT if sel else CyberUIStyle.STEEL_RIM, 13)
		b.pressed.connect(func():
			RetroAudio.play_ui_click()
			_select_entry(idx)
			_rebuild_list()
		)
		_list_box.add_child(b)

func _select_entry(idx: int) -> void:
	_selected_idx = clampi(idx, 0, ENTRIES.size() - 1)
	var ent := ENTRIES[_selected_idx]
	_name_lbl.text = str(ent["name"])
	_stats_lbl.text = str(ent["stats"])
	_lore_lbl.text = str(ent["lore"])
	_tactic_lbl.text = str(ent["tactic"])
	if str(ent["cat"]) == "boss":
		var def := UpgradeState.defeated_boss_ids.has(str(ent["id"]))
		_status_lbl.text = "DEFEATED" if def else "ACTIVE THREAT"
		_status_lbl.add_theme_color_override("font_color", CyberUIStyle.EMERALD_RIM if def else CyberUIStyle.CRIMSON_RIM)
	else:
		_status_lbl.text = "ARCHIVED"
		_status_lbl.add_theme_color_override("font_color", CyberUIStyle.CYAN_BRIGHT)

	for c in _model_holder.get_children():
		c.queue_free()
	var m := SciFiVisual3D.instantiate_model(str(ent["model"]))
	if m:
		m.scale = Vector3.ONE * float(ent["scale"])
		if str(ent["id"]) == "vanguard":
			EndgameElites._tint_model_hull(m, Color(0.11, 0.12, 0.16), Color(1.0, 0.22, 0.28), "codex_vanguard")
		elif str(ent["id"]) == "stalker":
			EndgameElites._tint_model_hull(m, Color(0.12, 0.08, 0.20), Color(0.84, 0.28, 1.0), "codex_stalker")
		elif str(ent["id"]) == "sniper":
			EndgameElites._tint_model_hull(m, Color(0.14, 0.14, 0.18), Color(1.0, 0.24, 0.14), "codex_sniper")
		_model_holder.add_child(m)

	if _cam:
		_cam.position = Vector3(0.0, float(ent["cam_y"]), float(ent["cam_z"]))
		_cam.look_at(Vector3(0.0, float(ent["target_y"]), 0.0), Vector3.UP)
