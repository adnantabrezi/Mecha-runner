class_name LaserMechaBoss
extends CharacterBody3D

signal boss_defeated

enum State {
	DORMANT,
	INTRO_CUTSCENE,
	WALK,
	LASER_ATTACK,
	SMASH,
	COMBAT_JUMP,
	DISABLED_SIT,
	WAKE_UP,
	DEFEATED,
	ORB_BARRAGE,
}

var boss_title: String = "APEX LASER-MECH"
var hp: int = 150
var max_hp: int = 150
var is_hud_visible: bool = false

var _arena_min_x: float = 0.0
var _arena_max_x: float = 30.0
var _ground_top_y: float = -1.5
var _trigger_x: float = 10.0
var _trapped_arena: bool = true

var _state: State = State.DORMANT
var _state_timer: float = 0.0
var _walk_cooldown: float = 1.45
var _attack_step: int = 0
var _invuln_timer: float = 0.0
var _enraged: bool = false
var _breakdown_count: int = 0
var _next_breakdown_ratio: float = 0.67
var _beam_hurt_cd: float = 0.0
var _jump_start: Vector3
var _jump_end: Vector3
var _jump_dur: float = 1.5
var _facing: float = -1.0
var _orbs_fired: int = 0
var _intro_jumped: bool = false
var _intro_landed: bool = false
var _defeat_spark_cd: float = 0.0
var _walk_step_cd: float = 0.0
var _beam_fired: bool = false
var _supply_dir := BossArenaSupplyDirector.new()

var _model: Node3D
var _anim: AnimationPlayer
var _col_shape: CollisionShape3D
var _box_shape: BoxShape3D
var _hurt_area: Area3D
var _barriers: Array[Node3D] = []
var _perch: Node3D
var _beam_outer: MeshInstance3D
var _beam_core: MeshInstance3D
var _beam_telegraph: MeshInstance3D
var _charge_orb: MeshInstance3D
var _jump_warn: MeshInstance3D

var game_manager: Node = null
var camera: PlatformerCamera3D = null
var player_provider: Callable = Callable()
var all_players_provider: Callable = Callable()
var on_fusion_charge: Callable = Callable()
var on_spawn_powerup: Callable = Callable()
var on_spawn_timed_powerup: Callable = Callable()
var on_spawn_orb: Callable = Callable()
var narrative_hud: Node = null

func is_boss_entity() -> bool:
	return true

var _loop_speed_mult: float = 1.0

func set_loop_difficulty(loop_idx: int) -> void:
	if loop_idx <= 1:
		return
	max_hp = int(round(float(max_hp) * (1.0 + 0.45 * float(loop_idx - 1))))
	hp = max_hp
	_loop_speed_mult = clampf(1.0 + 0.14 * float(loop_idx - 1), 1.0, 1.55)
	boss_title = "APEX LASER-MECH [MK.%d]" % loop_idx

