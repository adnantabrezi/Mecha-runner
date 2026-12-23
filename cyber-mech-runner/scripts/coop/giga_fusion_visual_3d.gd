class_name GigaFusionVisual3D
extends Node3D

var giga_scale: float = 0.318
var yaw_right_deg: float = 80.0
var yaw_left_deg: float = -80.0
var turn_speed: float = 12.0

var _model: Node3D
var _pelvis: Node3D
var _torso: Node3D
var _head: Node3D
var _backpack: Node3D
var _reactor_core: Node3D
var _wing_l: Node3D
var _wing_r: Node3D
var _shoulder_l: Node3D
var _shoulder_r: Node3D
var _elbow_l: Node3D
var _elbow_r: Node3D
var _wrist_l: Node3D
var _wrist_r: Node3D
var _hip_l: Node3D
var _hip_r: Node3D
var _knee_l: Node3D
var _knee_r: Node3D
var _ankle_l: Node3D
var _ankle_r: Node3D

var _pelvis_rest_pos := Vector3(0.0, 4.86, 0.0)
var _torso_rest_rot := Quaternion.IDENTITY
var _head_rest_rot := Quaternion.IDENTITY
var _wing_l_rest_rot := Quaternion.IDENTITY
var _wing_r_rest_rot := Quaternion.IDENTITY
var _shoulder_l_rest_rot := Quaternion.IDENTITY
var _shoulder_r_rest_rot := Quaternion.IDENTITY
var _elbow_l_rest_rot := Quaternion.IDENTITY
var _elbow_r_rest_rot := Quaternion.IDENTITY
var _hip_l_rest_rot := Quaternion.IDENTITY
var _hip_r_rest_rot := Quaternion.IDENTITY
var _knee_l_rest_rot := Quaternion.IDENTITY
var _knee_r_rest_rot := Quaternion.IDENTITY
var _ankle_l_rest_rot := Quaternion.IDENTITY
var _ankle_r_rest_rot := Quaternion.IDENTITY

var _jets: Array[Node3D] = []
var _muzzle_l: Node3D
var _muzzle_r: Node3D
var _foot_meshes: Array[MeshInstance3D] = []
var _mat_slots: Dictionary = {}
var _surface_keys: Array = []

var _facing_dir: float = 1.0
var _current_yaw: float = 80.0
var _aim_facing_yaw: float = 0.0
var _cur_torso_yaw: float = 0.0
var _run_phase: float = 0.0
var _recoil_timer: float = 0.0
var _shoot_timer: float = 0.0
var _boost_timer: float = 0.0
var _transform_pop_timer: float = 0.65
var _aim_dir: Vector2 = Vector2.RIGHT

func _ready() -> void:
	position = Vector3(0.0, -1.225, 0.0)
	scale = Vector3.ONE * giga_scale
	rotation_degrees = Vector3(0.0, yaw_right_deg, 0.0)
	_model = SciFiVisual3D.instantiate_model("GigaFusionMech")
	if _model:
		add_child(_model)
		_bind_hierarchy()
		_cache_rest_transforms()
		_enhance_imported_materials()
		_collect_foot_meshes()
		_create_thrusters()
		_create_muzzles()

