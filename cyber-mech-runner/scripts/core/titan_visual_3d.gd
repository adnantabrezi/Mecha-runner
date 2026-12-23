class_name TitanVisual3D
extends Node3D

var titan_scale: float = 0.78
var ground_offset_y: float = -0.78
var yaw_right_deg: float = 80.0
var yaw_left_deg: float = -80.0
var turn_speed: float = 12.0
var transform_duration: float = 0.95
var double_jump_pose_duration: float = 0.42

# Exact Unity TitanVisual3D BonePoses converted to Godot GLB coordinates:
#   pos_g = Vector3(-pos_u.x * 100.0, pos_u.z * 100.0, -pos_u.y * 100.0)
#   rot_g = Quaternion(q_u.x, -q_u.z, q_u.y, q_u.w)
const PELVIS0_POS := Vector3(0.0, 0.58, 0.0)
const PELVIS0_ROT := Quaternion(-0.694659, 0.0, 0.0, 0.719340)
const PELVIS1_POS := Vector3(0.0, 1.31, 0.0)
const PELVIS1_ROT := Quaternion(-0.2971, 0.0, 0.0, 0.9548)
const PELVIS2_POS := Vector3(0.0, 1.44, 0.0)
const PELVIS2_ROT := Quaternion.IDENTITY

const THIGH_L0_POS := Vector3(-0.28, -0.08, 0.0)
const THIGH_L0_ROT := Quaternion(0.087156, 0.0, 0.0, 0.996195)
const THIGH_L1_POS := Vector3(-0.31, -0.10, 0.0)
const THIGH_L1_ROT := Quaternion(0.4502, 0.0, 0.0, 0.8929)
const THIGH_L2_POS := Vector3(-0.31, -0.10, 0.0)
const THIGH_L2_ROT := Quaternion.IDENTITY

const THIGH_R0_POS := Vector3(0.28, -0.08, 0.0)
const THIGH_R0_ROT := THIGH_L0_ROT
const THIGH_R1_POS := Vector3(0.31, -0.10, 0.0)
const THIGH_R1_ROT := THIGH_L1_ROT
const THIGH_R2_POS := Vector3(0.31, -0.10, 0.0)
const THIGH_R2_ROT := Quaternion.IDENTITY

const SHIN0_POS := Vector3(0.0, -0.52, 0.0)
const SHIN0_ROT := Quaternion(-0.139173, 0.0, 0.0, 0.990268)
const SHIN1_POS := Vector3(0.0, -0.58, 0.0)
const SHIN1_ROT := Quaternion(-0.5263, 0.0, 0.0, 0.8503)
const SHIN2_POS := Vector3(0.0, -0.58, 0.0)
const SHIN2_ROT := Quaternion.IDENTITY

const FOOT0_POS := Vector3(0.0, -0.58, 0.0)
const FOOT0_ROT := Quaternion(0.694659, 0.0, 0.0, 0.719340)
const FOOT1_POS := Vector3(0.0, -0.62, 0.0)
const FOOT1_ROT := Quaternion(0.3945, 0.0, 0.0, 0.9189)
const FOOT2_POS := Vector3(0.0, -0.62, 0.0)
const FOOT2_ROT := Quaternion.IDENTITY

const TORSO0_POS := Vector3(0.0, 0.14, 0.0)
const TORSO0_ROT := Quaternion.IDENTITY
const TORSO1_POS := Vector3(0.0, 0.16, 0.0)
const TORSO1_ROT := Quaternion(0.1037, 0.0, 0.0, 0.9946)
const TORSO2_POS := Vector3(0.0, 0.18, 0.0)
const TORSO2_ROT := Quaternion.IDENTITY

const HEAD0_POS := Vector3(0.0, 0.40, -0.02)
const HEAD0_SCALE := Vector3(0.12, 0.12, 0.12)
const HEAD1_POS := Vector3(0.0, 0.75, 0.02)
const HEAD1_SCALE := Vector3(0.8044, 0.8044, 0.8044)
const HEAD2_POS := Vector3(0.0, 0.88, 0.04)
const HEAD2_SCALE := Vector3.ONE

const POD_L0_POS := Vector3(-0.34, 0.54, -0.24)
const POD_L0_ROT := Quaternion(0.034894, 0.000609, 0.017442, 0.999239)
const POD_L0_SCALE := Vector3(0.86, 0.86, 0.86)
const POD_L1_POS := Vector3(-0.42, 0.68, -0.31)
const POD_L1_ROT := Quaternion(0.2388, 0.1519, 0.1241, 0.9511)
const POD_L1_SCALE := Vector3(0.9595, 0.9595, 0.9595)
const POD_L2_POS := Vector3(-0.46, 0.74, -0.34)
const POD_L2_ROT := Quaternion(0.182158, 0.106274, 0.104540, 0.971903)
const POD_L2_SCALE := Vector3.ONE