func init_arena(arena_min_x: float, arena_max_x: float, ground_top_y: float, trigger_x: float, trapped: bool = true) -> void:
	_arena_min_x = arena_min_x
	_arena_max_x = arena_max_x
	_ground_top_y = ground_top_y
	_trigger_x = trigger_x
	_trapped_arena = trapped
	max_hp = 300 if CoopSessionConfig.is_coop else 150
	hp = max_hp
	position = Vector3(_arena_max_x - 2.4, _ground_top_y + 2.8, -3.5)

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	reset_physics_interpolation()
	axis_lock_angular_x = true
	axis_lock_angular_y = true
	axis_lock_angular_z = true
	collision_layer = SciFiVisual3D.LAYER_ENEMY
	collision_mask = SciFiVisual3D.LAYER_WORLD
	PlasmaTargetRegistry.register_target(self)

	_col_shape = CollisionShape3D.new()
	_box_shape = BoxShape3D.new()
	_box_shape.size = Vector3(2.1, 3.25, 1.6)
	_col_shape.shape = _box_shape
	_col_shape.position = Vector3(0.0, 1.62, 0.0)
	add_child(_col_shape)

	_hurt_area = Area3D.new()
	_hurt_area.collision_layer = SciFiVisual3D.LAYER_ENEMY
	_hurt_area.collision_mask = SciFiVisual3D.LAYER_PLAYER
	var acol := CollisionShape3D.new()
	var abox := BoxShape3D.new()
	abox.size = Vector3(2.2, 3.3, 1.6)
	acol.shape = abox
	acol.position = Vector3(0.0, 1.65, 0.0)
	_hurt_area.add_child(acol)
	add_child(_hurt_area)
	_hurt_area.body_entered.connect(_on_player_touch)

	_model = SciFiVisual3D.instantiate_model("LaserMechaBoss")
	if _model:
		_model.scale = Vector3.ONE * 0.48
		_model.rotation_degrees.y = -76.0
		add_child(_model)
		_anim = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		var raw_beam := _model.find_child("VFX_Beam", true, false)
		if raw_beam:
			raw_beam.visible = false

	# Distant perch
	_perch = SciFiVisual3D.make_box(Vector3(6.0, 1.2, 5.0), SciFiVisual3D.get_mat("steel", Color(0.18, 0.22, 0.28), 0.7, 0.5), false)
	_perch.position = Vector3(0.0, -0.6, 0.0)
	add_child(_perch)

	# Dynamic laser beam & charge orb
	var outer_mat := SciFiVisual3D.create_unlit_mat(Color(1.0, 0.16, 0.24, 0.65), true, true, 1.8)
	var core_mat := SciFiVisual3D.create_unlit_mat(Color(1.0, 0.92, 0.92, 0.96), true, true, 2.2)
	var tele_mat := SciFiVisual3D.create_unlit_mat(Color(1.0, 0.48, 0.16, 0.72), true, true, 2.0)
	_beam_outer = SciFiVisual3D.make_box(Vector3(1.0, 0.92, 0.45), outer_mat, false)
	_beam_outer.visible = false
	add_child(_beam_outer)
	_beam_core = SciFiVisual3D.make_box(Vector3(1.0, 0.30, 0.30), core_mat, false)
	_beam_core.visible = false
	add_child(_beam_core)
	_beam_telegraph = SciFiVisual3D.make_box(Vector3(1.0, 0.09, 0.09), tele_mat, false)
	_beam_telegraph.visible = false
	add_child(_beam_telegraph)

	_charge_orb = SciFiVisual3D.make_sphere(0.45, outer_mat, false)
	_charge_orb.position = Vector3(-0.6, 2.35, 0.0)
	_charge_orb.visible = false
	add_child(_charge_orb)

	_jump_warn = SciFiVisual3D.make_cylinder(1.8, 0.14, outer_mat, false)
	_jump_warn.visible = false
	add_child(_jump_warn)

	_play_anim("Walk", true)

func _exit_tree() -> void:
	_set_players_hold(false)
	PlasmaTargetRegistry.unregister_target(self)

func _play_anim(clip: String, loop: bool = false, speed: float = 1.0) -> void:
	if _anim and _anim.has_animation(clip):
		var a := _anim.get_animation(clip)
		if a:
			a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
		_anim.play(clip, 0.12, speed * _loop_speed_mult)

func _get_nearest_player() -> Node3D:
	if player_provider.is_valid():
		return player_provider.call(global_position, 100.0)
	return null

func _set_players_hold(hold: bool) -> void:
	BossArenaPhysics.set_players_cutscene_hold(all_players_provider, hold, game_manager)

