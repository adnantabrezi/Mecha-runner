class_name JunkColossusBoss
extends CharacterBody3D

signal boss_defeated

enum State {
	DORMANT,
	INTRO_CUTSCENE,
	STALK,
	SCRAP_MORTAR,
	MAGNET_BEAM,
	SEISMIC_CRUSH,
	OVERLOAD_RAGE,
	DEFEATED,
}

var boss_title: String = "JUNK COLOSSUS"
var hp: int = 280
var max_hp: int = 280
var is_hud_visible: bool = false

var _arena_min_x: float = 0.0
var _arena_max_x: float = 48.0
var _ground_top_y: float = -1.5
var _trigger_x: float = 10.5
var _trapped_arena: bool = true

var _state: State = State.DORMANT
var _state_timer: float = 0.0
var _stalk_cooldown: float = 1.25
var _attack_idx: int = 0
var _invuln_timer: float = 0.0
var _enraged: bool = false
var _beam_hurt_cd: float = 0.0
var _facing: float = -1.0
var _anim_t: float = 0.0
var _walk_step_cd: float = 0.0
var _defeat_spark_cd: float = 0.0
var _loop_speed_mult: float = 1.0

var _jump_start: Vector3
var _jump_end: Vector3
var _jump_dur: float = 1.35
var _intro_landed: bool = false
var _beam_fired: bool = false
var _orbs_fired: int = 0
var _leaps_left: int = 0

var _model: Node3D
var _skel: Skeleton3D
var _bone_idx: Dictionary = {}
var _bone_rest: Dictionary = {}

var _col_shape: CollisionShape3D
var _box_shape: BoxShape3D
var _hurt_area: Area3D
var _crit_head_area: Area3D
var _barriers: Array[Node3D] = []

var _beam_outer: MeshInstance3D
var _beam_core: MeshInstance3D
var _beam_telegraph: MeshInstance3D
var _charge_orb: MeshInstance3D
var _jump_warn: MeshInstance3D
var _core_light: OmniLight3D

var _supply_dir := BossArenaSupplyDirector.new()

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

func set_loop_difficulty(loop_idx: int) -> void:
	if loop_idx <= 1:
		return
	max_hp = int(round(float(max_hp) * (1.0 + 0.45 * float(loop_idx - 1))))
	hp = max_hp
	_loop_speed_mult = clampf(1.0 + 0.14 * float(loop_idx - 1), 1.0, 1.55)
	boss_title = "JUNK COLOSSUS [MK.%d]" % loop_idx