const POD_R0_POS := Vector3(0.34, 0.54, -0.24)
const POD_R0_ROT := Quaternion(0.034894, -0.000609, -0.017442, 0.999239)
const POD_R0_SCALE := POD_L0_SCALE
const POD_R1_POS := Vector3(0.42, 0.68, -0.31)
const POD_R1_ROT := Quaternion(0.2388, -0.1519, -0.1241, 0.9511)
const POD_R1_SCALE := POD_L1_SCALE
const POD_R2_POS := Vector3(0.46, 0.74, -0.34)
const POD_R2_ROT := Quaternion(0.182158, -0.106274, -0.104540, 0.971903)
const POD_R2_SCALE := Vector3.ONE

const WING_L0_POS := Vector3(-0.26, 0.56, -0.16)
const WING_L0_ROT := Quaternion(0.196647, -0.180365, -0.631081, 0.728379)
const WING_L0_SCALE := Vector3(0.62, 0.62, 0.62)
const WING_L1_POS := Vector3(-0.34, 0.70, -0.32)
const WING_L1_ROT := Quaternion(0.0669, -0.1534, -0.3427, 0.9244)
const WING_L1_SCALE := Vector3(0.8852, 0.8852, 0.8852)
const WING_L2_POS := Vector3(-0.38, 0.76, -0.40)
const WING_L2_ROT := Quaternion(-0.083834, -0.197075, -0.106434, 0.970982)
const WING_L2_SCALE := Vector3.ONE

const WING_R0_POS := Vector3(0.26, 0.56, -0.16)
const WING_R0_ROT := Quaternion(0.196647, 0.180365, 0.631081, 0.728379)
const WING_R0_SCALE := WING_L0_SCALE
const WING_R1_POS := Vector3(0.34, 0.70, -0.32)
const WING_R1_ROT := Quaternion(0.0669, 0.1534, 0.3427, 0.9244)
const WING_R1_SCALE := WING_L1_SCALE
const WING_R2_POS := Vector3(0.38, 0.76, -0.40)
const WING_R2_ROT := Quaternion(-0.083834, 0.197075, 0.106434, 0.970982)
const WING_R2_SCALE := Vector3.ONE

const SHOULDER_L0_POS := Vector3(-0.56, 0.56, 0.04)
const SHOULDER_L0_ROT := Quaternion(0.0, 0.0, -0.052336, 0.998630)
const SHOULDER_L1_POS := Vector3(-0.68, 0.64, 0.02)
const SHOULDER_L1_ROT := Quaternion(0.1550, 0.0190, 0.1201, 0.9804)
const SHOULDER_L2_POS := Vector3(-0.74, 0.68, 0.02)
const SHOULDER_L2_ROT := Quaternion(0.086943, 0.006080, 0.069491, 0.993768)

const SHOULDER_R0_POS := Vector3(0.56, 0.56, 0.04)
const SHOULDER_R0_ROT := Quaternion(0.0, 0.0, 0.052336, 0.998630)
const SHOULDER_R1_POS := Vector3(0.68, 0.64, 0.02)
const SHOULDER_R1_ROT := Quaternion(0.1550, -0.0190, -0.1201, 0.9804)
const SHOULDER_R2_POS := Vector3(0.74, 0.68, 0.02)
const SHOULDER_R2_ROT := Quaternion(0.086943, -0.006080, -0.069491, 0.993768)

const FOREARM_L0_POS := Vector3(-0.06, -0.42, 0.0)
const FOREARM_L0_ROT := Quaternion.IDENTITY
const FOREARM_L1_POS := Vector3(-0.06, -0.46, 0.0)
const FOREARM_L1_ROT := Quaternion(-0.4378, 0.0, 0.0, 0.8990)
const FOREARM_L2_POS := Vector3(-0.06, -0.46, 0.0)
const FOREARM_L2_ROT := Quaternion(-0.358368, 0.0, 0.0, 0.933580)

const FOREARM_R0_POS := Vector3(0.06, -0.42, 0.0)
const FOREARM_R0_ROT := Quaternion.IDENTITY
const FOREARM_R1_POS := Vector3(0.06, -0.46, 0.0)
const FOREARM_R1_ROT := FOREARM_L1_ROT
const FOREARM_R2_POS := Vector3(0.06, -0.46, 0.0)
const FOREARM_R2_ROT := FOREARM_L2_ROT

var _model: Node3D
var _pelvis: Node3D
var _torso: Node3D
var _head: Node3D
var _pod_l: Node3D
var _pod_r: Node3D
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

var _pod_jets: Array[Node3D] = []
var _calf_jets: Array[Node3D] = []
var _booster_mats: Array[StandardMaterial3D] = []

var _facing_dir: float = 1.0
var _current_yaw: float = 80.0
var _is_p2: bool = false
var _skin_glow: Color = Color(0.15, 0.91, 1.00)
var _is_transforming: bool = false
var _transform_timer: float = 0.0
var _run_phase: float = 0.0
var _shoot_timer: float = 0.0
var _aim_pitch_deg: float = 0.0
var _boost_timer: float = 0.0
var _boost_ready: bool = true
var _dash_timer: float = 0.0
var _dash_duration: float = 0.18
var _dash_color: Color = Color(0.18, 0.94, 1.0)