func _physics_process(delta: float) -> void:
	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - delta)
	if _beam_hurt_cd > 0.0:
		_beam_hurt_cd = maxf(0.0, _beam_hurt_cd - delta)

	var tgt := _get_nearest_player()

	var combat_dt := delta * _loop_speed_mult
	match _state:
		State.DORMANT:
			if is_instance_valid(tgt) and tgt.global_position.x >= _trigger_x:
				_begin_intro()
		State.INTRO_CUTSCENE:
			_tick_intro(delta)
		State.WALK:
			_tick_walk(combat_dt, tgt)
		State.LASER_ATTACK:
			_tick_laser(combat_dt, tgt)
		State.SMASH:
			_tick_smash(combat_dt)
		State.COMBAT_JUMP:
			_tick_jump(combat_dt)
		State.DISABLED_SIT:
			_tick_disabled(combat_dt)
		State.WAKE_UP:
			_tick_wakeup(combat_dt)
		State.ORB_BARRAGE:
			_tick_orb_barrage(combat_dt, tgt)
		State.DEFEATED:
			_state_timer += delta
			_defeat_spark_cd -= delta
			if _defeat_spark_cd <= 0.0 and _state_timer < 2.0:
				_defeat_spark_cd = 0.22
				RetroAudio.play_boss_spark()
				var sp := global_position + Vector3(randf_range(-1.2, 1.2), randf_range(0.5, 2.5), 0.0)
				SciFiVisual3D.spawn_impact_sparks(get_parent(), sp, Color(1.0, 0.42, 0.16), 8)
				BossArenaPhysics.spawn_blast_sphere(get_parent(), sp, Color(1.0, 0.35, 0.12), 2.8, 0.28)
			if _state_timer > 2.2:
				queue_free()

	if _state != State.DORMANT and _state != State.INTRO_CUTSCENE and _state != State.DEFEATED:
		_supply_dir.tick(delta, global_position.x, _enraged)

func _lock_arena_barriers() -> void:
	if _trapped_arena and _barriers.is_empty():
		_barriers.append(BossArenaPhysics.create_trap_barrier(get_parent(), _arena_min_x - 0.5, _ground_top_y))
		_barriers.append(BossArenaPhysics.create_trap_barrier(get_parent(), _arena_max_x + 0.5, _ground_top_y))
		RetroAudio.play_boss_barrier_slam()

func _begin_intro() -> void:
	_state = State.INTRO_CUTSCENE
	_state_timer = 0.0
	_intro_jumped = false
	_intro_landed = false
	is_hud_visible = true
	if _perch:
		_perch.visible = true
	_set_players_hold(true)
	BossArenaPhysics.corral_players_into_arena(all_players_provider, _arena_min_x, _arena_max_x, _ground_top_y)
	_supply_dir.configure(get_parent(), _arena_min_x, _arena_max_x, _ground_top_y, game_manager, player_provider, all_players_provider, on_fusion_charge, Color(1.0, 0.25, 0.20), true)
	if camera:
		camera.set_arena_bounds(_arena_min_x + 8.5, _arena_max_x - 8.5)
		camera.zoom_to_focus(Vector3(_arena_max_x - 8.5, _ground_top_y + 2.5, 0.0), 6.6, 1.0)
	if narrative_hud and narrative_hud.has_method("show_transmission"):
		narrative_hud.call("show_transmission", "ALERT // APEX LASER-MECH", "Arena containment locking! Vanguard Mech dropping into sector perimeter!", 3.0)
	RetroAudio.play_boss_alarm()
	_jump_start = global_position
	_jump_end = Vector3(_arena_max_x - 6.8, _ground_top_y, 0.0)

func _tick_intro(delta: float) -> void:
	_state_timer += delta
	if _state_timer < 0.72:
		_charge_orb.visible = true
		_charge_orb.scale = Vector3.ONE * (0.6 + 0.5 * sin(_state_timer * 14.0))
	elif _state_timer < 2.15:
		_charge_orb.visible = false
		if not _intro_jumped:
			_intro_jumped = true
			if _perch:
				_perch.visible = false
			_play_anim("Jump", false, 1.20)
			RetroAudio.play_jet_boost()
		var u := (_state_timer - 0.72) / 1.43
		var p := _jump_start.lerp(_jump_end, u)
		p.y += sin(u * PI) * 2.3
		global_position = p
		if camera:
			camera.zoom_to_focus(Vector3(p.x - 1.5, _ground_top_y + 2.2, 0.0), 7.2, 0.4)
	elif _state_timer < 2.70:
		if not _intro_landed:
			_intro_landed = true
			global_position = _jump_end
			_lock_arena_barriers()
			BossArenaPhysics.spawn_shockwave_ring(get_parent(), _jump_end + Vector3(0, 0.1, 0), 10.0, Color(1.0, 0.25, 0.2))
			SciFiVisual3D.spawn_impact_sparks(get_parent(), _jump_end + Vector3(0, 0.2, 0), Color(1.0, 0.45, 0.16), 14)
			if camera: camera.shake(0.28, 0.22)
			RetroAudio.play_boss_slam(0.95)
			RetroAudio.play_boss_roar("mecha")
			_play_anim("Walk", true)
	else:
		_lock_arena_barriers()
		_set_players_hold(false)
		if camera: camera.release_focus()
		_state = State.WALK
		_walk_cooldown = 1.20

