extends Node

const SCRATCH_DIR := "/home/adnan/.t3/userdata/providers/antigravity/dcf638f6acb03abd4359c18641bc024a0ed91d02f1574c2880def3b2a75689aa/antigravity-acp/brain/f6d19de9-cd05-4909-b226-271ccfe99e0f/scratch"

var _failures: Array[String] = []

func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append("FAIL: " + msg)
		printerr("FAIL: ", msg)
	else:
		print("PASS: ", msg)

func _wait_frames(n: int = 3) -> void:
	var tree := get_tree()
	for _i in n:
		await tree.process_frame

func _wait_phys(n: int = 3) -> void:
	var tree := get_tree()
	for _i in n:
		await tree.physics_frame

func _snap(file_name: String) -> void:
	await _wait_frames(3)
	var vp := get_viewport()
	if vp and vp.get_texture() and DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(SCRATCH_DIR)
		var img := vp.get_texture().get_image()
		if img != null and img.get_width() > 0:
			var err := img.save_png(SCRATCH_DIR + "/" + file_name)
			print("Saved screenshot %s (err=%d)" % [file_name, err])

func _tap_jump(p: PlayerController) -> void:
	p.touch_jump_queued = true
	p.touch_jump_held = true
	await _wait_phys(2)
	p.touch_jump_held = false