static func _u_rot(ex: float, ey: float, ez: float) -> Quaternion:
	var uq := Basis.from_euler(Vector3(deg_to_rad(ex), deg_to_rad(ey), deg_to_rad(ez)), EULER_ORDER_YXZ).get_rotation_quaternion()
	return Quaternion(uq.x, -uq.z, uq.y, uq.w)

static func _lerp_pose(node: Node3D, p0: Vector3, r0: Quaternion, s0: Vector3, p1: Vector3, r1: Quaternion, s1: Vector3, p2: Vector3, r2: Quaternion, s2: Vector3, u: float) -> void:
	if node == null:
		return
	if u < 0.5:
		var k := u * 2.0
		node.position = p0.lerp(p1, k)
		node.quaternion = r0.normalized().slerp(r1.normalized(), k)
		node.scale = s0.lerp(s1, k)
	else:
		var k := (u - 0.5) * 2.0
		node.position = p1.lerp(p2, k)
		node.quaternion = r1.normalized().slerp(r2.normalized(), k)
		node.scale = s1.lerp(s2, k)

static func _blend_rot(node: Node3D, ex: float, ey: float, ez: float, weight: float) -> void:
	if node == null:
		return
	var target := _u_rot(ex, ey, ez)
	node.quaternion = target if weight >= 0.999 else node.quaternion.slerp(target, weight)

func _ready() -> void:
	position = Vector3(0.0, ground_offset_y, 0.0)
	scale = Vector3.ONE * titan_scale
	_model = SciFiVisual3D.instantiate_model("ApexTitanMech")
	if _model:
		add_child(_model)
		_pelvis = _model.find_child("Titan_Pelvis", true, false) as Node3D
		if _pelvis:
			_torso = _pelvis.find_child("Titan_Torso", true, false) as Node3D
			_thigh_l = _pelvis.find_child("Titan_Thigh_L", true, false) as Node3D
			_thigh_r = _pelvis.find_child("Titan_Thigh_R", true, false) as Node3D
			_shin_l = _pelvis.find_child("Titan_Shin_L", true, false) as Node3D
			_shin_r = _pelvis.find_child("Titan_Shin_R", true, false) as Node3D
			_foot_l = _pelvis.find_child("Titan_Foot_L", true, false) as Node3D
			_foot_r = _pelvis.find_child("Titan_Foot_R", true, false) as Node3D
		if _torso:
			_head = _torso.find_child("Titan_Head", true, false) as Node3D
			_pod_l = _torso.find_child("Titan_BoosterPod_L", true, false) as Node3D
			_pod_r = _torso.find_child("Titan_BoosterPod_R", true, false) as Node3D
			_wing_l = _torso.find_child("Titan_Wing_L", true, false) as Node3D
			_wing_r = _torso.find_child("Titan_Wing_R", true, false) as Node3D
			_shoulder_l = _torso.find_child("Titan_Shoulder_L", true, false) as Node3D
			_shoulder_r = _torso.find_child("Titan_Shoulder_R", true, false) as Node3D
			_forearm_l = _torso.find_child("Titan_Forearm_L", true, false) as Node3D
			_forearm_r = _torso.find_child("Titan_Forearm_R", true, false) as Node3D

		_apply_unity_materials()

		for p in [_pod_l, _pod_r]:
			if p:
				for off_x in [-0.082, 0.082]:
					var jet := SciFiVisual3D.create_jet_thruster(p, "TitanPodJet", Color(0.18, 0.88, 1.0), 0.72, 0.08)
					jet.position = Vector3(off_x, -0.4522, -0.020)
					_pod_jets.append(jet)

		for s_node in [_shin_l, _shin_r]:
			if s_node:
				var cj := SciFiVisual3D.create_jet_thruster(s_node, "TitanCalfJet", Color(0.18, 0.88, 1.0), 0.55, 0.07)
				cj.position = Vector3(0.0, -0.3212, -0.2869)
				cj.rotation_degrees = Vector3(35.0, 0.0, 0.0)
				_calf_jets.append(cj)

		if _forearm_r:
			_muzzle_r = Node3D.new()
			_muzzle_r.name = "TitanMuzzle_R"
			_muzzle_r.position = Vector3(0.20, -0.80, 0.10)
			_forearm_r.add_child(_muzzle_r)

		for m in _model.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			if mi.name.contains("CyanRing") or mi.name.contains("WingGlowStrip"):
				if mi.mesh and mi.mesh.get_surface_count() > 0:
					var sm := mi.get_active_material(0)
					if sm is StandardMaterial3D:
						var dup := sm.duplicate() as StandardMaterial3D
						mi.set_surface_override_material(0, dup)
						_booster_mats.append(dup)

		apply_unfold_pose(1.0)

	sync_facing_immediate(1.0)
	set_boost_ready(true)