func init_arena(arena_min_x: float, arena_max_x: float, ground_top_y: float, trigger_x: float, trapped: bool = true) -> void:
	_arena_min_x = arena_min_x
	_arena_max_x = arena_max_x
	_ground_top_y = ground_top_y
	_trigger_x = trigger_x
	_trapped_arena = trapped
	max_hp = 480 if CoopSessionConfig.is_coop else 280
	hp = max_hp
	position = Vector3(_arena_max_x - 3.0, _ground_top_y + 11.0, -7.5)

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
	_box_shape.size = Vector3(2.45, 3.90, 1.90)
	_col_shape.shape = _box_shape
	_col_shape.position = Vector3(0.0, 1.95, 0.0)
	add_child(_col_shape)

	_hurt_area = Area3D.new()
	_hurt_area.collision_layer = SciFiVisual3D.LAYER_ENEMY
	_hurt_area.collision_mask = SciFiVisual3D.LAYER_PLAYER
	var acol := CollisionShape3D.new()
	var abox := BoxShape3D.new()
	abox.size = Vector3(2.55, 3.95, 1.95)
	acol.shape = abox
	acol.position = Vector3(0.0, 1.98, 0.0)
	_hurt_area.add_child(acol)
	add_child(_hurt_area)
	_hurt_area.body_entered.connect(_on_player_touch)

	_crit_head_area = Area3D.new()
	_crit_head_area.collision_layer = SciFiVisual3D.LAYER_ENEMY
	_crit_head_area.collision_mask = SciFiVisual3D.LAYER_PLAYER
	_crit_head_area.set_meta("crit_boss", self)
	var hcol := CollisionShape3D.new()
	var hbox := BoxShape3D.new()
	hbox.size = Vector3(1.45, 1.10, 1.50)
	hcol.shape = hbox
	_crit_head_area.add_child(hcol)
	_crit_head_area.position = Vector3(0.0, 3.60, 0.0)
	add_child(_crit_head_area)

	_model = SciFiVisual3D.instantiate_model("JunkColossusBoss")
	if _model:
		_model.scale = Vector3.ONE * 1.40
		_model.rotation_degrees.y = -76.0
		add_child(_model)
		_skel = _model.find_child("Skeleton3D", true, false) as Skeleton3D
		if _skel:
			for bname in [
				"Root", "Hips", "Spine", "Chest", "Neck", "Head",
				"Clavicle.L", "UpperArm.L", "Forearm.L", "Hand.L",
				"Clavicle.R", "UpperArm.R", "Forearm.R", "Hand.R",
				"Thigh.L", "Shin.L", "Foot.L",
				"Thigh.R", "Shin.R", "Foot.R",
			]:
				var bi := _skel.find_bone(bname)
				if bi >= 0:
					_bone_idx[bname] = bi
					_bone_rest[bname] = _skel.get_bone_rest(bi).basis.get_rotation_quaternion()

	var outer_mat := SciFiVisual3D.create_unlit_mat(Color(1.0, 0.44, 0.08, 0.72), true, true, 2.0)
	var core_mat := SciFiVisual3D.create_unlit_mat(Color(1.0, 0.94, 0.72, 0.96), true, true, 2.5)
	var tele_mat := SciFiVisual3D.create_unlit_mat(Color(1.0, 0.65, 0.14, 0.78), true, true, 2.1)

	_beam_outer = SciFiVisual3D.make_box(Vector3(1.0, 0.95, 0.48), outer_mat, false)
	_beam_outer.visible = false
	add_child(_beam_outer)
	_beam_core = SciFiVisual3D.make_box(Vector3(1.0, 0.30, 0.30), core_mat, false)
	_beam_core.visible = false
	add_child(_beam_core)
	_beam_telegraph = SciFiVisual3D.make_box(Vector3(1.0, 0.09, 0.09), tele_mat, false)
	_beam_telegraph.visible = false
	add_child(_beam_telegraph)

	_charge_orb = SciFiVisual3D.make_sphere(0.48, outer_mat, false)
	_charge_orb.visible = false
	add_child(_charge_orb)

	_jump_warn = SciFiVisual3D.make_cylinder(2.2, 0.16, outer_mat, false)
	_jump_warn.visible = false
	add_child(_jump_warn)

	_core_light = OmniLight3D.new()
	_core_light.light_color = Color(1.0, 0.52, 0.16)
	_core_light.light_energy = 1.6
	_core_light.omni_range = 6.0
	_core_light.position = Vector3(0.0, 2.1, 0.8)
	add_child(_core_light)

func _exit_tree() -> void:
	_set_players_hold(false)
	PlasmaTargetRegistry.unregister_target(self)

func _set_players_hold(hold: bool) -> void:
	BossArenaPhysics.set_players_cutscene_hold(all_players_provider, hold, game_manager)

func _get_nearest_player() -> Node3D:
	if player_provider.is_valid():
		return player_provider.call(global_position, 110.0)
	return null

func _lock_arena_barriers() -> void:
	if _trapped_arena and _barriers.is_empty():
		_barriers.append(BossArenaPhysics.create_trap_barrier(get_parent(), _arena_min_x - 0.5, _ground_top_y))
		_barriers.append(BossArenaPhysics.create_trap_barrier(get_parent(), _arena_max_x + 0.5, _ground_top_y))
		RetroAudio.play_boss_barrier_slam()

