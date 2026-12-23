class_name MegaWardenBoss
extends EnemyBase

signal boss_defeated

enum State {
	DORMANT,
	INTRO,
	PATROL_BARRAGE,
	CITADEL_BEAM,
	SEISMIC_LEAP,
	ORB_NOVA,
	DEFEATED,
}

var boss_title: String = "MEGA-WARDEN"
var is_hud_visible: bool = false
var _phase: int = 5
var _anchor_x: float = 0.0
var _arena_min_x: float = 0.0
var _arena_max_x: float = 46.0
var _ground_top_y: float = -1.5
var _trigger_x: float = 10.5
var _trapped_arena: bool = false
var _has_arena: bool = false

var _state: State = State.PATROL_BARRAGE
var _state_timer: float = 0.0
var _patrol_timer: float = 2.0
var _attack_idx: int = 0
var _fire_timer: float = 1.4
var _patrol_dir: float = 1.0
var _walk_phase: float = 0.0
var _current_yaw: float = -76.0
var _hit_recoil_timer: float = 0.0
var _enraged: bool = false
var _beam_hurt_cd: float = 0.0
var _step_done: bool = false
var _leap_start: Vector3 = Vector3.ZERO
var _leap_end: Vector3 = Vector3.ZERO
var _facing: float = -1.0
var _defeat_spark_cd: float = 0.0
var _walk_step_cd: float = 0.0
var _beam_fired: bool = false
var _leap_swooped: bool = false

var _supply_dir := BossArenaSupplyDirector.new()
var _barriers: Array[Node3D] = []
var _beam_outer: MeshInstance3D
var _beam_core: MeshInstance3D
var _beam_telegraph: MeshInstance3D
var _charge_orb: MeshInstance3D
var _leap_warn: MeshInstance3D

var _citadel_core: Node3D
var _core_vis: Node3D
var _core_rest_pos := Vector3(0.0, 1.2, 0.0)
var _turret_l: Node3D
var _turret_r: Node3D
var _mandible_l: Node3D
var _mandible_r: Node3D
var _mandible_l_rest := Quaternion.IDENTITY
var _mandible_r_rest := Quaternion.IDENTITY
var _legs: Array[Node3D] = []
var _femurs: Array[Node3D] = []
var _tibias: Array[Node3D] = []
var _claws: Array[Node3D] = []
var _leg_rest: Array[Quaternion] = []
var _femur_rest: Array[Quaternion] = []
var _tibia_rest: Array[Quaternion] = []
var _claw_rest: Array[Quaternion] = []

static func _u_rot(ex: float, ey: float, ez: float) -> Quaternion:
	var uq := Basis.from_euler(Vector3(deg_to_rad(ex), deg_to_rad(ey), deg_to_rad(ez)), EULER_ORDER_YXZ).get_rotation_quaternion()
	return Quaternion(uq.x, -uq.z, uq.y, uq.w)

var camera: PlatformerCamera3D = null
var all_players_provider: Callable = Callable()
var narrative_hud: Node = null
var on_spawn_orb: Callable = Callable()
var on_spawn_powerup: Callable = Callable()
var on_spawn_timed_powerup: Callable = Callable()

func is_boss_entity() -> bool:
	return true

func init_arena(arena_min_x: float, arena_max_x: float, ground_top_y: float, trigger_x: float, phase: int = 5, trapped: bool = true) -> void:
	_arena_min_x = arena_min_x
	_arena_max_x = arena_max_x
	_ground_top_y = ground_top_y
	_trigger_x = trigger_x
	_trapped_arena = trapped
	_has_arena = true
	_state = State.DORMANT
	setup(Vector3(_arena_max_x - 7.5, _ground_top_y + 10.5, -10.5), phase)
	var base_hp := 160 + 35 * maxi(0, phase - 5)
	hp = int(ceil(float(base_hp) * (1.7 if CoopSessionConfig.is_coop else 1.0)))
	max_hp = hp
	boss_title = "MEGA-WARDEN MK.%d" % maxi(1, phase - 4)

