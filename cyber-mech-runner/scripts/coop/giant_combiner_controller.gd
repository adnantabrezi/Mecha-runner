class_name GiantCombinerController
extends CharacterBody3D

signal fusion_ended

const MOVE_SPEED_MULT := 1.25
const RUN_SPEED := 14.2 * MOVE_SPEED_MULT
const JUMP_VEL := 24.5
const DOUBLE_JUMP_VEL := 23.0
const MAX_AIR_JUMPS := 2
const GRAVITY := -31.392 # -9.81 * 3.2
const FALL_GRAVITY_MULT := 1.8
const LOW_JUMP_GRAVITY_MULT := 1.95
const MAX_FALL_SPEED := -24.0
const SHOOT_COOLDOWN := 0.16

var _visual: GigaFusionVisual3D
var _col_shape: CollisionShape3D
var _reticle: Node3D
var _reticle_ring: Node3D
var _has_mouse_aim: bool = false
var _mouse_screen_ready: bool = false
var _last_mouse_screen: Vector2 = Vector2.ZERO
var _cursor_world: Vector2 = Vector2.ZERO
var _has_cursor_world: bool = false
var _facing: float = 1.0
var _coyote: float = 0.0
var _jump_buf: float = 0.0
var _first_jump_available: bool = true
var _air_jumps: int = MAX_AIR_JUMPS
var _shoot_timer: float = 0.0
var _fire_face_timer: float = 0.0
var _fire_face_dir: float = 0.0
var _invuln_timer: float = 1.6
var _time_left: float = 25.0
var _aim_dir: Vector2 = Vector2.RIGHT
var _prev_jump: bool = false
var external_cutscene_hold: bool = false
var is_remote_mirror: bool = false
var _net_target_pos: Vector3 = Vector3.ZERO
var _has_net_target_pos: bool = false

func apply_network_snapshot(pos: Vector3, vel: Vector3, facing: float, time_left: float) -> void:
	_net_target_pos = pos
	if not _has_net_target_pos:
		_has_net_target_pos = true
		global_position = pos
		reset_physics_interpolation()
	velocity = vel
	_facing = facing
	_time_left = time_left

var game_manager: Node = null
var on_spawn_bolt: Callable = Callable()
var on_drain_time: Callable = Callable()

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	reset_physics_interpolation()
	axis_lock_linear_z = true
	axis_lock_angular_x = true
	axis_lock_angular_y = true
	axis_lock_angular_z = true
	floor_max_angle = deg_to_rad(52.0)
	floor_snap_length = 0.25
	platform_floor_layers = 0
	platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_DO_NOTHING
	collision_layer = SciFiVisual3D.LAYER_PLAYER
	collision_mask = SciFiVisual3D.LAYER_WORLD | SciFiVisual3D.LAYER_ENEMY | SciFiVisual3D.LAYER_DESTRUCTIBLE

	_col_shape = CollisionShape3D.new()
	_col_shape.shape = _make_chamfered_box_shape(Vector3(1.50, 2.45, 1.2), 0.10)
	add_child(_col_shape)

	_visual = GigaFusionVisual3D.new()
	add_child(_visual)
	_visual.sync_facing_immediate(_facing)
	_visual.apply_skin(UpgradeState.equipped_skin, UpgradeState.equipped_glow)

	# Unity GigaFusionVisual3D.CreateAimReticle: rotating 4-tick emerald crosshair + gold center dot (cursor only)
	_reticle = Node3D.new()
	_reticle.name = "GigaAimReticle"
	_reticle.top_level = true
	_reticle.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_reticle)

	_reticle_ring = Node3D.new()
	_reticle_ring.name = "ReticleRing"
	_reticle.add_child(_reticle_ring)

	var tick_mat := StandardMaterial3D.new()
	tick_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tick_mat.albedo_color = Color(0.22, 1.0, 0.58, 1.0)
	tick_mat.no_depth_test = true
	tick_mat.render_priority = 20
	for i in 4:
		var a := float(i) * PI * 0.5
		var tick := SciFiVisual3D.make_box(Vector3(0.24, 0.08, 0.06), tick_mat, false)
		tick.name = "Tick_%d" % i
		tick.position = Vector3(cos(a) * 0.44, sin(a) * 0.44, 0.0)
		tick.rotation_degrees = Vector3(0.0, 0.0, float(i) * 90.0)
		_reticle_ring.add_child(tick)

	var dot_mat := StandardMaterial3D.new()
	dot_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dot_mat.albedo_color = Color(1.0, 0.92, 0.35, 1.0)
	dot_mat.no_depth_test = true
	dot_mat.render_priority = 20
	var dot := SciFiVisual3D.make_sphere(0.07, dot_mat, false)
	dot.name = "ReticleCenter"
	_reticle.add_child(dot)

	var crush_area := Area3D.new()
	crush_area.collision_layer = SciFiVisual3D.LAYER_PLAYER
	crush_area.collision_mask = SciFiVisual3D.LAYER_ENEMY | SciFiVisual3D.LAYER_DESTRUCTIBLE
	var ccol := CollisionShape3D.new()
	var cbox := BoxShape3D.new()
	cbox.size = Vector3(1.65, 2.55, 1.2)
	ccol.shape = cbox
	crush_area.add_child(ccol)
	add_child(crush_area)
	crush_area.body_entered.connect(_on_crush_body)

