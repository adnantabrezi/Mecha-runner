class_name TrainingProtocolDirector
extends Node3D

signal training_completed

enum CutscenePhase {
	NONE = 0,
	INTRO = 1,
	REVIVE_PRE = 2,
	EXIT = 3,
}

var _player: PlayerController
var _camera: PlatformerCamera3D
var _narrative: NarrativeTransmissionHUD
var _game_manager: Node
var _overlay: TrainingSchematicOverlay

var _gates: Array[StaticBody3D] = []
var _gate_unlocked: Array[bool] = []
var _blast_door: StaticBody3D
var _blast_opened: bool = false
var _stage: int = 0
var _checkpoint_pos := Vector3(1.5, -0.82, 0.0)
var _pit_timer: float = 0.0

# Cutscene & Letterbox UI state
var _cutscene_phase: CutscenePhase = CutscenePhase.NONE
var _cutscene_t: float = 0.0
var _cutscene_layer: CanvasLayer = null
var _cutscene_top_bar: ColorRect = null
var _cutscene_bot_bar: ColorRect = null
var _cutscene_title_lbl: Label = null
var _cutscene_sub_lbl: Label = null
var _cutscene_skip_btn: Button = null
var _prev_skip_key: bool = false
var _bay_strips: Array[MeshInstance3D] = []
var _intro_burst_done: bool = false
var _exit_launched_fx: bool = false

# Stage 0 (Drive & Dash) live progress
var _t_right: float = 0.0
var _t_left: float = 0.0
var _dash_used: bool = false
var _last_stage_sig: String = ""

# Stage 1 (Jump & Break) crates tracking
var _break_brick: InteractiveBlock3D
var _coin_block: InteractiveBlock3D

# Stage 2 (Combat) targets & ammo safety
var _dummy_1: EnemyBase
var _dummy_2: EnemyBase
var _ammo_backup_t: float = 0.0

# Stage 3 (Reactor Evolution)
var _reactor_pod: InteractiveBlock3D
var _evo_celebrated: bool = false

# Stage 5 (Vault)
var _vault_banked: bool = false

# Stage 6 (Survival Diagnostics)
var _sim_step: int = 0
var _sim_pad_arrows: SciFiVisual3D.HoloArrowIndicator3D = null
var _sim_hint_cd: float = 0.0
var _revive_modal: CanvasLayer

const SIM_PAD_POS := [180.5, 185.0, 190.5, 196.0]

func is_in_cutscene() -> bool:
	return _cutscene_phase != CutscenePhase.NONE

func start_training(player: PlayerController, cam: PlatformerCamera3D, narr: NarrativeTransmissionHUD, gm: Node) -> void:
	_player = player
	_camera = cam
	_narrative = narr
	_game_manager = gm

	UpgradeState.begin_training_run()
	_player.tutorial_intercept_death = true
	_player.on_tutorial_fatal_hit = Callable(self, "_on_fatal_hit")
	_player.prepare_training_baseline()
	_player.global_position = Vector3(-1.2, -0.82, 0.0)
	_player.reset_physics_interpolation()
	_player.velocity = Vector3.ZERO
	_checkpoint_pos = Vector3(1.5, -0.82, 0.0)

	if _camera:
		_camera.set_default_ortho_size(6.2)
	if _narrative:
		_narrative.set_training_layout(true)

	_overlay = TrainingSchematicOverlay.new()
	add_child(_overlay)

	_build_cutscene_letterbox()
	_build_facility()
	_enter_stage(0)
	_begin_intro_cutscene()

func _exit_tree() -> void:
	# Only tear down shared singletons if no newer TrainingProtocolDirector has replaced us.
	var still_owner := (_game_manager == null) or (not is_instance_valid(_game_manager))
	if not still_owner:
		var active_td = _game_manager.get("_training_dir")
		still_owner = (active_td == null) or (active_td == self)
	if not still_owner:
		return

	if is_instance_valid(_player):
		_player.tutorial_intercept_death = false
		_player.set_external_cutscene_hold(false)
	if is_instance_valid(_narrative):
		_narrative.set_training_layout(false)
	UpgradeState.end_training_run()