func _bind_hierarchy() -> void:
	_pelvis = _model.find_child("PELVIS_Frame_Pivot", true, false) as Node3D
	if _pelvis:
		_hip_l = _pelvis.find_child("LEFT_HIP_Pivot", true, false) as Node3D
		_hip_r = _pelvis.find_child("RIGHT_HIP_Pivot", true, false) as Node3D
		if _hip_l:
			_knee_l = _hip_l.find_child("LEFT_KNEE_Pivot", true, false) as Node3D
			if _knee_l:
				_ankle_l = _knee_l.find_child("LEFT_ANKLE_Pivot", true, false) as Node3D
		if _hip_r:
			_knee_r = _hip_r.find_child("RIGHT_KNEE_Pivot", true, false) as Node3D
			if _knee_r:
				_ankle_r = _knee_r.find_child("RIGHT_ANKLE_Pivot", true, false) as Node3D

	_torso = _model.find_child("TORSO_Pivot", true, false) as Node3D
	if _torso:
		_head = _torso.find_child("HEAD_Pivot", true, false) as Node3D
		_backpack = _torso.find_child("Torso_FusionBackpack", true, false) as Node3D
		if _backpack:
			_reactor_core = _backpack.find_child("Backpack_CyanReactorCore", true, false) as Node3D
			_wing_l = _backpack.find_child("Backpack_SpoilerWing_L_Red", true, false) as Node3D
			_wing_r = _backpack.find_child("Backpack_SpoilerWing_R_Blue", true, false) as Node3D
		_shoulder_l = _torso.find_child("LEFT_SHOULDER_Pivot", true, false) as Node3D
		_shoulder_r = _torso.find_child("RIGHT_SHOULDER_Pivot", true, false) as Node3D
		if _shoulder_l:
			_elbow_l = _shoulder_l.find_child("LEFT_ELBOW_Pivot", true, false) as Node3D
			if _elbow_l:
				_wrist_l = _elbow_l.find_child("LEFT_WRIST_Pivot", true, false) as Node3D
		if _shoulder_r:
			_elbow_r = _shoulder_r.find_child("RIGHT_ELBOW_Pivot", true, false) as Node3D
			if _elbow_r:
				_wrist_r = _elbow_r.find_child("RIGHT_WRIST_Pivot", true, false) as Node3D

func _cache_rest_transforms() -> void:
	_pelvis_rest_pos = _pelvis.position if _pelvis else Vector3(0.0, 4.86, 0.0)
	_torso_rest_rot = _torso.quaternion.normalized() if _torso else Quaternion.IDENTITY
	_head_rest_rot = _head.quaternion.normalized() if _head else Quaternion.IDENTITY
	_wing_l_rest_rot = _wing_l.quaternion.normalized() if _wing_l else Quaternion.IDENTITY
	_wing_r_rest_rot = _wing_r.quaternion.normalized() if _wing_r else Quaternion.IDENTITY
	_shoulder_l_rest_rot = _shoulder_l.quaternion.normalized() if _shoulder_l else Quaternion.IDENTITY
	_shoulder_r_rest_rot = _shoulder_r.quaternion.normalized() if _shoulder_r else Quaternion.IDENTITY
	_elbow_l_rest_rot = _elbow_l.quaternion.normalized() if _elbow_l else Quaternion.IDENTITY
	_elbow_r_rest_rot = _elbow_r.quaternion.normalized() if _elbow_r else Quaternion.IDENTITY
	_hip_l_rest_rot = _hip_l.quaternion.normalized() if _hip_l else Quaternion.IDENTITY
	_hip_r_rest_rot = _hip_r.quaternion.normalized() if _hip_r else Quaternion.IDENTITY
	_knee_l_rest_rot = _knee_l.quaternion.normalized() if _knee_l else Quaternion.IDENTITY
	_knee_r_rest_rot = _knee_r.quaternion.normalized() if _knee_r else Quaternion.IDENTITY
	_ankle_l_rest_rot = _ankle_l.quaternion.normalized() if _ankle_l else Quaternion.IDENTITY
	_ankle_r_rest_rot = _ankle_r.quaternion.normalized() if _ankle_r else Quaternion.IDENTITY

func _collect_foot_meshes() -> void:
	for a in [_ankle_l, _ankle_r]:
		if a:
			for m in a.find_children("*", "MeshInstance3D", true, false):
				_foot_meshes.append(m as MeshInstance3D)

