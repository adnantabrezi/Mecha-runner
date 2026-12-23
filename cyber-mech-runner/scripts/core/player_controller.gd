class_name PlayerController
extends CharacterBody3D

signal state_changed

const GRAVITY := -31.392 # -9.81 * 3.2
const FALL_GRAVITY_MULT := 1.85
const LOW_JUMP_GRAVITY_MULT := 2.10
const MAX_FALL_SPEED := -22.0
const COYOTE_TIME := 0.12
const JUMP_BUFFER_TIME := 0.12
const DASH_DURATION := 0.18
const MOVE_SPEED_MULT := 1.25

var player_slot: int = 0
var is_remote_mirror: bool = false
var network_input_only: bool = false
var tutorial_intercept_death: bool = false

var evolution_stage: int = 1
var powerup_count: int = 0
var has_energy_shield: bool = false
var ammo: int = 0
var facing_dir: float = 1.0
var is_dashing: bool = false
var is_downed: bool = false
var revive_progress: float = 0.0
var is_suspended_in_fusion: bool = false
var is_dead: bool = false
var external_cutscene_hold: bool = false
var air_jumps_remaining: int = 0

var _col_shape: CollisionShape3D
var _box_shape: BoxShape3D
var _visual_root: Node3D
var _car_vis: CarVisual3D
var _tf_vis: TransformerVisual3D
var _titan_vis: TitanVisual3D
var _overlord_vis: OverlordVisual3D
var active_powerups: Dictionary = {}
var _powerup_order_seq: int = 0
var _aegis_hit_cds: Dictionary = {}
var _downed_ring: MeshInstance3D
var _coop_tag: Label3D
var _reticle_node: Node3D
var _reticle_ring: Node3D
var _reticle_tick_mat: StandardMaterial3D

var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _first_jump_available: bool = true
var _shoot_timer: float = 0.0
var _fire_face_timer: float = 0.0
var _fire_face_dir: float = 0.0
var _dash_timer: float = 0.0
var _was_dashing_physics: bool = false
var _dash_cooldown_timer: float = 0.0
var _dash_dir: float = 1.0
var _air_dash_available: bool = true
var _dash_hit_ids: Dictionary = {}
var _invuln_timer: float = 0.0
var _ext_push_timer: float = 0.0
var _ext_push_vx: float = 0.0
var _was_grounded: bool = false
var _active_platform: Node3D = null
var _last_platform_vel: Vector3 = Vector3.ZERO
var _net_target_pos: Vector3 = Vector3.ZERO
var _has_net_target_pos: bool = false
var _death_pos: Vector3 = Vector3.ZERO
var _has_death_pos: bool = false
var _last_safe_ground_pos: Vector3 = Vector3.ZERO
var _has_last_safe_ground_pos: bool = false

var _squash_timer: float = 0.0
var _squash_dur: float = 0.1
var _squash_target: Vector3 = Vector3.ONE

var _aim_dir: Vector2 = Vector2.RIGHT
var _has_mouse_aim: bool = false
var _has_explicit_manual_aim: bool = false
var _has_cursor_world: bool = false
var _mouse_screen_ready: bool = false
var _last_mouse_screen: Vector2 = Vector2.ZERO
var _mouse_aim_world: Vector3 = Vector3.ZERO
var _cursor_screen_pos: Vector2 = Vector2.ZERO
var _has_cursor_screen_pos: bool = false
var _last_vp_mouse: Vector2 = Vector2.ZERO

# Touch / external input state
var touch_move_x: float = 0.0
var touch_jump_held: bool = false
var touch_jump_queued: bool = false
var touch_fire_held: bool = false
var touch_dash_queued: bool = false
var touch_aim_vec: Vector2 = Vector2.ZERO
var touch_controls_active: bool = false

# Network / injected input state
var net_move_x: float = 0.0
var net_jump_held: bool = false
var net_jump_queued: bool = false
var net_fire_held: bool = false
var net_dash_queued: bool = false
var net_aim_dir: Vector2 = Vector2.RIGHT

var on_tutorial_fatal_hit: Callable = Callable()
var on_player_died: Callable = Callable()
var on_spawn_bolt: Callable = Callable()
var game_manager: Node = null

var mutator_speed_mult: float = 1.0
var mutator_fire_cd_mult: float = 1.0
var mutator_dmg_mult: int = 1
var mutator_no_shield: bool = false

func reset_mutators() -> void:
	mutator_speed_mult = 1.0
	mutator_fire_cd_mult = 1.0
	mutator_dmg_mult = 1
	mutator_no_shield = false

var is_super: bool:
	get: return evolution_stage >= 2
var is_armed_car: bool:
	get: return evolution_stage >= 3
var is_transformer: bool:
	get: return evolution_stage >= 4
var is_titan_mech: bool:
	get: return evolution_stage >= 5
var is_overlord_mech: bool:
	get: return evolution_stage >= 6
var is_mech_form: bool:
	get: return evolution_stage >= 4
var can_shoot: bool:
	get: return evolution_stage >= 2 or has_powerup(PowerupTypes.Kind.OVERDRIVE)

var stage_name: String:
	get:
		match evolution_stage:
			1: return "CYBER CAR"
			2: return "SUPER CAR"
			3: return "GUN CAR"
			4: return "TRANSFORMER MECH"
			5: return "APEX TITAN"
			6: return "OVERLORD MECH"
		return "CYBER CAR"

var max_ammo: int:
	get:
		var base := 30
		if evolution_stage == 5: base = 40
		elif evolution_stage >= 6: base = 50
		return base + UpgradeState.capacitor_level * 10

var max_air_jumps: int:
	get:
		var base := 0
		if evolution_stage == 5: base = 1
		elif evolution_stage >= 6: base = 2
		if has_powerup(PowerupTypes.Kind.HYPER):
			base += 1
		return base

var shoot_cooldown: float:
	get:
		var cd := 0.22
		if evolution_stage >= 6: cd = 0.14
		elif evolution_stage == 5: cd = 0.17
		var wspec := WeaponModules.get_spec(UpgradeState.equipped_weapon)
		cd *= float(wspec.get("cooldown_mult", 1.0)) * mutator_fire_cd_mult
		if has_powerup(PowerupTypes.Kind.OVERDRIVE):
			cd *= 0.50
		return maxf(0.05, cd)

var run_speed: float:
	get:
		var b := 9.5
		match evolution_stage:
			3: b = 10.4
			4: b = 11.5
			5: b = 12.2
			6: b = 13.0
		var pu_mult := 1.35 if has_powerup(PowerupTypes.Kind.HYPER) else 1.0
		return b * MOVE_SPEED_MULT * (1.0 + float(UpgradeState.thruster_level) * 0.06) * pu_mult * mutator_speed_mult

var dash_cooldown_duration: float:
	get:
		var base := maxf(0.45, 0.85 - float(UpgradeState.thruster_level) * 0.08)
		if has_powerup(PowerupTypes.Kind.HYPER):
			base *= 0.50
		return base

var can_dash: bool:
	get:
		return (not is_dead) and (not is_downed) and (not is_suspended_in_fusion) and _dash_cooldown_timer <= 0.0 and _dash_timer <= 0.0001 and (is_on_floor() or _coyote_timer > 0.0 or _air_dash_available)

func get_mobility_indicator_state() -> Dictionary:
	var vis := visible and (not is_suspended_in_fusion) and (not external_cutscene_hold) and (not (is_dead and not CoopSessionConfig.is_coop))
	var max_j := 1 + max_air_jumps
	var grounded := is_on_floor()
	var ground_avail := 1 if (grounded or _coyote_timer > 0.0 or _first_jump_available) else 0
	var jumps_left := clampi(ground_avail + air_jumps_remaining, 0, max_j)
	var dash_active := _dash_timer > 0.0001
	var dash_ready := can_dash
	var dash_air_spent := (not grounded) and _coyote_timer <= 0.0 and (not _air_dash_available) and _dash_cooldown_timer <= 0.0 and (not dash_active)
	var total_cd := maxf(0.1, dash_cooldown_duration)
	var dash_frac := 1.0
	if dash_active:
		dash_frac = clampf(_dash_timer / DASH_DURATION, 0.0, 1.0)
	elif _dash_cooldown_timer > 0.0:
		dash_frac = clampf(1.0 - (_dash_cooldown_timer / total_cd), 0.0, 1.0)
	return {
		"visible": vis,
		"downed": is_downed or is_dead,
		"max_jumps": max_j,
		"jumps_left": jumps_left,
		"hyper_bonus_active": has_powerup(PowerupTypes.Kind.HYPER),
		"grounded": grounded,
		"has_dash": true,
		"dash_ready": dash_ready,
		"dash_active": dash_active,
		"dash_air_spent": dash_air_spent,
		"dash_cooldown_frac": dash_frac,
		"accent_color": Color(0.24, 1.0, 0.62) if player_slot == 1 else Color(0.18, 0.94, 1.0),
	}

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	axis_lock_linear_z = true
	axis_lock_angular_x = true
	axis_lock_angular_y = true
	axis_lock_angular_z = true
	floor_max_angle = deg_to_rad(52.0)
	floor_snap_length = 0.25
	# Use Godot platform floor tracking for jitter-free horizontal/vertical carry while keeping
	# PLATFORM_ON_LEAVE_DO_NOTHING so we apply Unity's exact horizontal + upward-only jump inheritance.
	platform_floor_layers = SciFiVisual3D.LAYER_WORLD
	platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_DO_NOTHING
	collision_layer = SciFiVisual3D.LAYER_PLAYER
	collision_mask = SciFiVisual3D.LAYER_WORLD | SciFiVisual3D.LAYER_ENEMY | SciFiVisual3D.LAYER_DESTRUCTIBLE

	_col_shape = CollisionShape3D.new()
	_box_shape = BoxShape3D.new()
	_box_shape.size = Vector3(1.25, 0.72, 1.0)
	_col_shape.shape = _make_chamfered_box_shape(_box_shape.size, 0.08)
	add_child(_col_shape)

	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

	_car_vis = CarVisual3D.new()
	_visual_root.add_child(_car_vis)

	_tf_vis = TransformerVisual3D.new()
	_tf_vis.visible = false
	_visual_root.add_child(_tf_vis)

	_titan_vis = TitanVisual3D.new()
	_titan_vis.visible = false
	_visual_root.add_child(_titan_vis)

	_overlord_vis = OverlordVisual3D.new()
	_overlord_vis.visible = false
	_visual_root.add_child(_overlord_vis)

	_create_coop_and_aim_visuals()
	apply_equipped_skin()
	if not UpgradeState.skin_changed.is_connected(apply_equipped_skin):
		UpgradeState.skin_changed.connect(apply_equipped_skin)
	_apply_stage_setup(1, false)