func _apply_unity_materials() -> void:
	if _model == null:
		return
	var mat_map := {
		"Titan_Armor_Crimson": SciFiVisual3D.get_mat("titan_crimson", Color(0.89, 0.21, 0.25), 0.25, 0.46),
		"Titan_Alloy_Titanium": SciFiVisual3D.get_mat("titan_titanium", Color(0.72, 0.75, 0.80), 0.30, 0.44),
		"Titan_Accent_Gold": SciFiVisual3D.get_mat("titan_gold", Color(0.90, 0.72, 0.26), 0.40, 0.48),
		"Titan_Armor_Obsidian": SciFiVisual3D.get_mat("titan_obsidian", Color(0.32, 0.36, 0.44), 0.34, 0.48),
		"Titan_Frame_Gunmetal": SciFiVisual3D.get_mat("titan_gunmetal", Color(0.33, 0.35, 0.39), 0.40, 0.44),
		"Titan_Rubber_Tire": SciFiVisual3D.get_mat("titan_tire", Color(0.17, 0.17, 0.19), 0.00, 0.22),
		"Titan_Glow_Cyan": SciFiVisual3D.get_mat("titan_glow_cyan", Color(0.15, 0.91, 1.00), 0.00, 0.80, Color(0.08, 1.25, 1.45)),
		"Titan_Glow_Amber": SciFiVisual3D.get_mat("titan_glow_amber", Color(1.00, 0.57, 0.15), 0.00, 0.80, Color(1.45, 0.62, 0.08)),
		"Titan_Glow_White": SciFiVisual3D.get_mat("titan_glow_white", Color(0.86, 0.90, 0.94), 0.00, 0.80, Color(1.05, 1.15, 1.25)),
	}
	for m in _model.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var orig := mi.mesh.surface_get_material(s)
			if orig and mat_map.has(orig.resource_name):
				mi.set_surface_override_material(s, mat_map[orig.resource_name])

func apply_unfold_pose(norm: float) -> void:
	var e := Ease.out_cubic(clampf(norm, 0.0, 1.0))
	var upright_e := Ease.out_cubic(clampf(norm * 2.4, 0.0, 1.0))
	_lerp_pose(_pelvis, PELVIS1_POS, PELVIS1_ROT, Vector3.ONE, PELVIS1_POS, PELVIS1_ROT, Vector3.ONE, PELVIS2_POS, PELVIS2_ROT, Vector3.ONE, upright_e)
	_lerp_pose(_thigh_l, THIGH_L1_POS, THIGH_L1_ROT, Vector3.ONE, THIGH_L1_POS, THIGH_L1_ROT, Vector3.ONE, THIGH_L2_POS, THIGH_L2_ROT, Vector3.ONE, upright_e)
	_lerp_pose(_thigh_r, THIGH_R1_POS, THIGH_R1_ROT, Vector3.ONE, THIGH_R1_POS, THIGH_R1_ROT, Vector3.ONE, THIGH_R2_POS, THIGH_R2_ROT, Vector3.ONE, upright_e)
	_lerp_pose(_shin_l, SHIN1_POS, SHIN1_ROT, Vector3.ONE, SHIN1_POS, SHIN1_ROT, Vector3.ONE, SHIN2_POS, SHIN2_ROT, Vector3.ONE, upright_e)
	_lerp_pose(_shin_r, SHIN1_POS, SHIN1_ROT, Vector3.ONE, SHIN1_POS, SHIN1_ROT, Vector3.ONE, SHIN2_POS, SHIN2_ROT, Vector3.ONE, upright_e)
	_lerp_pose(_foot_l, FOOT1_POS, FOOT1_ROT, Vector3.ONE, FOOT1_POS, FOOT1_ROT, Vector3.ONE, FOOT2_POS, FOOT2_ROT, Vector3.ONE, upright_e)
	_lerp_pose(_foot_r, FOOT1_POS, FOOT1_ROT, Vector3.ONE, FOOT1_POS, FOOT1_ROT, Vector3.ONE, FOOT2_POS, FOOT2_ROT, Vector3.ONE, upright_e)
	_lerp_pose(_torso, TORSO1_POS, TORSO1_ROT, Vector3.ONE, TORSO1_POS, TORSO1_ROT, Vector3.ONE, TORSO2_POS, TORSO2_ROT, Vector3.ONE, upright_e)
	_lerp_pose(_head, HEAD0_POS, Quaternion.IDENTITY, HEAD0_SCALE, HEAD1_POS, Quaternion.IDENTITY, HEAD1_SCALE, HEAD2_POS, Quaternion.IDENTITY, HEAD2_SCALE, e)
	_lerp_pose(_pod_l, POD_L0_POS, POD_L0_ROT, POD_L0_SCALE, POD_L1_POS, POD_L1_ROT, POD_L1_SCALE, POD_L2_POS, POD_L2_ROT, POD_L2_SCALE, e)
	_lerp_pose(_pod_r, POD_R0_POS, POD_R0_ROT, POD_R0_SCALE, POD_R1_POS, POD_R1_ROT, POD_R1_SCALE, POD_R2_POS, POD_R2_ROT, POD_R2_SCALE, e)
	_lerp_pose(_wing_l, WING_L0_POS, WING_L0_ROT, WING_L0_SCALE, WING_L1_POS, WING_L1_ROT, WING_L1_SCALE, WING_L2_POS, WING_L2_ROT, WING_L2_SCALE, e)
	_lerp_pose(_wing_r, WING_R0_POS, WING_R0_ROT, WING_R0_SCALE, WING_R1_POS, WING_R1_ROT, WING_R1_SCALE, WING_R2_POS, WING_R2_ROT, WING_R2_SCALE, e)
	_lerp_pose(_shoulder_l, SHOULDER_L0_POS, SHOULDER_L0_ROT, Vector3.ONE, SHOULDER_L1_POS, SHOULDER_L1_ROT, Vector3.ONE, SHOULDER_L2_POS, SHOULDER_L2_ROT, Vector3.ONE, e)
	_lerp_pose(_shoulder_r, SHOULDER_R0_POS, SHOULDER_R0_ROT, Vector3.ONE, SHOULDER_R1_POS, SHOULDER_R1_ROT, Vector3.ONE, SHOULDER_R2_POS, SHOULDER_R2_ROT, Vector3.ONE, e)
	_lerp_pose(_forearm_l, FOREARM_L0_POS, FOREARM_L0_ROT, Vector3.ONE, FOREARM_L1_POS, FOREARM_L1_ROT, Vector3.ONE, FOREARM_L2_POS, FOREARM_L2_ROT, Vector3.ONE, e)
	_lerp_pose(_forearm_r, FOREARM_R0_POS, FOREARM_R0_ROT, Vector3.ONE, FOREARM_R1_POS, FOREARM_R1_ROT, Vector3.ONE, FOREARM_R2_POS, FOREARM_R2_ROT, Vector3.ONE, e)