func bounce_combiner(vy: float) -> void:
	velocity.y = vy
	_air_jumps = MAX_AIR_JUMPS

func get_mobility_indicator_state() -> Dictionary:
	var vis := visible and (not external_cutscene_hold)
	var max_j := 1 + MAX_AIR_JUMPS
	var grounded := is_on_floor()
	var ground_avail := 1 if (grounded or _coyote > 0.0 or _first_jump_available) else 0
	var jumps_left := clampi(ground_avail + _air_jumps, 0, max_j)
	return {
		"visible": vis,
		"downed": false,
		"max_jumps": max_j,
		"jumps_left": jumps_left,
		"hyper_bonus_active": false,
		"grounded": grounded,
		"has_dash": false,
		"dash_ready": false,
		"dash_active": false,
		"dash_air_spent": false,
		"dash_cooldown_frac": 0.0,
		"accent_color": Color(0.22, 1.0, 0.72),
	}

func on_collect_reactor_core() -> void:
	_time_left = minf(25.0, _time_left + 3.75)
	RetroAudio.play_powerup()

func on_collect_ammo(_amt: int) -> void:
	_time_left = minf(25.0, _time_left + 1.5)
	RetroAudio.play_ammo_pickup()

func on_collect_timed_powerup(kind: int, dur: float) -> void:
	_time_left = minf(25.0, _time_left + 3.0)
	if game_manager and game_manager.has_method("activate_team_powerup"):
		game_manager.call("activate_team_powerup", kind, dur)
	RetroAudio.play_powerup()

func take_hazard_hit() -> void:
	if _invuln_timer > 0.0:
		return
	_invuln_timer = 0.75
	_time_left -= 3.0
	RetroAudio.play_hurt()
	if game_manager and game_manager.has_method("shake_camera"):
		game_manager.shake_camera(0.28, 0.20)
	if on_drain_time.is_valid():
		on_drain_time.call(12.0)

func _on_crush_body(body: Node3D) -> void:
	if body == null:
		return
	if body is EnemyBase:
		(body as EnemyBase).on_combiner_crush(self)
	elif body.has_method("on_plasma_hit"):
		body.call("on_plasma_hit", 4)
		bounce_combiner(12.5)

func set_external_cutscene_hold(hold: bool) -> void:
	external_cutscene_hold = hold
	if hold:
		_jump_buf = 0.0
		_fire_face_timer = 0.0
		_fire_face_dir = 0.0
		velocity = Vector3(0.0, minf(0.0, velocity.y), 0.0)
		if _reticle:
			_reticle.visible = false