func apply_equipped_skin() -> void:
	if player_slot != 0:
		return
	var sid := UpgradeState.equipped_skin
	var gid := UpgradeState.equipped_glow
	if _car_vis: _car_vis.apply_skin(sid, gid)
	if _tf_vis: _tf_vis.apply_skin(sid, gid)
	if _titan_vis: _titan_vis.apply_skin(sid, gid)
	if _overlord_vis: _overlord_vis.apply_skin(sid, gid)
	_sync_outline_layers()

func _create_coop_and_aim_visuals() -> void:

	# Downed revive ring
	var ring_mat := SciFiVisual3D.get_mat("downed_ring", Color(1.0, 0.45, 0.12, 0.75), 0.1, 0.9, Color(2.4, 0.7, 0.1), true)
	_downed_ring = SciFiVisual3D.make_cylinder(1.15, 0.08, ring_mat, false)
	_downed_ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_downed_ring.visible = false
	add_child(_downed_ring)

	# Coop overhead tag
	_coop_tag = Label3D.new()
	_coop_tag.text = "P1"
	_coop_tag.font_size = 42
	_coop_tag.pixel_size = 0.01
	_coop_tag.position = Vector3(0.0, 1.48, 0.15)
	_coop_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_coop_tag.no_depth_test = true
	_coop_tag.visible = false
	add_child(_coop_tag)

	# Unity PlayerController2D.EnsureAimSight: rotating 4-tick crosshair + gold center dot (cursor only, no laser beam)
	_reticle_node = Node3D.new()
	_reticle_node.name = "PlayerAimReticle"
	_reticle_node.top_level = true
	_reticle_node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_reticle_node.visible = false
	add_child(_reticle_node)

	_reticle_ring = Node3D.new()
	_reticle_ring.name = "ReticleRing"
	_reticle_node.add_child(_reticle_ring)

	_reticle_tick_mat = _make_reticle_mat(Color(0.18, 0.95, 1.0), Color(0.30, 1.9, 2.2))
	for i in 4:
		var a := float(i) * PI * 0.5
		var tick := SciFiVisual3D.make_box(Vector3(0.14, 0.045, 0.04), _reticle_tick_mat, false)
		tick.name = "Tick_%d" % i
		tick.position = Vector3(cos(a) * 0.26, sin(a) * 0.26, 0.0)
		tick.rotation_degrees = Vector3(0.0, 0.0, float(i) * 90.0)
		_reticle_ring.add_child(tick)

	var dot_mat := _make_reticle_mat(Color(1.0, 0.88, 0.28), Color(2.4, 1.8, 0.35))
	var dot := SciFiVisual3D.make_sphere(0.045, dot_mat, false)
	dot.name = "ReticleCenter"
	_reticle_node.add_child(dot)