func setup(pos: Vector3, phase: int) -> void:
	position = pos
	_anchor_x = pos.x
	_phase = phase
	gravity = -31.392
	if not _has_arena:
		var base_hp := 24 + 6 * phase
		hp = int(ceil(float(base_hp) * (1.65 if CoopSessionConfig.is_coop else 1.0)))
		max_hp = hp
	stompable = true
	uses_gravity = true
	patrol_ledge_check = false
	walk_speed = 4.4 + float(maxi(0, phase - 5)) * 0.35
	score_value = 3500
	fusion_reward = 50.0
	ammo_drop_chance = 1.0

func _ready() -> void:
	super._ready()
	_setup_box_collider(Vector3(2.2, 2.5, 1.4))
	_visual = SciFiVisual3D.instantiate_model("MegaWardenBoss")
	if _visual:
		_visual.position = Vector3(0.0, -1.22, 0.0)
		_visual.scale = Vector3.ONE * 1.05
		_visual.rotation_degrees.y = -76.0
		add_child(_visual)
		_citadel_core = _visual.find_child("MW_CitadelCore", true, false) as Node3D
		if _citadel_core:
			_core_rest_pos = _citadel_core.position
			_core_vis = _citadel_core.find_child("MW_ReactorCore", true, false) as Node3D
			_turret_l = _citadel_core.find_child("MW_TurretHead_L", true, false) as Node3D
			_turret_r = _citadel_core.find_child("MW_TurretHead_R", true, false) as Node3D
			_mandible_l = _citadel_core.find_child("MW_Mandible_L", true, false) as Node3D
			_mandible_r = _citadel_core.find_child("MW_Mandible_R", true, false) as Node3D
			if _mandible_l: _mandible_l_rest = _mandible_l.quaternion
			if _mandible_r: _mandible_r_rest = _mandible_r.quaternion
			for tag in ["FL", "FR", "RL", "RR"]:
				var leg := _citadel_core.find_child("MW_Leg_" + tag, true, false) as Node3D
				var fem := _citadel_core.find_child("MW_Femur_" + tag, true, false) as Node3D
				var tib := _citadel_core.find_child("MW_Tibia_" + tag, true, false) as Node3D
				var clw := (tib.find_child("MW_Claw_" + tag, true, false) as Node3D) if tib else null
				_legs.append(leg)
				_femurs.append(fem)
				_tibias.append(tib)
				_claws.append(clw)
				_leg_rest.append(leg.quaternion if leg else Quaternion.IDENTITY)
				_femur_rest.append(fem.quaternion if fem else Quaternion.IDENTITY)
				_tibia_rest.append(tib.quaternion if tib else Quaternion.IDENTITY)
				_claw_rest.append(clw.quaternion if clw else Quaternion.IDENTITY)

	var outer_mat := SciFiVisual3D.create_unlit_mat(Color(1.0, 0.20, 0.14, 0.72), true, true, 2.0)
	var core_mat := SciFiVisual3D.create_unlit_mat(Color(1.0, 0.94, 0.78, 0.96), true, true, 2.5)
	var tele_mat := SciFiVisual3D.create_unlit_mat(Color(1.0, 0.52, 0.16, 0.75), true, true, 2.0)
	_beam_outer = SciFiVisual3D.make_box(Vector3(1.0, 0.84, 0.4), outer_mat, false)
	_beam_outer.visible = false
	add_child(_beam_outer)
	_beam_core = SciFiVisual3D.make_box(Vector3(1.0, 0.26, 0.26), core_mat, false)
	_beam_core.visible = false
	add_child(_beam_core)
	_beam_telegraph = SciFiVisual3D.make_box(Vector3(1.0, 0.08, 0.08), tele_mat, false)
	_beam_telegraph.visible = false
	add_child(_beam_telegraph)
	_charge_orb = SciFiVisual3D.make_sphere(0.45, outer_mat, false)
	_charge_orb.visible = false
	add_child(_charge_orb)
	_leap_warn = SciFiVisual3D.make_cylinder(2.0, 0.14, outer_mat, false)
	_leap_warn.visible = false
	add_child(_leap_warn)