func _enhance_imported_materials() -> void:
	if _model == null:
		return
	var tuned_cache := {}
	for m in _model.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s) as StandardMaterial3D
			if src == null:
				continue
			var k := src.resource_name
			if not tuned_cache.has(k):
				var mat := src.duplicate() as StandardMaterial3D
				if k.contains("AutoPaint") or k.contains("Red_Secondary") or k.contains("Blue_Secondary") or k.contains("Red_Dark") or k.contains("Blue_Dark"):
					mat.metallic = 0.38
					mat.roughness = 0.24
					mat.emission_enabled = true
					mat.emission = src.albedo_color
					mat.emission_energy_multiplier = 0.16
				elif k.contains("Silver_Alloy"):
					mat.metallic = 0.56
					mat.roughness = 0.26
					mat.emission_enabled = true
					mat.emission = src.albedo_color
					mat.emission_energy_multiplier = 0.10
				elif k.contains("Gold_Armor"):
					mat.metallic = 0.48
					mat.roughness = 0.46
					mat.emission_enabled = true
					mat.emission = src.albedo_color
					mat.emission_energy_multiplier = 0.12
				elif k.contains("Brushed_Titanium") or k.contains("Dark_Gunmetal"):
					mat.metallic = 0.42
					mat.roughness = 0.50
					mat.emission_enabled = true
					mat.emission = src.albedo_color
					mat.emission_energy_multiplier = 0.04
				elif k.contains("Recessed_Grille"):
					mat.metallic = 0.28
					mat.roughness = 0.58
				elif k.contains("Black_Rubber"):
					mat.metallic = 0.0
					mat.roughness = 0.64
				elif k.contains("Emissive_"):
					mat.emission_enabled = true
					mat.emission_energy_multiplier = clampf(mat.emission_energy_multiplier, 0.90, 1.45)
				elif k.contains("Headlight_Lens"):
					mat.metallic = 0.08
					mat.roughness = 0.06
					mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					mat.albedo_color.a = 0.22
				tuned_cache[k] = mat
			mi.set_surface_override_material(s, tuned_cache[k])
			_surface_keys.append([mi, s, k])
	_mat_slots = tuned_cache

func apply_skin(skin_id: String, glow_id: String = VehicleSkins.DEFAULT_GLOW_ID) -> void:
	if _mat_slots.is_empty():
		return
	var skin := VehicleSkins.get_skin(skin_id)
	var glow := VehicleSkins.get_effective_glow(skin_id, glow_id)
	var use_sh := VehicleSkins.has_shader_fx(skin_id)
	var sh_mat := VehicleSkins.get_primary_material(skin_id, glow_id, 1) if use_sh else null
	var pri: Color = skin["primary"] as Color
	var dark_pri: Color = pri.darkened(0.32)
	var acc: Color = skin["accent"] as Color
	for k_var in _mat_slots.keys():
		var k := str(k_var)
		var mat := _mat_slots[k_var] as StandardMaterial3D
		if mat == null:
			continue
		if k.contains("Red_Secondary") or (k.contains("AutoPaint") and not k.contains("Blue")):
			mat.albedo_color = pri
			mat.emission = pri
		elif k.contains("Red_Dark"):
			mat.albedo_color = dark_pri
			mat.emission = dark_pri
		elif k.contains("Gold_Armor"):
			mat.albedo_color = acc
			mat.emission = acc
		elif k.contains("Emissive_Cyan") or k.contains("Emissive_Core"):
			mat.albedo_color = glow
			mat.emission = glow
	for entry in _surface_keys:
		var mi: MeshInstance3D = entry[0]
		if not is_instance_valid(mi):
			continue
		var s: int = entry[1]
		var k: String = str(entry[2])
		if use_sh and (k.contains("Red_Secondary") or k.contains("Red_Dark") or (k.contains("AutoPaint") and not k.contains("Blue"))):
			mi.set_surface_override_material(s, sh_mat)
		else:
			mi.set_surface_override_material(s, _mat_slots[k])

func _create_thrusters() -> void:
	if _backpack:
		for n_name in ["Backpack_MainThruster_L_Red_Glow", "Backpack_MainThruster_R_Blue_Glow"]:
			var p := _backpack.find_child(n_name, true, false) as Node3D
			var host: Node3D = p if p else _backpack
			var j := SciFiVisual3D.create_jet_thruster(host, "GigaBackJet_" + n_name, Color(0.18, 0.92, 1.0), 1.8, 0.30)
			j.visible = false
			_jets.append(j)
	for pair in [[_knee_l, Vector3(-0.20, -0.78, -0.98)], [_knee_r, Vector3(0.20, -0.78, -0.98)]]:
		var kn: Node3D = pair[0]
		if kn:
			var cj := SciFiVisual3D.create_jet_thruster(kn, "GigaCalfJet", Color(0.18, 0.92, 1.0), 1.4, 0.22)
			cj.position = pair[1]
			cj.rotation_degrees = Vector3(35.0, 0.0, 0.0)
			cj.visible = false
			_jets.append(cj)