func _build_cutscene_letterbox() -> void:
	_cutscene_layer = CanvasLayer.new()
	_cutscene_layer.layer = 62
	_cutscene_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_cutscene_layer)

	_cutscene_top_bar = ColorRect.new()
	_cutscene_top_bar.color = Color(0.015, 0.025, 0.055, 0.94)
	_cutscene_top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_cutscene_top_bar.offset_bottom = 52
	_cutscene_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cutscene_layer.add_child(_cutscene_top_bar)

	var top_rim := ColorRect.new()
	top_rim.color = Color(0.14, 0.84, 1.0, 0.60)
	top_rim.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	top_rim.offset_top = -2
	_cutscene_top_bar.add_child(top_rim)

	_cutscene_title_lbl = CyberUIStyle.make_label("TRAINING PROTOCOL", 15, CyberUIStyle.CYAN_BRIGHT, true)
	_cutscene_title_lbl.position = Vector2(24, 14)
	_cutscene_top_bar.add_child(_cutscene_title_lbl)

	_cutscene_bot_bar = ColorRect.new()
	_cutscene_bot_bar.color = Color(0.015, 0.025, 0.055, 0.94)
	_cutscene_bot_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_cutscene_bot_bar.offset_top = -74
	_cutscene_layer.add_child(_cutscene_bot_bar)

	var bot_rim := ColorRect.new()
	bot_rim.color = Color(0.14, 0.84, 1.0, 0.60)
	bot_rim.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bot_rim.offset_bottom = 2
	_cutscene_bot_bar.add_child(bot_rim)

	_cutscene_sub_lbl = CyberUIStyle.make_label("", 17, Color(0.95, 0.98, 1.0), false, HORIZONTAL_ALIGNMENT_CENTER)
	_cutscene_sub_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cutscene_sub_lbl.offset_left = 24
	_cutscene_sub_lbl.offset_right = -188
	_cutscene_sub_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cutscene_bot_bar.add_child(_cutscene_sub_lbl)

	_cutscene_skip_btn = Button.new()
	_cutscene_skip_btn.text = "SKIP >>"
	_cutscene_skip_btn.focus_mode = Control.FOCUS_NONE
	_cutscene_skip_btn.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_cutscene_skip_btn.offset_left = -168
	_cutscene_skip_btn.offset_right = -20
	_cutscene_skip_btn.offset_top = -20
	_cutscene_skip_btn.offset_bottom = 20
	CyberUIStyle.style_button(_cutscene_skip_btn, CyberUIStyle.TEAL_CARD_FILL, CyberUIStyle.CYAN_BORDER, 14)
	_cutscene_skip_btn.pressed.connect(skip_cutscene)
	_cutscene_bot_bar.add_child(_cutscene_skip_btn)

	_set_cutscene_ui_visible(false)

func _set_cutscene_ui_visible(vis: bool, title: String = "", subtitle: String = "", allow_skip: bool = true) -> void:
	if _cutscene_layer:
		_cutscene_layer.visible = vis
	if vis:
		if _cutscene_title_lbl:
			_cutscene_title_lbl.text = title
		if _cutscene_sub_lbl:
			_cutscene_sub_lbl.text = subtitle
		if _cutscene_skip_btn:
			_cutscene_skip_btn.visible = allow_skip
	if is_instance_valid(_overlay):
		_overlay.set_cutscene_hidden(vis)

func _begin_intro_cutscene() -> void:
	_cutscene_phase = CutscenePhase.INTRO
	_cutscene_t = 0.0
	_intro_burst_done = false
	_prev_skip_key = Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_ESCAPE)
	if is_instance_valid(_player):
		_player.set_external_cutscene_hold(true)
	if _game_manager and _game_manager.has_method("_get_hud_powerups"):
		var hud = _game_manager.get("_hud")
		if is_instance_valid(hud) and hud.has_method("set_hud_visible"):
			hud.call("set_hud_visible", false)
		var touch = _game_manager.get("_touch_ui")
		if is_instance_valid(touch) and touch.has_method("set_active"):
			touch.call("set_active", false)
	if _camera:
		_camera.snap_to_pose(2.0, 1.15, 7.0)
		_camera.zoom_to_focus(Vector3(4.5, 1.35, 0.0), 7.2, 2.2)
	_set_cutscene_ui_visible(true, "TRAINING BAY // INITIATION PROTOCOL", "MECHA-01 online. Complete 8 tactical diagnostics to unlock Sector 1 deployment.", true)
	if _narrative:
		_narrative.hide_immediately()
	RetroAudio.play_boot_chime()

func _finish_intro_cutscene() -> void:
	if _cutscene_phase != CutscenePhase.INTRO:
		return
	_cutscene_phase = CutscenePhase.NONE
	_set_cutscene_ui_visible(false)
	for strip in _bay_strips:
		if is_instance_valid(strip):
			strip.material_override = SciFiVisual3D.get_mat("bay_strip_on", Color(0.18, 0.96, 1.0), 0.1, 0.9, Color(0.25, 1.85, 2.2))
	if is_instance_valid(_player):
		_player.global_position = Vector3(1.5, -0.82, 0.0)
		_player.reset_physics_interpolation()
		_player.velocity = Vector3.ZERO
		_player.set_external_cutscene_hold(false)
	if _camera:
		_camera.release_focus()
	if _game_manager:
		var hud = _game_manager.get("_hud")
		if is_instance_valid(hud) and hud.has_method("set_hud_visible"):
			hud.call("set_hud_visible", true)
		var touch = _game_manager.get("_touch_ui")
		if is_instance_valid(touch) and touch.has_method("set_active"):
			touch.call("set_active", true)
	_refresh_overlay_for_stage()
	if _narrative:
		_narrative.show_transmission("TRAINING // STAGE 01", "Test drive, reverse, and Dash surge to unlock Gate 01.", 3.4)

func _begin_revive_cutscene() -> void:
	_cutscene_phase = CutscenePhase.REVIVE_PRE
	_cutscene_t = 0.0
	if is_instance_valid(_player):
		_player.set_external_cutscene_hold(true)
		SciFiVisual3D.spawn_impact_sparks(get_parent(), _player.global_position + Vector3(0.0, 0.5, 0.0), Color(1.0, 0.25, 0.22), 14)
	RetroAudio.play_hurt()
	if _camera:
		_camera.shake(0.24, 0.22)
		_camera.zoom_to_focus(_player.global_position + Vector3(0.0, 0.8, 0.0), 5.6, 0.7)
	if _narrative:
		_narrative.hide_immediately()
	_set_cutscene_ui_visible(true, "SURVIVAL DIAGNOSTICS // SYSTEM CRITICAL", "Simulated hull failure triggered — engaging Emergency Revive protocol.", false)

