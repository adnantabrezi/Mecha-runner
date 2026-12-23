class_name TransformerVisual3D
extends Node3D

var mech_scale: float = 0.72
var transform_duration: float = 0.95
var yaw_right_deg: float = 80.0
var yaw_left_deg: float = -80.0
var turn_speed: float = 12.0

# Exact Unity TransformerVisual3D wing quaternions converted via (qx, -qz, qy, qw)
const WING_L_CLOSED := Quaternion(0.6085, 0.0399, 0.0598, 0.7882)
const WING_L_OPEN := Quaternion(0.1404, 0.1203, 0.1404, 0.9726)
const WING_R_CLOSED := Quaternion(0.6085, -0.0399, -0.0598, 0.7882)
const WING_R_OPEN := Quaternion(0.1404, -0.1203, -0.1404, 0.9726)

const PELVIS_UNFOLDED_POS := Vector3(0.0, 1.05, 0.0)
const PELVIS_FOLDED_POS := Vector3(0.0, 0.68, 0.0)
const HEAD_FOLDED_POS := Vector3(0.0, 0.22, -0.08)
const HEAD_UNFOLDED_POS := Vector3(0.0, 0.62, 0.02)
const SHOULDER_L_FOLDED_POS := Vector3(-0.48, 0.42, 0.02)
const SHOULDER_L_UNFOLDED_POS := Vector3(-0.56, 0.48, 0.0)
const SHOULDER_R_FOLDED_POS := Vector3(0.48, 0.42, 0.02)
const SHOULDER_R_UNFOLDED_POS := Vector3(0.56, 0.48, 0.0)

var _model: Node3D
var _pelvis: Node3D
var _torso: Node3D
var _head: Node3D
var _wing_l: Node3D
var _wing_r: Node3D
var _shoulder_l: Node3D
var _shoulder_r: Node3D
var _forearm_l: Node3D
var _forearm_r: Node3D
var _thigh_l: Node3D
var _thigh_r: Node3D
var _shin_l: Node3D
var _shin_r: Node3D
var _foot_l: Node3D
var _foot_r: Node3D
var _muzzle_r: Node3D
var _thruster_l: Node3D
var _thruster_r: Node3D

var _facing_dir: float = 1.0
var _current_yaw: float = 80.0
var _is_p2: bool = false
var _is_transforming: bool = false
var _transform_timer: float = 0.0
var _run_phase: float = 0.0
var _shoot_timer: float = 0.0
var _aim_pitch_deg: float = 0.0
var _dash_timer: float = 0.0
var _dash_duration: float = 0.18

static func _u_rot(ex: float, ey: float, ez: float) -> Quaternion:
	var uq := Basis.from_euler(Vector3(deg_to_rad(ex), deg_to_rad(ey), deg_to_rad(ez)), EULER_ORDER_YXZ).get_rotation_quaternion()
	return Quaternion(uq.x, -uq.z, uq.y, uq.w)

static func _blend_rot(node: Node3D, ex: float, ey: float, ez: float, weight: float) -> void:
	if node == null:
		return
	var target := _u_rot(ex, ey, ez)
	node.quaternion = target if weight >= 0.999 else node.quaternion.slerp(target, weight)