func _exit_tree() -> void:
	_set_players_hold(false)
	super._exit_tree()

func _set_players_hold(hold: bool) -> void:
	BossArenaPhysics.set_players_cutscene_hold(all_players_provider, hold, game_manager)

func _lock_arena_barriers() -> void:
	if _trapped_arena and _barriers.is_empty():
		_barriers.append(BossArenaPhysics.create_trap_barrier(get_parent(), _arena_min_x - 0.5, _ground_top_y))
		_barriers.append(BossArenaPhysics.create_trap_barrier(get_parent(), _arena_max_x + 0.5, _ground_top_y))
		RetroAudio.play_boss_barrier_slam()

func _begin_intro() -> void:
	_state = State.INTRO
	_state_timer = 0.0
	_step_done = false
	is_hud_visible = true
	_set_players_hold(true)
	_leap_start = global_position
	_leap_end = Vector3(_arena_max_x - 8.2, _ground_top_y + 1.22, 0.0)
	BossArenaPhysics.corral_players_into_arena(all_players_provider, _arena_min_x, _arena_max_x, _ground_top_y)
	_supply_dir.configure(get_parent(), _arena_min_x, _arena_max_x, _ground_top_y, game_manager, player_provider, all_players_provider, on_fusion_charge, Color(1.0, 0.30, 0.14), true)
	if camera:
		camera.set_arena_bounds(_arena_min_x + 8.5, _arena_max_x - 8.5)
		camera.zoom_to_focus(Vector3(_arena_max_x - 8.5, _ground_top_y + 2.2, 0.0), 6.2, 2.2)
	if narrative_hud and narrative_hud.has_method("show_transmission"):
		narrative_hud.call("show_transmission", "ALERT // " + boss_title, "Titan Citadel Walker descending to lock arena containment!", 2.8)
	RetroAudio.play_boss_alarm()
	RetroAudio.play_boss_charge(0.74)

func _physics_process(delta: float) -> void:
	if _state == State.DEFEATED:
		_state_timer += delta
		position.y -= delta * 0.55
		if _visual:
			_visual.rotation_degrees.z = sin(_state_timer * 18.0) * 8.0
		_defeat_spark_cd -= delta
		if _defeat_spark_cd <= 0.0 and _state_timer < 1.65:
			_defeat_spark_cd = 0.20
			RetroAudio.play_boss_spark()
			var sp := global_position + Vector3(randf_range(-1.3, 1.3), randf_range(-0.3, 1.4), 0.0)
			SciFiVisual3D.spawn_impact_sparks(get_parent(), sp, Color(1.0, 0.45, 0.15), 8)
			BossArenaPhysics.spawn_blast_sphere(get_parent(), sp, Color(1.0, 0.36, 0.12), 3.0, 0.26)
		if _state_timer >= 1.85:
			queue_free()
		return
	if _hurt_area:
		var active := not _dead and (not _has_arena or (_state != State.DORMANT and _state != State.INTRO))
		_hurt_area.monitoring = active
		_hurt_area.monitorable = active
	super._physics_process(delta)