func _begin_exit_cutscene() -> void:
	_cutscene_phase = CutscenePhase.EXIT
	_cutscene_t = 0.0
	_exit_launched_fx = false
	_prev_skip_key = Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_ESCAPE)
	if is_instance_valid(_player):
		_player.set_external_cutscene_hold(true)
	if _game_manager:
		var hud = _game_manager.get("_hud")
		if is_instance_valid(hud) and hud.has_method("set_hud_visible"):
			hud.call("set_hud_visible", false)
		var touch = _game_manager.get("_touch_ui")
		if is_instance_valid(touch) and touch.has_method("set_active"):
			touch.call("set_active", false)
	if _narrative:
		_narrative.hide_immediately()
	if _camera:
		_camera.snap_to_pose(217.5, 1.2, 6.8)
		_camera.zoom_to_focus(Vector3(220.5, 1.3, 0.0), 6.5, 1.8)
	_set_cutscene_ui_visible(true, "TRAINING COMPLETE // DEPLOYMENT READY", "All MECHA-01 combat systems verified. Launching to Sector 1: Neon Outskirts!", true)
	RetroAudio.play_win()

func _finish_exit_cutscene() -> void:
	_cutscene_phase = CutscenePhase.NONE
	_set_cutscene_ui_visible(false)
	if _camera:
		_camera.release_focus()
	UpgradeState.mark_tutorial_completed()
	UpgradeState.end_training_run()
	training_completed.emit()
	queue_free()

func skip_cutscene() -> void:
	if get_tree() and get_tree().paused:
		return
	if _cutscene_phase == CutscenePhase.INTRO:
		RetroAudio.play_ui_click()
		_finish_intro_cutscene()
	elif _cutscene_phase == CutscenePhase.EXIT:
		RetroAudio.play_ui_click()
		_finish_exit_cutscene()