func _apply_static_unfolded_refs() -> void:
	if _pelvis: _pelvis.quaternion = PELVIS2_ROT
	if _foot_l:
		_foot_l.position = FOOT2_POS
		_foot_l.quaternion = FOOT2_ROT
	if _foot_r:
		_foot_r.position = FOOT2_POS
		_foot_r.quaternion = FOOT2_ROT
	if _torso: _torso.position = TORSO2_POS
	if _head:
		_head.position = HEAD2_POS
		_head.quaternion = Quaternion.IDENTITY
		_head.scale = HEAD2_SCALE
	if _wing_l:
		_wing_l.position = WING_L2_POS
		_wing_l.scale = WING_L2_SCALE
	if _wing_r:
		_wing_r.position = WING_R2_POS
		_wing_r.scale = WING_R2_SCALE
	if _pod_l:
		_pod_l.position = POD_L2_POS
		_pod_l.scale = POD_L2_SCALE
	if _pod_r:
		_pod_r.position = POD_R2_POS
		_pod_r.scale = POD_R2_SCALE
	if _shoulder_l: _shoulder_l.position = SHOULDER_L2_POS
	if _shoulder_r: _shoulder_r.position = SHOULDER_R2_POS
	if _forearm_l: _forearm_l.position = FOREARM_L2_POS
	if _forearm_r: _forearm_r.position = FOREARM_R2_POS
	if _thigh_l: _thigh_l.position = THIGH_L2_POS
	if _thigh_r: _thigh_r.position = THIGH_R2_POS
	if _shin_l: _shin_l.position = SHIN2_POS
	if _shin_r: _shin_r.position = SHIN2_POS

func set_p2_style() -> void:
	_is_p2 = true
	SciFiVisual3D.apply_p2_emerald_remap(self)
	_booster_mats.clear()
	if _model:
		for m in _model.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			if mi.name.contains("CyanRing") or mi.name.contains("WingGlowStrip"):
				if mi.mesh and mi.mesh.get_surface_count() > 0:
					var sm := mi.get_active_material(0)
					if sm is StandardMaterial3D:
						_booster_mats.append(sm as StandardMaterial3D)

func apply_skin(skin_id: String, glow_id: String = VehicleSkins.DEFAULT_GLOW_ID) -> void:
	if _is_p2 or _model == null:
		return
	var skin := VehicleSkins.get_skin(skin_id)
	var glow := VehicleSkins.get_effective_glow(skin_id, glow_id)
	var tag := skin_id + "_" + glow_id
	_skin_glow = glow
	var mat_map := {
		"Titan_Armor_Crimson": VehicleSkins.get_primary_material(skin_id, glow_id, 1),
		"Titan_Alloy_Titanium": SciFiVisual3D.get_mat("skin_ti_all_%s" % skin_id, VehicleSkins.soft_albedo((skin["alloy"] as Color).lerp(Color(0.72, 0.76, 0.82), 0.35), 0.76), 0.30, 0.44),
		"Titan_Accent_Gold": SciFiVisual3D.get_mat("skin_ti_acc_%s" % skin_id, VehicleSkins.soft_albedo(skin["accent"] as Color, 0.88), 0.40, 0.48),
		"Titan_Armor_Obsidian": SciFiVisual3D.get_mat("skin_ti_obs_%s" % skin_id, skin["dark"] as Color, 0.34, 0.48),
		"Titan_Frame_Gunmetal": SciFiVisual3D.get_mat("titan_gunmetal", Color(0.33, 0.35, 0.39), 0.40, 0.44),
		"Titan_Rubber_Tire": SciFiVisual3D.get_mat("titan_tire", Color(0.17, 0.17, 0.19), 0.00, 0.22),
		"Titan_Glow_Cyan": SciFiVisual3D.get_mat("skin_ti_glow_%s" % tag, glow, 0.00, 0.80, Color(glow.r * 1.45, glow.g * 1.45, glow.b * 1.45)),
		"Titan_Glow_Amber": SciFiVisual3D.get_mat("titan_glow_amber", Color(1.00, 0.57, 0.15), 0.00, 0.80, Color(1.45, 0.62, 0.08)),
		"Titan_Glow_White": SciFiVisual3D.get_mat("titan_glow_white", Color(0.86, 0.90, 0.94), 0.00, 0.80, Color(1.05, 1.15, 1.25)),
	}
	for m in _model.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		var is_booster := mi.name.contains("CyanRing") or mi.name.contains("WingGlowStrip")
		for s in mi.mesh.get_surface_count():
			if is_booster and s == 0:
				continue
			var orig := mi.mesh.surface_get_material(s)
			if orig and mat_map.has(orig.resource_name):
				mi.set_surface_override_material(s, mat_map[orig.resource_name])
	_refresh_glow_color()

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
	_boost_timer = 0.0
	_shoot_timer = 0.0
	visible = true
	set_boost_ready(true)
	apply_unfold_pose(0.0)
	position = Vector3(0.0, ground_offset_y, 0.0)
	scale = Vector3.ONE * titan_scale
	RetroAudio.play_transform()