func _tick_walk(delta: float, tgt: Node3D) -> void:
	if is_instance_valid(tgt):
		var dx := tgt.global_position.x - global_position.x
		_facing = -1.0 if dx < 0.0 else 1.0
		if _model:
			_model.rotation_degrees.y = -76.0 if _facing < 0.0 else 76.0
		var spd := 4.2 if _enraged else 3.25
		var adx := absf(dx)
		if adx > 4.2:
			velocity.x = _facing * spd
		elif adx < 2.2:
			velocity.x = -_facing * spd * 0.65
		else:
			velocity.x = 0.0
	velocity.y = maxf(-100.0, velocity.y - 31.392 * delta)
	move_and_slide()
	global_position.x = clampf(global_position.x, _arena_min_x + 2.8, _arena_max_x - 2.8)
	global_position.z = 0.0
	if absf(velocity.x) > 0.45:
		_walk_step_cd -= delta
		if _walk_step_cd <= 0.0:
			_walk_step_cd = 0.36 if _enraged else 0.46
			RetroAudio.play_boss_step(0.92 if _enraged else 0.85)
	else:
		_walk_step_cd = 0.08

	_walk_cooldown -= delta
	if _walk_cooldown <= 0.0:
		var adx := absf(tgt.global_position.x - global_position.x) if is_instance_valid(tgt) else 10.0
		var step := _attack_step % 5
		_attack_step += 1
		if adx < 5.0 and step != 2:
			_start_smash()
		elif step == 0:
			_start_smash()
		elif step == 1 or step == 3:
			_start_orb_barrage()
		elif step == 2:
			_start_laser()
		else:
			_start_jump(tgt)

func _start_orb_barrage() -> void:
	_state = State.ORB_BARRAGE
	_state_timer = 0.0
	_orbs_fired = 0
	RetroAudio.play_boss_charge(1.10)
	_play_anim("Walk", true, 1.2)

func _tick_orb_barrage(delta: float, tgt: Node3D) -> void:
	_state_timer += delta
	if is_instance_valid(tgt):
		_facing = -1.0 if tgt.global_position.x < global_position.x else 1.0
		if _model:
			_model.rotation_degrees.y = -76.0 if _facing < 0.0 else 76.0
	var windup := 0.48
	var total := 1.45 if _enraged else 1.30
	var muzzle := global_position + Vector3(_facing * 0.9, 2.35, 0.0)
	if _state_timer < windup:
		_charge_orb.visible = true
		_charge_orb.position = Vector3(_facing * 0.9, 2.35, 0.0)
		_charge_orb.scale = Vector3.ONE * (0.4 + 0.7 * (_state_timer / windup))
	else:
		_charge_orb.visible = false
		var waves := 2 if _enraged else 1
		if _orbs_fired == 0:
			_orbs_fired = 1
			_fire_orb_fan(muzzle, tgt, 3 if _enraged else 3)
		elif waves > 1 and _orbs_fired == 1 and _state_timer >= windup + 0.42:
			_orbs_fired = 2
			_fire_orb_fan(muzzle, tgt, 4)
	if _state_timer >= total:
		_charge_orb.visible = false
		_state = State.WALK
		_walk_cooldown = 0.85 if _enraged else 1.15
		_play_anim("Walk", true)