func _build_facility() -> void:
	var biome := TerrainVisual3D.TerrainBiome.OVERGROWN_RUINS
	# Ground spans with progressive platforming gaps
	TerrainVisual3D.build_ground_span(self, -4, 35, -2, -7, biome, false, true)
	TerrainVisual3D.build_ground_span(self, 38, 45, -2, -7, biome, true, true)
	TerrainVisual3D.build_ground_span(self, 49, 120, -2, -7, biome, true, true)
	var mp := StageElements3D.MovingPlatform3D.new()
	mp.setup(Vector3(127.5, -1.2, 0.0), 3.4, Vector3(3.2, 0.0, 0.0), 1.6, 0.0)
	add_child(mp)
	TerrainVisual3D.build_ground_span(self, 135, 140, -2, -7, biome, true, true)
	var jp := StageElements3D.JumpPad3D.new()
	jp.position = Vector3(138.0, -1.35, 0.0)
	add_child(jp)
	var br := NewStageMechanics.BoostRing3D.new()
	br.position = Vector3(143.5, 3.0, 0.0)
	br.game_manager = _game_manager
	add_child(br)
	TerrainVisual3D.build_ground_span(self, 149, 228, -2, -7, biome, true, false)

	# Opening Initiation Arch + animated gantry strips at Bay 01 (x = -1..4)
	_build_entry_arch()

	# 7 StageGates with holographic station signage
	var gate_specs := [
		{ "x": 25.0,  "lbl": "GATE 01 // DRIVE CHECK" },
		{ "x": 55.0,  "lbl": "GATE 02 // JUMP & BREAK" },
		{ "x": 85.0,  "lbl": "GATE 03 // COMBAT TARGETS" },
		{ "x": 109.0, "lbl": "GATE 04 // REACTOR CORE" },
		{ "x": 153.0, "lbl": "GATE 05 // LASER & AERIAL" },
		{ "x": 177.0, "lbl": "GATE 06 // CELL VAULT" },
		{ "x": 205.0, "lbl": "GATE 07 // DIAGNOSTICS" },
	]
	for gs in gate_specs:
		var gx: float = float(gs["x"])
		var gate := BossArenaPhysics.create_trap_barrier(self, gx, -1.5, 10.0)
		_add_world_sign(gate, str(gs["lbl"]), Vector3(0.0, 4.9, 0.0), Color(1.0, 0.72, 0.24), 38)
		_gates.append(gate)
		_gate_unlocked.append(false)

	# Stage 2: Overhead Brick (x=29) and QuestionCoin (x=31.2)
	_break_brick = InteractiveBlock3D.new()
	_break_brick.setup(Vector3(29.0, 1.15, 0.0), InteractiveBlock3D.BlockKind.BRICK, biome)
	_break_brick.game_manager = _game_manager
	add_child(_break_brick)
	_attach_under_arrows(_break_brick, Color(0.15, 0.92, 1.0))

	_coin_block = InteractiveBlock3D.new()
	_coin_block.setup(Vector3(31.2, 1.15, 0.0), InteractiveBlock3D.BlockKind.QUESTION_COIN, biome, 3)
	_coin_block.game_manager = _game_manager
	add_child(_coin_block)
	_attach_under_arrows(_coin_block, Color(1.0, 0.78, 0.14))

	# Stage 3: Ammo pickup & 2 training dummy drones
	var ammo := AmmoPickup3D.new()
	ammo.setup(Vector3(62.0, -0.85, 0.0), 14, true)
	add_child(ammo)
	_dummy_1 = StandardEnemies.GoombaEnemy.new()
	_dummy_1.setup(Vector3(71.5, -0.8, 0.0), 1, true)
	_dummy_1.game_manager = _game_manager
	add_child(_dummy_1)
	_dummy_2 = StandardEnemies.GoombaEnemy.new()
	_dummy_2.setup(Vector3(77.0, 2.2, 0.0), 1, true)
	_dummy_2.uses_gravity = false
	_dummy_2.game_manager = _game_manager
	add_child(_dummy_2)

	# Stage 4: Reactor Core QuestionMushroom at x=91.5
	_reactor_pod = InteractiveBlock3D.new()
	_reactor_pod.setup(Vector3(91.5, 1.15, 0.0), InteractiveBlock3D.BlockKind.QUESTION_MUSHROOM, biome)
	_reactor_pod.game_manager = _game_manager
	_reactor_pod.on_spawn_powerup = Callable(self, "_spawn_powerup")
	add_child(_reactor_pod)
	_attach_under_arrows(_reactor_pod, Color(1.0, 0.78, 0.14))

	# Stage 5: LaserGate at 115.5
	var lg := StageElements3D.LaserGate3D.new()
	lg.setup(Vector3(115.5, 0.1, 0.0), 3.2, 0.0)
	lg.on_duration = 1.4
	lg.off_duration = 2.2
	add_child(lg)

	# Stage 6: 5x5=25 Energy Cells + Training Vault at x=172
	for i in 5:
		var c := PickupsAndGoal.CoinPickup3D.new()
		c.cell_value = 5
		c.position = Vector3(158.0 + float(i) * 2.1, -0.55, 0.0)
		c.game_manager = _game_manager
		add_child(c)
	var vault := NewStageMechanics.SectorVaultGate3D.new()
	vault.setup(Vector3(172.0, -1.5, 0.0), 1, true)
	vault.game_manager = _game_manager
	vault.vault_triggered.connect(_on_training_vault_triggered)
	add_child(vault)

	# Stage 7: 4 Sim Pads with crisp 3D labels & active-pad indicator
	var sim_specs := [
		{ "x": SIM_PAD_POS[0], "id": 0, "col": Color(0.2, 0.95, 1.0),  "lbl": "PAD 1\nSHIELD ON" },
		{ "x": SIM_PAD_POS[1], "id": 1, "col": Color(1.0, 0.65, 0.15), "lbl": "PAD 2\nSHIELD HIT" },
		{ "x": SIM_PAD_POS[2], "id": 2, "col": Color(1.0, 0.30, 0.25), "lbl": "PAD 3\nARMOR HIT" },
		{ "x": SIM_PAD_POS[3], "id": 3, "col": Color(0.3, 1.0, 0.55),  "lbl": "PAD 4\nREVIVE SIM" },
	]
	for sp in sim_specs:
		var pad := Area3D.new()
		pad.position = Vector3(sp["x"], -1.35, 0.0)
		pad.collision_layer = SciFiVisual3D.LAYER_TRIGGER
		pad.collision_mask = SciFiVisual3D.LAYER_PLAYER
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1.5, 0.7, 1.2)
		col.shape = box
		pad.add_child(col)
		var mesh := SciFiVisual3D.make_box(Vector3(1.4, 0.18, 1.15), SciFiVisual3D.create_unlit_mat(sp["col"], false, false, 1.45), false)
		pad.add_child(mesh)
		_add_world_sign(pad, str(sp["lbl"]), Vector3(0.0, 1.25, 0.0), sp["col"] as Color, 32)
		var sid: int = sp["id"]
		pad.body_entered.connect(func(b):
			if b == _player: _on_sim_pad(sid)
		)
		add_child(pad)

	_sim_pad_arrows = SciFiVisual3D.attach_holo_arrows(self, 2, Color(0.2, 0.96, 1.0), 0.2, 1.0, 180.0, 0.65, 1.6, true, 0.70)
	_sim_pad_arrows.position = Vector3(SIM_PAD_POS[0], 0.95, 0.0)

	# Stage 8: Facility Exit Blast Door (x=213) + Sector 1 Extraction Launch Pad (x=220)
	_blast_door = BossArenaPhysics.create_trap_barrier(self, 213.0, -1.5, 8.0)
	_add_world_sign(_blast_door, "EXIT BLAST DOOR", Vector3(0.0, 4.9, 0.0), Color(0.30, 1.0, 0.58), 38)
	_build_exit_launch_pad()

func _build_entry_arch() -> void:
	var steel_mat := SciFiVisual3D.get_mat("bay_steel", Color(0.18, 0.23, 0.30), 0.7, 0.6)
	var dim_strip := SciFiVisual3D.get_mat("bay_strip_off", Color(0.08, 0.22, 0.30), 0.2, 0.6)
	for gx in [-0.2, 3.2]:
		var footing := SciFiVisual3D.make_box(Vector3(0.54, 0.24, 0.56), steel_mat, false)
		footing.position = Vector3(gx, -1.38, -0.70)
		add_child(footing)
		var pillar_b := SciFiVisual3D.make_box(Vector3(0.32, 3.8, 0.32), steel_mat, false)
		pillar_b.position = Vector3(gx, 0.40, -0.70)
		add_child(pillar_b)
		var v_strip := SciFiVisual3D.make_box(Vector3(0.12, 3.3, 0.14), dim_strip, false)
		v_strip.position = Vector3(gx, 0.40, -0.52)
		add_child(v_strip)
		_bay_strips.append(v_strip)
	var lintel := SciFiVisual3D.make_box(Vector3(3.9, 0.28, 0.42), steel_mat, false)
	lintel.position = Vector3(1.5, 2.38, -0.68)
	add_child(lintel)
	var h_strip := SciFiVisual3D.make_box(Vector3(3.4, 0.10, 0.14), dim_strip, false)
	h_strip.position = Vector3(1.5, 2.22, -0.50)
	add_child(h_strip)
	_bay_strips.append(h_strip)
	_add_world_sign(self, "MECHA-01 // TRAINING BAY", Vector3(1.5, 3.05, 0.0), Color(0.20, 0.95, 1.0), 40)