func _pose_bone(bname: String, euler_deg: Vector3) -> void:
	if _skel == null or not _bone_idx.has(bname):
		return
	var bi: int = _bone_idx[bname]
	var rest_q: Quaternion = _bone_rest[bname]
	var delta_q := Quaternion.from_euler(Vector3(deg_to_rad(euler_deg.x), deg_to_rad(euler_deg.y), deg_to_rad(euler_deg.z)))
	_skel.set_bone_pose_rotation(bi, rest_q * delta_q)

func _update_procedural_rig(delta: float) -> void:
	if _skel == null:
		return
	_anim_t += delta
	var walk_w := clampf(absf(velocity.x) / 3.4, 0.0, 1.0) if _state == State.STALK else 0.0
	var s := sin(_anim_t * (6.2 if _enraged else 4.8))
	var c := cos(_anim_t * (6.2 if _enraged else 4.8))

	var hip_bob := absf(c) * 4.0 * walk_w
	var spine_pitch := 8.0 * walk_w + sin(_anim_t * 2.2) * 2.5
	var arm_raise := 0.0
	var torso_twist := s * 7.0 * walk_w

	match _state:
		State.SCRAP_MORTAR:
			spine_pitch = -10.0
			arm_raise = -42.0
		State.MAGNET_BEAM:
			spine_pitch = 12.0
			arm_raise = -68.0
		State.SEISMIC_CRUSH:
			spine_pitch = 22.0 if velocity.y < 0.0 else -14.0
			arm_raise = -115.0 if velocity.y > 0.0 else 35.0
		State.OVERLOAD_RAGE:
			spine_pitch = -18.0 + sin(_anim_t * 16.0) * 6.0
			arm_raise = -85.0
		State.DEFEATED:
			spine_pitch = 38.0
			arm_raise = 30.0

	_pose_bone("Hips", Vector3(0.0, torso_twist * 0.4, hip_bob * 0.3))
	_pose_bone("Spine", Vector3(spine_pitch * 0.5, torso_twist * 0.6, 0.0))
	_pose_bone("Chest", Vector3(spine_pitch * 0.5, torso_twist * 0.4, 0.0))
	_pose_bone("Head", Vector3(-spine_pitch * 0.4 + sin(_anim_t * 3.1) * 4.0, 0.0, 0.0))

	_pose_bone("UpperArm.L", Vector3(arm_raise + s * 28.0 * walk_w, 0.0, -10.0))
	_pose_bone("Forearm.L", Vector3(-24.0 - absf(s) * 12.0 * walk_w, 0.0, 0.0))
	_pose_bone("UpperArm.R", Vector3(arm_raise - s * 28.0 * walk_w, 0.0, 10.0))
	_pose_bone("Forearm.R", Vector3(-24.0 - absf(c) * 12.0 * walk_w, 0.0, 0.0))

	_pose_bone("Thigh.L", Vector3(s * 30.0 * walk_w, 0.0, 0.0))
	_pose_bone("Shin.L", Vector3(maxf(0.0, -c) * 34.0 * walk_w, 0.0, 0.0))
	_pose_bone("Thigh.R", Vector3(-s * 30.0 * walk_w, 0.0, 0.0))
	_pose_bone("Shin.R", Vector3(maxf(0.0, c) * 34.0 * walk_w, 0.0, 0.0))

	if _crit_head_area:
		_crit_head_area.position = Vector3(_facing * 0.25, 3.58, 0.0)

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
		State.STALK:
			_tick_stalk(combat_dt, tgt)
		State.SCRAP_MORTAR:
			_tick_mortar(combat_dt, tgt)
		State.MAGNET_BEAM:
			_tick_magnet_beam(combat_dt, tgt)
		State.SEISMIC_CRUSH:
			_tick_seismic_crush(combat_dt, tgt)
		State.OVERLOAD_RAGE:
			_tick_overload_rage(combat_dt)
		State.DEFEATED:
			_state_timer += delta
			_defeat_spark_cd -= delta
			if _model:
				_model.rotation_degrees.z = sin(_state_timer * 18.0) * 7.0
			if _defeat_spark_cd <= 0.0 and _state_timer < 2.0:
				_defeat_spark_cd = 0.20
				RetroAudio.play_boss_spark()
				var sp := global_position + Vector3(randf_range(-1.3, 1.3), randf_range(0.5, 2.8), 0.0)
				SciFiVisual3D.spawn_impact_sparks(get_parent(), sp, Color(1.0, 0.55, 0.16), 9)
				BossArenaPhysics.spawn_blast_sphere(get_parent(), sp, Color(1.0, 0.42, 0.12), 3.0, 0.28)
			if _state_timer > 2.2:
				queue_free()

	if _state != State.DORMANT and _state != State.INTRO_CUTSCENE and _state != State.DEFEATED:
		_supply_dir.tick(delta, global_position.x, _enraged)
	_update_procedural_rig(delta)