func _fire_orb_fan(muzzle: Vector3, tgt: Node3D, count: int) -> void:
	if not on_spawn_orb.is_valid():
		return
	RetroAudio.play_boss_orb()
	var base := Vector2(_facing, -0.08).normalized()
	if is_instance_valid(tgt):
		base = Vector2(tgt.global_position.x - muzzle.x, (tgt.global_position.y + 0.35) - muzzle.y).normalized()
	var spread := 26.0 if count >= 4 else 18.0
	for i in count:
		var u := float(i) / maxf(1.0, float(count - 1))
		var ang := deg_to_rad(lerpf(-spread, spread, u))
		on_spawn_orb.call(muzzle, base.rotated(ang), 12.2 if _enraged else 10.6, 0.25 if i % 2 == 1 else 0.0)

func _start_laser() -> void:
	_state = State.LASER_ATTACK
	_state_timer = 0.0
	_beam_fired = false
	var spd := 1.95 if _enraged else 1.75
	_play_anim("LaserAttack", false, spd)
	if narrative_hud and narrative_hud.has_method("show_transmission"):
		narrative_hud.call("show_transmission", "WARNING // LASER SWEEP", "CHARGING LASER — USE JUMP PADS OR DASH!", 2.0)
	RetroAudio.play_boss_alarm()
	RetroAudio.play_boss_charge(0.92)

func _tick_laser(delta: float, _tgt: Node3D) -> void:
	_state_timer += delta
	var spd := 1.95 if _enraged else 1.75
	var total_dur := 8.47 / spd
	var charge_end := 1.68 / spd
	var beam_end := 7.65 / spd
	var muzzle := global_position + Vector3(_facing * 0.9, 2.35, 0.0)

	if _state_timer < charge_end:
		_charge_orb.visible = true
		_charge_orb.position = Vector3(_facing * 0.9, 2.35, 0.0)
		_charge_orb.scale = Vector3.ONE * (0.4 + 0.8 * (_state_timer / charge_end))
		_beam_outer.visible = false
		_beam_core.visible = false
		_beam_telegraph.visible = true
		var init_dir := Vector2(_facing * cos(deg_to_rad(-50.0)), sin(deg_to_rad(-50.0))).normalized()
		var t_dist := BossArenaPhysics.raycast_solid_distance(get_world_3d(), muzzle, init_dir, 56.0)
		_beam_telegraph.position = Vector3(init_dir.x, init_dir.y, 0.0) * (t_dist * 0.5) + Vector3(_facing * 0.9, 2.35, 0.0)
		_beam_telegraph.scale = Vector3(t_dist, 1.0 + absf(sin(_state_timer * 20.0)) * 0.8, 1.0)
		_beam_telegraph.rotation_degrees = Vector3(0.0, 0.0, rad_to_deg(atan2(init_dir.y, init_dir.x)))
	elif _state_timer < beam_end:
		if not _beam_fired:
			_beam_fired = true
			RetroAudio.play_boss_beam(0.96)
		_charge_orb.visible = false
		_beam_telegraph.visible = false
		var u := (_state_timer - charge_end) / maxf(0.1, beam_end - charge_end)
		var pitch_deg: float
		if _enraged:
			pitch_deg = lerpf(-52.0, 8.0, u / 0.62) if u < 0.62 else lerpf(8.0, -24.0, (u - 0.62) / 0.38)
		else:
			pitch_deg = lerpf(-50.0, 8.0, u)
		var b_dir := Vector2(_facing * cos(deg_to_rad(pitch_deg)), sin(deg_to_rad(pitch_deg))).normalized()
		var dist := BossArenaPhysics.raycast_solid_distance(get_world_3d(), muzzle, b_dir, 56.0)

		_beam_outer.visible = true
		_beam_core.visible = true
		var mid := Vector3(b_dir.x, b_dir.y, 0.0) * (dist * 0.5) + Vector3(_facing * 0.9, 2.35, 0.0)
		var ang := rad_to_deg(atan2(b_dir.y, b_dir.x))
		_beam_outer.position = mid
		_beam_outer.scale = Vector3(dist, 1.0, 1.0)
		_beam_outer.rotation_degrees = Vector3(0.0, 0.0, ang)
		_beam_core.position = mid
		_beam_core.scale = Vector3(dist, 1.0, 1.0)
		_beam_core.rotation_degrees = Vector3(0.0, 0.0, ang)

		if _beam_hurt_cd <= 0.0 and BossArenaPhysics.check_beam_hit_players(all_players_provider, muzzle, b_dir, dist, 0.58):
			_beam_hurt_cd = 0.75
	else:
		_beam_outer.visible = false
		_beam_core.visible = false
		_beam_telegraph.visible = false
		_charge_orb.visible = false

	if _state_timer >= total_dur:
		_beam_outer.visible = false
		_beam_core.visible = false
		_beam_telegraph.visible = false
		_state = State.WALK
		_walk_cooldown = (0.95 if _enraged else 1.25) / (1.5 if CoopSessionConfig.is_coop else 1.0)
		_play_anim("Walk", true)