func _build_exit_launch_pad() -> void:
	var steel_mat := SciFiVisual3D.get_mat("bay_steel", Color(0.18, 0.23, 0.30), 0.7, 0.6)
	var em_mat := SciFiVisual3D.get_mat("launch_emerald", Color(0.18, 1.0, 0.58), 0.2, 0.92, Color(0.28, 1.85, 0.90))
	var pad := SciFiVisual3D.make_box(Vector3(8.5, 0.16, 1.6), steel_mat, false)
	pad.position = Vector3(220.5, -1.44, 0.0)
	add_child(pad)
	var glow_strip := SciFiVisual3D.make_box(Vector3(7.8, 0.08, 1.25), em_mat, false)
	glow_strip.position = Vector3(220.5, -1.35, 0.0)
	add_child(glow_strip)
	_add_world_sign(self, "SECTOR 1 LAUNCH PAD >>", Vector3(220.5, 2.35, 0.0), Color(0.28, 1.0, 0.62), 42)
	var ar := Node3D.new()
	ar.position = Vector3(217.5, -0.3, 0.0)
	add_child(ar)
	SciFiVisual3D.attach_holo_arrows(ar, 3, Color(0.25, 1.0, 0.60), 0.0, 2.4, -90.0, 0.75, 1.6, true, 0.85)

func _add_world_sign(parent: Node3D, txt: String, offset: Vector3, col: Color, fsz: int = 34) -> Label3D:
	var lbl := Label3D.new()
	lbl.text = txt
	lbl.position = offset + Vector3(0.0, 0.0, 0.25 if parent == self else 0.0)
	lbl.font_size = fsz
	lbl.pixel_size = 0.011
	lbl.modulate = col
	lbl.outline_size = 7
	lbl.outline_modulate = Color(0.02, 0.04, 0.08, 0.94)
	lbl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	lbl.no_depth_test = true
	lbl.render_priority = 12
	lbl.outline_render_priority = 11
	parent.add_child(lbl)
	return lbl

func _spawn_powerup(pos: Vector3) -> void:
	var pu := PickupsAndGoal.MushroomPowerup3D.new()
	pu.position = pos
	get_parent().add_child(pu)

func _on_training_vault_triggered(_banked: int) -> void:
	_vault_banked = true
	if UpgradeState.training_vault_cells < 25:
		UpgradeState.training_vault_cells = 25
		UpgradeState.vault_changed.emit()

func _unlock_gate(idx: int) -> void:
	if idx < 0 or idx >= _gates.size() or _gate_unlocked[idx]:
		return
	_gate_unlocked[idx] = true
	RetroAudio.play_boot_chime()
	var g := _gates[idx]
	if is_instance_valid(g):
		_dissolve_barrier(g)
		if _game_manager and _game_manager.has_method("spawn_float_text"):
			_game_manager.call("spawn_float_text", "GATE %02d OPEN!" % [idx + 1], g.global_position + Vector3(0.0, 2.2, 0.0), Color(0.24, 1.0, 0.86))

func _dissolve_barrier(b: StaticBody3D) -> void:
	if not is_instance_valid(b):
		return
	for ch in b.find_children("*", "CollisionShape3D", true, false):
		(ch as CollisionShape3D).disabled = true
	b.collision_layer = 0
	var bpos := b.global_position
	SciFiVisual3D.spawn_impact_sparks(get_parent(), bpos + Vector3(0.0, 1.6, 0.0), Color(0.20, 0.96, 1.0), 12)
	BossArenaPhysics.spawn_shockwave_ring(get_parent(), bpos + Vector3(0.0, 0.25, 0.0), 4.2, Color(0.20, 0.96, 1.0), 0.32)
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector3(0.15, 0.02, 0.15), 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_callback(b.queue_free)

func _use_touch_prompts() -> bool:
	if OS.has_feature("mobile") or TouchControlsConfig.enabled_mode == 1:
		return true
	return is_instance_valid(_player) and _player.touch_controls_active

func _mark(done: bool) -> String:
	return "[OK]" if done else "[  ]"