func _ready() -> void:
	position = Vector3(0.0, -0.572, 0.0)
	scale = Vector3.ONE * mech_scale
	_model = SciFiVisual3D.instantiate_model("TransformerMech")
	if _model:
		add_child(_model)
		_pelvis = _model.find_child("TF_Pelvis", true, false) as Node3D
		if _pelvis:
			_torso = _pelvis.find_child("TF_Torso", true, false) as Node3D
			_thigh_l = _pelvis.find_child("TF_Thigh_L", true, false) as Node3D
			_thigh_r = _pelvis.find_child("TF_Thigh_R", true, false) as Node3D
			_shin_l = _pelvis.find_child("TF_Shin_L", true, false) as Node3D
			_shin_r = _pelvis.find_child("TF_Shin_R", true, false) as Node3D
			_foot_l = _pelvis.find_child("TF_Foot_L", true, false) as Node3D
			_foot_r = _pelvis.find_child("TF_Foot_R", true, false) as Node3D
		if _torso:
			_head = _torso.find_child("TF_Head", true, false) as Node3D
			_wing_l = _torso.find_child("TF_BackWing_L", true, false) as Node3D
			_wing_r = _torso.find_child("TF_BackWing_R", true, false) as Node3D
			_shoulder_l = _torso.find_child("TF_Shoulder_L", true, false) as Node3D
			_shoulder_r = _torso.find_child("TF_Shoulder_R", true, false) as Node3D
			_forearm_l = _torso.find_child("TF_Forearm_L", true, false) as Node3D
			_forearm_r = _torso.find_child("TF_Forearm_R", true, false) as Node3D

			_thruster_l = SciFiVisual3D.create_jet_thruster(_torso, "RobotThruster_L", Color(0.2, 0.92, 1.0), 1.15, 0.16)
			_thruster_l.position = Vector3(-0.32, 0.20, -0.35)
			_thruster_l.rotation_degrees = Vector3(-15.0, 0.0, 0.0)
			_thruster_l.visible = false
			_thruster_r = SciFiVisual3D.create_jet_thruster(_torso, "RobotThruster_R", Color(0.2, 0.92, 1.0), 1.15, 0.16)
			_thruster_r.position = Vector3(0.32, 0.20, -0.35)
			_thruster_r.rotation_degrees = Vector3(-15.0, 0.0, 0.0)
			_thruster_r.visible = false

		if _forearm_r:
			_muzzle_r = Node3D.new()
			_muzzle_r.name = "RobotMuzzle_R"
			_muzzle_r.position = Vector3(0.0, -0.46, 0.0)
			_forearm_r.add_child(_muzzle_r)

		_apply_unity_materials()
		_apply_unfold_pose(1.0)

	sync_facing_immediate(1.0)

func _apply_unity_materials() -> void:
	if _model == null:
		return
	var mat_map := {
		"Car_Paint_Red": SciFiVisual3D.get_mat("tf_paint_red", Color(0.88, 0.18, 0.22), 0.30, 0.56),
		"Car_Alloy_Silver": SciFiVisual3D.get_mat("tf_alloy_silver", Color(0.72, 0.75, 0.80), 0.35, 0.48),
		"Car_Chrome": SciFiVisual3D.get_mat("tf_chrome", Color(0.76, 0.79, 0.84), 0.45, 0.54),
		"Car_Trim_Dark": SciFiVisual3D.get_mat("tf_trim_dark", Color(0.24, 0.27, 0.32), 0.25, 0.45),
		"Car_Tire_Rubber": SciFiVisual3D.get_mat("tf_tire_rubber", Color(0.17, 0.17, 0.19), 0.00, 0.20),
		"Car_Headlight": SciFiVisual3D.get_mat("tf_headlight", Color(0.92, 0.96, 1.0), 0.0, 0.84, Color(1.40, 1.48, 1.60)),
		"Car_Taillight": SciFiVisual3D.get_mat("tf_taillight", Color(0.96, 0.16, 0.12), 0.0, 0.82, Color(1.45, 0.20, 0.10)),
		"TF_Visor_Cyan": SciFiVisual3D.get_mat("tf_visor_cyan", Color(0.14, 0.92, 1.0), 0.0, 0.82, Color(0.12, 1.35, 1.65)),
	}
	for m in _model.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var orig := mi.mesh.surface_get_material(s)
			if orig and mat_map.has(orig.resource_name):
				mi.set_surface_override_material(s, mat_map[orig.resource_name])