func _start_smash() -> void:
	_state = State.SMASH
	_state_timer = 0.0
	set_meta("smash_impacted", false)
	var spd := 1.18 if _enraged else 1.0
	RetroAudio.play_boss_charge(0.78)
	_play_anim("Smash", false, spd)

func _tick_smash(delta: float) -> void:
	_state_timer += delta
	var spd := 1.18 if _enraged else 1.0
	var impact_t := 1.08 / spd
	var total_t := 2.23 / spd
	if not get_meta("smash_impacted", false) and _state_timer >= impact_t:
		set_meta("smash_impacted", true)
		RetroAudio.play_boss_slam(0.96)
		if camera: camera.shake(0.32, 0.24)
		BossArenaPhysics.spawn_shockwave_ring(get_parent(), global_position + Vector3(0, 0.15, 0), 14.0, Color(1.0, 0.35, 0.15))
		for sgn in [-1.0, 1.0]:
			var w := BossArenaPhysics.BossWaveProjectile.new()
			w.setup(Vector3(global_position.x + sgn * 1.4, _ground_top_y + 0.7, 0.0), sgn, 17.0, Color(1.0, 0.35, 0.15), 0.9, 1.3)
			get_parent().add_child(w)
		if all_players_provider.is_valid():
			for p in all_players_provider.call():
				if is_instance_valid(p) and p is PlayerController:
					var pc := p as PlayerController
					var h_above := pc.global_position.y - _ground_top_y
					var dx := pc.global_position.x - global_position.x
					if absf(dx) < 2.75 and h_above < 1.75:
						pc.take_damage()
					elif h_above < 1.9:
						pc.apply_external_push((1.0 if dx >= 0.0 else -1.0) * 14.5, 5.4, 0.46)
	if _state_timer >= total_t:
		_state = State.WALK
		_walk_cooldown = 1.1 if _enraged else 1.45
		_play_anim("Walk", true)

func _start_jump(tgt: Node3D = null) -> void:
	_state = State.COMBAT_JUMP
	_state_timer = 0.0
	_jump_dur = 2.00 / (1.28 if _enraged else 1.15)
	_jump_start = global_position
	var mid := (_arena_min_x + _arena_max_x) * 0.5
	var target_x := (_arena_max_x - 6.0) if global_position.x < mid else (_arena_min_x + 6.0)
	if is_instance_valid(tgt):
		target_x = clampf(tgt.global_position.x, _arena_min_x + 5.0, _arena_max_x - 5.0)
	_jump_end = Vector3(target_x, _ground_top_y, 0.0)
	_jump_warn.visible = true
	_jump_warn.global_position = Vector3(_jump_end.x, _ground_top_y + 0.08, 0.0)
	RetroAudio.play_jet_boost()
	RetroAudio.play_boss_step(1.05)
	_play_anim("Jump", false, 1.25)