func _refresh_overlay_for_stage(force: bool = false) -> void:
	if not is_instance_valid(_overlay):
		return
	var is_touch := _use_touch_prompts()
	var title := ""
	var body := ""
	var prog := -1.0
	match _stage:
		0:
			title = "DRIVE & DASH"
			var d_r := _t_right >= 0.20
			var d_l := _t_left >= 0.12
			var d_d := _dash_used
			prog = float(int(d_r) + int(d_l) + int(d_d)) / 24.0 + 0.02
			if is_touch:
				body = "%s Drive Right (Move Stick)   %s Reverse Left\n%s Tap [DASH] for afterburner surge" % [_mark(d_r), _mark(d_l), _mark(d_d)]
			else:
				body = "%s Hold [D / Right] to drive   %s Hold [A / Left] to reverse\n%s Press [E / C / Right-Click] for Dash" % [_mark(d_r), _mark(d_l), _mark(d_d)]
		1:
			title = "JUMP & BREAK CRATES"
			var brk_done := not is_instance_valid(_break_brick)
			var act := "Tap [JUMP]" if is_touch else "Press [Space / W]"
			body = "%s Smash overhead Cyber Brick from below\n• %s to clear both canyon chasms ahead" % [_mark(brk_done), act]
		2:
			title = "COMBAT MODULE"
			var rem := int(is_instance_valid(_dummy_1)) + int(is_instance_valid(_dummy_2))
			var killed := 2 - rem
			var ctrl := "Drag-Aim & tap [FIRE]" if is_touch else "Aim with Mouse/Stick + press [F / Click]"
			body = "%s %s (%d/2 target drones destroyed)\n• Fire upward for elevated drone at right" % [_mark(killed >= 2), ctrl, killed]
		3:
			title = "REACTOR EVOLUTION"
			var pod_hit := is_instance_valid(_reactor_pod) and bool(_reactor_pod.get("_used"))
			var evolved := is_instance_valid(_player) and _player.evolution_stage >= 4
			body = "%s Strike Upgrade Pod from below\n%s Collect Reactor Core -> Transform into Transformer Mech!" % [_mark(pod_hit), _mark(evolved)]
		4:
			title = "HAZARDS & AERIAL BOOST"
			body = "• Wait for Laser Gate beam to cycle OFF cleanly\n• Ride Moving Bridge, Jump Pad & soar through Aero Boost Ring!"
		5:
			title = "ENERGY CELLS & VAULT"
			var banked_ok := _vault_banked and UpgradeState.training_vault_cells >= 25
			body = "• Collect unbanked Cells (+%d at risk)\n%s Enter Sector Vault to bank safely (Vault: %d)" % [UpgradeState.unbanked_cells, _mark(banked_ok), UpgradeState.training_vault_cells]
		6:
			title = "SURVIVAL DIAGNOSTICS"
			body = "• Step across Sim Pads in order (%d/4 complete):\n  Pad 1 Shield -> Pad 2 Shield Hit -> Pad 3 Armor -> Pad 4 Revive" % mini(4, _sim_step)
		7:
			title = "DEPLOY TO SECTOR 1"
			body = "%s Exit Blast Door opened! Proceed onto the green Sector 1 Launch Pad." % _mark(_blast_opened)

	var sig := "%d|%s|%s" % [_stage, title, body]
	if force or sig != _last_stage_sig:
		_last_stage_sig = sig
		_overlay.set_stage(_stage, title, body, prog)

func _enter_stage(s: int) -> void:
	if _cutscene_phase == CutscenePhase.INTRO and s > 0:
		_finish_intro_cutscene()
	_stage = s
	match s:
		0:
			_checkpoint_pos = Vector3(1.5, -0.82, 0.0)
		1:
			_checkpoint_pos = Vector3(26.5, -0.82, 0.0)
			if _narrative: _narrative.show_transmission("TRAINING // STAGE 02", "Strike overhead crates from below and clear the canyon chasms.", 3.5)
		2:
			_checkpoint_pos = Vector3(56.5, -0.82, 0.0)
			_player.grant_training_weapon_module(14)
			if _narrative: _narrative.show_transmission("TRAINING // STAGE 03", "Gun Car Weapon online! Destroy both target drones ahead.", 3.5)
		3:
			_checkpoint_pos = Vector3(86.5, -0.82, 0.0)
			if _narrative: _narrative.show_transmission("TRAINING // STAGE 04", "Collect the Reactor Core to trigger Mech Evolution!", 3.5)
		4:
			_checkpoint_pos = Vector3(110.5, -0.82, 0.0)
			if _narrative: _narrative.show_transmission("TRAINING // STAGE 05", "Navigate the Laser Gate, Moving Bridge, and Aero Boost Ring.", 3.5)
		5:
			_checkpoint_pos = Vector3(154.5, -0.82, 0.0)
			if _narrative: _narrative.show_transmission("TRAINING // STAGE 06", "Collect the 25 Energy Cells and bank them at the Sector Vault.", 3.5)
		6:
			_checkpoint_pos = Vector3(178.5, -0.82, 0.0)
			if _narrative: _narrative.show_transmission("TRAINING // STAGE 07", "Step onto Sim Pads 1 through 4 in order to verify survival systems.", 3.6)
		7:
			_checkpoint_pos = Vector3(206.5, -0.82, 0.0)
			if _narrative: _narrative.show_transmission("TRAINING COMPLETE", "Exit Blast Door opening — advance onto the Sector 1 Launch Pad!", 4.0)
			if is_instance_valid(_blast_door) and not _blast_opened:
				_blast_opened = true
				_dissolve_barrier(_blast_door)
				RetroAudio.play_boot_chime()
	_refresh_overlay_for_stage(true)