func trigger_double_jump_boost() -> void:
	_boost_timer = double_jump_pose_duration

func trigger_dash_pose(duration: float, dash_color: Color) -> void:
	_dash_duration = maxf(0.28, duration * 1.55)
	_dash_timer = _dash_duration
	_dash_color = dash_color
	_refresh_glow_color()

func _dash_pose_weight() -> float:
	if _dash_timer <= 0.0:
		return 0.0
	var progress := clampf(1.0 - _dash_timer / maxf(0.06, _dash_duration), 0.0, 1.0)
	return sin(progress * PI)

func set_boost_ready(ready: bool) -> void:
	_boost_ready = ready
	_refresh_glow_color()

func _refresh_glow_color() -> void:
	var surging := _boost_timer > 0.0 or _is_transforming or _dash_timer > 0.0
	var col: Color
	var eng: float
	if surging:
		if _dash_timer > 0.0:
			col = Color(_dash_color.r, _dash_color.g, _dash_color.b)
			eng = 1.55
		else:
			col = _skin_glow.lerp(Color(0.35, 0.96, 1.0), 0.35)
			eng = 1.65
	elif _boost_ready:
		col = Color(_skin_glow.r, _skin_glow.g, _skin_glow.b)
		eng = 1.45
	else:
		col = Color(_skin_glow.r * 0.35, _skin_glow.g * 0.35, _skin_glow.b * 0.35)
		eng = 0.85
	for bm in _booster_mats:
		bm.emission_enabled = true
		bm.emission = col
		bm.emission_energy_multiplier = eng

func trigger_shoot_pose(aim_dir: Vector2) -> void:
	_shoot_timer = 0.25
	if aim_dir.x > 0.05:
		_facing_dir = 1.0
	elif aim_dir.x < -0.05:
		_facing_dir = -1.0
	var horiz := maxf(0.05, absf(aim_dir.x))
	_aim_pitch_deg = clampf(rad_to_deg(atan2(aim_dir.y, horiz)), -55.0, 65.0)
	sync_facing_immediate(_facing_dir)
	if _is_transforming:
		if _pelvis:
			_pelvis.position = PELVIS2_POS
			_pelvis.quaternion = PELVIS2_ROT
		if _torso:
			_torso.position = TORSO2_POS
			_torso.quaternion = TORSO2_ROT
		if _shoulder_r:
			_shoulder_r.position = SHOULDER_R2_POS
		if _forearm_r:
			_forearm_r.position = FOREARM_R2_POS
	if _shoulder_r:
		_shoulder_r.quaternion = _u_rot(-90.0 - _aim_pitch_deg, -8.0, 0.0)
	if _forearm_r:
		_forearm_r.quaternion = Quaternion.IDENTITY

func get_muzzle_world_position() -> Vector3:
	if is_instance_valid(_muzzle_r) and _muzzle_r.is_inside_tree():
		var p := _muzzle_r.global_position
		return Vector3(p.x, p.y, 0.0)
	return global_position + Vector3(_facing_dir * 0.85, 0.90, 0.0)