func _apply_unfold_pose(norm: float) -> void:
	var e := Ease.out_cubic(clampf(norm, 0.0, 1.0))
	var upright_e := Ease.out_cubic(clampf(norm * 2.4, 0.0, 1.0))
	if _pelvis:
		_pelvis.position = PELVIS_FOLDED_POS.lerp(PELVIS_UNFOLDED_POS, upright_e)
		_pelvis.quaternion = _u_rot(-38.0, 0.0, 0.0).slerp(Quaternion.IDENTITY, upright_e)
	if _torso:
		_torso.quaternion = Quaternion.IDENTITY
	if _head:
		_head.position = HEAD_FOLDED_POS.lerp(HEAD_UNFOLDED_POS, e)
		_head.scale = (Vector3.ONE * 0.25).lerp(Vector3.ONE, e)
	if _wing_l:
		_wing_l.quaternion = WING_L_CLOSED.normalized().slerp(WING_L_OPEN.normalized(), e)
	if _wing_r:
		_wing_r.quaternion = WING_R_CLOSED.normalized().slerp(WING_R_OPEN.normalized(), e)
	if _shoulder_l:
		_shoulder_l.position = SHOULDER_L_FOLDED_POS.lerp(SHOULDER_L_UNFOLDED_POS, e)
		_shoulder_l.quaternion = Quaternion.IDENTITY.slerp(_u_rot(8.0, -8.0, 0.0), e)
	if _shoulder_r:
		_shoulder_r.position = SHOULDER_R_FOLDED_POS.lerp(SHOULDER_R_UNFOLDED_POS, e)
		_shoulder_r.quaternion = Quaternion.IDENTITY.slerp(_u_rot(8.0, 8.0, 0.0), e)
	if _forearm_l:
		_forearm_l.quaternion = Quaternion.IDENTITY.slerp(_u_rot(-25.0, 0.0, 0.0), e)
	if _forearm_r:
		_forearm_r.quaternion = Quaternion.IDENTITY.slerp(_u_rot(-25.0, 0.0, 0.0), e)
	if _thigh_l:
		_thigh_l.quaternion = _u_rot(6.0, 0.0, 0.0).slerp(Quaternion.IDENTITY, upright_e)
	if _thigh_r:
		_thigh_r.quaternion = _u_rot(6.0, 0.0, 0.0).slerp(Quaternion.IDENTITY, upright_e)
	if _shin_l:
		_shin_l.quaternion = Quaternion.IDENTITY
	if _shin_r:
		_shin_r.quaternion = Quaternion.IDENTITY
	if _foot_l:
		_foot_l.quaternion = _u_rot(45.0, 0.0, 0.0).slerp(Quaternion.IDENTITY, upright_e)
	if _foot_r:
		_foot_r.quaternion = _u_rot(45.0, 0.0, 0.0).slerp(Quaternion.IDENTITY, upright_e)

func set_p2_style() -> void:
	_is_p2 = true
	SciFiVisual3D.apply_p2_emerald_remap(self)

func apply_skin(skin_id: String, glow_id: String = VehicleSkins.DEFAULT_GLOW_ID) -> void:
	if _is_p2 or _model == null:
		return
	var skin := VehicleSkins.get_skin(skin_id)
	var glow := VehicleSkins.get_effective_glow(skin_id, glow_id)
	var tag := skin_id + "_" + glow_id
	var mat_map := {
		"Car_Paint_Red": VehicleSkins.get_primary_material(skin_id, glow_id, 1),
		"Car_Alloy_Silver": SciFiVisual3D.get_mat("skin_tf_alloy_%s" % skin_id, VehicleSkins.soft_albedo(skin["alloy"] as Color, 0.76), 0.35, 0.48),
		"Car_Chrome": SciFiVisual3D.get_mat("tf_chrome", Color(0.76, 0.79, 0.84), 0.45, 0.54),
		"Car_Trim_Dark": SciFiVisual3D.get_mat("skin_tf_dark_%s" % skin_id, skin["dark"] as Color, 0.25, 0.48),
		"Car_Tire_Rubber": SciFiVisual3D.get_mat("tf_tire_rubber", Color(0.17, 0.17, 0.19), 0.00, 0.20),
		"Car_Headlight": SciFiVisual3D.get_mat("tf_headlight", Color(0.92, 0.96, 1.0), 0.0, 0.84, Color(1.40, 1.48, 1.60)),
		"Car_Taillight": SciFiVisual3D.get_mat("tf_taillight", Color(0.96, 0.16, 0.12), 0.0, 0.82, Color(1.45, 0.20, 0.10)),
		"TF_Visor_Cyan": SciFiVisual3D.get_mat("skin_tf_visor_%s" % tag, glow, 0.0, 0.82, Color(glow.r * 1.50, glow.g * 1.50, glow.b * 1.50)),
	}
	for m in _model.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var orig := mi.mesh.surface_get_material(s)
			if orig and mat_map.has(orig.resource_name):
				mi.set_surface_override_material(s, mat_map[orig.resource_name])