func _on_sim_pad(id: int) -> void:
	if id == 0 and _sim_step < 1:
		_sim_step = 1
		_player.grant_training_energy_shield()
		_update_sim_arrow()
		_refresh_overlay_for_stage(true)
		if _narrative: _narrative.show_transmission("SIM 01 // SHIELD ONLINE", "Energy Shield activated! Step onto Pad 2 to test impact absorption.", 3.0)
	elif id == 1 and _sim_step == 1:
		_sim_step = 2
		_player.take_damage()
		_update_sim_arrow()
		_refresh_overlay_for_stage(true)
		if _narrative: _narrative.show_transmission("SIM 02 // SHIELD ABSORBED", "Shield absorbed the hit! Step onto Pad 3 to test Armor downgrade.", 3.0)
	elif id == 2 and _sim_step == 2:
		_sim_step = 3
		if _player.evolution_stage < 2:
			_player._apply_stage_setup(2, false)
		_player.take_damage()
		_update_sim_arrow()
		_refresh_overlay_for_stage(true)
		if _narrative: _narrative.show_transmission("SIM 03 // ARMOR DOWNGRADE", "Armor downgraded cleanly! Step onto Pad 4 to run the Revive Simulation.", 3.0)
	elif id == 3 and _sim_step == 3:
		_sim_step = 4
		_update_sim_arrow()
		_refresh_overlay_for_stage(true)
		if UpgradeState.training_vault_cells < 25:
			UpgradeState.training_vault_cells = 25
			UpgradeState.vault_changed.emit()
		_begin_revive_cutscene()
	elif id > _sim_step and _sim_hint_cd <= 0.0:
		_sim_hint_cd = 1.2
		RetroAudio.play_bump()
		if _narrative:
			_narrative.show_transmission("SIM SEQUENCE", "Step onto Pad %d first before activating Pad %d." % [_sim_step + 1, id + 1], 2.4)

func _update_sim_arrow() -> void:
	if not is_instance_valid(_sim_pad_arrows):
		return
	if _sim_step >= 4:
		_sim_pad_arrows.visible = false
	else:
		_sim_pad_arrows.visible = true
		_sim_pad_arrows.position = Vector3(SIM_PAD_POS[_sim_step], 0.95, 0.0)

func is_revive_modal_open() -> bool:
	return _revive_modal != null and is_instance_valid(_revive_modal)

func _open_revive_sim_modal() -> void:
	# Ensure any running training cutscene yields cleanly before pausing SceneTree for modal.
	if _cutscene_phase == CutscenePhase.INTRO:
		_finish_intro_cutscene()
	else:
		_cutscene_phase = CutscenePhase.NONE
		_set_cutscene_ui_visible(false)
		if _camera:
			_camera.release_focus()
	if is_instance_valid(_overlay):
		_overlay.set_cutscene_hidden(true)

	get_tree().paused = true
	_revive_modal = CanvasLayer.new()
	_revive_modal.layer = 140
	_revive_modal.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_revive_modal)

	var bg := ColorRect.new()
	bg.color = CyberUIStyle.BACKDROP_SCRIM
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_revive_modal.add_child(bg)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", CyberUIStyle.make_panel_box(Color(0.03, 0.07, 0.15, 0.92), CyberUIStyle.GOLD_RIM, 10, 2))
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -280; panel.offset_right = 280; panel.offset_top = -125; panel.offset_bottom = 125
	_revive_modal.add_child(panel)

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)

	v.add_child(CyberUIStyle.make_label("SURVIVAL DIAGNOSTICS", 13, CyberUIStyle.GOLD_RIM, true, HORIZONTAL_ALIGNMENT_CENTER))
	var lbl := CyberUIStyle.make_label("EMERGENCY REVIVE SIMULATION\nSpend 25 Training Vault Cells to redeploy at site?", 16, Color(0.94, 0.98, 1.0), false, HORIZONTAL_ALIGNMENT_CENTER)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(lbl)

	var btn := Button.new()
	btn.text = "REVIVE NOW (-25 VAULT CELLS)"
	btn.custom_minimum_size = Vector2(300, 44)
	CyberUIStyle.style_button(btn, CyberUIStyle.GOLD_FILL, CyberUIStyle.GOLD_RIM, 15)
	btn.pressed.connect(func():
		UpgradeState.spend_revive()
		_player.revive_at_site()
		BossArenaPhysics.spawn_shockwave_ring(get_parent(), _player.global_position, 6.5, Color(1.0, 0.82, 0.24), 0.42)
		SciFiVisual3D.spawn_impact_sparks(get_parent(), _player.global_position + Vector3(0.0, 0.6, 0.0), Color(1.0, 0.85, 0.28), 14)
		get_tree().paused = false
		_revive_modal.queue_free()
		_revive_modal = null
		if is_instance_valid(_overlay):
			_overlay.set_cutscene_hidden(false)
		_unlock_gate(6)
		_enter_stage(7)
	)
	v.add_child(btn)

func _on_fatal_hit(pc: PlayerController) -> void:
	RetroAudio.play_bump()
	pc.recover_at_checkpoint(_checkpoint_pos + Vector3(0.0, 1.0, 0.0))