func update_visual(delta: float, vx: float, _vy: float, grounded: bool, facing_dir: float, blinking_off: bool) -> void:
	_dash_timer = maxf(0.0, _dash_timer - delta)
	_facing_dir = -1.0 if facing_dir < 0.0 else 1.0
	var target_yaw := yaw_left_deg if _facing_dir < 0.0 else yaw_right_deg
	_current_yaw = lerpf(_current_yaw, target_yaw, minf(1.0, turn_speed * delta))
	position = Vector3(0.0, ground_offset_y, 0.0)
	rotation_degrees = Vector3(0.0, _current_yaw, 0.0)

	if _model:
		_model.visible = not blinking_off

	if _shoot_timer > 0.0:
		_shoot_timer = maxf(0.0, _shoot_timer - delta)
	if _boost_timer > 0.0:
		_boost_timer = maxf(0.0, _boost_timer - delta)

	var unfold_norm := 1.0
	if _is_transforming:
		_transform_timer += delta
		unfold_norm = clampf(_transform_timer / maxf(0.1, transform_duration), 0.0, 1.0)
		apply_unfold_pose(unfold_norm)
		if unfold_norm >= 1.0:
			_is_transforming = false
	else:
		_apply_static_unfolded_refs()

	_refresh_glow_color()

	var dash_weight := _dash_pose_weight()
	var surging := _boost_timer > 0.0 or _is_transforming or dash_weight > 0.01
	var speed := absf(vx)
	var limb_blend := clampf(0.45 + unfold_norm * 0.55, 0.0, 1.0) if _is_transforming else 1.0
	var t_now := Time.get_ticks_msec() * 0.001

	# Thruster jets: PilotReady (grounded idle/run), Airborne, AfterburnerSurge
	var pod_active := surging or ((_boost_ready) and (not grounded or speed > 0.35 or true))
	var calf_active := surging or (not grounded and _boost_ready)
	var jp := (1.45 if surging else (0.95 if not grounded else 0.40)) + (0.20 if surging or not grounded else 0.08) * sin(t_now * 42.0)
	var jw := 1.20 if surging else (1.0 if not grounded else 0.65)
	for j in _pod_jets:
		j.visible = pod_active and (_boost_ready or surging)
		j.scale = Vector3(jw, maxf(0.15, jp), jw)
	for j in _calf_jets:
		j.visible = calf_active
		j.scale = Vector3(jw, maxf(0.15, jp), jw)

	var surge_wave := sin(clampf(_boost_timer / maxf(0.05, double_jump_pose_duration), 0.0, 1.0) * PI) if _boost_timer > 0.0 else 0.0
	surge_wave = maxf(surge_wave, dash_weight)
	if not _is_transforming:
		var idle_flutter := sin(t_now * 3.1) * 2.5
		if _wing_l:
			_wing_l.quaternion = WING_L2_ROT * _u_rot(-12.0 * surge_wave + idle_flutter * 0.4, -15.0 * surge_wave, 20.0 * surge_wave)
		if _wing_r:
			_wing_r.quaternion = WING_R2_ROT * _u_rot(-12.0 * surge_wave + idle_flutter * 0.4, 15.0 * surge_wave, -20.0 * surge_wave)
		if _pod_l:
			_pod_l.quaternion = POD_L2_ROT * _u_rot(14.0 * surge_wave, -8.0 * surge_wave, 9.0 * surge_wave)
		if _pod_r:
			_pod_r.quaternion = POD_R2_ROT * _u_rot(14.0 * surge_wave, 8.0 * surge_wave, -9.0 * surge_wave)

	if not _is_transforming and _head:
		_head.quaternion = _u_rot(-_aim_pitch_deg * 0.45, 0.0, 0.0) if _shoot_timer > 0.0 else Quaternion.IDENTITY

	if not grounded:
		var tuck := 14.0 * surge_wave if _boost_timer > 0.0 else 0.0
		_blend_rot(_thigh_l, -34.0 - tuck, 0.0, 0.0, limb_blend)
		_blend_rot(_shin_l, 54.0 + tuck, 0.0, 0.0, limb_blend)
		_blend_rot(_thigh_r, 14.0 + tuck * 0.5, 0.0, 0.0, limb_blend)
		_blend_rot(_shin_r, 22.0 + tuck * 0.6, 0.0, 0.0, limb_blend)

		_blend_rot(_shoulder_l, -26.0 - 18.0 * surge_wave, 8.0, 0.0, limb_blend)
		_blend_rot(_forearm_l, -42.0, 0.0, 0.0, limb_blend)
		if _shoot_timer > 0.0:
			if _pelvis:
				_pelvis.position = PELVIS2_POS
				_pelvis.quaternion = PELVIS2_ROT
			if _shoulder_r: _shoulder_r.position = SHOULDER_R2_POS
			if _forearm_r: _forearm_r.position = FOREARM_R2_POS
			if _shoulder_r: _shoulder_r.quaternion = _u_rot(-90.0 - _aim_pitch_deg, -8.0, 0.0)
			if _forearm_r: _forearm_r.quaternion = Quaternion.IDENTITY
		else:
			_blend_rot(_shoulder_r, -26.0 - 18.0 * surge_wave, -8.0, 0.0, limb_blend)
			_blend_rot(_forearm_r, -42.0, 0.0, 0.0, limb_blend)
			if _pelvis and not _is_transforming:
				_pelvis.position = PELVIS2_POS
		if _torso:
			_torso.quaternion = _u_rot(10.0 + 16.0 * surge_wave, 0.0, 0.0)
		_apply_dash_pose()
		return

	if speed > 0.35:
		var gait: Dictionary = SciFiVisual3D.compute_walk_gait(delta, vx, _facing_dir, _run_phase, 1.35, 6.0, 15.0)
		_run_phase = float(gait["phase"])
		var backpedal: bool = gait["backpedal"]
		var stride_sc: float = float(gait["stride_scale"])
		var arm_sc: float = float(gait["arm_scale"])
		var s := sin(_run_phase)
		var c := cos(_run_phase)
		var torso_pitch := -3.5 if backpedal else 9.0
		var torso_yaw := s * (4.0 if backpedal else 6.0)
		var pelvis_bob := 0.06 if backpedal else 0.08

		_blend_rot(_thigh_l, s * 36.0 * stride_sc, 0.0, 0.0, limb_blend)
		_blend_rot(_thigh_r, -s * 36.0 * stride_sc, 0.0, 0.0, limb_blend)
		_blend_rot(_shin_l, maxf(0.0, -c * 44.0) * stride_sc, 0.0, 0.0, limb_blend)
		_blend_rot(_shin_r, maxf(0.0, c * 44.0) * stride_sc, 0.0, 0.0, limb_blend)

		_blend_rot(_shoulder_l, -s * 30.0 * arm_sc, 8.0, 0.0, limb_blend)
		_blend_rot(_forearm_l, -38.0, 0.0, 0.0, limb_blend)
		if _shoot_timer > 0.0:
			if _pelvis:
				_pelvis.position = PELVIS2_POS + Vector3(0.0, absf(c) * pelvis_bob, 0.0)
				_pelvis.quaternion = PELVIS2_ROT
			if _shoulder_r: _shoulder_r.position = SHOULDER_R2_POS
			if _forearm_r: _forearm_r.position = FOREARM_R2_POS
			if _shoulder_r: _shoulder_r.quaternion = _u_rot(-90.0 - _aim_pitch_deg, -8.0, 0.0)
			if _forearm_r: _forearm_r.quaternion = Quaternion.IDENTITY
		else:
			_blend_rot(_shoulder_r, s * 30.0 * arm_sc, -8.0, 0.0, limb_blend)
			_blend_rot(_forearm_r, -38.0, 0.0, 0.0, limb_blend)
			if _pelvis and not _is_transforming:
				_pelvis.position = PELVIS2_POS + Vector3(0.0, absf(c) * pelvis_bob, 0.0)
		if _torso:
			_torso.quaternion = _u_rot(torso_pitch, torso_yaw, 0.0)
	else:
		var breathe := sin(t_now * 2.4)
		_blend_rot(_thigh_l, 0.0, 0.0, 0.0, limb_blend)
		_blend_rot(_thigh_r, 0.0, 0.0, 0.0, limb_blend)
		_blend_rot(_shin_l, 0.0, 0.0, 0.0, limb_blend)
		_blend_rot(_shin_r, 0.0, 0.0, 0.0, limb_blend)
		_blend_rot(_shoulder_l, 10.0 + breathe * 2.0, 8.0, 0.0, limb_blend)
		_blend_rot(_forearm_l, -42.0, 0.0, 0.0, limb_blend)
		if _shoot_timer > 0.0:
			if _pelvis:
				_pelvis.position = PELVIS2_POS
				_pelvis.quaternion = PELVIS2_ROT
			if _shoulder_r: _shoulder_r.position = SHOULDER_R2_POS
			if _forearm_r: _forearm_r.position = FOREARM_R2_POS
			if _shoulder_r: _shoulder_r.quaternion = _u_rot(-90.0 - _aim_pitch_deg, -8.0, 0.0)
			if _forearm_r: _forearm_r.quaternion = Quaternion.IDENTITY
		else:
			_blend_rot(_shoulder_r, 10.0 + breathe * 2.0, -8.0, 0.0, limb_blend)
			_blend_rot(_forearm_r, -42.0, 0.0, 0.0, limb_blend)
			if _pelvis and not _is_transforming:
				_pelvis.position = PELVIS2_POS
		if _torso:
			_torso.quaternion = _u_rot(breathe * 2.0, 0.0, 0.0)
	_apply_dash_pose()