func _create_muzzles() -> void:
	var host_l: Node3D = _wrist_l if _wrist_l else (_elbow_l if _elbow_l else _torso)
	var host_r: Node3D = _wrist_r if _wrist_r else (_elbow_r if _elbow_r else _torso)
	if host_l:
		_muzzle_l = Node3D.new()
		_muzzle_l.name = "TitanMuzzle_L"
		_muzzle_l.position = Vector3(0.0, -0.45, 0.35)
		host_l.add_child(_muzzle_l)
	if host_r:
		_muzzle_r = Node3D.new()
		_muzzle_r.name = "TitanMuzzle_R"
		_muzzle_r.position = Vector3(0.0, -0.45, 0.35)
		host_r.add_child(_muzzle_r)

static func _rot_around_world_axis(joint: Node3D, rest_q: Quaternion, world_axis: Vector3, degrees: float) -> Quaternion:
	if joint == null:
		return rest_q
	var p := joint.get_parent() as Node3D
	var parent_basis := p.global_transform.basis.orthonormalized() if p else Basis.IDENTITY
	var combined_q := (parent_basis * Basis(rest_q)).get_rotation_quaternion()
	var local_axis := (combined_q.inverse() * world_axis.normalized()).normalized()
	return rest_q * Quaternion(local_axis, deg_to_rad(degrees))

static func _rot_around_ref_axis(joint: Node3D, rest_q: Quaternion, ref_node: Node3D, ref_local_axis: Vector3, degrees: float) -> Quaternion:
	if joint == null or ref_node == null:
		return rest_q
	var world_axis := (ref_node.global_transform.basis.orthonormalized() * ref_local_axis.normalized()).normalized()
	return _rot_around_world_axis(joint, rest_q, world_axis, degrees)

static func _rot_shoulder_pose(joint: Node3D, rest_q: Quaternion, ref_node: Node3D, pitch_deg: float, flare_deg: float) -> Quaternion:
	if joint == null or ref_node == null:
		return rest_q
	var ref_b := ref_node.global_transform.basis.orthonormalized()
	var sag_world := (ref_b * Vector3.LEFT).normalized()
	var q_pitch := _rot_around_world_axis(joint, rest_q, sag_world, pitch_deg)
	if absf(flare_deg) <= 0.01:
		return q_pitch
	var fwd_world := (ref_b * Vector3.FORWARD).normalized()
	var p := joint.get_parent() as Node3D
	var parent_basis := p.global_transform.basis.orthonormalized() if p else Basis.IDENTITY
	var cur_q := (parent_basis * Basis(q_pitch)).get_rotation_quaternion()
	var flare_local := (cur_q.inverse() * fwd_world).normalized()
	return q_pitch * Quaternion(flare_local, deg_to_rad(flare_deg))

func sync_facing_immediate(dir: float) -> void:
	_facing_dir = -1.0 if dir < 0.0 else 1.0
	_current_yaw = yaw_left_deg if _facing_dir < 0.0 else yaw_right_deg
	rotation_degrees = Vector3(0.0, _current_yaw, 0.0)

func set_aim_direction(d: Vector2) -> void:
	_aim_dir = d.normalized() if d.length_squared() > 0.01 else Vector2.RIGHT

func trigger_fire_pose(snap_body_to_aim: bool = false) -> void:
	_recoil_timer = 0.14
	_shoot_timer = 0.28
	if snap_body_to_aim:
		_cur_torso_yaw = 0.0
		_aim_facing_yaw = 0.0
		if _aim_dir.x > 0.05:
			sync_facing_immediate(1.0)
		elif _aim_dir.x < -0.05:
			sync_facing_immediate(-1.0)

func trigger_double_jump_boost() -> void:
	_boost_timer = 0.42