func _tick_ai(delta: float) -> void:
	if _hit_recoil_timer > 0.0:
		_hit_recoil_timer = maxf(0.0, _hit_recoil_timer - delta)
	if _beam_hurt_cd > 0.0:
		_beam_hurt_cd = maxf(0.0, _beam_hurt_cd - delta)
	if not player_provider.is_valid():
		return

	var tgt: Node3D = player_provider.call(global_position, 100.0 if _has_arena else 26.0)
	if _has_arena and _state == State.DORMANT:
		if is_instance_valid(tgt) and tgt.global_position.x >= _trigger_x:
			_begin_intro()
		return

	if _has_arena and _state != State.INTRO and _state != State.DEFEATED:
		_supply_dir.tick(delta, global_position.x, _enraged)

	if not _has_arena:
		if not is_instance_valid(tgt):
			is_hud_visible = false
			return
		var dist_x := absf(tgt.global_position.x - global_position.x)
		if dist_x <= 16.0:
			is_hud_visible = true
		elif dist_x > 26.0:
			is_hud_visible = false
		if not is_hud_visible:
			velocity.y = maxf(MAX_FALL_SPEED, velocity.y + gravity * delta)
			move_and_slide()
			global_position.z = 0.0
			return

	match _state:
		State.INTRO:
			_state_timer += delta
			velocity = Vector3.ZERO
			if _state_timer < 0.55:
				_charge_orb.visible = true
				_charge_orb.position = Vector3(0.0, 1.0, 0.0)
				_charge_orb.scale = Vector3.ONE * (0.4 + 0.6 * sin(_state_timer * 16.0))
			elif _state_timer < 1.65:
				_charge_orb.visible = false
				var u := (_state_timer - 0.55) / 1.10
				var p := _leap_start.lerp(_leap_end, u)
				p.y += sin(u * PI) * 4.5
				global_position = p
			else:
				if not _step_done:
					_step_done = true
					global_position = _leap_end
					_lock_arena_barriers()
					RetroAudio.play_boss_slam(0.76)
					RetroAudio.play_boss_roar("warden")
					if camera: camera.shake(0.36, 0.26)
					BossArenaPhysics.spawn_shockwave_ring(get_parent(), global_position - Vector3(0, 1.0, 0), 11.0, Color(1.0, 0.25, 0.16))
					SciFiVisual3D.spawn_impact_sparks(get_parent(), global_position - Vector3(0, 0.9, 0), Color(1.0, 0.45, 0.16), 14)
				if _state_timer >= 2.25:
					_lock_arena_barriers()
					_set_players_hold(false)
					if camera: camera.release_focus()
					_state = State.PATROL_BARRAGE
					_patrol_timer = 1.45
		State.PATROL_BARRAGE:
			_tick_patrol(delta, tgt)
		State.CITADEL_BEAM:
			_tick_citadel_beam(delta, tgt)
		State.SEISMIC_LEAP:
			_tick_seismic_leap(delta)
		State.ORB_NOVA:
			_tick_orb_nova(delta, tgt)

	_animate_citadel_body(delta, tgt)

func _tick_patrol(delta: float, tgt: Node3D) -> void:
	var lo := (_arena_min_x + 5.0) if _has_arena else (_anchor_x - 3.5)
	var hi := (_arena_max_x - 5.0) if _has_arena else (_anchor_x + 3.5)
	if global_position.x >= hi:
		_patrol_dir = -1.0
	elif global_position.x <= lo:
		_patrol_dir = 1.0
	var spd := walk_speed * (1.28 if _enraged else 1.0)
	velocity.x = _patrol_dir * spd
	velocity.y = maxf(MAX_FALL_SPEED, velocity.y + gravity * delta)
	move_and_slide()
	global_position.z = 0.0
	if absf(velocity.x) > 0.5:
		_walk_step_cd -= delta
		if _walk_step_cd <= 0.0:
			_walk_step_cd = 0.34 if _enraged else 0.44
			RetroAudio.play_boss_step(0.76)

	_fire_timer -= delta
	if _fire_timer <= 0.0 and is_instance_valid(tgt):
		_fire_timer = 1.15 if _enraged else 1.55
		if on_spawn_orb.is_valid():
			RetroAudio.play_boss_orb(0.82)
			var muzzle := global_position + Vector3(0.0, 0.65, 0.0)
			var d := Vector2(tgt.global_position.x - muzzle.x, tgt.global_position.y - muzzle.y).normalized()
			d.y = maxf(-0.35, d.y)
			d = d.normalized()
			on_spawn_orb.call(muzzle, d, 11.2 if _enraged else 9.8)
			if _enraged or _phase >= 6:
				on_spawn_orb.call(muzzle, d.rotated(deg_to_rad(14.0)), 10.6)
				on_spawn_orb.call(muzzle, d.rotated(deg_to_rad(-14.0)), 10.6)

	if not _has_arena:
		return
	_patrol_timer -= delta
	if _patrol_timer <= 0.0:
		var mode := _attack_idx % 3
		_attack_idx += 1
		_state_timer = 0.0
		_step_done = false
		_beam_fired = false
		_leap_swooped = false
		if is_instance_valid(tgt):
			_facing = -1.0 if tgt.global_position.x < global_position.x else 1.0
		match mode:
			0:
				_state = State.SEISMIC_LEAP
				_leap_start = global_position
				var tx := clampf(tgt.global_position.x if is_instance_valid(tgt) else ((_arena_min_x + _arena_max_x) * 0.5), _arena_min_x + 5.5, _arena_max_x - 5.5)
				_leap_end = Vector3(tx, _ground_top_y + 1.22, 0.0)
				_leap_warn.visible = true
				_leap_warn.global_position = Vector3(tx, _ground_top_y + 0.08, 0.0)
				RetroAudio.play_boss_charge(0.72)
			1:
				_state = State.CITADEL_BEAM
				RetroAudio.play_boss_charge(0.82)
			2:
				_state = State.ORB_NOVA
				RetroAudio.play_boss_charge(1.02)