func _make_reticle_mat(albedo: Color, emission: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(
		clampf(albedo.r * 0.55 + emission.r * 0.35, 0.0, 1.0),
		clampf(albedo.g * 0.55 + emission.g * 0.35, 0.0, 1.0),
		clampf(albedo.b * 0.55 + emission.b * 0.35, 0.0, 1.0),
		1.0
	)
	m.no_depth_test = true
	m.render_priority = 20
	return m

func configure_as_p2() -> void:
	player_slot = 1
	if _reticle_tick_mat:
		_reticle_tick_mat.albedo_color = Color(0.24, 1.0, 0.58, 1.0)
	_car_vis.set_p2_style()
	_tf_vis.set_p2_style()
	_titan_vis.set_p2_style()
	_overlord_vis.set_p2_style()
	_coop_tag.text = "P2"
	_coop_tag.modulate = Color(0.24, 1.0, 0.62)
	_coop_tag.visible = true

func show_p1_coop_tag(show: bool) -> void:
	_coop_tag.text = "P1"
	_coop_tag.modulate = Color(0.18, 0.94, 1.0)
	_coop_tag.visible = show

func reset_for_run() -> void:
	is_dead = false
	is_downed = false
	is_remote_mirror = false
	network_input_only = false
	_has_net_target_pos = false
	revive_progress = 0.0
	is_suspended_in_fusion = false
	external_cutscene_hold = false
	is_dashing = false
	_was_dashing_physics = false
	_dash_timer = 0.0
	_fire_face_timer = 0.0
	_fire_face_dir = 0.0
	_dash_cooldown_timer = 0.0
	_dash_hit_ids.clear()
	_invuln_timer = 0.0
	_ext_push_timer = 0.0
	_ext_push_vx = 0.0
	_active_platform = null
	_last_platform_vel = Vector3.ZERO
	_death_pos = Vector3.ZERO
	_has_death_pos = false
	_last_safe_ground_pos = Vector3.ZERO
	_has_last_safe_ground_pos = false
	velocity = Vector3.ZERO
	facing_dir = 1.0
	_col_shape.disabled = false
	_downed_ring.visible = false
	apply_equipped_skin()
	_has_mouse_aim = false
	_has_explicit_manual_aim = false
	_has_cursor_world = false
	_mouse_screen_ready = false
	_has_cursor_screen_pos = false
	_aim_dir = Vector2.RIGHT
	if _reticle_node:
		_reticle_node.visible = false
	powerup_count = 0
	ammo = 0
	has_energy_shield = false
	_first_jump_available = true
	_coyote_timer = 0.0
	_jump_buffer_timer = 0.0
	clear_powerups()
	_apply_stage_setup(1, false)
	apply_hangar_loadout()
	_sync_shield_visual()
	_sync_powerup_visuals()
	state_changed.emit()

func apply_hangar_loadout() -> void:
	var armor_lv := UpgradeState.armor_level
	if armor_lv >= 1 and not mutator_no_shield:
		has_energy_shield = true
	if armor_lv >= 3 and evolution_stage < 3:
		_apply_stage_setup(3, false)
		ammo = maxi(ammo, 14 + UpgradeState.capacitor_level * 4)
	elif armor_lv >= 2 and evolution_stage < 2:
		_apply_stage_setup(2, false)
		ammo = maxi(ammo, 10 + UpgradeState.capacitor_level * 4)
	if mutator_no_shield:
		has_energy_shield = false
	_sync_shield_visual()

func grant_training_weapon_module(ammo_grant: int = 14) -> void:
	if evolution_stage < 3:
		_apply_stage_setup(3, false)
	ammo = mini(max_ammo, maxi(ammo, ammo_grant))
	RetroAudio.play_powerup()
	state_changed.emit()

func grant_training_energy_shield() -> void:
	has_energy_shield = true
	_sync_shield_visual()
	RetroAudio.play_shield_up()
	state_changed.emit()

func prepare_training_baseline() -> void:
	powerup_count = 0
	ammo = 0
	has_energy_shield = false
	_first_jump_available = true
	_coyote_timer = 0.0
	_jump_buffer_timer = 0.0
	clear_powerups()
	_apply_stage_setup(1, false)
	_sync_shield_visual()
	_sync_powerup_visuals()
	state_changed.emit()

func set_external_cutscene_hold(hold: bool) -> void:
	external_cutscene_hold = hold
	if hold:
		_jump_buffer_timer = 0.0
		_fire_face_timer = 0.0
		_fire_face_dir = 0.0
		is_dashing = false
		_dash_timer = 0.0
		_was_dashing_physics = false
		velocity = Vector3(0.0, minf(0.0, velocity.y), 0.0)

func set_fusion_suspended(suspended: bool) -> void:
	is_suspended_in_fusion = suspended
	_col_shape.disabled = suspended or is_dead
	_visual_root.visible = not suspended
	if _coop_tag:
		_coop_tag.visible = (not suspended) and CoopSessionConfig.is_coop
	if suspended:
		velocity = Vector3.ZERO
		if _reticle_node:
			_reticle_node.visible = false

func _apply_stage_setup(stage: int, play_transform_fx: bool) -> void:
	var prev := evolution_stage
	var prev_h := _box_shape.size.y if _box_shape != null else 0.72
	evolution_stage = clampi(stage, 1, 6)
	air_jumps_remaining = max_air_jumps
	_air_dash_available = true

	var new_h := 0.72
	if evolution_stage <= 3:
		_box_shape.size = Vector3(1.25, 0.72, 1.0)
	elif evolution_stage == 4:
		new_h = 1.15
		_box_shape.size = Vector3(0.85, 1.15, 1.0)
	elif evolution_stage == 5:
		new_h = 1.48
		_box_shape.size = Vector3(0.96, 1.48, 1.0)
	else:
		new_h = 1.56
		_box_shape.size = Vector3(1.02, 1.56, 1.0)
	_col_shape.shape = _make_chamfered_box_shape(_box_shape.size, 0.08)

	if is_inside_tree() and prev >= 1 and evolution_stage > prev and new_h > prev_h:
		global_position.y += (new_h - prev_h) * 0.5

	_car_vis.visible = evolution_stage <= 3
	_tf_vis.visible = evolution_stage == 4
	_titan_vis.visible = evolution_stage == 5
	_overlord_vis.visible = evolution_stage >= 6

	if evolution_stage <= 3:
		_car_vis.set_car_stage(evolution_stage)
		_car_vis.sync_facing_immediate(facing_dir)
	elif evolution_stage == 4:
		_tf_vis.sync_facing_immediate(facing_dir)
		if play_transform_fx and prev < 4:
			_tf_vis.begin_transform()
	elif evolution_stage == 5:
		_titan_vis.sync_facing_immediate(facing_dir)
		_titan_vis.set_boost_ready(true)
		if play_transform_fx and prev < 5:
			_titan_vis.begin_transform()
	else:
		_overlord_vis.sync_facing_immediate(facing_dir)
		_overlord_vis.set_boost_ready(true)
		if play_transform_fx and prev < 6:
			_overlord_vis.begin_transform()

	_sync_shield_visual()
	_sync_powerup_visuals()
	state_changed.emit()

func power_up() -> void:
	if is_overlord_mech:
		ammo = mini(max_ammo, ammo + 6)
		var gained_shield := false
		if not has_energy_shield and not mutator_no_shield:
			has_energy_shield = true
			_sync_shield_visual()
			gained_shield = true
		if game_manager and game_manager.has_method("add_score"):
			game_manager.add_score(1500, global_position, "MAX SHIELD +1500")
		if gained_shield:
			RetroAudio.play_shield_up()
		else:
			RetroAudio.play_powerup()
		state_changed.emit()
		return

	powerup_count += 1
	var next_stage := mini(6, evolution_stage + 1)
	if game_manager:
		var phase := int(game_manager.get("current_phase"))
		if phase >= 3 and next_stage < 3:
			next_stage = 3
		elif phase >= 4 and next_stage < 4:
			next_stage = 4
		elif phase >= 5 and next_stage < 5:
			next_stage = 5

	_apply_stage_setup(next_stage, true)
	var ammo_gain := 10
	match next_stage:
		2: ammo_gain = 10
		3: ammo_gain = 12
		4: ammo_gain = 15
		5: ammo_gain = 20
		6: ammo_gain = 25
	ammo = mini(max_ammo, maxi(ammo_gain, ammo + ammo_gain))
	RetroAudio.play_powerup()
	if game_manager and game_manager.has_method("add_score"):
		game_manager.add_score(1000, global_position, stage_name + "!")
	state_changed.emit()

func add_ammo(amount: int) -> void:
	if amount <= 0:
		return
	ammo = mini(max_ammo, ammo + amount)
	state_changed.emit()

func trigger_squash(target: Vector3, dur: float) -> void:
	_squash_target = target
	_squash_dur = maxf(0.04, dur)
	_squash_timer = _squash_dur

func bounce(vel_y: float) -> void:
	_active_platform = null
	_last_platform_vel = Vector3.ZERO
	velocity.y = vel_y
	_air_dash_available = true
	trigger_squash(Vector3(0.84, 1.18, 1.0), 0.10)

func apply_ring_boost(min_vx: float, min_vy: float) -> void:
	# Unity uses facing (not current velocity) to choose the boost direction.
	_active_platform = null
	_last_platform_vel = Vector3.ZERO
	var dir := 1.0 if facing_dir >= 0.0 else -1.0
	velocity.x = velocity.x if absf(velocity.x) > min_vx else dir * min_vx
	velocity.y = maxf(velocity.y, min_vy)
	_air_dash_available = true
	_first_jump_available = true
	air_jumps_remaining = max_air_jumps
	_set_mech_boost_ready(true)
	RetroAudio.play_boost_ring()

func apply_external_push(push_vel_x: float, lift_vy: float, hold_sec: float) -> void:
	_active_platform = null
	_last_platform_vel = Vector3.ZERO
	_ext_push_vx = push_vel_x
	velocity.x = push_vel_x
	velocity.y = maxf(velocity.y, lift_vy)
	_ext_push_timer = maxf(_ext_push_timer, hold_sec)

func trigger_touch_dash() -> void:
	touch_dash_queued = true

func get_dash_damage() -> int:
	if evolution_stage >= 6:
		return 6
	if evolution_stage == 5:
		return 5
	if evolution_stage == 4:
		return 4
	return 3

func try_claim_dash_hit(target: Node) -> bool:
	if target == null or not is_dashing:
		return false
	var iid := target.get_instance_id()
	if _dash_hit_ids.has(iid):
		return false
	_dash_hit_ids[iid] = true
	return true

func _dash_fx_color() -> Color:
	if is_invincible_active():
		return Color(1.0, 0.84, 0.20)
	if has_powerup(PowerupTypes.Kind.HYPER):
		return Color(0.20, 1.0, 0.62)
	if has_powerup(PowerupTypes.Kind.OVERDRIVE):
		return Color(1.0, 0.50, 0.14)
	if player_slot == 1:
		return Color(0.24, 1.0, 0.58)
	if evolution_stage == 3:
		return Color(1.0, 0.28, 0.16)
	if evolution_stage == 2:
		return Color(1.0, 0.78, 0.14)
	if evolution_stage >= 6:
		return Color(0.28, 0.96, 1.0)
	return Color(0.18, 0.94, 1.0)

func _trigger_active_dash_visual(dur: float) -> void:
	if evolution_stage <= 3:
		_car_vis.trigger_dash_pose(dur, evolution_stage, _dash_fx_color())
	elif evolution_stage == 4:
		_tf_vis.trigger_dash_pose(dur, _dash_fx_color())
	elif evolution_stage == 5:
		_titan_vis.trigger_dash_pose(dur, _dash_fx_color())
	else:
		_overlord_vis.trigger_dash_pose(dur, _dash_fx_color())

func _perform_dash_attack_sweep() -> void:
	var world := get_world_3d()
	if world == null:
		return
	var space := world.direct_space_state
	var box := BoxShape3D.new()
	var sweep_w := 1.85 if evolution_stage >= 5 else 1.55
	var sweep_h := 1.45 if evolution_stage >= 4 else 1.15
	box.size = Vector3(sweep_w, sweep_h, 1.5)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.collision_mask = SciFiVisual3D.LAYER_ENEMY | SciFiVisual3D.LAYER_DESTRUCTIBLE | SciFiVisual3D.LAYER_ENEMY_PROJ
	q.collide_with_bodies = true
	q.collide_with_areas = true
	q.transform = Transform3D(Basis.IDENTITY, global_position + Vector3(_dash_dir * 0.42, 0.12, 0.0))
	for hit in space.intersect_shape(q, 24):
		var col: Object = hit.get("collider")
		if col is Node:
			_apply_dash_hit_to_collider(col as Node)

func _apply_dash_hit_to_collider(col: Node) -> bool:
	if not is_dashing:
		return false
	return _apply_contact_strike(col, get_dash_damage(), _dash_fx_color(), false)

func _apply_contact_strike(col: Node, dmg: int, fx_col: Color, is_aegis: bool) -> bool:
	if col == null or not is_instance_valid(col):
		return false
	var crit_head := col.has_meta("crit_boss")
	var target: Node = col
	if crit_head:
		var cb_var: Variant = col.get_meta("crit_boss")
		if cb_var is Node and is_instance_valid(cb_var):
			target = cb_var as Node
	elif not col.has_method("on_dash_hit") and not col.has_method("on_plasma_hit") and not col.has_method("detonate"):
		if col is Area3D and col.get_parent() and (col.get_parent().has_method("on_dash_hit") or col.get_parent().has_method("on_plasma_hit")):
			target = col.get_parent()

	if not (target.has_method("on_dash_hit") or target.has_method("on_plasma_hit") or target.has_method("detonate")):
		return false
	if "_dead" in target and bool(target.get("_dead")):
		return false

	var iid := target.get_instance_id()
	if is_aegis:
		if _aegis_hit_cds.has(iid) and float(_aegis_hit_cds[iid]) > 0.0:
			return false
		_aegis_hit_cds[iid] = 0.35 if target.has_method("is_boss_entity") else 0.18
	else:
		if not try_claim_dash_hit(target):
			return false

	var fx_pos := (col as Node3D).global_position if col is Node3D else global_position
	SciFiVisual3D.spawn_impact_sparks(get_parent(), fx_pos, fx_col, 10)
	if not target.has_method("is_boss_entity"):
		RetroAudio.play_dash_hit()
	if game_manager and game_manager.has_method("shake_camera"):
		game_manager.shake_camera(0.14 if is_aegis else 0.16, 0.12 if is_aegis else 0.14)

	var eff_dmg := (2 if target.has_method("is_boss_entity") else dmg) if is_aegis else dmg
	if target.has_method("on_dash_hit"):
		target.call("on_dash_hit", eff_dmg, self, crit_head)
	elif target.has_method("detonate"):
		if target is CollisionObject3D:
			add_collision_exception_with(target)
		target.call("detonate")
	elif target.has_method("on_plasma_hit"):
		if target is StaticBody3D and target.get("kind") == 1:
			add_collision_exception_with(target)
		target.call("on_plasma_hit", eff_dmg)

	if "_dead" in target and bool(target.get("_dead")) and target is PhysicsBody3D:
		add_collision_exception_with(target)
	elif target.has_method("is_boss_entity") and game_manager and game_manager.has_method("register_combo_action"):
		game_manager.register_combo_action(75, fx_pos + Vector3(0.0, 0.9, 0.0), "AEGIS RAM!" if is_aegis else "DASH STRIKE!")
	return true

func _perform_aegis_ram_sweep(delta: float) -> void:
	for k in _aegis_hit_cds.keys().duplicate():
		var rem := float(_aegis_hit_cds[k]) - delta
		if rem <= 0.0:
			_aegis_hit_cds.erase(k)
		else:
			_aegis_hit_cds[k] = rem

	var world := get_world_3d()
	if world == null:
		return
	var space := world.direct_space_state
	var box := BoxShape3D.new()
	var sz := _box_shape.size if _box_shape != null else Vector3(1.25, 0.85, 1.0)
	box.size = Vector3(sz.x + 0.45, sz.y + 0.35, 1.5)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.collision_mask = SciFiVisual3D.LAYER_ENEMY | SciFiVisual3D.LAYER_ENEMY_PROJ
	q.collide_with_bodies = true
	q.collide_with_areas = true
	q.transform = Transform3D(Basis.IDENTITY, global_position)
	for hit in space.intersect_shape(q, 24):
		var col: Object = hit.get("collider")
		if col is Node:
			var n := col as Node
			if n is PlasmaBolt3D.EnemyOrb:
				SciFiVisual3D.spawn_impact_sparks(get_parent(), (n as Node3D).global_position, Color(1.0, 0.86, 0.25), 6)
				n.queue_free()
			else:
				_apply_contact_strike(n, 5, Color(1.0, 0.86, 0.22), true)

func take_damage() -> void:
	if is_remote_mirror or is_downed or is_suspended_in_fusion or _invuln_timer > 0.0 or is_dead or is_dashing or is_invincible_active():
		return
	UpgradeState.break_combo()
	if has_energy_shield:
		has_energy_shield = false
		_sync_shield_visual()
		_invuln_timer = 1.6
		bounce(9.5)
		RetroAudio.play_shield_break()
		if game_manager and game_manager.has_method("spawn_float_text"):
			game_manager.spawn_float_text("SHIELD BROKEN!", global_position + Vector3(0, 1.0, 0), Color(0.25, 0.92, 1.0))
		if game_manager and game_manager.has_method("shake_camera"):
			game_manager.shake_camera(0.20, 0.16)
		state_changed.emit()
		return

	if evolution_stage > 1:
		_invuln_timer = 1.6
		_apply_stage_setup(evolution_stage - 1, false)
		bounce(8.0)
		RetroAudio.play_hurt()
		if game_manager and game_manager.has_method("shake_camera"):
			game_manager.shake_camera(0.24, 0.18)
		state_changed.emit()
		return

	die()

func die() -> void:
	if is_dead:
		return
	if tutorial_intercept_death:
		_invuln_timer = 1.2
		_active_platform = null
		_last_platform_vel = Vector3.ZERO
		if on_tutorial_fatal_hit.is_valid():
			on_tutorial_fatal_hit.call(self)
		return
	if CoopSessionConfig.is_coop and on_player_died.is_valid():
		_death_pos = global_position
		_has_death_pos = true
		on_player_died.call(self)
		return
	_death_pos = global_position
	_has_death_pos = true
	is_dead = true
	is_dashing = false
	_dash_timer = 0.0
	_was_dashing_physics = false
	_active_platform = null
	_last_platform_vel = Vector3.ZERO
	_col_shape.disabled = true
	velocity = Vector3(0.0, 11.0, 0.0)
	clear_powerups()
	UpgradeState.forfeit_cargo()
	RetroAudio.play_hurt()
	if game_manager and game_manager.has_method("shake_camera"):
		game_manager.shake_camera(0.30, 0.22)
	if game_manager and game_manager.has_method("lose"):
		game_manager.lose()

func set_downed_state(downed: bool) -> void:
	is_downed = downed
	revive_progress = 0.0
	_downed_ring.visible = downed
	if downed:
		velocity = Vector3.ZERO
		clear_powerups()
		RetroAudio.play_hurt()
	else:
		_has_death_pos = false
		_invuln_timer = 2.0
		velocity.y = 8.0
		RetroAudio.play_revive()
	state_changed.emit()

func clear_death_position() -> void:
	_has_death_pos = false

func revive_at_site(barrier_anchor_x: float = NAN) -> void:
	var ref_pos := _death_pos if (is_dead and _has_death_pos) else global_position
	is_dead = false
	is_downed = false
	is_remote_mirror = false
	network_input_only = false
	_has_net_target_pos = false
	_has_death_pos = false
	_col_shape.disabled = false
	_active_platform = null
	_last_platform_vel = Vector3.ZERO
	_invuln_timer = 2.6
	if UpgradeState.armor_level >= 1 and not mutator_no_shield:
		has_energy_shield = true
	if evolution_stage < 3:
		_apply_stage_setup(3, false)
	apply_hangar_loadout()
	global_position = find_nearest_ground_position(ref_pos, barrier_anchor_x)
	reset_physics_interpolation()
	velocity = Vector3.ZERO
	_first_jump_available = true
	air_jumps_remaining = max_air_jumps
	ammo = mini(max_ammo, ammo + 15)
	_sync_shield_visual()
	RetroAudio.play_revive()
	state_changed.emit()

func find_nearest_ground_position(ref_pos: Vector3, barrier_anchor_x: float = NAN) -> Vector3:
	var body_size := _box_shape.size if _box_shape != null else Vector3(1.25, 0.72, 1.0)
	var fallback := _last_safe_ground_pos if _has_last_safe_ground_pos else Vector3(ref_pos.x, maxf(ref_pos.y, -1.0), 0.0)
	var excl: Array[RID] = []
	if is_inside_tree():
		excl.append(get_rid())
	return find_nearest_ground_in_world(get_world_3d(), get_tree(), ref_pos, body_size, excl, fallback, barrier_anchor_x)

## Find the closest safe static ground position in the world to `ref_pos` for a body of `body_size`.
static func find_nearest_ground_in_world(world_3d: World3D, tree: SceneTree, ref_pos: Vector3, body_size: Vector3, exclude_rids: Array[RID] = [], fallback_pos: Vector3 = Vector3.INF, barrier_anchor_x: float = NAN) -> Vector3:
	var ref_2d := Vector3(ref_pos.x, ref_pos.y, 0.0)
	var anchor_x := ref_2d.x if is_nan(barrier_anchor_x) else barrier_anchor_x
	if world_3d == null:
		return fallback_pos if fallback_pos.is_finite() else Vector3(ref_2d.x, maxf(ref_2d.y, -1.0), 0.0)
	var space := world_3d.direct_space_state
	if space == null:
		return fallback_pos if fallback_pos.is_finite() else Vector3(ref_2d.x, maxf(ref_2d.y, -1.0), 0.0)

	var barriers: Array = tree.get_nodes_in_group("respawn_barriers") if tree != null else []
	var avoid_triggers: Array = tree.get_nodes_in_group("respawn_avoid_triggers") if tree != null else []
	var hw := body_size.x * 0.5
	var hh := body_size.y * 0.5
	var test_box_size := Vector3(maxf(0.25, body_size.x - 0.08), maxf(0.25, body_size.y - 0.08), maxf(0.25, body_size.z * 0.7))

	var passes := [
		{ "foot_half": minf(hw * 0.85, 0.50), "require_flat": true, "avoid_hazards": true },
		{ "foot_half": minf(hw * 0.50, 0.30), "require_flat": false, "avoid_hazards": true },
		{ "foot_half": 0.0, "require_flat": false, "avoid_hazards": false },
	]
	const STEP := 0.35
	const MAX_RADIUS := 30.0
	var max_steps := int(ceil(MAX_RADIUS / STEP))

	for pass_cfg in passes:
		var foot_half: float = pass_cfg["foot_half"]
		var require_flat: bool = pass_cfg["require_flat"]
		var avoid_hazards: bool = pass_cfg["avoid_hazards"]
		var best_found := false
		var best_dist := INF
		var best_pos := Vector3.ZERO

		for s_i in range(max_steps + 1):
			var dx := float(s_i) * STEP
			if best_found and dx > best_dist:
				break
			var x_offsets: Array[float] = [0.0]
			if s_i > 0:
				x_offsets = [-dx, dx]
			for ox in x_offsets:
				var cand_x := ref_2d.x + ox
				if _crosses_respawn_barrier(barriers, anchor_x, cand_x, hw + 0.65):
					continue
				var surfaces := _probe_ground_surfaces_at_x(space, cand_x, exclude_rids)
				for surf in surfaces:
					var sy: float = surf["y"]
					var norm: Vector3 = surf["normal"]
					if require_flat and norm.y < 0.95:
						continue
					if foot_half > 0.0 and not _has_foot_support(space, cand_x, sy, foot_half, require_flat, exclude_rids):
						continue
					var slope_lift := hw * absf(norm.x / maxf(0.5, norm.y))
					var spawn_y := sy + hh + slope_lift + 0.05
					var cand_pos := Vector3(cand_x, spawn_y, 0.0)
					if not _has_spawn_clearance(space, cand_pos, test_box_size, exclude_rids):
						continue
					if avoid_hazards and _hits_avoid_trigger(avoid_triggers, cand_pos, hw, hh):
						continue
					var d := Vector2(cand_pos.x - ref_2d.x, cand_pos.y - ref_2d.y).length()
					if d < best_dist:
						best_dist = d
						best_pos = cand_pos
						best_found = true
		if best_found:
			return best_pos

	return fallback_pos if fallback_pos.is_finite() else Vector3(ref_2d.x, maxf(ref_2d.y, -1.0), 0.0)

static func _is_valid_ground_collider(col: Object) -> bool:
	if col == null:
		return false
	if col is StageElements3D.MovingPlatform3D:
		return false
	if col is NewStageMechanics.FragileHoloBridge3D:
		return false
	if col is InteractiveBlock3D:
		return false
	if col is NewStageMechanics.ExplosiveBarrel3D:
		return false
	if col is Node:
		var node := col as Node
		if node.is_in_group("respawn_barriers") or node.name == "ArenaTrapBarrier" or node.name.begins_with("Barrier_"):
			return false
		if node.has_meta("barrier_body") or node.has_meta("coop_gate") or node.has_meta("coop_hold_bridge"):
			return false
	return true

static func _crosses_respawn_barrier(barriers: Array, ref_x: float, cand_x: float, margin: float) -> bool:
	for raw in barriers:
		if not is_instance_valid(raw):
			continue
		var b := raw as Node3D
		if b == null or b.is_queued_for_deletion() or not b.is_inside_tree():
			continue
		var bx := b.global_position.x
		if absf(cand_x - bx) < margin:
			return true
		if (bx - ref_x) * (bx - cand_x) < 0.0:
			return true
	return false

static func _probe_ground_surfaces_at_x(space: PhysicsDirectSpaceState3D, x: float, exclude_rids: Array[RID]) -> Array[Dictionary]:
	var hits: Array[Dictionary] = []
	var excluded := exclude_rids.duplicate()
	var q := PhysicsRayQueryParameters3D.new()
	q.from = Vector3(x, 16.0, 0.0)
	q.to = Vector3(x, -4.0, 0.0)
	q.collision_mask = SciFiVisual3D.LAYER_WORLD
	q.hit_from_inside = false
	for _step in 10:
		q.exclude = excluded
		var res := space.intersect_ray(q)
		if res.is_empty():
			break
		var rid: RID = res["rid"]
		excluded.append(rid)
		var normal: Vector3 = res.get("normal", Vector3.UP)
		var pos: Vector3 = res["position"]
		if normal.y >= 0.45 and _is_valid_ground_collider(res.get("collider")):
			hits.append({ "y": pos.y, "normal": normal })
	return hits

static func _has_foot_support(space: PhysicsDirectSpaceState3D, cand_x: float, surface_y: float, foot_half: float, require_flat: bool, exclude_rids: Array[RID]) -> bool:
	var max_dy := 0.12 if require_flat else 0.68
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = SciFiVisual3D.LAYER_WORLD
	q.hit_from_inside = false
	q.exclude = exclude_rids
	for sx in [cand_x - foot_half, cand_x + foot_half]:
		q.from = Vector3(sx, surface_y + 0.65, 0.0)
		q.to = Vector3(sx, surface_y - 0.75, 0.0)
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return false
		var normal: Vector3 = hit.get("normal", Vector3.UP)
		if normal.y < (0.95 if require_flat else 0.45):
			return false
		if not _is_valid_ground_collider(hit.get("collider")):
			return false
		if absf((hit["position"] as Vector3).y - surface_y) > max_dy:
			return false
	return true

static func _has_spawn_clearance(space: PhysicsDirectSpaceState3D, center: Vector3, box_size: Vector3, exclude_rids: Array[RID]) -> bool:
	var box := BoxShape3D.new()
	box.size = box_size
	var sq := PhysicsShapeQueryParameters3D.new()
	sq.shape = box
	sq.transform = Transform3D(Basis.IDENTITY, center)
	sq.collision_mask = SciFiVisual3D.LAYER_WORLD | SciFiVisual3D.LAYER_DESTRUCTIBLE
	sq.collide_with_bodies = true
	sq.collide_with_areas = false
	sq.exclude = exclude_rids
	return space.intersect_shape(sq, 1).is_empty()

static func _hits_avoid_trigger(avoid_triggers: Array, cand_pos: Vector3, hw: float, hh: float) -> bool:
	for raw in avoid_triggers:
		if not is_instance_valid(raw):
			continue
		var node := raw as Node3D
		if node == null or node.is_queued_for_deletion() or not node.is_inside_tree():
			continue
		var npos := node.global_position
		if node is StageElements3D.LaserGate3D:
			var lg := node as StageElements3D.LaserGate3D
			if absf(cand_pos.x - npos.x) < (hw + 0.65) and absf(cand_pos.y - npos.y) < (hh + lg.height * 0.5 + 0.35):
				return true
		elif node is StageElements3D.JumpPad3D:
			if absf(cand_pos.x - npos.x) < (hw + 0.65) and absf(cand_pos.y - npos.y) < (hh + 0.45):
				return true
	return false

func recover_at_checkpoint(world_pos: Vector3) -> void:
	global_position = Vector3(world_pos.x, world_pos.y, 0.0)
	reset_physics_interpolation()
	velocity = Vector3.ZERO
	_invuln_timer = 0.8
	is_dashing = false
	_was_dashing_physics = false
	_dash_timer = 0.0
	_fire_face_timer = 0.0
	_fire_face_dir = 0.0

func is_shield_outline_visible() -> bool:
	return player_slot == 0 and is_outline_visible()

func is_outline_visible() -> bool:
	return (has_energy_shield or has_any_powerup()) and not is_downed and not is_dead and not is_suspended_in_fusion and not is_remote_mirror

func get_outline_spec() -> Dictionary:
	var colors: Array[Color] = []
	var has_pu := false
	var has_aegis := false
	var expiring := false
	var priority := [
		[PowerupTypes.Kind.AEGIS, Color(1.00, 0.86, 0.16, 1.0)],
		[PowerupTypes.Kind.OVERDRIVE, Color(1.00, 0.46, 0.12, 1.0)],
		[PowerupTypes.Kind.HYPER, Color(0.18, 1.00, 0.60, 1.0)],
		[PowerupTypes.Kind.MAGNET, Color(0.86, 0.32, 1.00, 1.0)],
		[PowerupTypes.Kind.OVERCLOCK, Color(0.22, 0.72, 1.00, 1.0)],
	]
	for pair in priority:
		var k: int = pair[0]
		if has_powerup(k):
			if not has_pu:
				has_pu = true
				expiring = get_powerup_remaining(k) <= 2.5
			if k == PowerupTypes.Kind.AEGIS:
				has_aegis = true
			colors.append(pair[1] as Color)
	if has_energy_shield:
		colors.append(Color(0.26, 0.90, 1.0, 1.0))
	return {
		"colors": colors,
		"has_powerup": has_pu,
		"has_aegis": has_aegis,
		"expiring": expiring,
	}

func _sync_shield_visual() -> void:
	_sync_outline_layers()

func _sync_outline_layers() -> void:
	var mask := SciFiVisual3D.VIS_DEFAULT
	if (has_energy_shield or has_any_powerup()) and not is_downed and not is_dead:
		if player_slot == 0:
			mask |= SciFiVisual3D.VIS_SHIELD_OUTLINE
		elif player_slot == 1:
			mask |= SciFiVisual3D.VIS_P2_OUTLINE
	_car_vis.set_visual_layers(mask)
	_tf_vis.set_visual_layers(mask)
	_titan_vis.set_visual_layers(mask)
	_overlord_vis.set_visual_layers(mask)

func _set_mech_boost_ready(ready: bool) -> void:
	if evolution_stage == 5:
		_titan_vis.set_boost_ready(ready)
	elif evolution_stage >= 6:
		_overlord_vis.set_boost_ready(ready)

func _read_input() -> Dictionary:
	if network_input_only:
		var res_net := {
			"move": net_move_x,
			"jump_held": net_jump_held,
			"jump_pressed": net_jump_queued,
			"fire": net_fire_held,
			"dash": net_dash_queued,
			"aim_down": false,
		}
		net_jump_queued = false
		net_dash_queued = false
		return res_net

	var move := 0.0
	var jump_held := false
	var jump_pressed := false
	var fire := false
	var dash := false
	var aim_down := false

	var is_local_p2 := CoopSessionConfig.is_local_coop and player_slot == 1
	var is_local_p1 := CoopSessionConfig.is_local_coop and player_slot == 0

	if is_local_p2:
		if InputBindingsConfig.is_key_action_held("p2_left"): move -= 1.0
		if InputBindingsConfig.is_key_action_held("p2_right"): move += 1.0
		jump_held = InputBindingsConfig.is_key_action_held("p2_jump")
		jump_pressed = _edge_key("p2_jump", jump_held)
		fire = InputBindingsConfig.is_key_action_held("p2_fire")
		var dash_held := InputBindingsConfig.is_key_action_held("p2_dash")
		dash = _edge_key("p2_dash", dash_held)
		aim_down = InputBindingsConfig.is_key_action_held("p2_aim_down")
	elif is_local_p1:
		if InputBindingsConfig.is_key_action_held("p1_left", true): move -= 1.0
		if InputBindingsConfig.is_key_action_held("p1_right", true): move += 1.0
		jump_held = InputBindingsConfig.is_key_action_held("p1_jump", true)
		jump_pressed = _edge_key("p1_jump", jump_held)
		fire = InputBindingsConfig.is_key_action_held("p1_fire", true) or Input.is_key_pressed(KEY_G)
		var dash_held := InputBindingsConfig.is_key_action_held("p1_dash", true)
		dash = _edge_key("p1_dash", dash_held)
		aim_down = InputBindingsConfig.is_key_action_held("p1_aim_down", true)
	else:
		# Solo or Online local owner
		var ui_blocked := _is_pointer_over_ui() or touch_controls_active
		if InputBindingsConfig.is_key_action_held("p1_left"): move -= 1.0
		if InputBindingsConfig.is_key_action_held("p1_right"): move += 1.0
		jump_held = InputBindingsConfig.is_key_action_held("p1_jump")
		jump_pressed = _edge_key("solo_jump", jump_held)
		var mouse_fire := InputBindingsConfig.is_mouse_action_held("p1_fire", ui_blocked)
		if mouse_fire:
			_has_mouse_aim = true
			_has_explicit_manual_aim = false
		fire = InputBindingsConfig.is_key_action_held("p1_fire") or mouse_fire
		var mouse_dash := InputBindingsConfig.is_mouse_action_held("p1_dash", ui_blocked)
		var dash_held := InputBindingsConfig.is_key_action_held("p1_dash") or mouse_dash
		dash = _edge_key("solo_dash", dash_held)
		aim_down = InputBindingsConfig.is_key_action_held("p1_aim_down")

	# Gamepad support (pad 0 for P1/Solo, pad 1 for Local P2)
	var pad_id := 1 if is_local_p2 else 0
	var pad_prefix := "p2_" if is_local_p2 else "p1_"
	var pads := Input.get_connected_joypads()
	if pads.has(pad_id):
		var ax := Input.get_joy_axis(pad_id, JOY_AXIS_LEFT_X)
		if absf(ax) > 0.2:
			move = clampf(move + ax, -1.0, 1.0)
		if InputBindingsConfig.is_joy_action_held(pad_prefix + "left", pad_id): move = -1.0
		if InputBindingsConfig.is_joy_action_held(pad_prefix + "right", pad_id): move = 1.0
		var gp_jmp := InputBindingsConfig.is_joy_action_held(pad_prefix + "jump", pad_id)
		if gp_jmp:
			jump_held = true
		if _edge_key("gp_jmp_%d" % pad_id, gp_jmp):
			jump_pressed = true
		if InputBindingsConfig.is_joy_action_held(pad_prefix + "fire", pad_id) or Input.get_joy_axis(pad_id, JOY_AXIS_TRIGGER_RIGHT) > 0.35:
			fire = true
		var gp_dash := InputBindingsConfig.is_joy_action_held(pad_prefix + "dash", pad_id)
		if _edge_key("gp_dash_%d" % pad_id, gp_dash):
			dash = true

	# Merge touch inputs for Slot 0
	if player_slot == 0 and not CoopSessionConfig.is_local_coop:
		if absf(touch_move_x) > 0.05:
			move = clampf(touch_move_x, -1.0, 1.0)
		if touch_jump_held:
			jump_held = true
		if touch_jump_queued:
			jump_pressed = true
			touch_jump_queued = false
		if touch_fire_held:
			fire = true
		if touch_dash_queued:
			dash = true
			touch_dash_queued = false

	return {
		"move": clampf(move, -1.0, 1.0),
		"jump_held": jump_held,
		"jump_pressed": jump_pressed,
		"fire": fire,
		"dash": dash,
		"aim_down": aim_down,
	}

var _prev_edges: Dictionary = {}
func _edge_key(id: String, held: bool) -> bool:
	var was: bool = _prev_edges.get(id, false)
	_prev_edges[id] = held
	return held and not was

func _is_pointer_over_ui() -> bool:
	var vp := get_viewport()
	if vp == null:
		return false
	var hovered := vp.gui_get_hovered_control()
	return hovered != null and hovered.is_visible_in_tree() and hovered.mouse_filter != Control.MOUSE_FILTER_IGNORE

func _has_independent_aim() -> bool:
	if _has_explicit_manual_aim:
		return true
	if player_slot == 0 and touch_aim_vec.length_squared() > 0.04:
		return true
	var pad_id := 1 if (CoopSessionConfig.is_local_coop and player_slot == 1) else 0
	if Input.get_connected_joypads().has(pad_id):
		var rx := Input.get_joy_axis(pad_id, JOY_AXIS_RIGHT_X)
		var ry := -Input.get_joy_axis(pad_id, JOY_AXIS_RIGHT_Y)
		if Vector2(rx, ry).length_squared() > 0.06:
			return true
	var is_local_p2 := CoopSessionConfig.is_local_coop and player_slot == 1
	if (not is_local_p2) and (not touch_controls_active) and _has_mouse_aim:
		return true
	return false

func _input(event: InputEvent) -> void:
	if is_suspended_in_fusion or is_remote_mirror or touch_controls_active:
		return
	if CoopSessionConfig.is_local_coop and player_slot == 1:
		return
	if event is InputEventMouseMotion:
		_cursor_screen_pos = (event as InputEventMouseMotion).position
		_has_cursor_screen_pos = true
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		_cursor_screen_pos = (event as InputEventMouseButton).position
		_has_cursor_screen_pos = true

func _get_mouse_screen_pos(vp: Viewport) -> Vector2:
	var vpm := vp.get_mouse_position()
	if vpm != _last_vp_mouse:
		_last_vp_mouse = vpm
		_cursor_screen_pos = vpm
		_has_cursor_screen_pos = true
	return _cursor_screen_pos if _has_cursor_screen_pos else vpm

func _compute_mouse_aim_dir(mouse_world: Vector3, muzzle: Vector3, center_x: float) -> Vector2:
	var center_dv := Vector2(mouse_world.x - center_x, mouse_world.y - muzzle.y)
	var muzzle_dv := Vector2(mouse_world.x - muzzle.x, mouse_world.y - muzzle.y)
	if (muzzle_dv.x * center_dv.x <= 0.0 or absf(center_dv.x) < 1.1) and center_dv.length_squared() > 0.01:
		return center_dv.normalized()
	if muzzle_dv.length_squared() > 0.01:
		return muzzle_dv.normalized()
	if center_dv.length_squared() > 0.01:
		return center_dv.normalized()
	return _aim_dir

func _update_aim(aim_down: bool) -> void:
	if network_input_only:
		_aim_dir = net_aim_dir.normalized() if net_aim_dir.length_squared() > 0.01 else Vector2(facing_dir, 0.0)
		_has_cursor_world = false
		return

	var pad_id := 1 if (CoopSessionConfig.is_local_coop and player_slot == 1) else 0
	if Input.get_connected_joypads().has(pad_id):
		var rx := Input.get_joy_axis(pad_id, JOY_AXIS_RIGHT_X)
		var ry := -Input.get_joy_axis(pad_id, JOY_AXIS_RIGHT_Y)
		var rv := Vector2(rx, ry)
		if rv.length_squared() > 0.06:
			_aim_dir = rv.normalized()
			_has_mouse_aim = false
			_has_explicit_manual_aim = false
			_has_cursor_world = false
			return

	if player_slot == 0 and touch_aim_vec.length_squared() > 0.04:
		_aim_dir = touch_aim_vec.normalized()
		_has_mouse_aim = false
		_has_explicit_manual_aim = false
		_has_cursor_world = false
		return

	var is_local_p2 := CoopSessionConfig.is_local_coop and player_slot == 1
	if not is_local_p2 and not touch_controls_active:
		var vp := get_viewport()
		if vp:
			var mpos := _get_mouse_screen_pos(vp)
			if not _mouse_screen_ready:
				_last_mouse_screen = mpos
				_mouse_screen_ready = true
			elif (mpos - _last_mouse_screen).length_squared() > 0.25:
				_last_mouse_screen = mpos
				_has_mouse_aim = true
				_has_explicit_manual_aim = false
			if _has_mouse_aim:
				var cam := vp.get_camera_3d()
				if cam:
					var ray_orig := cam.project_ray_origin(mpos)
					var ray_dir := cam.project_ray_normal(mpos)
					if absf(ray_dir.z) > 0.0001:
						var t := -ray_orig.z / ray_dir.z
						if t > 0.0:
							_mouse_aim_world = ray_orig + ray_dir * t
							_has_cursor_world = true
							var muzzle := _get_muzzle_world_pos()
							_aim_dir = _compute_mouse_aim_dir(_mouse_aim_world, muzzle, global_position.x)
							return

	_has_cursor_world = false
	if _has_explicit_manual_aim:
		return
	_aim_dir = Vector2(facing_dir, -0.45 if aim_down else 0.0).normalized()

func _physics_process(delta: float) -> void:
	if is_suspended_in_fusion:
		return
	if is_remote_mirror:
		if _has_net_target_pos:
			if global_position.distance_squared_to(_net_target_pos) > 36.0:
				global_position = _net_target_pos
				reset_physics_interpolation()
			else:
				global_position = global_position.lerp(_net_target_pos, clampf(delta * 18.0, 0.0, 1.0))
		if _downed_ring:
			_downed_ring.visible = is_downed
			if is_downed:
				_downed_ring.rotation.z += delta * 3.5
		_update_active_visual(delta, velocity.x, velocity.y, absf(velocity.y) < 0.35, false)
		return

	var running := true
	if game_manager and game_manager.has_method("is_running"):
		running = game_manager.is_running()

	if not external_cutscene_hold:
		if _invuln_timer > 0.0:
			_invuln_timer = maxf(0.0, _invuln_timer - delta)
		if _dash_cooldown_timer > 0.0:
			_dash_cooldown_timer = maxf(0.0, _dash_cooldown_timer - delta)
		if _shoot_timer > 0.0:
			_shoot_timer = maxf(0.0, _shoot_timer - delta)
		if _fire_face_timer > 0.0:
			_fire_face_timer = maxf(0.0, _fire_face_timer - delta)
			if _fire_face_timer <= 0.0:
				_fire_face_dir = 0.0

	if is_dead:
		if _reticle_node:
			_reticle_node.visible = false
		velocity.y += GRAVITY * delta
		global_position += velocity * delta
		return

	if is_downed:
		if _reticle_node:
			_reticle_node.visible = false
		_downed_ring.rotation.z += delta * 3.5
		var blink := int(_invuln_timer * 7.0) % 2 == 1
		_update_active_visual(delta, 0.0, 0.0, true, blink)
		_invuln_timer += delta
		return

	if not running:
		if _reticle_node:
			_reticle_node.visible = false
		_update_active_visual(delta, 0.0, 0.0, is_on_floor(), false)
		return

	# Pause active power-up durations and contact sweeps while held in a boss intro / cutscene.
	if not external_cutscene_hold:
		_tick_powerups(delta)
		if is_invincible_active():
			_perform_aegis_ram_sweep(delta)

	var inp: Dictionary
	if external_cutscene_hold:
		inp = {
			"move": 0.0,
			"jump_held": false,
			"jump_pressed": false,
			"fire": false,
			"dash": false,
			"aim_down": false,
		}
		_jump_buffer_timer = 0.0
		_fire_face_timer = 0.0
		_fire_face_dir = 0.0
		is_dashing = false
		_dash_timer = 0.0
		_was_dashing_physics = false
		if _reticle_node:
			_reticle_node.visible = false
	else:
		inp = _read_input()

	var move_x: float = inp["move"]
	var jump_held: bool = inp["jump_held"]
	var jump_pressed: bool = inp["jump_pressed"]
	var fire_held: bool = inp["fire"]
	var dash_pressed: bool = inp["dash"]
	var aim_down: bool = inp["aim_down"]

	var has_indep_aim := _has_independent_aim()
	var fire_hold_face := (not external_cutscene_hold) and can_shoot and _fire_face_timer > 0.0 and absf(_fire_face_dir) > 0.5
	var fire_face_active := (not external_cutscene_hold) and can_shoot and ((fire_held and has_indep_aim) or fire_hold_face)
	if _dash_timer <= 0.0001 and not fire_face_active:
		if absf(move_x) > 0.1:
			facing_dir = 1.0 if move_x > 0.0 else -1.0

	if not external_cutscene_hold:
		_update_aim(aim_down)

	if _dash_timer <= 0.0001 and fire_face_active:
		if has_indep_aim:
			if _aim_dir.x > 0.05:
				facing_dir = 1.0
				_fire_face_dir = 1.0
			elif _aim_dir.x < -0.05:
				facing_dir = -1.0
				_fire_face_dir = -1.0
		elif fire_hold_face:
			facing_dir = _fire_face_dir

	# Ground / Coyote / Jump buffer
	var grounded := is_on_floor()
	var prev_platform := _active_platform
	_active_platform = _find_floor_platform() if grounded else null
	var plat_vel := Vector3.ZERO
	if _active_platform != null:
		plat_vel = (_active_platform as StageElements3D.MovingPlatform3D).platform_velocity
	if grounded:
		_coyote_timer = COYOTE_TIME
		_air_dash_available = true
		if velocity.y <= 1.5:
			_first_jump_available = true
			air_jumps_remaining = max_air_jumps
			_set_mech_boost_ready(true)
		if not _was_grounded and velocity.y <= 0.1:
			trigger_squash(Vector3(1.16, 0.85, 1.0), 0.09)
	else:
		_coyote_timer = maxf(0.0, _coyote_timer - delta)
	_was_grounded = grounded

	if jump_pressed:
		_jump_buffer_timer = JUMP_BUFFER_TIME
	else:
		_jump_buffer_timer = maxf(0.0, _jump_buffer_timer - delta)

	# Dash initiation
	if dash_pressed and can_dash:
		_dash_timer = DASH_DURATION
		is_dashing = true
		_dash_cooldown_timer = dash_cooldown_duration
		_dash_dir = (1.0 if move_x > 0.0 else -1.0) if absf(move_x) > 0.1 else facing_dir
		facing_dir = _dash_dir
		_dash_hit_ids.clear()
		_active_platform = null
		_last_platform_vel = Vector3.ZERO
		if not grounded and _coyote_timer <= 0.0:
			_air_dash_available = false
		velocity = Vector3(_dash_dir * maxf(20.0, run_speed * 2.15), 0.0, 0.0)
		RetroAudio.play_jet_boost()
		_trigger_active_dash_visual(DASH_DURATION)
		SciFiVisual3D.spawn_impact_sparks(get_parent(), global_position + Vector3(-_dash_dir * 0.35, 0.25, 0.0), _dash_fx_color(), 8)
		trigger_squash(Vector3(1.22, 0.82, 1.0), 0.12)

	if _dash_timer > 0.0001:
		_dash_timer = maxf(0.0, _dash_timer - delta)
		_was_dashing_physics = true
		is_dashing = _dash_timer > 0.0001
		_last_platform_vel = Vector3.ZERO
		velocity = Vector3(_dash_dir * maxf(20.0, run_speed * 2.15), 0.0, 0.0)
		if Engine.get_physics_frames() % 2 == 0:
			SciFiVisual3D.spawn_impact_sparks(get_parent(), global_position + Vector3(-_dash_dir * 0.45, 0.12, 0.0), _dash_fx_color(), 4)
		_perform_dash_attack_sweep()
	else:
		if _was_dashing_physics:
			_was_dashing_physics = false
			is_dashing = false
			velocity.x = clampf(velocity.x, -run_speed * 1.15, run_speed * 1.15)

		# Horizontal movement. With native platform carry active, velocity is surface-relative
		# while standing on MovingPlatform3D; convert seamlessly on landing or walk-off.
		var max_spd := run_speed
		var target_vx := move_x * max_spd
		var accel := ((55.0 if absf(target_vx) > 0.05 else 65.0) if grounded else (38.0 if absf(target_vx) > 0.05 else 18.0)) * MOVE_SPEED_MULT
		var current_vx := velocity.x
		if prev_platform == null and _active_platform != null:
			current_vx -= plat_vel.x
		elif prev_platform != null and _active_platform == null:
			current_vx += _last_platform_vel.x
		var next_vx := move_toward(current_vx, target_vx, accel * delta)
		# Unity blends external pushes at 55 u/s^2 instead of freezing control entirely.
		if _ext_push_timer > 0.0:
			_ext_push_timer = maxf(0.0, _ext_push_timer - delta)
			next_vx = move_toward(current_vx, _ext_push_vx, 55.0 * delta)
		velocity.x = next_vx

		# Jump / Double Jump
		var jmp_bonus := (1.0 + float(UpgradeState.thruster_level) * 0.04) * (1.12 if has_powerup(PowerupTypes.Kind.HYPER) else 1.0)
		var just_jumped := false
		var can_first_jump := grounded or _coyote_timer > 0.0 or _first_jump_available
		if _jump_buffer_timer > 0.0 and can_first_jump:
			just_jumped = true
			var jv := (24.0 if is_mech_form else 20.5) * jmp_bonus
			if _active_platform != null:
				velocity.x += plat_vel.x
				velocity.y = jv + maxf(0.0, plat_vel.y)
			else:
				velocity.y = jv
			_coyote_timer = 0.0
			_first_jump_available = false
			_jump_buffer_timer = 0.0
			_active_platform = null
			plat_vel = Vector3.ZERO
			RetroAudio.play_jump()
			trigger_squash(Vector3(0.84, 1.18, 1.0), 0.10)
		elif jump_pressed and not can_first_jump and air_jumps_remaining > 0:
			just_jumped = true
			air_jumps_remaining -= 1
			velocity.y = 24.0 * jmp_bonus
			RetroAudio.play_jet_boost()
			if evolution_stage == 5:
				_titan_vis.trigger_double_jump_boost()
			elif evolution_stage >= 6:
				_overlord_vis.trigger_double_jump_boost()
			if air_jumps_remaining <= 0:
				_set_mech_boost_ready(false)
			trigger_squash(Vector3(0.84, 1.18, 1.0), 0.10)

		var g := GRAVITY
		if velocity.y < 0.0:
			g *= FALL_GRAVITY_MULT
		elif velocity.y > 0.0 and not jump_held:
			g *= LOW_JUMP_GRAVITY_MULT
		velocity.y = maxf(MAX_FALL_SPEED, velocity.y + g * delta)

	_last_platform_vel = plat_vel if _active_platform != null else Vector3.ZERO

	move_and_slide()
	global_position.z = 0.0

	# Process slide collisions (ceiling blocks, enemy stomps/hits, dash impacts)
	var on_valid_static_floor := false
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var collider := col.get_collider()
		var n := col.get_normal()
		if n.y > 0.5 and _is_valid_ground_collider(collider):
			on_valid_static_floor = true
		if is_dashing and collider is Node and _apply_dash_hit_to_collider(collider as Node):
			continue
		if collider and collider.has_method("hit_from_below") and n.y < -0.5:
			collider.call("hit_from_below", self)
		elif collider and collider.has_method("on_player_collision"):
			collider.call("on_player_collision", self, n)
	if on_valid_static_floor and _active_platform == null:
		_last_safe_ground_pos = global_position
		_has_last_safe_ground_pos = true

	# Fire weapon
	if fire_held and can_shoot and _shoot_timer <= 0.0:
		_shoot_plasma()

	# Update aim direction in physics tick without stepping visual reticle at 50 Hz
	_update_aim_reticle(0.0, false)

	# Pit fall check
	if global_position.y < -4.5:
		die()

	# Visuals & squash
	if _squash_timer > 0.0:
		_squash_timer = maxf(0.0, _squash_timer - delta)
		var u := _squash_timer / _squash_dur
		_visual_root.scale = Vector3.ONE.lerp(_squash_target, u)
	else:
		_visual_root.scale = Vector3.ONE

	if has_powerup(PowerupTypes.Kind.HYPER) and absf(velocity.x) > 8.0 and Engine.get_physics_frames() % 4 == 0:
		SciFiVisual3D.spawn_impact_sparks(get_parent(), global_position + Vector3(-facing_dir * 0.45, -0.15, 0.0), Color(0.18, 1.0, 0.62), 3)

	var blinking_off := _invuln_timer > 0.0 and (int(_invuln_timer * 16.0) % 2 == 0)
	var rel_vx := velocity.x
	_update_active_visual(delta, rel_vx, velocity.y, is_on_floor(), blinking_off)

func _process(delta: float) -> void:
	_update_aim_reticle(delta, true)

func _update_aim_reticle(delta: float, update_visual: bool = true) -> void:
	if _reticle_node == null:
		return
	var running: bool = true
	if game_manager and game_manager.has_method("is_running"):
		running = bool(game_manager.is_running())
	var is_client_p2: bool = player_slot == 1 and CoopSessionConfig.is_online_coop and (not CoopSessionConfig.is_host)
	var is_local_owner: bool = (not network_input_only) and ((not is_remote_mirror) or is_client_p2)
	var show_aim: bool = can_shoot and is_local_owner and (not is_dead) and (not is_downed) and (not is_suspended_in_fusion) and (not external_cutscene_hold) and running and (not CoopSessionConfig.is_local_coop or player_slot == 0)
	_reticle_node.visible = show_aim
	if not show_aim:
		return

	var muzzle := _get_muzzle_world_pos()
	var center_x := global_position.x
	if update_visual and is_inside_tree():
		var interp_dx := get_global_transform_interpolated().origin - global_position
		muzzle += interp_dx
		center_x += interp_dx.x
	muzzle.z = 0.0

	if not (CoopSessionConfig.is_local_coop and player_slot == 1) and not touch_controls_active:
		var vp := get_viewport()
		if vp:
			var mpos := _get_mouse_screen_pos(vp)
			if _mouse_screen_ready and (mpos - _last_mouse_screen).length_squared() > 0.25:
				_last_mouse_screen = mpos
				_has_mouse_aim = true
				_has_explicit_manual_aim = false
			if _has_mouse_aim:
				var cam := vp.get_camera_3d()
				if cam:
					var ro := cam.project_ray_origin(mpos)
					var rd := cam.project_ray_normal(mpos)
					if absf(rd.z) > 0.0001:
						var t := -ro.z / rd.z
						if t > 0.0:
							_mouse_aim_world = ro + rd * t
							_has_cursor_world = true
							_aim_dir = _compute_mouse_aim_dir(_mouse_aim_world, muzzle, center_x)

	var dir := _aim_dir.normalized() if _aim_dir.length_squared() > 0.001 else Vector2(facing_dir, 0.0)
	var dist := 5.2
	if _has_mouse_aim and _has_cursor_world:
		dist = clampf(Vector2(muzzle.x, muzzle.y).distance_to(Vector2(_mouse_aim_world.x, _mouse_aim_world.y)), 1.8, 11.5)

	if update_visual:
		_reticle_node.global_position = Vector3(muzzle.x + dir.x * dist, muzzle.y + dir.y * dist, 0.15)
		if _reticle_ring and delta > 0.0:
			_reticle_ring.rotation.z += deg_to_rad(140.0) * delta

static func _make_chamfered_box_shape(sz: Vector3, bevel: float = 0.08) -> ConvexPolygonShape3D:
	var shape := ConvexPolygonShape3D.new()
	var hw := sz.x * 0.5
	var hh := sz.y * 0.5
	var hd := sz.z * 0.5
	var b := minf(bevel, minf(hw * 0.35, hh * 0.25))
	var pts := PackedVector3Array()
	for z in [-hd, hd]:
		pts.append(Vector3(-hw + b, -hh, z))
		pts.append(Vector3(hw - b, -hh, z))
		pts.append(Vector3(hw, -hh + b, z))
		pts.append(Vector3(hw, hh - b, z))
		pts.append(Vector3(hw - b, hh, z))
		pts.append(Vector3(-hw + b, hh, z))
		pts.append(Vector3(-hw, hh - b, z))
		pts.append(Vector3(-hw, -hh + b, z))
	shape.points = pts
	return shape

# Unity PlayerController2D.CheckGrounded: pick the topmost moving platform under the feet.
func _find_floor_platform() -> Node3D:
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		if col.get_normal().y <= 0.5:
			continue
		var c := col.get_collider()
		if c is StageElements3D.MovingPlatform3D:
			return c as Node3D
	return null

func _get_muzzle_world_pos() -> Vector3:
	if evolution_stage <= 3:
		return _car_vis.get_muzzle_world_position()
	elif evolution_stage == 4:
		return _tf_vis.get_muzzle_world_position()
	elif evolution_stage == 5:
		return _titan_vis.get_muzzle_world_position()
	return _overlord_vis.get_muzzle_world_position()

func _shoot_plasma() -> void:
	var overdrive := has_powerup(PowerupTypes.Kind.OVERDRIVE)
	if not overdrive and ammo <= 0:
		_shoot_timer = 0.25
		RetroAudio.play_dry_fire()
		if game_manager and game_manager.has_method("spawn_float_text"):
			game_manager.spawn_float_text("NO AMMO!", global_position + Vector3(0, 0.9, 0), Color(1.0, 0.4, 0.4))
		return

	if not overdrive:
		ammo -= 1
	_shoot_timer = shoot_cooldown
	_fire_face_timer = maxf(shoot_cooldown + 0.18, 0.42)
	if _aim_dir.x > 0.05:
		facing_dir = 1.0
		_fire_face_dir = 1.0 if _has_independent_aim() else 0.0
	elif _aim_dir.x < -0.05:
		facing_dir = -1.0
		_fire_face_dir = -1.0 if _has_independent_aim() else 0.0
	else:
		_fire_face_dir = 0.0

	if evolution_stage <= 3:
		_car_vis.trigger_shoot_pose(_aim_dir)
	elif evolution_stage == 4:
		_tf_vis.trigger_shoot_pose(_aim_dir)
	elif evolution_stage == 5:
		_titan_vis.trigger_shoot_pose(_aim_dir)
	else:
		_overlord_vis.trigger_shoot_pose(_aim_dir)

	var muzzle := _get_muzzle_world_pos()
	RetroAudio.play_laser()
	if on_spawn_bolt.is_valid():
		var wspec := WeaponModules.get_spec(UpgradeState.equipped_weapon)
		var wkind := int(wspec["kind"])
		var dmg_bonus := int(wspec.get("damage_bonus", 0))
		var spd := float(wspec.get("speed", 18.0))
		var force_pierce := bool(wspec.get("force_pierce", false)) or (evolution_stage >= 6)
		var homing := bool(wspec.get("homing", false))
		var b_sc := float(wspec.get("bolt_scale", 1.0))
		var tint: Color = wspec.get("tint", Color(-1.0, -1.0, -1.0))
		var spreads: Array = wspec.get("spread_deg", [0.0])

		if overdrive:
			var od_dmg := (2 + dmg_bonus) * mutator_dmg_mult
			if wkind == WeaponModules.Kind.PLASMA_PULSE and mutator_dmg_mult == 1:
				on_spawn_bolt.call(muzzle, _aim_dir, player_slot, 23.0, 2, true, 1.22)
				for ang_deg in [-9.0, 9.0]:
					on_spawn_bolt.call(muzzle, _aim_dir.rotated(deg_to_rad(ang_deg)), player_slot, 21.5, 1, false, 0.94)
			else:
				on_spawn_bolt.call(muzzle, _aim_dir, player_slot, maxf(23.0, spd), od_dmg, true, 1.22 * b_sc, homing, tint)
				for ang_deg in [-9.0, 9.0]:
					on_spawn_bolt.call(muzzle, _aim_dir.rotated(deg_to_rad(ang_deg)), player_slot, maxf(21.5, spd * 0.92), maxi(1, mutator_dmg_mult), force_pierce, 0.94 * b_sc, homing, tint)
		else:
			var shot_dmg := (1 + dmg_bonus) * mutator_dmg_mult
			if wkind == WeaponModules.Kind.PLASMA_PULSE and mutator_dmg_mult == 1 and not force_pierce and not homing:
				on_spawn_bolt.call(muzzle, _aim_dir, player_slot, 18.0, 1, false, 1.0)
			else:
				for ang_deg in spreads:
					var shot_dir := _aim_dir.rotated(deg_to_rad(float(ang_deg)))
					on_spawn_bolt.call(muzzle, shot_dir, player_slot, spd, shot_dmg, force_pierce, b_sc, homing, tint)
	state_changed.emit()

func activate_powerup(kind: int, dur_override: float = -1.0) -> void:
	var dur := dur_override if dur_override > 0.0 else PowerupTypes.get_duration(kind)
	var was_active := active_powerups.has(kind)
	var order := int(active_powerups[kind]["order"]) if was_active else _powerup_order_seq
	var final_left := dur
	var final_dur := dur
	if was_active:
		var old_entry: Dictionary = active_powerups[kind]
		final_left = maxf(float(old_entry.get("left", 0.0)), dur)
		final_dur = maxf(float(old_entry.get("duration", dur)), final_left)
	else:
		_powerup_order_seq += 1
	active_powerups[kind] = {
		"left": final_left,
		"duration": final_dur,
		"order": order,
	}
	if kind == PowerupTypes.Kind.HYPER and not was_active:
		air_jumps_remaining += 1
		_set_mech_boost_ready(true)
	_sync_powerup_visuals()
	state_changed.emit()

func clear_powerups() -> void:
	if active_powerups.is_empty():
		_sync_powerup_visuals()
		return
	active_powerups.clear()
	_aegis_hit_cds.clear()
	_sync_powerup_visuals()
	state_changed.emit()

func has_powerup(kind: int) -> bool:
	return active_powerups.has(kind) and float(active_powerups[kind]["left"]) > 0.0

func has_any_powerup() -> bool:
	for k in active_powerups:
		if float(active_powerups[k]["left"]) > 0.0:
			return true
	return false

func is_invincible_active() -> bool:
	return has_powerup(PowerupTypes.Kind.AEGIS)

func get_powerup_remaining(kind: int) -> float:
	if active_powerups.has(kind):
		return maxf(0.0, float(active_powerups[kind]["left"]))
	return 0.0

func get_active_powerups_snapshot() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k in active_powerups:
		var entry: Dictionary = active_powerups[k]
		var left := float(entry["left"])
		if left > 0.0:
			out.append({
				"kind": int(k),
				"left": left,
				"duration": maxf(0.1, float(entry["duration"])),
				"order": int(entry["order"]),
			})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["order"]) < int(b["order"])
	)
	return out