func get_aim_origin() -> Vector3:
	var c := (_torso.global_position + Vector3(0.0, 0.15, 0.0)) if is_instance_valid(_torso) else (global_position + Vector3(0.0, 1.9, 0.0))
	c.z = 0.0
	return c

func get_muzzle_positions() -> Array[Vector3]:
	var center := get_aim_origin()
	var perp := Vector3(-_aim_dir.y, _aim_dir.x, 0.0)
	var target_a := center + Vector3(_aim_dir.x, _aim_dir.y, 0.0) * 1.15 + perp * 0.36
	var target_b := center + Vector3(_aim_dir.x, _aim_dir.y, 0.0) * 1.15 - perp * 0.36
	if is_instance_valid(_muzzle_l) and _muzzle_l.is_inside_tree() and is_instance_valid(_muzzle_r) and _muzzle_r.is_inside_tree():
		var ba := _muzzle_l.global_position
		var bb := _muzzle_r.global_position
		ba.z = 0.0
		bb.z = 0.0
		return [ba.lerp(target_a, 0.35), bb.lerp(target_b, 0.35)]
	return [center + Vector3(_aim_dir.x, _aim_dir.y, 0.0) * 1.25 + perp * 0.36, center + Vector3(_aim_dir.x, _aim_dir.y, 0.0) * 1.25 - perp * 0.36]