func _tick_jump(delta: float) -> void:
	_state_timer += delta
	var u := clampf(_state_timer / _jump_dur, 0.0, 1.0)
	var p := _jump_start.lerp(_jump_end, u)
	p.y += sin(u * PI) * 4.8
	global_position = _resolve_solid_movement(p)
	_jump_warn.global_position = Vector3(_jump_end.x, _ground_top_y + 0.08, 0.0)
	if u >= 1.0:
		_jump_warn.visible = false
		RetroAudio.play_boss_slam(0.92)
		if camera: camera.shake(0.32, 0.22)
		BossArenaPhysics.spawn_shockwave_ring(get_parent(), _jump_end + Vector3(0, 0.12, 0), 12.0, Color(1.0, 0.32, 0.16))
		for sgn in [-1.0, 1.0]:
			var w := BossArenaPhysics.BossWaveProjectile.new()
			w.setup(Vector3(_jump_end.x + sgn * 1.4, _ground_top_y + 0.7, 0.0), sgn, 15.0 if _enraged else 12.5, Color(1.0, 0.35, 0.15), 0.9, 1.3)
			get_parent().add_child(w)
		if on_spawn_orb.is_valid():
			var cnt := 4 if _enraged else 2
			for i in cnt:
				var ang := deg_to_rad(lerpf(35.0, 145.0, float(i) / maxf(1.0, float(cnt - 1))))
				on_spawn_orb.call(_jump_end + Vector3(0.0, 1.6, 0.0), Vector2(cos(ang), sin(ang)), 9.6, 1.4)
		_state = State.WALK
		_walk_cooldown = 0.95 if _enraged else 1.25
		_play_anim("Walk", true)

func _resolve_solid_movement(next_pos: Vector3) -> Vector3:
	if _box_shape == null or _col_shape == null:
		return next_pos
	return BossArenaPhysics.resolve_solid_movement(
		self,
		global_position,
		next_pos,
		Vector2(_box_shape.size.x, _box_shape.size.y),
		Vector2(_col_shape.position.x, _col_shape.position.y),
		0.14,
		_box_shape.size.z
	)

func _tick_disabled(delta: float) -> void:
	_state_timer -= delta
	if _state_timer <= 0.0:
		_state = State.WAKE_UP
		_state_timer = 0.0
		RetroAudio.play_boss_charge(0.75)
		_play_anim("WakeUp", false, 1.08)
		_box_shape.size = Vector3(2.1, 3.25, 1.6)
		_col_shape.position = Vector3(0.0, 1.62, 0.0)

func _tick_wakeup(delta: float) -> void:
	_state_timer += delta
	if _state_timer >= 2.57 / 1.08:
		_enraged = true
		RetroAudio.play_boss_enrage()
		RetroAudio.play_boss_roar("mecha")
		BossArenaPhysics.spawn_shockwave_ring(get_parent(), global_position + Vector3(0, 0.15, 0), 12.0, Color(1.0, 0.30, 0.14))
		if on_spawn_orb.is_valid():
			for i in 4:
				var ang := deg_to_rad(lerpf(30.0, 150.0, float(i) / 3.0))
				on_spawn_orb.call(global_position + Vector3(0.0, 2.0, 0.0), Vector2(cos(ang), sin(ang)), 10.2, 1.35)
		_supply_dir.trigger_phase_burst(global_position.x)
		if narrative_hud and narrative_hud.has_method("show_transmission"):
			narrative_hud.call("show_transmission", "WARNING // CORE REIGNITED", "APEX LASER-MECH OVERDRIVE ENGAGED!", 2.4)
		_state = State.WALK
		_walk_cooldown = 0.75
		_play_anim("Walk", true)

func _on_player_touch(body: Node3D) -> void:
	if _state == State.DORMANT or _state == State.INTRO_CUTSCENE or _state == State.DEFEATED:
		return
	if body.has_method("bounce_combiner"):
		body.call("bounce_combiner", 13.0)
		take_hit(4, true)
		return
	if body is PlayerController:
		var pc := body as PlayerController
		if pc.is_dashing:
			if pc.try_claim_dash_hit(self):
				on_dash_hit(pc.get_dash_damage(), pc, false)
			return
		if pc.is_invincible_active():
			pc._apply_contact_strike(self, 2, Color(1.0, 0.86, 0.22), true)
			return
		if pc.global_position.y > global_position.y + 1.8 and pc.velocity.y <= 1.2:
			pc.bounce(14.5)
			var dmg := 10 if _state == State.DISABLED_SIT else 5
			take_hit(dmg, true)
		elif _state != State.DISABLED_SIT:
			pc.take_damage()