func _tick_citadel_beam(delta: float, _tgt: Node3D) -> void:
	_state_timer += delta
	velocity = Vector3.ZERO
	var spd := 1.25 if _enraged else 1.05
	var charge_end := 1.05 / spd
	var beam_end := 3.10 / spd
	var dur := 3.55 / spd
	var muzzle := global_position + Vector3(_facing * 1.1, 0.65, 0.0)
	if _state_timer < charge_end:
		_charge_orb.visible = true
		_charge_orb.position = Vector3(_facing * 1.1, 0.65, 0.0)
		_charge_orb.scale = Vector3.ONE * (0.4 + 0.8 * (_state_timer / charge_end))
		_beam_telegraph.visible = true
		var init_dir := Vector2(_facing * cos(deg_to_rad(-12.0)), sin(deg_to_rad(-12.0))).normalized()
		var td := BossArenaPhysics.raycast_solid_distance(get_world_3d(), muzzle, init_dir, 56.0)
		_beam_telegraph.position = Vector3(init_dir.x, init_dir.y, 0.0) * (td * 0.5) + Vector3(_facing * 1.1, 0.65, 0.0)
		_beam_telegraph.scale = Vector3(td, 1.0 + absf(sin(_state_timer * 20.0)) * 0.8, 1.0)
		_beam_telegraph.rotation_degrees = Vector3(0.0, 0.0, rad_to_deg(atan2(init_dir.y, init_dir.x)))
	elif _state_timer < beam_end:
		if not _beam_fired:
			_beam_fired = true
			RetroAudio.play_boss_beam(0.78)
		_beam_telegraph.visible = false
		_charge_orb.visible = true
		_charge_orb.position = Vector3(_facing * 1.1, 0.65, 0.0)
		var u := (_state_timer - charge_end) / maxf(0.1, beam_end - charge_end)
		var pitch := lerpf(-12.0, 20.0, u) if not _enraged else (lerpf(-12.0, 22.0, u / 0.6) if u < 0.6 else lerpf(22.0, -4.0, (u - 0.6) / 0.4))
		var b_dir := Vector2(_facing * cos(deg_to_rad(pitch)), sin(deg_to_rad(pitch))).normalized()
		var dist := BossArenaPhysics.raycast_solid_distance(get_world_3d(), muzzle, b_dir, 56.0)
		_beam_outer.visible = true
		_beam_core.visible = true
		var mid := Vector3(b_dir.x, b_dir.y, 0.0) * (dist * 0.5) + Vector3(_facing * 1.1, 0.65, 0.0)
		var ang := rad_to_deg(atan2(b_dir.y, b_dir.x))
		_beam_outer.position = mid
		_beam_outer.scale = Vector3(dist, 1.0, 1.0)
		_beam_outer.rotation_degrees = Vector3(0.0, 0.0, ang)
		_beam_core.position = mid
		_beam_core.scale = Vector3(dist, 1.0, 1.0)
		_beam_core.rotation_degrees = Vector3(0.0, 0.0, ang)
		if _beam_hurt_cd <= 0.0 and BossArenaPhysics.check_beam_hit_players(all_players_provider, muzzle, b_dir, dist, 0.58):
			_beam_hurt_cd = 0.72
	else:
		_hide_vfx()
	if _state_timer >= dur:
		_end_special()