func set_visual_layers(mask: int) -> void:
	SciFiVisual3D.set_visual_layers(self, mask)

func sync_facing_immediate(dir: float) -> void:
	_facing_dir = -1.0 if dir < 0.0 else 1.0
	_current_yaw = yaw_left_deg if _facing_dir < 0.0 else yaw_right_deg
	rotation_degrees = Vector3(0.0, _current_yaw, 0.0)

func begin_transform() -> void:
	sync_facing_immediate(_facing_dir)
	_is_transforming = true
	_transform_timer = 0.0
	_shoot_timer = 0.0
	visible = true
	_apply_unfold_pose(0.0)
	position = Vector3(0.0, -0.572, 0.0)
	RetroAudio.play_transform()

func trigger_dash_pose(duration: float, _dash_color: Color) -> void:
	_dash_duration = maxf(0.28, duration * 1.55)
	_dash_timer = _dash_duration

func _dash_pose_weight() -> float:
	if _dash_timer <= 0.0:
		return 0.0
	var progress := clampf(1.0 - _dash_timer / maxf(0.06, _dash_duration), 0.0, 1.0)
	return sin(progress * PI)

func trigger_shoot_pose(aim_dir: Vector2) -> void:
	_shoot_timer = 0.26
	if aim_dir.x > 0.05:
		_facing_dir = 1.0
	elif aim_dir.x < -0.05:
		_facing_dir = -1.0
	var horiz := maxf(0.05, absf(aim_dir.x))
	_aim_pitch_deg = clampf(rad_to_deg(atan2(aim_dir.y, horiz)), -55.0, 65.0)
	sync_facing_immediate(_facing_dir)
	if _is_transforming:
		if _pelvis:
			_pelvis.position = PELVIS_UNFOLDED_POS
			_pelvis.quaternion = Quaternion.IDENTITY
		if _torso:
			_torso.quaternion = Quaternion.IDENTITY
		if _shoulder_r:
			_shoulder_r.position = SHOULDER_R_UNFOLDED_POS
	if _shoulder_r:
		_shoulder_r.quaternion = _u_rot(-90.0 - _aim_pitch_deg, 8.0, 0.0)
	if _forearm_r:
		_forearm_r.quaternion = Quaternion.IDENTITY

func get_muzzle_world_position() -> Vector3:
	if is_instance_valid(_muzzle_r) and _muzzle_r.is_inside_tree():
		var p := _muzzle_r.global_position
		return Vector3(p.x, p.y, 0.0)
	return global_position + Vector3(_facing_dir * 0.65, 0.75, 0.0)