func _tick_cutscenes(delta: float) -> bool:
	if _cutscene_phase == CutscenePhase.NONE:
		return false

	var skip_held := Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_ESCAPE)
	var skip_pressed := skip_held and not _prev_skip_key
	_prev_skip_key = skip_held

	_cutscene_t += delta
	match _cutscene_phase:
		CutscenePhase.INTRO:
			if skip_pressed and _cutscene_t > 0.15:
				skip_cutscene()
				return true
			var u := clampf(_cutscene_t / 1.25, 0.0, 1.0)
			var px := lerpf(-1.2, 1.5, Ease.out_cubic(u))
			if is_instance_valid(_player):
				_player.global_position = Vector3(px, -0.82, 0.0)
				_player._update_active_visual(delta, 8.5 if u < 0.98 else 0.0, 0.0, true, false)
			for i in _bay_strips.size():
				if is_instance_valid(_bay_strips[i]) and _cutscene_t >= 0.20 + float(i) * 0.28:
					_bay_strips[i].material_override = SciFiVisual3D.get_mat("bay_strip_on", Color(0.18, 0.96, 1.0), 0.1, 0.9, Color(0.25, 1.85, 2.2))
			if _cutscene_t >= 1.20 and not _intro_burst_done:
				_intro_burst_done = true
				BossArenaPhysics.spawn_shockwave_ring(get_parent(), Vector3(1.5, -1.35, 0.0), 4.5, Color(0.18, 0.94, 1.0), 0.40)
				SciFiVisual3D.spawn_impact_sparks(get_parent(), Vector3(1.5, -0.6, 0.0), Color(0.22, 0.96, 1.0), 10)
			if _cutscene_t >= 1.25 and _camera:
				var pan_u := clampf((_cutscene_t - 1.25) / 0.70, 0.0, 1.0)
				_camera.zoom_to_focus(Vector3(lerpf(4.5, 4.0, pan_u), lerpf(1.35, 1.05, pan_u), 0.0), lerpf(7.2, 6.2, pan_u), 0.35)
			if _cutscene_t >= 2.0:
				_finish_intro_cutscene()
			return true

		CutscenePhase.REVIVE_PRE:
			if is_instance_valid(_player):
				_player._update_active_visual(delta, 0.0, 0.0, true, int(_cutscene_t * 16.0) % 2 == 0)
			if _cutscene_t >= 0.55:
				_cutscene_phase = CutscenePhase.NONE
				_open_revive_sim_modal()
			return true

		CutscenePhase.EXIT:
			if skip_pressed and _cutscene_t > 0.15:
				skip_cutscene()
				return true
			var u := clampf(_cutscene_t / 1.05, 0.0, 1.0)
			var next_x := lerpf(215.5, 221.2, Ease.out_cubic(u))
			if is_instance_valid(_player):
				_player.global_position = Vector3(next_x, _player.global_position.y, 0.0)
				_player._update_active_visual(delta, 10.5 if u < 0.98 else 0.0, 0.0, true, false)
			if u >= 0.92 and not _exit_launched_fx:
				_exit_launched_fx = true
				BossArenaPhysics.spawn_shockwave_ring(get_parent(), Vector3(221.2, -1.35, 0.0), 6.2, Color(0.24, 1.0, 0.58), 0.45)
				SciFiVisual3D.spawn_impact_sparks(get_parent(), Vector3(221.2, -0.4, 0.0), Color(0.28, 1.0, 0.62), 14)
				RetroAudio.play_jet_boost()
			if _cutscene_t >= 1.55:
				_finish_exit_cutscene()
			return true

	return false

func _process(delta: float) -> void:
	if not is_instance_valid(_player):
		return
	if _sim_hint_cd > 0.0:
		_sim_hint_cd = maxf(0.0, _sim_hint_cd - delta)

	if _tick_cutscenes(delta):
		return

	if _player.global_position.y < -2.35:
		_pit_timer += delta
		if _pit_timer > 0.12:
			_pit_timer = 0.0
			_on_fatal_hit(_player)
	else:
		_pit_timer = 0.0

	var px := _player.global_position.x
	match _stage:
		0:
			var move_r := Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT) or _player.touch_move_x > 0.15 or _player.velocity.x > 1.0
			var move_l := Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT) or _player.touch_move_x < -0.15 or _player.velocity.x < -1.0
			if move_r:
				_t_right += delta
			if move_l:
				_t_left += delta
			if _player.is_dashing or _player._dash_cooldown_timer > 0.0:
				_dash_used = true
			if _t_right >= 0.20 and _t_left >= 0.12 and _dash_used:
				_unlock_gate(0)
			if px >= 26.0:
				_enter_stage(1)
		1:
			if px >= 50.0:
				_unlock_gate(1)
			if px >= 56.0:
				_enter_stage(2)
		2:
			# Ensure player never runs completely out of ammo before hitting both targets
			if (is_instance_valid(_dummy_1) or is_instance_valid(_dummy_2)) and _player.ammo <= 1:
				_ammo_backup_t += delta
				if _ammo_backup_t >= 1.2:
					_ammo_backup_t = 0.0
					_player.add_ammo(8)
			if not is_instance_valid(_dummy_1) and not is_instance_valid(_dummy_2):
				_unlock_gate(2)
			if px >= 86.0:
				_enter_stage(3)
		3:
			if _player.evolution_stage >= 4:
				if not _evo_celebrated:
					_evo_celebrated = true
					BossArenaPhysics.spawn_shockwave_ring(get_parent(), _player.global_position, 5.5, Color(0.20, 0.96, 1.0), 0.40)
					if _game_manager and _game_manager.has_method("spawn_float_text"):
						_game_manager.call("spawn_float_text", "TRANSFORMER MECH ONLINE!", _player.global_position + Vector3(0.0, 1.8, 0.0), Color(0.22, 0.96, 1.0))
				_unlock_gate(3)
			if px >= 110.0:
				_enter_stage(4)
		4:
			if px >= 149.5:
				_unlock_gate(4)
			if px >= 154.0:
				_enter_stage(5)
		5:
			if _vault_banked:
				_unlock_gate(5)
			if px >= 178.0:
				_enter_stage(6)
		6:
			pass
		7:
			if px >= 215.5:
				_begin_exit_cutscene()
				return

	_refresh_overlay_for_stage()

func _attach_under_arrows(block: Node3D, col: Color) -> void:
	var arrow_root := Node3D.new()
	arrow_root.position = Vector3(0.0, -1.52, 0.06)
	block.add_child(arrow_root)
	SciFiVisual3D.attach_holo_arrows(arrow_root, 2, col, 0.0, 0.92, 0.0, 0.72, 1.45, true, 0.72)