func _begin_intro() -> void:
	_state = State.INTRO_CUTSCENE
	_state_timer = 0.0
	_intro_landed = false
	is_hud_visible = true
	_set_players_hold(true)
	BossArenaPhysics.corral_players_into_arena(all_players_provider, _arena_min_x, _arena_max_x, _ground_top_y)
	_supply_dir.configure(get_parent(), _arena_min_x, _arena_max_x, _ground_top_y, game_manager, player_provider, all_players_provider, on_fusion_charge, Color(1.0, 0.48, 0.14), true)
	if camera:
		camera.set_arena_bounds(_arena_min_x + 8.5, _arena_max_x - 8.5)
		camera.zoom_to_focus(Vector3(_arena_max_x - 8.5, _ground_top_y + 2.6, 0.0), 6.8, 1.2)
	if narrative_hud and narrative_hud.has_method("show_transmission"):
		narrative_hud.call("show_transmission", "ALERT // " + boss_title, "Heavy Scrapyard Colossus detected! Brace for seismic drop!", 3.0)
	RetroAudio.play_boss_alarm()
	_jump_start = global_position
	_jump_end = Vector3(_arena_max_x - 7.0, _ground_top_y, 0.0)

func _tick_intro(delta: float) -> void:
	_state_timer += delta
	if _state_timer < 0.55:
		_charge_orb.visible = true
		_charge_orb.position = Vector3(0.0, 2.2, 0.4)
		_charge_orb.scale = Vector3.ONE * (0.65 + 0.45 * sin(_state_timer * 15.0))
	elif _state_timer < 1.85:
		_charge_orb.visible = false
		var u := (_state_timer - 0.55) / 1.30
		var p := _jump_start.lerp(_jump_end, u)
		p.y += sin(u * PI) * 2.8
		global_position = p
		if camera:
			camera.zoom_to_focus(Vector3(p.x - 1.5, _ground_top_y + 2.4, 0.0), 7.3, 0.4)
	elif _state_timer < 2.40:
		if not _intro_landed:
			_intro_landed = true
			global_position = _jump_end
			_lock_arena_barriers()
			BossArenaPhysics.spawn_shockwave_ring(get_parent(), _jump_end + Vector3(0, 0.12, 0), 11.5, Color(1.0, 0.48, 0.14))
			SciFiVisual3D.spawn_impact_sparks(get_parent(), _jump_end + Vector3(0, 0.2, 0), Color(1.0, 0.62, 0.18), 16)
			if camera:
				camera.shake(0.35, 0.25)
			RetroAudio.play_boss_slam(0.84)
			RetroAudio.play_boss_roar("mecha")
	else:
		_lock_arena_barriers()
		_set_players_hold(false)
		if camera:
			camera.release_focus()
		_state = State.STALK
		_stalk_cooldown = 1.15

