extends Node

var _failures: Array[String] = []

func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append("FAIL: " + msg)
		printerr("FAIL: ", msg)
	else:
		print("PASS: ", msg)

func _wait_phys(n: int = 2) -> void:
	var tree := get_tree()
	for _i in n:
		await tree.physics_frame

func _key(kc: int, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = kc
	ev.physical_keycode = kc
	ev.pressed = pressed
	Input.parse_input_event(ev)

func _get_vis(p1: PlayerController, stg: int) -> Node3D:
	if stg <= 3: return p1.get("_car_vis")
	if stg == 4: return p1.get("_tf_vis")
	if stg == 5: return p1.get("_titan_vis")
	return p1.get("_overlord_vis")

func _clear_bolts(wr: Node) -> void:
	for c in wr.get_children():
		if c is PlasmaBolt3D.PlayerBolt:
			c.queue_free()

func _latest_bolt(wr: Node) -> PlasmaBolt3D.PlayerBolt:
	var best: PlasmaBolt3D.PlayerBolt = null
	for c in wr.get_children():
		if c is PlasmaBolt3D.PlayerBolt and not c.is_queued_for_deletion():
			best = c as PlasmaBolt3D.PlayerBolt
	return best

func _ready() -> void:
	var abs_ucfg := ProjectSettings.globalize_path(UpgradeState.SAVE_PATH)
	var had_ucfg := FileAccess.file_exists(abs_ucfg)
	var prev_ucfg := FileAccess.get_file_as_bytes(abs_ucfg) if had_ucfg else PackedByteArray()

	UpgradeState.has_seen_intro = true
	UpgradeState.training_sandbox = true

	var main_ps := load("res://scenes/main.tscn") as PackedScene
	var gm := main_ps.instantiate()
	add_child(gm)
	for _i in 6:
		await get_tree().process_frame

	gm.start_endless_run(1)
	UpgradeState.training_sandbox = true
	for _i in 4:
		await get_tree().process_frame

	var p1: PlayerController = gm.get("_player1")
	var wr: Node3D = gm.get("_world_root")
	var lgen: EndlessLevelGenerator = gm.get("_level_gen")
	lgen.stop_generation()
	TerrainVisual3D.build_ground_span(wr, -10, 25, -2, -7, 0, false, false)

	# 1. Stages 1+Overdrive, 3, 4, 5, 6: moving LEFT (A) while aiming RIGHT and firing
	for stg in [1, 3, 4, 5, 6]:
		p1.global_position = Vector3(8.0, -0.5, 0.0)
		p1.velocity = Vector3.ZERO
		p1._apply_stage_setup(stg, false)
		if stg == 1:
			p1.activate_powerup(PowerupTypes.Kind.OVERDRIVE, 20.0)
		else:
			p1.clear_powerups()
		p1.ammo = 50
		p1.set("_shoot_timer", 0.0)
		p1.set("_fire_face_timer", 0.0)
		p1.touch_aim_vec = Vector2.ZERO
		p1.set("_has_mouse_aim", false)
		p1.set("_has_explicit_manual_aim", false)
		_clear_bolts(wr)

		_key(KEY_A, true)
		await _wait_phys(15)
		var vis := _get_vis(p1, stg)
		_assert(float(vis.get("_current_yaw")) < -60.0, "Stage %d turns LEFT when moving left (yaw=%.1f)" % [stg, float(vis.get("_current_yaw"))])

		p1.touch_aim_vec = Vector2(1.0, 0.1).normalized()
		_key(KEY_F, true)
		await _wait_phys(2)
		var bolt := _latest_bolt(wr)
		var muzzle := p1._get_muzzle_world_pos()
		_assert(bolt != null, "Stage %d spawned bolt while moving back & firing" % stg)
		_assert(float(vis.get("_current_yaw")) > 60.0, "Stage %d immediately faces RIGHT on shot (yaw=%.1f)" % [stg, float(vis.get("_current_yaw"))])
		_assert(muzzle.x > p1.global_position.x, "Stage %d muzzle is on RIGHT/front side (dx=%.2f)" % [stg, muzzle.x - p1.global_position.x])
		if bolt:
			_assert(bolt.dir.x > 0.5, "Stage %d bolt flies RIGHT (dir.x=%.2f)" % [stg, bolt.dir.x])

		var phase_start := float(vis.get("_run_phase")) if stg >= 4 else float(vis.get("_wheel_angle"))
		var stayed_right := true
		for _k in 5:
			await _wait_phys(2)
			if float(vis.get("_current_yaw")) <= 60.0 or p1.facing_dir < 0.0:
				stayed_right = false
		_assert(stayed_right, "Stage %d stays facing RIGHT during cooldown while moving back & holding fire" % stg)
		var phase_end := float(vis.get("_run_phase")) if stg >= 4 else float(vis.get("_wheel_angle"))
		_assert(phase_end < phase_start - 0.1, "Stage %d walks/rolls BACKWARD while facing & firing right (delta=%.2f)" % [stg, phase_end - phase_start])

		_key(KEY_F, false)
		p1.touch_aim_vec = Vector2.ZERO
		await _wait_phys(7)
		_assert(p1.facing_dir > 0.0, "Stage %d keeps facing RIGHT briefly during tap-fire hold" % stg)
		await _wait_phys(34)
		_assert(float(vis.get("_current_yaw")) < -50.0, "Stage %d returns to facing LEFT after stopping fire (yaw=%.1f)" % [stg, float(vis.get("_current_yaw"))])
		_key(KEY_A, false)

	# 2. Moving RIGHT (D) while aiming LEFT and firing
	p1.global_position = Vector3(8.0, -0.5, 0.0)
	p1.velocity = Vector3.ZERO
	p1._apply_stage_setup(4, false)
	p1.clear_powerups()
	p1.ammo = 50
	p1.set("_shoot_timer", 0.0)
	_clear_bolts(wr)
	_key(KEY_D, true)
	await _wait_phys(15)
	var tf_vis := _get_vis(p1, 4)
	_assert(float(tf_vis.get("_current_yaw")) > 60.0, "Moving right initially faces RIGHT")
	p1.touch_aim_vec = Vector2(-1.0, 0.0)
	_key(KEY_F, true)
	await _wait_phys(2)
	var b2 := _latest_bolt(wr)
	_assert(float(tf_vis.get("_current_yaw")) < -60.0 and p1._get_muzzle_world_pos().x < p1.global_position.x and b2 != null and b2.dir.x < -0.5, "Moving RIGHT + aiming LEFT faces LEFT and fires LEFT")
	_key(KEY_F, false)
	_key(KEY_D, false)
	p1.touch_aim_vec = Vector2.ZERO

	# 3. Desktop real MouseMotion + LMB right-aim while holding A (Stage 6 Overlord backpedal)
	p1.global_position = Vector3(8.0, -0.5, 0.0)
	p1.velocity = Vector3.ZERO
	p1._apply_stage_setup(6, false)
	p1.clear_powerups()
	p1.ammo = 50
	p1.set("_shoot_timer", 0.0)
	p1.set("_fire_face_timer", 0.0)
	p1.touch_controls_active = false
	_clear_bolts(wr)
	var ov_vis := _get_vis(p1, 6)
	var cam := gm.get("_camera") as Camera3D
	var mouse_right_px: Vector2 = cam.unproject_position(p1.global_position + Vector3(6.0, 0.8, 0.0)) if cam else Vector2(980, 420)
	get_viewport().warp_mouse(mouse_right_px)
	var mm := InputEventMouseMotion.new()
	mm.position = mouse_right_px
	mm.relative = Vector2(40, 0)
	Input.parse_input_event(mm)
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.position = mouse_right_px
	mb.pressed = true
	Input.parse_input_event(mb)
	await _wait_phys(2)
	_key(KEY_A, true)
	var ov_ph0 := float(ov_vis.get("_run_phase"))
	await _wait_phys(10)
	var ov_ph1 := float(ov_vis.get("_run_phase"))
	var b_mouse := _latest_bolt(wr)
	_assert(float(ov_vis.get("_current_yaw")) > 60.0 and p1.facing_dir > 0.0 and b_mouse != null and b_mouse.dir.x > 0.5, "Desktop mouse right + LMB while moving LEFT faces RIGHT and fires RIGHT")
	_assert(ov_ph1 < ov_ph0 - 0.1, "Overlord walks BACKWARD under real mouse+LMB fire (delta=%.2f)" % (ov_ph1 - ov_ph0))
	var mb_rel := InputEventMouseButton.new()
	mb_rel.button_index = MOUSE_BUTTON_LEFT
	mb_rel.position = mouse_right_px
	mb_rel.pressed = false
	Input.parse_input_event(mb_rel)
	_key(KEY_A, false)
	await _wait_phys(2)

	# 4. Keyboard-only (no independent aim): switching D -> A while holding F turns LEFT and fires LEFT
	p1.global_position = Vector3(8.0, -0.5, 0.0)
	p1.velocity = Vector3.ZERO
	p1._apply_stage_setup(4, false)
	p1.set("_shoot_timer", 0.0)
	p1.set("_fire_face_timer", 0.0)
	p1.set("_has_mouse_aim", false)
	p1.set("_has_explicit_manual_aim", false)
	p1.set("_mouse_screen_ready", false)
	_clear_bolts(wr)
	_key(KEY_D, true)
	_key(KEY_F, true)
	await _wait_phys(6)
	_key(KEY_D, false)
	_key(KEY_A, true)
	await _wait_phys(6)
	p1.set("_shoot_timer", 0.0)
	_clear_bolts(wr)
	await _wait_phys(2)
	var b3 := _latest_bolt(wr)
	_assert(p1.facing_dir < 0.0 and float(tf_vis.get("_current_yaw")) < -60.0 and b3 != null and b3.dir.x < -0.5, "Keyboard-only D->A while holding F turns LEFT and fires LEFT")
	_key(KEY_F, false)
	_key(KEY_A, false)

	# 5. Near-body cursor flip guard (_compute_mouse_aim_dir)
	var near_right: Vector2 = p1.call("_compute_mouse_aim_dir", p1.global_position + Vector3(0.35, 0.2, 0.0), p1.global_position + Vector3(0.85, 0.4, 0.0), p1.global_position.x)
	_assert(near_right.x > 0.0, "Cursor slightly right of body center aims RIGHT inside muzzle x (aim.x=%.2f)" % near_right.x)
	var near_left: Vector2 = p1.call("_compute_mouse_aim_dir", p1.global_position + Vector3(-0.35, 0.2, 0.0), p1.global_position + Vector3(-0.85, 0.4, 0.0), p1.global_position.x)
	_assert(near_left.x < 0.0, "Cursor slightly left of body center aims LEFT inside muzzle x (aim.x=%.2f)" % near_left.x)

	# 6. GiantCombinerController + GigaFusionVisual3D: moving LEFT (A) while aiming RIGHT (arrows) snaps torso & muzzles RIGHT
	gm.start_local_coop_run(true)
	UpgradeState.training_sandbox = true
	await _wait_phys(4)
	var coop_mgr: CoopManager = gm.get("_coop_mgr")
	coop_mgr.fusion_charge = 100.0
	coop_mgr.try_trigger_fusion()
	await _wait_phys(4)
	var combiner: GiantCombinerController = coop_mgr.active_combiner
	_assert(is_instance_valid(combiner), "GiantCombinerController spawned for fusion check")
	if is_instance_valid(combiner):
		_clear_bolts(wr)
		_key(KEY_A, true)
		await _wait_phys(10)
		_key(KEY_RIGHT, true)
		_key(KEY_F, true)
		await _wait_phys(2)
		var gvis: GigaFusionVisual3D = combiner.get("_visual")
		var muzzles := gvis.get_muzzle_positions()
		var cb := _latest_bolt(wr)
		_assert(muzzles.size() == 2 and muzzles[0].x > combiner.global_position.x and muzzles[1].x > combiner.global_position.x, "GiantCombiner muzzles orient RIGHT when moving left & firing right")
		_assert(cb != null and cb.dir.x > 0.5, "GiantCombiner bolt fires RIGHT when moving left & aiming right")
		_key(KEY_F, false)
		_key(KEY_RIGHT, false)
		_key(KEY_A, false)
		var gf_phase_0 := float(gvis.get("_run_phase"))
		for _j in 6:
			gvis.update_visual(0.016, -12.0, 0.0, true, 1.0)
		var gf_phase_1 := float(gvis.get("_run_phase"))
		_assert(gf_phase_1 < gf_phase_0 - 0.1, "GigaFusion walks BACKWARD when moving left while facing right (delta=%.2f)" % (gf_phase_1 - gf_phase_0))

	if had_ucfg:
		var uw := FileAccess.open(abs_ucfg, FileAccess.WRITE)
		uw.store_buffer(prev_ucfg)
		uw.close()
	elif FileAccess.file_exists(abs_ucfg):
		DirAccess.remove_absolute(abs_ucfg)

	UpgradeState.training_sandbox = false
	UpgradeState.load_all()

	print("=== FIRING DIRECTION VERIFY SUMMARY: %d failures ===" % _failures.size())
	get_tree().quit(1 if _failures.size() > 0 else 0)