func _tap_dash(p: PlayerController) -> void:
	p.touch_dash_queued = true
	await _wait_phys(1)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var prev_intro := UpgradeState.has_seen_intro
	var prev_sandbox := UpgradeState.training_sandbox
	UpgradeState.has_seen_intro = true
	UpgradeState.training_sandbox = true

	var main_ps := load("res://scenes/main.tscn") as PackedScene
	var gm := main_ps.instantiate()
	add_child(gm)
	await _wait_frames(8)

	var hud := gm.get("_hud") as GameHudUI
	var panel: Variant = hud.get_mobility_hud_panel()
	_assert(panel != null, "GameHudUI instantiated MobilityHudPanel")

	# 1. Hidden on Title Ready
	var p1 := gm.get("_player1") as PlayerController
	_assert(panel.call("get_slot_for_actor", p1) == null, "HUD mobility panel hidden on Title screen")

	# 2. Endless Run Stage 1: fixed HUD position (194, 90), 1/1 jump + dash ready
	gm.start_endless_run(1)
	p1 = gm.get("_player1") as PlayerController
	for _i in 25:
		await _wait_phys(1)
		if p1.is_on_floor():
			break
	await _wait_frames(3)
	var w1: Variant = panel.call("get_slot_for_actor", p1)
	var anchor_start := Vector2(w1.position)
	_assert(w1 != null and w1.visible, "Stage 1 HUD mobility panel visible during active run")
	_assert(anchor_start.is_equal_approx(Vector2(194.0, 90.0)), "Panel is fixed at static HUD anchor (194, 90), got %s" % str(anchor_start))
	_assert(int(w1.state.get("max_jumps", -1)) == 1 and int(w1.state.get("jumps_left", -1)) == 1, "Stage 1 shows 1/1 jump charge")
	_assert(bool(w1.state.get("has_dash", false)) and bool(w1.state.get("dash_ready", false)), "Stage 1 shows 1/1 dash ready")

	# Move player far forward & jump to verify widget stays anchored statically in HUD
	var start_px := p1.global_position.x
	p1.touch_move_x = 1.0
	await _tap_jump(p1)
	await _wait_phys(12)
	await _wait_frames(2)
	p1.touch_move_x = 0.0
	_assert(p1.global_position.x > start_px + 1.5 and w1.position.is_equal_approx(anchor_start), "HUD mobility panel stays fixed (does not float/move) while player moves & jumps")

	for _i in 60:
		await _wait_phys(2)
		if p1.is_on_floor():
			break

	# 2b. Verify mid-air first jump when not touching ground (Stage 1 Car)
	p1.global_position = Vector3(2.0, 4.5, 0.0)
	p1.velocity = Vector3.ZERO
	p1.reset_physics_interpolation()
	await _wait_phys(8) # Clear cached floor state and drain full 0.12s coyote window
	p1.set("_first_jump_available", true)
	_assert(not p1.is_on_floor() and float(p1.get("_coyote_timer")) <= 0.0, "Stage 1 Car is airborne past coyote time (coy=%.3f)" % float(p1.get("_coyote_timer")))
	await _tap_jump(p1)
	await _wait_phys(1)
	_assert(p1.velocity.y > 14.0 and int(w1.state.get("jumps_left", -1)) == 0, "Stage 1 Car executes first jump while not touching ground (vy=%.1f)" % p1.velocity.y)
	p1.velocity.y = -1.0
	await _tap_jump(p1)
	await _wait_phys(1)
	_assert(p1.velocity.y < 5.0, "Stage 1 Car cannot double-jump after consuming its airborne first jump (vy=%.1f)" % p1.velocity.y)
	for _i in 90:
		await _wait_phys(2)
		if p1.is_on_floor():
			break
	await _wait_frames(2)
	_assert(p1.is_on_floor() and int(w1.state.get("jumps_left", -1)) == 1, "Landing restores Stage 1 Car first jump cleanly")
	p1.global_position = Vector3(2.0, -0.4, 0.0)
	p1.velocity = Vector3.ZERO
	p1.reset_physics_interpolation()
	for _i in 30:
		await _wait_phys(1)
		if p1.is_on_floor():
			break

	# 3. Evolve Stage 5 Titan (2/2) -> Stage 6 Overlord (3/3)
	p1._apply_stage_setup(5, false)
	await _wait_phys(3)
	await _wait_frames(2)
	_assert(int(w1.state.get("max_jumps", -1)) == 2 and int(w1.state.get("jumps_left", -1)) == 2, "Stage 5 Titan shows 2/2 jumps")

	p1._apply_stage_setup(6, false)
	await _wait_phys(3)
	await _wait_frames(2)
	_assert(int(w1.state.get("max_jumps", -1)) == 3 and int(w1.state.get("jumps_left", -1)) == 3, "Stage 6 Overlord shows 3/3 jumps")

	await _tap_jump(p1)
	await _wait_phys(4)
	await _wait_frames(2)
	_assert(int(w1.state.get("jumps_left", -1)) == 2, "Overlord shows 2/3 jumps after ground jump (got %s)" % str(w1.state.get("jumps_left")))

	await _tap_jump(p1)
	await _wait_phys(3)
	await _wait_frames(2)
	_assert(int(w1.state.get("jumps_left", -1)) == 1, "Overlord shows 1/3 jumps after 1st air jump (got %s)" % str(w1.state.get("jumps_left")))
	await _snap("01_hud_overlord_midair_1jump.png")

	await _tap_jump(p1)
	await _wait_phys(3)
	await _wait_frames(2)
	_assert(int(w1.state.get("jumps_left", -1)) == 0, "Overlord shows 0/3 jumps after 2nd air jump (got %s)" % str(w1.state.get("jumps_left")))

	for _i in 90:
		await _wait_phys(2)
		if p1.is_on_floor():
			break
	await _wait_frames(2)
	_assert(p1.is_on_floor() and int(w1.state.get("jumps_left", -1)) == 3, "Landing restores all 3/3 jumps (got %s)" % str(w1.state.get("jumps_left")))

	# 4. HYPER bonus 4th jump pip
	p1.activate_powerup(PowerupTypes.Kind.HYPER, 6.0)
	await _wait_phys(2)
	await _wait_frames(2)
	_assert(int(w1.state.get("max_jumps", -1)) == 4 and bool(w1.state.get("hyper_bonus_active", false)), "HYPER adds bonus 4th jump pip on Overlord")
	p1.clear_powerups()
	p1._apply_stage_setup(6, false)
	await _wait_phys(2)
	await _wait_frames(2)

	# 5. Dash meter active + cooldown + recovery + mid-air lock
	await _tap_dash(p1)
	await _wait_frames(2)
	_assert(bool(w1.state.get("dash_active", false)) and not bool(w1.state.get("dash_ready", true)), "Dash meter enters SURGE and leaves ready state")
	await _snap("02_hud_dash_cooldown.png")
	await _wait_phys(16)
	await _wait_frames(2)
	var mid_frac := float(w1.state.get("dash_cooldown_frac", 0.0))
	_assert(not bool(w1.state.get("dash_ready", true)) and mid_frac > 0.05 and mid_frac < 0.99, "Dash meter fills smoothly during cooldown (frac=%.2f)" % mid_frac)

	for _i in 65:
		await _wait_phys(2)
		if bool(w1.state.get("dash_ready", false)):
			break
	await _wait_frames(2)
	_assert(bool(w1.state.get("dash_ready", false)) and float(w1.state.get("dash_cooldown_frac", 0.0)) >= 0.99, "Dash meter recovers to RDY after cooldown")

	p1.global_position = Vector3(2.0, -0.4, 0.0)
	p1.velocity = Vector3.ZERO
	p1.reset_physics_interpolation()
	for _i in 30:
		await _wait_phys(1)
		if p1.is_on_floor():
			break

	p1.velocity.y = 32.0
	await _wait_phys(10)
	await _tap_dash(p1)
	p1._dash_timer = 0.0
	p1._dash_cooldown_timer = 0.0
	p1.is_dashing = false
	p1.velocity.y = 6.0
	await _wait_phys(2)
	await _wait_frames(2)
	_assert(bool(w1.state.get("dash_air_spent", false)) and not bool(w1.state.get("dash_ready", true)), "Air-spent dash shows AIR lock state until landing")
	for _i in 100:
		await _wait_phys(2)
		if p1.is_on_floor():
			break
	await _wait_frames(2)
	_assert(p1.is_on_floor() and bool(w1.state.get("dash_ready", false)), "Landing unlocks air-spent dash cleanly")

	# 6. Co-op fixed P1 + P2 bays + Giga-Fusion
	gm.start_local_coop_run(true)
	await _wait_phys(4)
	await _wait_frames(4)
	var coop_mgr := gm.get("_coop_mgr") as CoopManager
	var cp1 := coop_mgr.player1
	var cp2 := coop_mgr.player2
	cp1._apply_stage_setup(6, false)
	cp2._apply_stage_setup(5, false)
	await _wait_phys(3)
	await _wait_frames(3)
	var cw1: Variant = panel.call("get_slot_for_actor", cp1)
	var cw2: Variant = panel.call("get_slot_for_actor", cp2)
	_assert(cw1 != null and cw2 != null, "Local Co-op renders fixed HUD bays for P1 and P2")
	_assert(cw1.position.is_equal_approx(Vector2(194.0, 90.0)) and cw2.position.is_equal_approx(Vector2(194.0, 152.0)), "Co-op P1 (194,90) & P2 (194,152) bays sit cleanly above powerup tray (y=202)")
	_assert(int(cw1.state.get("max_jumps", -1)) == 3 and int(cw2.state.get("max_jumps", -1)) == 2, "Co-op P1 (Overlord=3) & P2 (Titan=2) display independent counts")
	_assert(cp1._coop_tag.position.is_equal_approx(Vector3(0.0, 1.48, 0.15)), "Co-op P1/P2 overhead tag restored to original height")
	await _snap("03_hud_coop_mobility.png")

	coop_mgr.fusion_charge = 100.0
	coop_mgr.try_trigger_fusion()
	await _wait_phys(4)
	await _wait_frames(4)
	var comb := coop_mgr.active_combiner
	var wcomb: Variant = panel.call("get_slot_for_actor", comb)
	_assert(panel.call("get_slot_for_actor", cp1) == null and panel.call("get_slot_for_actor", cp2) == null, "Suspended Co-op players hide P1/P2 bays during Giga-Fusion")
	_assert(wcomb != null and wcomb.position.is_equal_approx(Vector2(194.0, 90.0)) and int(wcomb.state.get("max_jumps", -1)) == 3 and not bool(wcomb.state.get("has_dash", true)), "GiantCombiner shows 3-jump FUSE state cleanly in main HUD bay")

	gm.toggle_pause()
	await _wait_frames(2)
	_assert(gm.state == gm.RunState.PAUSED and panel.call("get_slot_for_actor", comb) != null, "HUD mobility panel stays intact while paused")
	gm.toggle_pause()
	await _wait_frames(2)

	UpgradeState.has_seen_intro = prev_intro
	UpgradeState.training_sandbox = prev_sandbox
	print("=== MOBILITY HUD VERIFY SUMMARY: %d failures ===" % _failures.size())
	get_tree().quit(1 if _failures.size() > 0 else 0)