func _tick_stalk(delta: float, tgt: Node3D) -> void:
	if is_instance_valid(tgt):
		var dx := tgt.global_position.x - global_position.x
		_facing = -1.0 if dx < 0.0 else 1.0
		if _model:
			_model.rotation_degrees.y = -76.0 if _facing < 0.0 else 76.0
		var spd := 4.4 if _enraged else 3.3
		var adx := absf(dx)
		if adx > 4.8:
			velocity.x = _facing * spd
		elif adx < 2.4:
			velocity.x = -_facing * spd * 0.55
		else:
			velocity.x = 0.0
	velocity.y = maxf(-100.0, velocity.y - 31.392 * delta)
	move_and_slide()
	global_position.x = clampf(global_position.x, _arena_min_x + 3.0, _arena_max_x - 3.0)
	global_position.z = 0.0

	if absf(velocity.x) > 0.45:
		_walk_step_cd -= delta
		if _walk_step_cd <= 0.0:
			_walk_step_cd = 0.34 if _enraged else 0.46
			RetroAudio.play_boss_step(0.76 if _enraged else 0.70)

	_stalk_cooldown -= delta
	if _stalk_cooldown <= 0.0:
		_attack_idx = (_attack_idx + 1) % 3
		match _attack_idx:
			0:
				_begin_mortar()
			1:
				_begin_magnet_beam()
			_:
				_leaps_left = 2 if _enraged else 1
				_begin_seismic_crush(tgt)

func _begin_mortar() -> void:
	_state = State.SCRAP_MORTAR
	_state_timer = 0.0
	_orbs_fired = 0
	velocity.x = 0.0
	RetroAudio.play_boss_charge(0.88)

func _tick_mortar(delta: float, tgt: Node3D) -> void:
	_state_timer += delta
	if is_instance_valid(tgt):
		_facing = -1.0 if tgt.global_position.x < global_position.x else 1.0
		if _model:
			_model.rotation_degrees.y = -76.0 if _facing < 0.0 else 76.0
	var count := 5 if _enraged else 3
	var interval := 0.28 if _enraged else 0.36
	if _state_timer >= 0.35 + float(_orbs_fired) * interval and _orbs_fired < count:
		_orbs_fired += 1
		RetroAudio.play_boss_orb(0.85 + float(_orbs_fired) * 0.05)
		if on_spawn_orb.is_valid():
			var muzzle := global_position + Vector3(_facing * 0.9, 2.55, 0.0)
			var spread := lerpf(0.28, 0.95, float(_orbs_fired - 1) / maxf(1.0, float(count - 1)))
			var dir := Vector2(_facing, spread).normalized()
			on_spawn_orb.call(muzzle, dir, 10.6 if _enraged else 9.0, 1.35)
	if _state_timer >= 0.65 + float(count) * interval:
		_state = State.STALK
		_stalk_cooldown = 0.95 if _enraged else 1.25

func _begin_magnet_beam() -> void:
	_state = State.MAGNET_BEAM
	_state_timer = 0.0
	_beam_fired = false
	velocity.x = 0.0
	RetroAudio.play_boss_charge(0.75)

func _tick_magnet_beam(delta: float, tgt: Node3D) -> void:
	_state_timer += delta
	var charge_dur := 0.78 if _enraged else 1.02
	var beam_dur := 0.85
	var muzzle := global_position + Vector3(_facing * 0.8, 1.45, 0.0)
	var b_dir := Vector2(_facing, 0.0)
	var dist := BossArenaPhysics.raycast_solid_distance(get_world_3d(), muzzle, b_dir, 40.0)

	if _state_timer < charge_dur:
		if is_instance_valid(tgt):
			_facing = -1.0 if tgt.global_position.x < global_position.x else 1.0
			if _model:
				_model.rotation_degrees.y = -76.0 if _facing < 0.0 else 76.0
		_charge_orb.visible = true
		_charge_orb.position = Vector3(_facing * 0.8, 1.45, 0.0)
		_charge_orb.scale = Vector3.ONE * (0.5 + (_state_timer / charge_dur) * 0.9)
		_beam_telegraph.visible = true
		_beam_telegraph.position = Vector3(_facing * (0.8 + dist * 0.5), 1.45, 0.0)
		_beam_telegraph.scale = Vector3(dist, 1.0, 1.0)
	elif _state_timer < charge_dur + beam_dur:
		if not _beam_fired:
			_beam_fired = true
			_charge_orb.visible = false
			_beam_telegraph.visible = false
			RetroAudio.play_boss_beam(0.84)
			if camera:
				camera.shake(0.24, 0.25)
		_beam_outer.visible = true
		_beam_core.visible = true
		_beam_outer.position = Vector3(_facing * (0.8 + dist * 0.5), 1.45, 0.0)
		_beam_outer.scale = Vector3(dist, 1.0 + sin(_state_timer * 42.0) * 0.14, 1.0)
		_beam_core.position = _beam_outer.position
		_beam_core.scale = Vector3(dist, 1.0, 1.0)
		if _beam_hurt_cd <= 0.0:
			if BossArenaPhysics.check_beam_hit_players(all_players_provider, muzzle, b_dir, dist, 0.65):
				_beam_hurt_cd = 0.28
	else:
		_beam_outer.visible = false
		_beam_core.visible = false
		_beam_telegraph.visible = false
		_charge_orb.visible = false
		_state = State.STALK
		_stalk_cooldown = 0.90 if _enraged else 1.20