func _tick_seismic_leap(delta: float) -> void:
	_state_timer += delta
	var windup := 0.36
	var air_dur := 1.05 if _enraged else 1.25
	var total := windup + air_dur + 0.35
	_leap_warn.global_position = Vector3(_leap_end.x, _ground_top_y + 0.08, 0.0)
	if _state_timer < windup:
		velocity = Vector3.ZERO
		return
	if not _leap_swooped:
		_leap_swooped = true
		RetroAudio.play_boss_swoop(0.80)
	var u := clampf((_state_timer - windup) / air_dur, 0.0, 1.0)
	var p := _leap_start.lerp(_leap_end, u)
	p.y += sin(u * PI) * 5.2
	global_position = Vector3(p.x, p.y, 0.0)
	if not _step_done and u >= 1.0:
		_step_done = true
		_leap_warn.visible = false
		global_position = _leap_end
		RetroAudio.play_boss_slam(0.74)
		RetroAudio.play_boss_roar("warden")
		if camera: camera.shake(0.36, 0.25)
		var slam_pos := Vector3(_leap_end.x, _ground_top_y + 0.15, 0.0)
		BossArenaPhysics.spawn_shockwave_ring(get_parent(), slam_pos, 11.0, Color(1.0, 0.32, 0.14))
		for sgn in [-1.0, 1.0]:
			var w := BossArenaPhysics.BossWaveProjectile.new()
			w.setup(Vector3(_leap_end.x + sgn * 1.4, _ground_top_y + 0.75, 0.0), sgn, 15.0 if _enraged else 12.6, Color(1.0, 0.28, 0.14), 1.0, 1.4)
			get_parent().add_child(w)
		if on_spawn_orb.is_valid():
			var cnt := 5 if _enraged else 3
			for i in cnt:
				var ang := deg_to_rad(lerpf(30.0, 150.0, float(i) / float(cnt - 1)))
				on_spawn_orb.call(slam_pos + Vector3(0.0, 1.6, 0.0), Vector2(cos(ang), sin(ang)), 10.2, 1.4)
	if _state_timer >= total:
		_end_special()

func _tick_orb_nova(delta: float, _tgt: Node3D) -> void:
	_state_timer += delta
	velocity = Vector3.ZERO
	var windup := 0.55
	if _state_timer < windup:
		_charge_orb.visible = true
		_charge_orb.position = Vector3(0.0, 0.85, 0.0)
		_charge_orb.scale = Vector3.ONE * (0.4 + 0.9 * (_state_timer / windup))
	elif not _step_done:
		_step_done = true
		_charge_orb.visible = false
		RetroAudio.play_boss_roar("warden")
		RetroAudio.play_boss_orb(0.88)
		if on_spawn_orb.is_valid():
			var cnt := 7 if _enraged else 5
			for i in cnt:
				var ang := deg_to_rad(lerpf(18.0, 162.0, float(i) / float(cnt - 1)))
				on_spawn_orb.call(global_position + Vector3(0.0, 0.85, 0.0), Vector2(cos(ang), sin(ang)), 11.2, 0.35)
	if _state_timer >= 1.35:
		_end_special()