func _physics_process(delta: float) -> void:
	if game_manager and game_manager.has_method("is_running") and not game_manager.is_running():
		return

	if is_remote_mirror:
		if _has_net_target_pos:
			global_position = global_position.lerp(_net_target_pos, clampf(delta * 18.0, 0.0, 1.0))
		_visual.update_visual(delta, velocity.x, velocity.y, absf(velocity.y) < 0.35, _facing)
		return

	if external_cutscene_hold:
		velocity.x = 0.0
		velocity.y = maxf(MAX_FALL_SPEED, velocity.y + GRAVITY * delta)
		move_and_slide()
		global_position.z = 0.0
		if _reticle:
			_reticle.visible = false
		_visual.update_visual(delta, 0.0, velocity.y, is_on_floor(), _facing)
		return

	_time_left -= delta
	if _time_left <= 0.0:
		fusion_ended.emit()
		return

	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - delta)
	if _shoot_timer > 0.0:
		_shoot_timer = maxf(0.0, _shoot_timer - delta)
	if _fire_face_timer > 0.0:
		_fire_face_timer = maxf(0.0, _fire_face_timer - delta)
		if _fire_face_timer <= 0.0:
			_fire_face_dir = 0.0

	# P1 controls movement
	var move_x := 0.0
	if InputBindingsConfig.is_key_action_held("p1_left", true): move_x -= 1.0
	if InputBindingsConfig.is_key_action_held("p1_right", true): move_x += 1.0
	var j_held := InputBindingsConfig.is_key_action_held("p1_jump", true)
	var j_pressed := j_held and not _prev_jump
	_prev_jump = j_held

	# P2 controls aiming & twin piercing cannons (or mouse in solo/online)
	var origin := _visual.get_aim_origin()
	var aim := _aim_dir if _aim_dir.length_squared() > 0.001 else Vector2(_facing, 0.0)
	var p2_x := (1.0 if Input.is_key_pressed(KEY_RIGHT) else 0.0) - (1.0 if Input.is_key_pressed(KEY_LEFT) else 0.0)
	var p2_y := (1.0 if Input.is_key_pressed(KEY_UP) else 0.0) - (1.0 if Input.is_key_pressed(KEY_DOWN) else 0.0)
	var p2_aim_active := absf(p2_x) > 0.1 or absf(p2_y) > 0.1
	var has_indep_aim := p2_aim_active or ((not CoopSessionConfig.is_local_coop) and _has_mouse_aim)
	var vp := get_viewport()
	var hovered := vp.gui_get_hovered_control() if vp else null
	var ui_blocked := hovered != null and hovered.is_visible_in_tree() and hovered.mouse_filter != Control.MOUSE_FILTER_IGNORE
	if p2_aim_active:
		aim = Vector2(p2_x, p2_y).normalized()
		_has_mouse_aim = false
		_has_cursor_world = false
		has_indep_aim = true
	elif not CoopSessionConfig.is_local_coop and vp:
		var cam := vp.get_camera_3d()
		var mpos := vp.get_mouse_position()
		if not _mouse_screen_ready:
			_last_mouse_screen = mpos
			_mouse_screen_ready = true
		elif (mpos - _last_mouse_screen).length_squared() > 0.25 or ((not ui_blocked) and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
			_last_mouse_screen = mpos
			_has_mouse_aim = true
		has_indep_aim = _has_mouse_aim
		if cam and _has_mouse_aim:
			var ro := cam.project_ray_origin(mpos)
			var rd := cam.project_ray_normal(mpos)
			if absf(rd.z) > 0.0001:
				var t := -ro.z / rd.z
				if t > 0.0:
					var wp := ro + rd * t
					_cursor_world = Vector2(wp.x, wp.y)
					_has_cursor_world = true
					var dv := _cursor_world - Vector2(origin.x, origin.y)
					if dv.length_squared() > 0.01:
						aim = dv.normalized()
	elif absf(move_x) > 0.1 and not _has_mouse_aim:
		aim = Vector2(1.0 if move_x > 0.0 else -1.0, 0.0)
	_aim_dir = aim
	_visual.set_aim_direction(_aim_dir)

	var fire := Input.is_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_K) or Input.is_key_pressed(KEY_F) or ((not ui_blocked) and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
	var fire_hold_face := _fire_face_timer > 0.0 and absf(_fire_face_dir) > 0.5
	if (has_indep_aim and (fire or _fire_face_timer > 0.0)) or fire_hold_face:
		if has_indep_aim:
			if _aim_dir.x > 0.05:
				_facing = 1.0
				_fire_face_dir = 1.0
			elif _aim_dir.x < -0.05:
				_facing = -1.0
				_fire_face_dir = -1.0
		elif fire_hold_face:
			_facing = _fire_face_dir
	elif absf(move_x) > 0.1:
		_facing = 1.0 if move_x > 0.0 else -1.0

	var grounded := is_on_floor()
	if grounded:
		_coyote = 0.12
		if velocity.y <= 1.5:
			_first_jump_available = true
			_air_jumps = MAX_AIR_JUMPS
	else:
		_coyote = maxf(0.0, _coyote - delta)

	if j_pressed:
		_jump_buf = 0.14
	else:
		_jump_buf = maxf(0.0, _jump_buf - delta)

	var spd := RUN_SPEED
	var target_vx := move_x * spd
	var accel := (52.0 if absf(target_vx) > 0.05 else 60.0) * MOVE_SPEED_MULT
	velocity.x = move_toward(velocity.x, target_vx, accel * delta)

	var just_jumped := false
	var can_first_jump := grounded or _coyote > 0.0 or _first_jump_available
	if _jump_buf > 0.0 and can_first_jump:
		just_jumped = true
		velocity.y = JUMP_VEL
		_coyote = 0.0
		_first_jump_available = false
		_jump_buf = 0.0
		RetroAudio.play_jump()
	elif j_pressed and not can_first_jump and _air_jumps > 0:
		just_jumped = true
		_air_jumps -= 1
		velocity.y = DOUBLE_JUMP_VEL
		_visual.trigger_double_jump_boost()
		RetroAudio.play_jet_boost()

	var g := GRAVITY
	if not just_jumped:
		if velocity.y < 0.0:
			g *= FALL_GRAVITY_MULT
		elif velocity.y > 0.0 and not j_held:
			g *= LOW_JUMP_GRAVITY_MULT
	velocity.y = maxf(MAX_FALL_SPEED, velocity.y + g * delta)
	move_and_slide()
	global_position.z = 0.0

	if global_position.y < -4.2:
		global_position = PlayerController.find_nearest_ground_in_world(
			get_world_3d(),
			get_tree(),
			Vector3(global_position.x, -1.5, 0.0),
			Vector3(1.50, 2.45, 1.2),
			[get_rid()]
		)
		reset_physics_interpolation()
		velocity = Vector3.ZERO
		_invuln_timer = maxf(_invuln_timer, 1.0)
		_time_left -= 4.5
		RetroAudio.play_hurt()

	if fire and _shoot_timer <= 0.0:
		_shoot_timer = SHOOT_COOLDOWN
		_fire_face_timer = maxf(SHOOT_COOLDOWN + 0.18, 0.42)
		if has_indep_aim:
			if _aim_dir.x > 0.05:
				_facing = 1.0
				_fire_face_dir = 1.0
			elif _aim_dir.x < -0.05:
				_facing = -1.0
				_fire_face_dir = -1.0
			else:
				_fire_face_dir = 0.0
		else:
			_fire_face_dir = 0.0
		_visual.trigger_fire_pose(has_indep_aim)
		RetroAudio.play_boss_orb(0.88)
		RetroAudio.play_laser()
		if on_spawn_bolt.is_valid():
			for mpos in _visual.get_muzzle_positions():
				on_spawn_bolt.call(mpos, _aim_dir, 0, 24.0, 2, true, 1.35)

	_visual.update_visual(delta, velocity.x, velocity.y, grounded, _facing)

func _process(delta: float) -> void:
	if _reticle:
		_reticle.visible = not external_cutscene_hold
	if is_remote_mirror:
		if _has_net_target_pos:
			global_position = global_position.lerp(_net_target_pos, clampf(delta * 18.0, 0.0, 1.0))
		_visual.update_visual(delta, velocity.x, velocity.y, absf(velocity.y) < 0.35, _facing)
		return

	if external_cutscene_hold:
		return
	if _reticle and is_inside_tree():
		var origin := _visual.get_aim_origin() + (get_global_transform_interpolated().origin - global_position)
		var ret_dist := clampf(Vector2(origin.x, origin.y).distance_to(_cursor_world), 2.2, 13.0) if (_has_mouse_aim and _has_cursor_world) else 6.5
		_reticle.global_position = Vector3(origin.x + _aim_dir.x * ret_dist, origin.y + _aim_dir.y * ret_dist, 0.35)
	if _reticle_ring:
		_reticle_ring.rotation.z += deg_to_rad(110.0) * delta

static func _make_chamfered_box_shape(sz: Vector3, bevel: float = 0.10) -> ConvexPolygonShape3D:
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