func _begin_seismic_crush(tgt: Node3D) -> void:
	_state = State.SEISMIC_CRUSH
	_state_timer = 0.0
	_jump_start = global_position
	var tx := tgt.global_position.x if is_instance_valid(tgt) else (_arena_min_x + _arena_max_x) * 0.5
	tx = BossArenaPhysics.find_clear_vertical_x(get_world_3d(), tx, _arena_min_x + 3.5, _arena_max_x - 3.5, _ground_top_y, 2.2)
	_jump_end = Vector3(tx, _ground_top_y, 0.0)
	_jump_dur = 1.05 if _enraged else 1.28
	_jump_warn.visible = true
	_jump_warn.global_position = Vector3(_jump_end.x, _ground_top_y + 0.08, 0.0)
	RetroAudio.play_jet_boost()

func _tick_seismic_crush(delta: float, tgt: Node3D) -> void:
	_state_timer += delta
	var u := clampf(_state_timer / _jump_dur, 0.0, 1.0)
	var p := _jump_start.lerp(_jump_end, u)
	p.y += sin(u * PI) * 5.2
	global_position = BossArenaPhysics.resolve_solid_movement(self, global_position, p, Vector2(_box_shape.size.x, _box_shape.size.y), Vector2(_col_shape.position.x, _col_shape.position.y), 0.14, _box_shape.size.z)
	_jump_warn.global_position = Vector3(_jump_end.x, _ground_top_y + 0.08, 0.0)
	if u >= 1.0:
		_jump_warn.visible = false
		RetroAudio.play_boss_slam(0.82)
		if camera:
			camera.shake(0.36, 0.25)
		BossArenaPhysics.spawn_shockwave_ring(get_parent(), _jump_end + Vector3(0, 0.12, 0), 13.0, Color(1.0, 0.45, 0.12))
		SciFiVisual3D.spawn_impact_sparks(get_parent(), _jump_end + Vector3(0, 0.2, 0), Color(1.0, 0.60, 0.18), 14)
		for sgn in [-1.0, 1.0]:
			var w := BossArenaPhysics.BossWaveProjectile.new()
			w.setup(Vector3(_jump_end.x + sgn * 1.4, _ground_top_y + 0.72, 0.0), sgn, 15.5 if _enraged else 13.0, Color(1.0, 0.45, 0.14), 0.95, 1.4)
			get_parent().add_child(w)
		_leaps_left -= 1
		if _leaps_left > 0:
			_begin_seismic_crush(tgt)
		else:
			_state = State.STALK
			_stalk_cooldown = 0.85 if _enraged else 1.15

func _tick_overload_rage(delta: float) -> void:
	_state_timer += delta
	if _state_timer >= 0.95:
		_enraged = true
		if _core_light:
			_core_light.light_color = Color(1.0, 0.25, 0.10)
			_core_light.light_energy = 2.8
		RetroAudio.play_boss_enrage()
		RetroAudio.play_boss_roar("mecha")
		BossArenaPhysics.spawn_shockwave_ring(get_parent(), global_position + Vector3(0, 0.16, 0), 13.5, Color(1.0, 0.32, 0.12))
		_supply_dir.trigger_phase_burst(global_position.x)
		if narrative_hud and narrative_hud.has_method("show_transmission"):
			narrative_hud.call("show_transmission", "WARNING // SCRAP REACTOR OVERLOAD", "JUNK COLOSSUS CORE CRITICAL! DOUBLE SEISMIC CRUSH ACTIVE!", 2.5)
		_state = State.STALK
		_stalk_cooldown = 0.65