func _tick_powerups(delta: float) -> void:
	if active_powerups.is_empty():
		return
	var expired: Array[int] = []
	for k in active_powerups:
		var entry: Dictionary = active_powerups[k]
		var next_left := float(entry["left"]) - delta
		if next_left <= 0.0:
			expired.append(int(k))
		else:
			entry["left"] = next_left
	if not expired.is_empty():
		for k in expired:
			active_powerups.erase(k)
			if k == PowerupTypes.Kind.AEGIS:
				_aegis_hit_cds.clear()
			elif k == PowerupTypes.Kind.HYPER:
				air_jumps_remaining = mini(air_jumps_remaining, max_air_jumps)
		_sync_powerup_visuals()
		state_changed.emit()

func _sync_powerup_visuals() -> void:
	var has_od := has_powerup(PowerupTypes.Kind.OVERDRIVE)
	if _car_vis:
		_car_vis.set_overdrive_gun(has_od)
	_sync_outline_layers()

func apply_network_snapshot(pos: Vector3, vel: Vector3, p_facing: float, p_stage: int, p_shield: bool, p_ammo: int, p_downed: bool, p_dead: bool) -> void:
	_net_target_pos = pos
	if not _has_net_target_pos:
		_has_net_target_pos = true
		global_position = pos
		reset_physics_interpolation()
	velocity = vel
	facing_dir = p_facing
	if p_stage != evolution_stage and p_stage >= 1 and p_stage <= 6:
		_apply_stage_setup(p_stage, false)
	if has_energy_shield != p_shield:
		has_energy_shield = p_shield
		_sync_shield_visual()
	ammo = p_ammo
	if is_downed != p_downed:
		set_downed_state(p_downed)
	if is_dead != p_dead:
		is_dead = p_dead
		_col_shape.disabled = p_dead
		_visual_root.visible = not p_dead

func _update_active_visual(delta: float, vx: float, vy: float, grounded: bool, blinking_off: bool) -> void:
	if evolution_stage <= 3:
		_car_vis.update_visual(delta, vx, vy, grounded, facing_dir, blinking_off)
	elif evolution_stage == 4:
		_tf_vis.update_visual(delta, vx, vy, grounded, facing_dir, blinking_off)
	elif evolution_stage == 5:
		_titan_vis.update_visual(delta, vx, vy, grounded, facing_dir, blinking_off)
	else:
		_overlord_vis.update_visual(delta, vx, vy, grounded, facing_dir, blinking_off)