func update_visual(delta: float, vx: float, _vy: float, grounded: bool, facing_dir: float, blinking_off: bool) -> void:
	_dash_timer = maxf(0.0, _dash_timer - delta)
	_facing_dir = -1.0 if facing_dir < 0.0 else 1.0
	var target_yaw := yaw_left_deg if _facing_dir < 0.0 else yaw_right_deg
	_current_yaw = lerpf(_current_yaw, target_yaw, minf(1.0, turn_speed * delta))
	position = Vector3(0.0, -0.572, 0.0)
	rotation_degrees = Vector3(0.0, _current_yaw, 0.0)

	if _model:
		_model.visible = not blinking_off

	if _shoot_timer > 0.0:
		_shoot_timer = maxf(0.0, _shoot_timer - delta)

	var unfold_norm := 1.0
	if _is_transforming:
		_transform_timer += delta
		unfold_norm = clampf(_transform_timer / maxf(0.1, transform_duration), 0.0, 1.0)
		_apply_unfold_pose(unfold_norm)
		if unfold_norm >= 1.0:
			_is_transforming = false
	else:
		if _pelvis: _pelvis.quaternion = Quaternion.IDENTITY
		if _foot_l: _foot_l.quaternion = Quaternion.IDENTITY
		if _foot_r: _foot_r.quaternion = Quaternion.IDENTITY
		if _wing_l: _wing_l.quaternion = WING_L_OPEN.normalized()
		if _wing_r: _wing_r.quaternion = WING_R_OPEN.normalized()
		if _head:
			_head.position = HEAD_UNFOLDED_POS
			_head.scale = Vector3.ONE
		if _shoulder_l: _shoulder_l.position = SHOULDER_L_UNFOLDED_POS
		if _shoulder_r: _shoulder_r.position = SHOULDER_R_UNFOLDED_POS

	var speed := absf(vx)
	var limb_blend := clampf(0.45 + unfold_norm * 0.55, 0.0, 1.0) if _is_transforming else 1.0
	var t_now := Time.get_ticks_msec() * 0.001

	var dash_weight := _dash_pose_weight()
	var jet_on := (not grounded) or _is_transforming or speed > 7.5 or dash_weight > 0.01
	var jp := 0.85 + 0.25 * sin(t_now * 40.0) + dash_weight * 1.45
	if _thruster_l:
		_thruster_l.visible = jet_on
		_thruster_l.scale = Vector3(1.0, jp, 1.0)
	if _thruster_r:
		_thruster_r.visible = jet_on
		_thruster_r.scale = Vector3(1.0, jp, 1.0)

	if not _is_transforming and _head:
		_head.quaternion = _u_rot(-_aim_pitch_deg * 0.45, 0.0, 0.0) if _shoot_timer > 0.0 else Quaternion.IDENTITY

	if not grounded:
		_blend_rot(_thigh_l, -35.0, 0.0, 0.0, limb_blend)
		_blend_rot(_shin_l, 55.0, 0.0, 0.0, limb_blend)
		_blend_rot(_thigh_r, 15.0, 0.0, 0.0, limb_blend)
		_blend_rot(_shin_r, 20.0, 0.0, 0.0, limb_blend)
		_blend_rot(_shoulder_l, -30.0, -10.0, 0.0, limb_blend)
		_blend_rot(_forearm_l, -45.0, 0.0, 0.0, limb_blend)
		if _shoot_timer > 0.0:
			if _pelvis:
				_pelvis.position = PELVIS_UNFOLDED_POS
				_pelvis.quaternion = Quaternion.IDENTITY
			if _shoulder_r: _shoulder_r.quaternion = _u_rot(-90.0 - _aim_pitch_deg, 8.0, 0.0)
			if _forearm_r: _forearm_r.quaternion = Quaternion.IDENTITY
		else:
			_blend_rot(_shoulder_r, -30.0, 10.0, 0.0, limb_blend)
			_blend_rot(_forearm_r, -45.0, 0.0, 0.0, limb_blend)
		if _torso: _torso.quaternion = _u_rot(10.0, 0.0, 0.0)
		_apply_dash_pose()
		return

	if speed > 0.35:
		var gait: Dictionary = SciFiVisual3D.compute_walk_gait(delta, vx, _facing_dir, _run_phase, 1.4, 6.0, 15.0)
		_run_phase = float(gait["phase"])
		var backpedal: bool = gait["backpedal"]
		var stride_sc: float = float(gait["stride_scale"])
		var arm_sc: float = float(gait["arm_scale"])
		var s := sin(_run_phase)
		var c := cos(_run_phase)
		var torso_pitch := -3.0 if backpedal else 8.0
		var torso_yaw := s * (4.0 if backpedal else 6.0)
		var pelvis_bob := 0.06 if backpedal else 0.08

		_blend_rot(_thigh_l, s * 38.0 * stride_sc, 0.0, 0.0, limb_blend)
		_blend_rot(_thigh_r, -s * 38.0 * stride_sc, 0.0, 0.0, limb_blend)
		_blend_rot(_shin_l, maxf(0.0, -c * 45.0) * stride_sc, 0.0, 0.0, limb_blend)
		_blend_rot(_shin_r, maxf(0.0, c * 45.0) * stride_sc, 0.0, 0.0, limb_blend)
		_blend_rot(_shoulder_l, -s * 32.0 * arm_sc, -8.0, 0.0, limb_blend)
		_blend_rot(_forearm_l, -35.0, 0.0, 0.0, limb_blend)
		if _shoot_timer > 0.0:
			if _pelvis:
				_pelvis.position = PELVIS_UNFOLDED_POS + Vector3(0.0, absf(c) * pelvis_bob, 0.0)
				_pelvis.quaternion = Quaternion.IDENTITY
			if _shoulder_r: _shoulder_r.quaternion = _u_rot(-90.0 - _aim_pitch_deg, 8.0, 0.0)
			if _forearm_r: _forearm_r.quaternion = Quaternion.IDENTITY
		else:
			_blend_rot(_shoulder_r, s * 32.0 * arm_sc, 8.0, 0.0, limb_blend)
			_blend_rot(_forearm_r, -35.0, 0.0, 0.0, limb_blend)
			if _pelvis and not _is_transforming:
				_pelvis.position = PELVIS_UNFOLDED_POS + Vector3(0.0, absf(c) * pelvis_bob, 0.0)
		if _torso: _torso.quaternion = _u_rot(torso_pitch, torso_yaw, 0.0)
	else:
		var breathe := sin(t_now * 2.5)
		_blend_rot(_thigh_l, 0.0, 0.0, 0.0, limb_blend)
		_blend_rot(_thigh_r, 0.0, 0.0, 0.0, limb_blend)
		_blend_rot(_shin_l, 0.0, 0.0, 0.0, limb_blend)
		_blend_rot(_shin_r, 0.0, 0.0, 0.0, limb_blend)
		_blend_rot(_shoulder_l, 8.0 + breathe * 2.0, -8.0, 0.0, limb_blend)
		_blend_rot(_forearm_l, -25.0, 0.0, 0.0, limb_blend)
		if _shoot_timer > 0.0:
			if _pelvis:
				_pelvis.position = PELVIS_UNFOLDED_POS
				_pelvis.quaternion = Quaternion.IDENTITY
			if _shoulder_r: _shoulder_r.quaternion = _u_rot(-90.0 - _aim_pitch_deg, 8.0, 0.0)
			if _forearm_r: _forearm_r.quaternion = Quaternion.IDENTITY
		else:
			_blend_rot(_shoulder_r, 8.0 + breathe * 2.0, 8.0, 0.0, limb_blend)
			_blend_rot(_forearm_r, -25.0, 0.0, 0.0, limb_blend)
			if _pelvis and not _is_transforming:
				_pelvis.position = PELVIS_UNFOLDED_POS
		if _torso: _torso.quaternion = _u_rot(breathe * 2.0, 0.0, 0.0)
	_apply_dash_pose()