func on_dash_hit(dmg: int = 4, _pc: Node3D = null, _crit: bool = false) -> void:
	_invuln_timer = 0.0
	take_hit(dmg, false)

func on_plasma_hit(dmg: int = 1) -> void:
	take_hit(dmg, false)

func take_hit(base_dmg: int, from_stomp: bool) -> void:
	if _state == State.DORMANT or _state == State.INTRO_CUTSCENE or _state == State.DEFEATED or _state == State.WAKE_UP:
		return
	var cd := 0.14 if from_stomp else (0.01 if CoopSessionConfig.is_coop else 0.06)
	if _invuln_timer > 0.0:
		return
	_invuln_timer = cd

	var dmg := base_dmg
	if _state == State.DISABLED_SIT and not CoopSessionConfig.is_coop and not from_stomp:
		dmg = maxi(3, base_dmg * 3)

	hp = maxi(0, hp - dmg)
	if _breakdown_count == 0 and _state == State.DISABLED_SIT:
		var floor_hp := maxi(36, int(round(float(max_hp) * 0.24)))
		if hp <= floor_hp:
			hp = floor_hp
			_state_timer = minf(_state_timer, 0.85)

	RetroAudio.play_boss_hit(from_stomp)
	if hp <= 0:
		_defeat()
		return

	if float(hp) / float(max_hp) <= _next_breakdown_ratio and _state != State.DISABLED_SIT and _breakdown_count < 2:
		_breakdown_count += 1
		_next_breakdown_ratio = 0.34 if _breakdown_count == 1 else -1.0
		_beam_outer.visible = false
		_beam_core.visible = false
		_beam_telegraph.visible = false
		_charge_orb.visible = false
		_jump_warn.visible = false
		_state = State.DISABLED_SIT
		_state_timer = 1.75 if CoopSessionConfig.is_coop else 4.5
		RetroAudio.play_boss_breakdown()
		_play_anim("FallSit", false, 1.0)
		_box_shape.size = Vector3(2.35, 2.0, 1.6)
		_col_shape.position = Vector3(0.0, 1.0, 0.0)
		_supply_dir.trigger_phase_burst(global_position.x)

func _defeat() -> void:
	_set_players_hold(false)
	_state = State.DEFEATED
	_state_timer = 0.0
	_defeat_spark_cd = 0.0
	is_hud_visible = false
	_beam_outer.visible = false
	_beam_core.visible = false
	_beam_telegraph.visible = false
	_charge_orb.visible = false
	_jump_warn.visible = false
	PlasmaTargetRegistry.unregister_target(self)
	_play_anim("FallSit", false, 1.0)
	for b in _barriers:
		if is_instance_valid(b):
			b.queue_free()
	_barriers.clear()
	if camera:
		camera.clear_arena_bounds()
		camera.shake(0.35, 0.30)
	var banked := UpgradeState.bank_cargo(1, 10)
	UpgradeState.record_boss_defeated("laser_mecha")
	if game_manager and game_manager.has_method("register_combo_action"):
		game_manager.register_combo_action(2500, global_position + Vector3(0, 2, 0), "LASER BOSS DEFEATED! +%d CELLS" % banked)
	if on_fusion_charge.is_valid():
		on_fusion_charge.call(40.0)
	if on_spawn_powerup.is_valid():
		on_spawn_powerup.call(Vector3((_arena_min_x + _arena_max_x) * 0.5, _ground_top_y + 1.5, 0.0))
	if narrative_hud and narrative_hud.has_method("show_transmission"):
		narrative_hud.call("show_transmission", "VICTORY // LASER-MECH OFFLINE", "Sector 1 Containment cleared! Proceed to the Extraction Vault.", 3.0)
	RetroAudio.play_boss_defeat()
	boss_defeated.emit()