func _hide_vfx() -> void:
	if _beam_outer: _beam_outer.visible = false
	if _beam_core: _beam_core.visible = false
	if _beam_telegraph: _beam_telegraph.visible = false
	if _charge_orb: _charge_orb.visible = false
	if _leap_warn: _leap_warn.visible = false

func _end_special() -> void:
	_hide_vfx()
	_state = State.PATROL_BARRAGE
	_patrol_timer = 1.65 if _enraged else 2.15

func _animate_citadel_body(delta: float, tgt: Node3D) -> void:
	var muzzle_origin := global_position + Vector3(0.0, 0.28, 0.0)
	var to_player := Vector2(tgt.global_position.x - muzzle_origin.x, tgt.global_position.y - muzzle_origin.y) if is_instance_valid(tgt) else Vector2(_facing, 0.0)
	if _visual:
		var target_yaw := -76.0 if to_player.x < 0.0 else 76.0
		_current_yaw = lerpf(_current_yaw, target_yaw, minf(1.0, delta * 6.0))
		_visual.rotation_degrees.y = _current_yaw

	var horiz := maxf(0.2, absf(to_player.x))
	var pitch_deg := clampf(rad_to_deg(atan2(to_player.y, horiz)), -18.0, 22.0)
	var turret_aim := _u_rot(-pitch_deg, 0.0, 0.0)
	if _turret_l: _turret_l.quaternion = _turret_l.quaternion.slerp(turret_aim, minf(1.0, delta * 8.0))
	if _turret_r: _turret_r.quaternion = _turret_r.quaternion.slerp(turret_aim, minf(1.0, delta * 8.0))

	var speed_x := absf(velocity.x)
	var move_factor := clampf(speed_x / 1.4, 0.0, 1.0)
	var facing_sign := 1.0 if to_player.x >= 0.0 else -1.0
	var walk_dir := 1.0 if velocity.x * facing_sign >= -0.05 else -1.0
	_walk_phase += delta * (speed_x * 3.8) * walk_dir
	for i in _femurs.size():
		var pair_off := 0.0 if (i == 0 or i == 3) else PI
		var leg_phase := _walk_phase + pair_off
		var side_sign := -1.0 if (i == 0 or i == 2) else 1.0
		var swing := sin(leg_phase) * 14.0 * move_factor * side_sign
		var step_lift := maxf(0.0, cos(leg_phase)) * move_factor
		var stance_press := maxf(0.0, -cos(leg_phase)) * move_factor
		var femur_pitch := -14.0 * step_lift + 2.5 * stance_press
		var tibia_pitch := 18.0 * step_lift - 2.5 * stance_press
		if _legs[i]: _legs[i].quaternion = _leg_rest[i] * _u_rot(0.0, 0.0, swing)
		if _femurs[i]: _femurs[i].quaternion = _femur_rest[i] * _u_rot(femur_pitch, 0.0, 0.0)
		if _tibias[i]: _tibias[i].quaternion = _tibia_rest[i] * _u_rot(tibia_pitch, 0.0, 0.0)
		if _claws[i]: _claws[i].quaternion = _claw_rest[i] * _u_rot(-4.0 * step_lift, 0.0, 0.0)

	var t_now := Time.get_ticks_msec() * 0.001
	var jaw_snap := sin(t_now * 5.2) * 6.0 + (12.0 if (_state == State.ORB_NOVA or _fire_timer < 0.35) else 0.0)
	if _mandible_l: _mandible_l.quaternion = _mandible_l_rest * _u_rot(0.0, 0.0, -jaw_snap)
	if _mandible_r: _mandible_r.quaternion = _mandible_r_rest * _u_rot(0.0, 0.0, jaw_snap)

	if _citadel_core:
		var heave := absf(sin(_walk_phase)) * 0.025 * move_factor
		var kick := sin((_hit_recoil_timer / 0.16) * PI) * 0.10 if _hit_recoil_timer > 0.0 else 0.0
		_citadel_core.position = _core_rest_pos + Vector3(0.0, heave + kick, 0.0)
	if _core_vis:
		_core_vis.scale = Vector3.ONE * (1.0 + sin(t_now * 9.0) * 0.10)