func _apply_dash_pose() -> void:
	var weight := _dash_pose_weight()
	if weight <= 0.01:
		return
	# Transformer locks into a forward fist charge, tucks its legs and folds its wings
	# around the silhouette before recovering into the normal run/air pose.
	_blend_rot(_shoulder_l, 28.0, -10.0, 0.0, weight)
	_blend_rot(_forearm_l, -68.0, 0.0, 0.0, weight)
	_blend_rot(_shoulder_r, -78.0, 8.0, 0.0, weight)
	_blend_rot(_forearm_r, -54.0, 0.0, 0.0, weight)
	_blend_rot(_thigh_l, -48.0, 0.0, 0.0, weight)
	_blend_rot(_shin_l, 62.0, 0.0, 0.0, weight)
	_blend_rot(_thigh_r, 24.0, 0.0, 0.0, weight)
	_blend_rot(_shin_r, 34.0, 0.0, 0.0, weight)
	if _torso:
		_torso.quaternion = _torso.quaternion.slerp(_u_rot(24.0, 0.0, 0.0), weight)
	if _wing_l:
		var target_l := WING_L_OPEN.normalized() * _u_rot(-16.0, -8.0, -8.0)
		_wing_l.quaternion = _wing_l.quaternion.slerp(target_l, weight)
	if _wing_r:
		var target_r := WING_R_OPEN.normalized() * _u_rot(-16.0, 8.0, 8.0)
		_wing_r.quaternion = _wing_r.quaternion.slerp(target_r, weight)