func update_visual(delta: float, vx: float, vy: float, grounded: bool, facing_dir: float) -> void:
	if _transform_pop_timer > 0.0:
		_transform_pop_timer = maxf(0.0, _transform_pop_timer - delta)
		var pt := 1.0 - (_transform_pop_timer / 0.65)
		var u := smoothstep(0.0, 1.0, pt)
		scale = Vector3.ONE * (giga_scale * lerpf(0.45, 1.0, u))
	else:
		scale = Vector3.ONE * giga_scale

	_facing_dir = -1.0 if facing_dir < 0.0 else 1.0
	var target_yaw := yaw_left_deg if _facing_dir < 0.0 else yaw_right_deg
	_current_yaw = lerpf(_current_yaw, target_yaw, minf(1.0, turn_speed * delta))
	rotation_degrees = Vector3(0.0, _current_yaw, 0.0)

	var spd := absf(vx)
	var backpedal := false
	var stride_sc := 1.0
	if grounded and spd > 0.35:
		var gf_gait: Dictionary = SciFiVisual3D.compute_walk_gait(delta, vx, _facing_dir, _run_phase, 1.22, 6.2, 13.5)
		_run_phase = float(gf_gait["phase"])
		backpedal = bool(gf_gait["backpedal"])
		stride_sc = float(gf_gait["stride_scale"])
	elif grounded:
		_run_phase = lerpf(_run_phase, 0.0, minf(1.0, delta * 8.0))

	if _shoot_timer > 0.0:
		_shoot_timer = maxf(0.0, _shoot_timer - delta)
	if _recoil_timer > 0.0:
		_recoil_timer = maxf(0.0, _recoil_timer - delta)
	if _boost_timer > 0.0:
		_boost_timer = maxf(0.0, _boost_timer - delta)

	var t_now := Time.get_ticks_msec() * 0.001
	var breathe := sin(t_now * 2.4)
	var gait := clampf(spd / 4.2, 0.0, 1.0) if grounded else 0.0
	var s := sin(_run_phase)
	var c := cos(_run_phase)
	var surge_wave := sin(clampf(_boost_timer / 0.42, 0.0, 1.0) * PI) if _boost_timer > 0.0 else 0.0

	var ref_model: Node3D = _model if _model else self
	var hip_l: float = 0.0
	var hip_r: float = 0.0
	var knee_l: float = 0.0
	var knee_r: float = 0.0
	var torso_lean: float = 0.0
	var torso_twist: float = 0.0
	var lift: float = 0.0

	if not grounded:
		var air_lift := clampf(vy / 10.0, -0.35, 1.0)
		var tuck := 16.0 * surge_wave
		hip_l = 42.0 + tuck
		knee_l = -68.0 - tuck * 0.6
		hip_r = -22.0 - 8.0 * air_lift
		knee_r = -32.0 - tuck * 0.4
		torso_lean = 12.0 + 12.0 * surge_wave
		lift = 0.04
	elif gait > 0.05:
		hip_l = s * 40.0 * gait * stride_sc
		hip_r = -s * 40.0 * gait * stride_sc
		knee_l = (-maxf(0.0, -c * 52.0) * gait - 8.0 * gait) * stride_sc
		knee_r = (-maxf(0.0, c * 52.0) * gait - 8.0 * gait) * stride_sc
		torso_lean = (-3.0 if backpedal else 10.0) * gait
		torso_twist = s * (5.0 if backpedal else 8.0) * gait
		lift = (0.075 if backpedal else 0.095) * gait * absf(c)
	else:
		# Grounded combat idle stance
		hip_l = 6.0
		hip_r = -6.0
		knee_l = -12.0
		knee_r = -10.0
		torso_lean = 2.5 + breathe * 1.5
		lift = breathe * 0.008

	var blend_w := minf(1.0, delta * 15.0)
	if _pelvis:
		_pelvis.position = _pelvis_rest_pos + Vector3(0.0, lift / maxf(0.05, scale.y), 0.0)
		_pelvis.quaternion = _pelvis.quaternion.slerp(_rot_around_ref_axis(_pelvis, Quaternion.IDENTITY, ref_model, Vector3.LEFT, 2.5 * gait), blend_w)

	if _hip_l:
		_hip_l.quaternion = _hip_l.quaternion.slerp(_rot_around_ref_axis(_hip_l, _hip_l_rest_rot, ref_model, Vector3.LEFT, hip_l), blend_w)
	if _hip_r:
		_hip_r.quaternion = _hip_r.quaternion.slerp(_rot_around_ref_axis(_hip_r, _hip_r_rest_rot, ref_model, Vector3.LEFT, hip_r), blend_w)
	if _knee_l:
		_knee_l.quaternion = _knee_l.quaternion.slerp(_rot_around_ref_axis(_knee_l, _knee_l_rest_rot, ref_model, Vector3.LEFT, knee_l), blend_w)
	if _knee_r:
		_knee_r.quaternion = _knee_r.quaternion.slerp(_rot_around_ref_axis(_knee_r, _knee_r_rest_rot, ref_model, Vector3.LEFT, knee_r), blend_w)
	if _ankle_l:
		_ankle_l.quaternion = _ankle_l.quaternion.slerp(_rot_around_ref_axis(_ankle_l, _ankle_l_rest_rot, ref_model, Vector3.LEFT, -hip_l - knee_l * 0.85), blend_w)
	if _ankle_r:
		_ankle_r.quaternion = _ankle_r.quaternion.slerp(_rot_around_ref_axis(_ankle_r, _ankle_r_rest_rot, ref_model, Vector3.LEFT, -hip_r - knee_r * 0.85), blend_w)

	var body_faces_right := _facing_dir >= 0.0
	if _shoot_timer > 0.0:
		if _aim_dir.x > 0.08:
			_aim_facing_yaw = 0.0 if body_faces_right else 180.0
		elif _aim_dir.x < -0.08:
			_aim_facing_yaw = 180.0 if body_faces_right else 0.0
	else:
		_aim_facing_yaw = 0.0

	_cur_torso_yaw = lerpf(_cur_torso_yaw, _aim_facing_yaw + torso_twist, minf(1.0, delta * 12.0))
	if _torso:
		var q_yaw := _rot_around_ref_axis(_torso, _torso_rest_rot, ref_model, Vector3.UP, _cur_torso_yaw)
		var q_final := _rot_around_ref_axis(_torso, q_yaw, ref_model, Vector3.LEFT, torso_lean)
		_torso.quaternion = _torso.quaternion.slerp(q_final, minf(1.0, delta * 14.0))
	if _head:
		var head_nod := (-torso_lean * 0.45) + breathe * 1.5
		_head.quaternion = _head.quaternion.slerp(_rot_around_ref_axis(_head, _head_rest_rot, ref_model, Vector3.LEFT, head_nod), blend_w)

	var wing_flutter := sin(t_now * 3.1) * 3.2 + 12.0 * surge_wave
	if _wing_l:
		_wing_l.quaternion = _wing_l_rest_rot * Quaternion(Vector3.FORWARD, deg_to_rad(wing_flutter)) * Quaternion(Vector3.UP, deg_to_rad(-10.0 * surge_wave))
	if _wing_r:
		_wing_r.quaternion = _wing_r_rest_rot * Quaternion(Vector3.FORWARD, deg_to_rad(-wing_flutter)) * Quaternion(Vector3.UP, deg_to_rad(10.0 * surge_wave))
	if _reactor_core:
		var rp := 1.0 + sin(t_now * 7.0) * 0.08 + 0.12 * surge_wave
		_reactor_core.scale = Vector3(rp, rp, 1.0)

	var ref_torso: Node3D = _torso if _torso else ref_model
	var recoil_kick := (_recoil_timer / 0.14) * 14.0 if _recoil_timer > 0.0 else 0.0
	var sh_l_pitch: float
	var sh_r_pitch: float
	var el_l_pitch: float
	var el_r_pitch: float
	var flare := 10.0

	var arm_blend := minf(1.0, delta * 28.0) if _shoot_timer > 0.0 else blend_w
	if _shoot_timer > 0.0:
		var elev := rad_to_deg(atan2(_aim_dir.y, maxf(0.001, absf(_aim_dir.x))))
		var total_elev := clampf(66.0 + elev, 8.0, 145.0)
		sh_l_pitch = maxf(4.0, total_elev - 8.0 - recoil_kick * 0.75)
		sh_r_pitch = maxf(4.0, total_elev - 8.0 - recoil_kick * 0.75)
		el_l_pitch = 10.0 + recoil_kick * 0.30
		el_r_pitch = 10.0 + recoil_kick * 0.30
		flare = 5.0
	elif not grounded:
		sh_l_pitch = -28.0 - 16.0 * surge_wave
		sh_r_pitch = 22.0 + 12.0 * surge_wave
		el_l_pitch = 48.0
		el_r_pitch = 54.0
		flare = 14.0 + 4.0 * surge_wave
	elif gait > 0.05:
		sh_l_pitch = (-s * 42.0 + 10.0) * gait
		sh_r_pitch = (s * 42.0 + 10.0) * gait
		el_l_pitch = 46.0 + maxf(0.0, -s) * 14.0
		el_r_pitch = 46.0 + maxf(0.0, s) * 14.0
		flare = 11.0
	else:
		sh_l_pitch = 8.0 + breathe * 2.5
		sh_r_pitch = 6.0 - breathe * 2.5
		el_l_pitch = 42.0 + breathe * 2.8
		el_r_pitch = 42.0 - breathe * 2.8
		flare = 12.0

	if _shoulder_l:
		_shoulder_l.quaternion = _shoulder_l.quaternion.slerp(_rot_shoulder_pose(_shoulder_l, _shoulder_l_rest_rot, ref_torso, sh_l_pitch, -flare), arm_blend)
	if _shoulder_r:
		_shoulder_r.quaternion = _shoulder_r.quaternion.slerp(_rot_shoulder_pose(_shoulder_r, _shoulder_r_rest_rot, ref_torso, sh_r_pitch, flare), arm_blend)
	if _elbow_l:
		_elbow_l.quaternion = _elbow_l.quaternion.slerp(_rot_around_ref_axis(_elbow_l, _elbow_l_rest_rot, ref_torso, Vector3.LEFT, el_l_pitch), arm_blend)
	if _elbow_r:
		_elbow_r.quaternion = _elbow_r.quaternion.slerp(_rot_around_ref_axis(_elbow_r, _elbow_r_rest_rot, ref_torso, Vector3.LEFT, el_r_pitch), arm_blend)

	var jet_on := (not grounded) or spd > 8.5 or surge_wave > 0.05
	var jp := (1.35 if surge_wave > 0.05 else 0.95) + 0.25 * sin(t_now * 40.0)
	for j in _jets:
		j.visible = jet_on
		j.scale = Vector3(1.0, jp, 1.0)