func _apply_dash_pose() -> void:
	var weight := _dash_pose_weight()
	if weight <= 0.01:
		return
	# Titan's dash is a heavy shoulder ram: one fist drives through while the other
	# guards the core, with both legs and booster pods braced for impact.
	_blend_rot(_shoulder_l, 22.0, 10.0, 0.0, weight)
	_blend_rot(_forearm_l, -70.0, 0.0, 0.0, weight)
	_blend_rot(_shoulder_r, -100.0, -8.0, 0.0, weight)
	_blend_rot(_forearm_r, -58.0, 0.0, 0.0, weight)
	_blend_rot(_thigh_l, -50.0, 0.0, 0.0, weight)
	_blend_rot(_shin_l, 64.0, 0.0, 0.0, weight)
	_blend_rot(_thigh_r, 25.0, 0.0, 0.0, weight)
	_blend_rot(_shin_r, 34.0, 0.0, 0.0, weight)
	if _torso:
		_torso.quaternion = _torso.quaternion.slerp(_u_rot(25.0, 0.0, 0.0), weight)
	if _pod_l:
		var target_l := POD_L2_ROT * _u_rot(20.0, -8.0, 8.0)
		_pod_l.quaternion = _pod_l.quaternion.slerp(target_l, weight)
	if _pod_r:
		var target_r := POD_R2_ROT * _u_rot(20.0, 8.0, -8.0)
		_pod_r.quaternion = _pod_r.quaternion.slerp(target_r, weight)