func _on_player_touch(body: Node3D) -> void:
	if _state == State.DORMANT or _state == State.INTRO_CUTSCENE or _state == State.DEFEATED:
		return
	if body.has_method("bounce_combiner"):
		body.call("bounce_combiner", 13.5)
		take_hit(5, true)
		return
	if body is PlayerController:
		var pc := body as PlayerController
		if pc.is_dashing:
			if pc.try_claim_dash_hit(self):
				on_dash_hit(pc.get_dash_damage(), pc, false)
			return
		if pc.is_invincible_active():
			pc._apply_contact_strike(self, 3, Color(1.0, 0.82, 0.22), true)
			return
		if pc.global_position.y > global_position.y + 2.2 and pc.velocity.y <= 1.2:
			pc.bounce(14.5)
			take_hit(6, true)
		else:
			pc.take_damage()

func on_dash_hit(dmg: int = 4, _pc: Node3D = null, _crit: bool = false) -> void:
	_invuln_timer = 0.0
	take_hit(dmg, false)

func on_plasma_crit_hit(dmg: int = 1) -> void:
	_invuln_timer = 0.0
	var crit_dmg := maxi(2, dmg * 2)
	if game_manager and game_manager.has_method("spawn_float_text"):
		game_manager.spawn_float_text("CRIT! -%d" % crit_dmg, global_position + Vector3(0.0, 3.8, 0.0), Color(1.0, 0.88, 0.24))
	take_hit(crit_dmg, false)

func on_plasma_hit(dmg: int = 1) -> void:
	take_hit(dmg, false)

func take_hit(base_dmg: int, from_stomp: bool) -> void:
	if _state == State.DORMANT or _state == State.INTRO_CUTSCENE or _state == State.DEFEATED or _state == State.OVERLOAD_RAGE:
		return
	var cd := 0.14 if from_stomp else (0.01 if CoopSessionConfig.is_coop else 0.05)
	if _invuln_timer > 0.0:
		return
	_invuln_timer = cd

	hp = maxi(0, hp - base_dmg)
	RetroAudio.play_boss_hit(from_stomp)
	if hp <= 0:
		_defeat()
		return

	if not _enraged and float(hp) / float(max_hp) <= 0.50:
		_beam_outer.visible = false
		_beam_core.visible = false
		_beam_telegraph.visible = false
		_charge_orb.visible = false
		_jump_warn.visible = false
		_state = State.OVERLOAD_RAGE
		_state_timer = 0.0
		velocity.x = 0.0
		RetroAudio.play_boss_breakdown()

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
	for b in _barriers:
		if is_instance_valid(b):
			b.queue_free()
	_barriers.clear()
	if camera:
		camera.clear_arena_bounds()
		camera.shake(0.38, 0.32)
	var banked := UpgradeState.bank_cargo(2, 20)
	if UpgradeState.has_method("record_boss_defeated"):
		UpgradeState.record_boss_defeated("junk_colossus")
	if game_manager and game_manager.has_method("register_combo_action"):
		game_manager.register_combo_action(4000, global_position + Vector3(0.0, 2.4, 0.0), "JUNK COLOSSUS SHATTERED! +%d CELLS" % banked)
	if on_fusion_charge.is_valid():
		on_fusion_charge.call(50.0)
	if on_spawn_powerup.is_valid():
		on_spawn_powerup.call(Vector3((_arena_min_x + _arena_max_x) * 0.5, _ground_top_y + 1.5, 0.0))
	if narrative_hud and narrative_hud.has_method("show_transmission"):
		narrative_hud.call("show_transmission", "VICTORY // JUNK COLOSSUS OFFLINE", "Scrapyard Titan dismantled! Sector loop stabilized.", 3.0)
	RetroAudio.play_boss_defeat()
	boss_defeated.emit()