func _on_stomped_by(pc: PlayerController) -> void:
	pc.bounce(14.5)
	_take_hit(5 if _has_arena else 2, true)

func on_dash_hit(dmg: int = 4, pc: Node3D = null, _crit: bool = false) -> void:
	_invuln_timer = 0.0
	_take_hit(dmg, false)
	if _dead and pc is PhysicsBody3D:
		(pc as PhysicsBody3D).add_collision_exception_with(self)

func on_blast_hit() -> void:
	_take_hit(6 if _has_arena else 2, false)

func _take_hit(dmg: int, _from_stomp: bool) -> void:
	if _invuln_timer > 0.0 or _dead or _state == State.DORMANT or _state == State.INTRO or _state == State.DEFEATED:
		return
	hp = maxi(0, hp - dmg)
	_invuln_timer = 0.14 if _from_stomp else (0.01 if CoopSessionConfig.is_coop else 0.05)
	_hit_recoil_timer = 0.16
	RetroAudio.play_boss_hit(_from_stomp)
	if _has_arena and not _enraged and hp > 0 and float(hp) <= float(max_hp) * 0.5:
		_enraged = true
		RetroAudio.play_boss_enrage()
		RetroAudio.play_boss_roar("warden")
		BossArenaPhysics.spawn_shockwave_ring(get_parent(), global_position, 10.0, Color(1.0, 0.22, 0.14))
		_supply_dir.trigger_phase_burst(global_position.x)
		if narrative_hud and narrative_hud.has_method("show_transmission"):
			narrative_hud.call("show_transmission", "WARNING // CITADEL OVERLOAD", boss_title + " CORE OVERDRIVING!", 2.2)
	if hp <= 0:
		_dead = true
		_state = State.DEFEATED
		_state_timer = 0.0
		_defeat_spark_cd = 0.0
		is_hud_visible = false
		_set_players_hold(false)
		_hide_vfx()
		if _col_shape:
			_col_shape.disabled = true
		if _hurt_area:
			_hurt_area.monitoring = false
			_hurt_area.monitorable = false
		PlasmaTargetRegistry.unregister_target(self)
		for b in _barriers:
			if is_instance_valid(b):
				b.queue_free()
		_barriers.clear()
		if camera:
			camera.clear_arena_bounds()
			camera.shake(0.36, 0.28)
		var banked := UpgradeState.bank_cargo(_phase, 14)
		UpgradeState.record_boss_defeated("mega_warden")
		if game_manager and game_manager.has_method("register_combo_action"):
			game_manager.register_combo_action(score_value, global_position, "WARDEN DOWN! +%d CELLS" % banked)
		if on_fusion_charge.is_valid():
			on_fusion_charge.call(fusion_reward)
		if on_spawn_powerup.is_valid():
			on_spawn_powerup.call(Vector3((_arena_min_x + _arena_max_x) * 0.5 if _has_arena else global_position.x, _ground_top_y + 1.5, 0.0))
		if _has_arena and narrative_hud and narrative_hud.has_method("show_transmission"):
			narrative_hud.call("show_transmission", "VICTORY // CITADEL BREACHED", boss_title + " destroyed! Proceed to the Extraction Vault.", 3.0)
		SciFiVisual3D.spawn_impact_sparks(get_parent(), global_position, Color(1.0, 0.45, 0.15), 22)
		BossArenaPhysics.spawn_blast_sphere(get_parent(), global_position, Color(1.0, 0.42, 0.14), 7.5, 0.5)
		if _has_arena:
			RetroAudio.play_boss_defeat()
		else:
			RetroAudio.play_explosion(1.25)
		boss_defeated.emit()
		if not _has_arena:
			queue_free()
