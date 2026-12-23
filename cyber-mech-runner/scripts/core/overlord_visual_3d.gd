class_name OverlordVisual3D
extends Node3D

var overlord_scale: float = 0.84
var ground_offset_y: float = -0.80
var yaw_right_deg: float = 80.0
var yaw_left_deg: float = -80.0
var turn_speed: float = 12.0
var transform_duration: float = 0.95
var double_jump_pose_duration: float = 0.42

var _model: Node3D
var _pelvis: Node3D
var _torso: Node3D
var _head: Node3D
var _reactor_core: Node3D
var _backpack: Node3D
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
var _muzzle_l: Node3D
var _muzzle_r: Node3D

var _pod_jets: Array[Node3D] = []
var _calf_jets: Array[Node3D] = []
var _booster_mats: Array[StandardMaterial3D] = []

var _pelvis_rest_pos := Vector3(0.0, 1.54, 0.0)
var _head_rest_pos := Vector3(0.0, 1.02, 0.06)
var _torso_rest_rot := Quaternion.IDENTITY
var _head_rest_rot := Quaternion.IDENTITY
var _wing_l_rest_rot := Quaternion.IDENTITY
var _wing_r_rest_rot := Quaternion.IDENTITY
var _pod_l_rest_rot := Quaternion.IDENTITY
var _pod_r_rest_rot := Quaternion.IDENTITY
var _thigh_l_rest_rot := Quaternion.IDENTITY
var _thigh_r_rest_rot := Quaternion.IDENTITY
var _shin_l_rest_rot := Quaternion.IDENTITY
var _shin_r_rest_rot := Quaternion.IDENTITY
var _foot_l_rest_rot := Quaternion.IDENTITY
var _foot_r_rest_rot := Quaternion.IDENTITY
var _thigh_l_yz := Vector2.ZERO
var _thigh_r_yz := Vector2.ZERO
var _shoulder_l_yz := Vector2.ZERO
var _shoulder_r_yz := Vector2.ZERO

var _facing_dir: float = 1.0
var _current_yaw: float = 80.0
var _is_p2: bool = false
var _skin_glow: Color = Color(0.14, 0.92, 1.00)
var _is_transforming: bool = false
var _transform_timer: float = 0.0
var _run_phase: float = 0.0
var _shoot_timer: float = 0.0
var _aim_pitch_deg: float = 0.0
var _use_left_cannon: bool = false
var _boost_timer: float = 0.0
var _boost_ready: bool = true
var _dash_timer: float = 0.0
var _dash_duration: float = 0.18
var _dash_color: Color = Color(0.28, 0.96, 1.0)

static func _u_rot(ex: float, ey: float, ez: float) -> Quaternion:
	var uq := Basis.from_euler(Vector3(deg_to_rad(ex), deg_to_rad(ey), deg_to_rad(ez)), EULER_ORDER_YXZ).get_rotation_quaternion()
	return Quaternion(uq.x, -uq.z, uq.y, uq.w)

static func _get_u_yz(gq: Quaternion) -> Vector2:
	var uq := Quaternion(gq.x, gq.z, -gq.y, gq.w)
	var ue := Basis(uq).get_euler(EULER_ORDER_YXZ)
	return Vector2(rad_to_deg(ue.y), rad_to_deg(ue.z))

static func _blend_rot(node: Node3D, ex: float, ey: float, ez: float, weight: float) -> void:
	if node == null:
		return
	var target := _u_rot(ex, ey, ez)
	node.quaternion = target if weight >= 0.999 else node.quaternion.slerp(target, weight)

func _ready() -> void:
	position = Vector3(0.0, ground_offset_y, 0.0)
	scale = Vector3.ONE * overlord_scale
	_model = SciFiVisual3D.instantiate_model("OmegaOverlordMech")
	if _model:
		add_child(_model)
		_pelvis = _model.find_child("OL_Pelvis", true, false) as Node3D
		if _pelvis:
			_torso = _pelvis.find_child("OL_Torso", true, false) as Node3D
			_thigh_l = _pelvis.find_child("OL_Thigh_L", true, false) as Node3D
			_thigh_r = _pelvis.find_child("OL_Thigh_R", true, false) as Node3D
			_shin_l = _pelvis.find_child("OL_Shin_L", true, false) as Node3D
			_shin_r = _pelvis.find_child("OL_Shin_R", true, false) as Node3D
			_foot_l = _pelvis.find_child("OL_Foot_L", true, false) as Node3D
			_foot_r = _pelvis.find_child("OL_Foot_R", true, false) as Node3D
		if _torso:
			_head = _torso.find_child("OL_Head", true, false) as Node3D
			_reactor_core = _torso.find_child("OL_ReactorCore", true, false) as Node3D
			_backpack = _torso.find_child("OL_Backpack", true, false) as Node3D
			if _backpack:
				_pod_l = _backpack.find_child("OL_BoosterPod_L", true, false) as Node3D
				_pod_r = _backpack.find_child("OL_BoosterPod_R", true, false) as Node3D
				_wing_l = _backpack.find_child("OL_Wing_L", true, false) as Node3D
				_wing_r = _backpack.find_child("OL_Wing_R", true, false) as Node3D
			_shoulder_l = _torso.find_child("OL_Shoulder_L", true, false) as Node3D
			_shoulder_r = _torso.find_child("OL_Shoulder_R", true, false) as Node3D
			_forearm_l = _torso.find_child("OL_Forearm_L", true, false) as Node3D
			_forearm_r = _torso.find_child("OL_Forearm_R", true, false) as Node3D

		_cache_rest_transforms()
		_apply_unity_materials()

		# Pod nozzles: attach directly to OL_MainNozzle_* children like Unity OverlordVisual3D
		var pod_nozzle_names := ["OL_MainNozzle_L_In", "OL_MainNozzle_L_Out", "OL_MainNozzle_R_In", "OL_MainNozzle_R_Out"]
		for n_name in pod_nozzle_names:
			var np := (_backpack.find_child(n_name, true, false) as Node3D) if _backpack else null
			var parent_node: Node3D = np if np else (_torso if _torso else self)
			var jet := SciFiVisual3D.create_jet_thruster(parent_node, "OverlordPodJet_" + n_name, Color(0.14, 0.88, 1.0), 0.78, 0.09)
			jet.position = Vector3(0.0, -0.09, 0.0)
			_pod_jets.append(jet)

		for pair in [[_shin_l, "OL_CalfThruster_L"], [_shin_r, "OL_CalfThruster_R"]]:
			var shin_n: Node3D = pair[0]
			var c_name: String = pair[1]
			var cp := (shin_n.find_child(c_name, true, false) as Node3D) if shin_n else null
			var parent_node: Node3D = cp if cp else (shin_n if shin_n else self)
			var cj := SciFiVisual3D.create_jet_thruster(parent_node, "OverlordCalfJet_" + c_name, Color(0.14, 0.88, 1.0), 0.65, 0.08)
			cj.position = Vector3(0.0, -0.09, 0.0)
			_calf_jets.append(cj)

		_muzzle_l = _create_muzzle(_forearm_l, "OL_CannonTipGlow_L_Top", "OverlordMuzzle_L", Vector3(0.24, -0.96, -0.02))
		_muzzle_r = _create_muzzle(_forearm_r, "OL_CannonTipGlow_R_Top", "OverlordMuzzle_R", Vector3(-0.24, -0.96, -0.02))

		_collect_booster_mats()

	sync_facing_immediate(1.0)
	set_boost_ready(true)

func _create_muzzle(forearm: Node3D, tip_name: String, m_name: String, fallback_pos: Vector3) -> Node3D:
	if forearm == null:
		return null
	var tip := forearm.find_child(tip_name, true, false) as Node3D
	var anchor := Node3D.new()
	anchor.name = m_name
	if tip:
		anchor.position = Vector3(0.0, -0.06, 0.0)
		tip.add_child(anchor)
	else:
		anchor.position = fallback_pos
		forearm.add_child(anchor)
	return anchor

func _cache_rest_transforms() -> void:
	_pelvis_rest_pos = _pelvis.position if _pelvis else Vector3(0.0, 1.55, 0.0)
	_head_rest_pos = _head.position if _head else Vector3(0.0, 1.02, 0.06)
	_torso_rest_rot = _torso.quaternion.normalized() if _torso else Quaternion.IDENTITY
	_head_rest_rot = _head.quaternion.normalized() if _head else Quaternion.IDENTITY
	_wing_l_rest_rot = _wing_l.quaternion.normalized() if _wing_l else Quaternion.IDENTITY
	_wing_r_rest_rot = _wing_r.quaternion.normalized() if _wing_r else Quaternion.IDENTITY
	_pod_l_rest_rot = _pod_l.quaternion.normalized() if _pod_l else Quaternion.IDENTITY
	_pod_r_rest_rot = _pod_r.quaternion.normalized() if _pod_r else Quaternion.IDENTITY
	_thigh_l_rest_rot = _thigh_l.quaternion.normalized() if _thigh_l else Quaternion.IDENTITY
	_thigh_r_rest_rot = _thigh_r.quaternion.normalized() if _thigh_r else Quaternion.IDENTITY
	_shin_l_rest_rot = _shin_l.quaternion.normalized() if _shin_l else Quaternion.IDENTITY
	_shin_r_rest_rot = _shin_r.quaternion.normalized() if _shin_r else Quaternion.IDENTITY
	_foot_l_rest_rot = _foot_l.quaternion.normalized() if _foot_l else Quaternion.IDENTITY
	_foot_r_rest_rot = _foot_r.quaternion.normalized() if _foot_r else Quaternion.IDENTITY

	if _thigh_l: _thigh_l_yz = _get_u_yz(_thigh_l_rest_rot)
	if _thigh_r: _thigh_r_yz = _get_u_yz(_thigh_r_rest_rot)
	if _shoulder_l: _shoulder_l_yz = _get_u_yz(_shoulder_l.quaternion)
	if _shoulder_r: _shoulder_r_yz = _get_u_yz(_shoulder_r.quaternion)

func _apply_unity_materials() -> void:
	if _model == null:
		return
	var mat_map := {
		"Overlord_Armor_Crimson": SciFiVisual3D.get_mat("ol_crimson", Color(0.89, 0.21, 0.25), 0.26, 0.46),
		"Overlord_Alloy_Titanium": SciFiVisual3D.get_mat("ol_titanium", Color(0.72, 0.75, 0.80), 0.30, 0.44),
		"Overlord_Accent_Gold": SciFiVisual3D.get_mat("ol_gold", Color(0.90, 0.70, 0.26), 0.40, 0.48),
		"Overlord_Armor_Obsidian": SciFiVisual3D.get_mat("ol_obsidian", Color(0.34, 0.38, 0.48), 0.34, 0.48),
		"Overlord_Frame_Gunmetal": SciFiVisual3D.get_mat("ol_gunmetal", Color(0.32, 0.34, 0.39), 0.40, 0.44),
		"Overlord_Glow_Cyan": SciFiVisual3D.get_mat("ol_glow_cyan", Color(0.14, 0.92, 1.00), 0.00, 0.80, Color(0.06, 1.25, 1.45)),
		"Overlord_Glow_Amber": SciFiVisual3D.get_mat("ol_glow_amber", Color(1.00, 0.58, 0.14), 0.00, 0.80, Color(1.45, 0.62, 0.06)),
		"Overlord_Glow_Ring": SciFiVisual3D.get_mat("ol_glow_ring", Color(0.14, 0.92, 1.00), 0.00, 0.80, Color(0.06, 1.25, 1.45)),
	}
	for m in _model.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var orig := mi.mesh.surface_get_material(s)
			if orig and mat_map.has(orig.resource_name):
				mi.set_surface_override_material(s, mat_map[orig.resource_name])

func _collect_booster_mats() -> void:
	_booster_mats.clear()
	if _model == null:
		return
	for m in _model.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.name.begins_with("OL_WingGlow_") or mi.name.contains("_GlowRing"):
			if mi.mesh and mi.mesh.get_surface_count() > 0:
				var sm := mi.get_active_material(0)
				if sm is StandardMaterial3D:
					var dup := sm.duplicate() as StandardMaterial3D
					mi.set_surface_override_material(0, dup)
					_booster_mats.append(dup)

func set_p2_style() -> void:
	_is_p2 = true
	SciFiVisual3D.apply_p2_emerald_remap(self)
	_booster_mats.clear()
	if _model:
		for m in _model.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			if mi.name.begins_with("OL_WingGlow_") or mi.name.contains("_GlowRing"):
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
		"Overlord_Armor_Crimson": VehicleSkins.get_primary_material(skin_id, glow_id, 1),
		"Overlord_Alloy_Titanium": SciFiVisual3D.get_mat("skin_ol_all_%s" % skin_id, VehicleSkins.soft_albedo((skin["alloy"] as Color).lerp(Color(0.72, 0.76, 0.82), 0.35), 0.76), 0.30, 0.44),
		"Overlord_Accent_Gold": SciFiVisual3D.get_mat("skin_ol_acc_%s" % skin_id, VehicleSkins.soft_albedo(skin["accent"] as Color, 0.88), 0.40, 0.48),
		"Overlord_Armor_Obsidian": SciFiVisual3D.get_mat("skin_ol_obs_%s" % skin_id, skin["dark"] as Color, 0.34, 0.48),
		"Overlord_Frame_Gunmetal": SciFiVisual3D.get_mat("ol_gunmetal", Color(0.32, 0.34, 0.39), 0.40, 0.44),
		"Overlord_Glow_Cyan": SciFiVisual3D.get_mat("skin_ol_glow_%s" % tag, glow, 0.00, 0.80, Color(glow.r * 1.45, glow.g * 1.45, glow.b * 1.45)),
		"Overlord_Glow_Amber": SciFiVisual3D.get_mat("ol_glow_amber", Color(1.00, 0.58, 0.14), 0.00, 0.80, Color(1.45, 0.62, 0.06)),
		"Overlord_Glow_Ring": SciFiVisual3D.get_mat("skin_ol_ring_%s" % tag, glow, 0.00, 0.80, Color(glow.r * 1.45, glow.g * 1.45, glow.b * 1.45)),
	}
	for m in _model.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		var is_booster := mi.name.begins_with("OL_WingGlow_") or mi.name.contains("_GlowRing")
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
	_apply_unfold_pose(0.0)
	position = Vector3(0.0, ground_offset_y, 0.0)
	scale = Vector3.ONE * overlord_scale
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
	_use_left_cannon = not _use_left_cannon
	if aim_dir.x > 0.05:
		_facing_dir = 1.0
	elif aim_dir.x < -0.05:
		_facing_dir = -1.0
	var horiz := maxf(0.05, absf(aim_dir.x))
	_aim_pitch_deg = clampf(rad_to_deg(atan2(aim_dir.y, horiz)), -55.0, 65.0)
	sync_facing_immediate(_facing_dir)
	if _is_transforming:
		if _pelvis:
			_pelvis.position = _pelvis_rest_pos
			_pelvis.quaternion = _u_rot(-3.0, 0.0, 0.0)
		if _torso:
			_torso.quaternion = _torso_rest_rot
	_apply_aim_pose()

func _apply_aim_pose() -> void:
	var aim_x := -90.0 - _aim_pitch_deg
	if _use_left_cannon:
		if _shoulder_l: _shoulder_l.quaternion = _u_rot(aim_x, _shoulder_l_yz.x, _shoulder_l_yz.y)
		if _forearm_l: _forearm_l.quaternion = Quaternion.IDENTITY
	else:
		if _shoulder_r: _shoulder_r.quaternion = _u_rot(aim_x, _shoulder_r_yz.x, _shoulder_r_yz.y)
		if _forearm_r: _forearm_r.quaternion = Quaternion.IDENTITY

func get_muzzle_world_position() -> Vector3:
	var m := _muzzle_l if _use_left_cannon else _muzzle_r
	if is_instance_valid(m) and m.is_inside_tree():
		var p := m.global_position
		return Vector3(p.x, p.y, 0.0)
	return global_position + Vector3(_facing_dir * 0.95, 0.95, 0.0)

func _apply_unfold_pose(norm: float) -> void:
	var e := Ease.out_cubic(clampf(norm, 0.0, 1.0))
	var upright_e := Ease.out_cubic(clampf(norm * 2.4, 0.0, 1.0))
	if _pelvis:
		_pelvis.position = (_pelvis_rest_pos - Vector3(0.0, 0.36, 0.0)).lerp(_pelvis_rest_pos, upright_e)
		_pelvis.quaternion = _u_rot(-16.0, 0.0, 0.0).slerp(_u_rot(-3.0, 0.0, 0.0), upright_e)
	if _torso:
		_torso.quaternion = _u_rot(14.0, 0.0, 0.0).slerp(_torso_rest_rot, upright_e)
	if _head:
		_head.position = (_head_rest_pos - Vector3(0.0, 0.25, 0.0)).lerp(_head_rest_pos, e)
		_head.scale = (Vector3.ONE * 0.25).lerp(Vector3.ONE, e)
	if _wing_l:
		_wing_l.quaternion = (_wing_l_rest_rot * _u_rot(28.0, -30.0, -20.0)).slerp(_wing_l_rest_rot, e)
	if _wing_r:
		_wing_r.quaternion = (_wing_r_rest_rot * _u_rot(28.0, 30.0, 20.0)).slerp(_wing_r_rest_rot, e)
	if _pod_l:
		_pod_l.quaternion = (_pod_l_rest_rot * _u_rot(-18.0, 0.0, 0.0)).slerp(_pod_l_rest_rot, e)
	if _pod_r:
		_pod_r.quaternion = (_pod_r_rest_rot * _u_rot(-18.0, 0.0, 0.0)).slerp(_pod_r_rest_rot, e)
	if _thigh_l:
		_thigh_l.quaternion = _u_rot(-30.0, _thigh_l_yz.x, _thigh_l_yz.y).slerp(_thigh_l_rest_rot, upright_e)
	if _thigh_r:
		_thigh_r.quaternion = _u_rot(-30.0, _thigh_r_yz.x, _thigh_r_yz.y).slerp(_thigh_r_rest_rot, upright_e)
	if _shin_l:
		_shin_l.quaternion = _u_rot(45.0, 0.0, 0.0).slerp(_shin_l_rest_rot, upright_e)
	if _shin_r:
		_shin_r.quaternion = _u_rot(45.0, 0.0, 0.0).slerp(_shin_r_rest_rot, upright_e)
	if _foot_l:
		_foot_l.quaternion = _u_rot(-15.0, 0.0, 0.0).slerp(_foot_l_rest_rot, upright_e)
	if _foot_r:
		_foot_r.quaternion = _u_rot(-15.0, 0.0, 0.0).slerp(_foot_r_rest_rot, upright_e)
	if _shoulder_l: _shoulder_l.quaternion = _u_rot(lerpf(32.0, 10.0, e), _shoulder_l_yz.x, _shoulder_l_yz.y)
	if _shoulder_r: _shoulder_r.quaternion = _u_rot(lerpf(32.0, 10.0, e), _shoulder_r_yz.x, _shoulder_r_yz.y)
	if _forearm_l: _forearm_l.quaternion = _u_rot(lerpf(-20.0, -58.0, e), 0.0, 0.0)
	if _forearm_r: _forearm_r.quaternion = _u_rot(lerpf(-20.0, -58.0, e), 0.0, 0.0)

func update_visual(delta: float, vx: float, _vy: float, grounded: bool, facing_dir: float, blinking_off: bool) -> void:
	_dash_timer = maxf(0.0, _dash_timer - delta)
	_facing_dir = -1.0 if facing_dir < 0.0 else 1.0
	var target_yaw := yaw_left_deg if _facing_dir < 0.0 else yaw_right_deg
	_current_yaw = lerpf(_current_yaw, target_yaw, minf(1.0, turn_speed * delta))
	position = Vector3(0.0, ground_offset_y, 0.0)
	rotation_degrees = Vector3(0.0, _current_yaw, 0.0)

	if _model:
		_model.visible = not blinking_off

	if _boost_timer > 0.0:
		_boost_timer = maxf(0.0, _boost_timer - delta)
	if _shoot_timer > 0.0:
		_shoot_timer = maxf(0.0, _shoot_timer - delta)

	var t_now := Time.get_ticks_msec() * 0.001
	var unfold_norm := 1.0
	if _is_transforming:
		_transform_timer += delta
		unfold_norm = clampf(_transform_timer / maxf(0.1, transform_duration), 0.0, 1.0)
		_apply_unfold_pose(unfold_norm)
		if unfold_norm >= 1.0:
			_is_transforming = false
	else:
		if _head:
			_head.position = _head_rest_pos
			_head.scale = Vector3.ONE
		if _pelvis:
			_pelvis.quaternion = _u_rot(-3.0, 0.0, 0.0)
		if _foot_l: _foot_l.quaternion = _foot_l_rest_rot
		if _foot_r: _foot_r.quaternion = _foot_r_rest_rot

	_refresh_glow_color()

	if _reactor_core:
		var pulse := 1.0 + 0.05 * sin(t_now * 7.0)
		_reactor_core.scale = Vector3.ONE * pulse

	var dash_weight := _dash_pose_weight()
	var surging := _boost_timer > 0.0 or _is_transforming or dash_weight > 0.01
	var speed := absf(vx)
	var limb_blend := clampf(0.45 + unfold_norm * 0.55, 0.0, 1.0) if _is_transforming else 1.0

	# Thruster jets (PilotReady on ground when _boost_ready, Airborne, AfterburnerSurge)
	var pod_on := surging or _boost_ready
	var calf_on := surging or (not grounded and _boost_ready)
	var jp := (1.50 if surging else (0.98 if not grounded else 0.42)) + (0.22 if surging or not grounded else 0.08) * sin(t_now * 42.0)
	var jw := 1.22 if surging else (1.0 if not grounded else 0.65)
	for j in _pod_jets:
		j.visible = pod_on
		j.scale = Vector3(jw, maxf(0.15, jp), jw)
	for j in _calf_jets:
		j.visible = calf_on
		j.scale = Vector3(jw, maxf(0.15, jp), jw)

	var surge_wave := sin(clampf(_boost_timer / maxf(0.05, double_jump_pose_duration), 0.0, 1.0) * PI) if _boost_timer > 0.0 else 0.0
	surge_wave = maxf(surge_wave, dash_weight)
	if not _is_transforming:
		var idle_flutter := sin(t_now * 3.1) * 2.5
		if _wing_l:
			_wing_l.quaternion = _wing_l_rest_rot * _u_rot(-12.0 * surge_wave + idle_flutter * 0.4, -15.0 * surge_wave, 18.0 * surge_wave)
		if _wing_r:
			_wing_r.quaternion = _wing_r_rest_rot * _u_rot(-12.0 * surge_wave + idle_flutter * 0.4, 15.0 * surge_wave, -18.0 * surge_wave)
		if _pod_l:
			_pod_l.quaternion = _pod_l_rest_rot * _u_rot(14.0 * surge_wave, -8.0 * surge_wave, 8.0 * surge_wave)
		if _pod_r:
			_pod_r.quaternion = _pod_r_rest_rot * _u_rot(14.0 * surge_wave, 8.0 * surge_wave, -8.0 * surge_wave)

	var shooting := _shoot_timer > 0.0
	if not _is_transforming and _head:
		_head.quaternion = _head_rest_rot * _u_rot(-_aim_pitch_deg * 0.45, 0.0, 0.0) if shooting else _head_rest_rot
	if not grounded:
		var tuck := 14.0 * surge_wave if _boost_timer > 0.0 else 0.0
		_blend_rot(_thigh_l, -32.0 - tuck, _thigh_l_yz.x, _thigh_l_yz.y, limb_blend)
		_blend_rot(_shin_l, 50.0 + tuck, 0.0, 0.0, limb_blend)
		_blend_rot(_thigh_r, 14.0 + tuck * 0.5, _thigh_r_yz.x, _thigh_r_yz.y, limb_blend)
		_blend_rot(_shin_r, 20.0 + tuck * 0.6, 0.0, 0.0, limb_blend)
		_blend_rot(_shoulder_l, -20.0 - 16.0 * surge_wave, _shoulder_l_yz.x, _shoulder_l_yz.y, limb_blend)
		_blend_rot(_shoulder_r, -20.0 - 16.0 * surge_wave, _shoulder_r_yz.x, _shoulder_r_yz.y, limb_blend)
		_blend_rot(_forearm_l, -52.0, 0.0, 0.0, limb_blend)
		_blend_rot(_forearm_r, -52.0, 0.0, 0.0, limb_blend)
		if shooting:
			if _pelvis:
				_pelvis.position = _pelvis_rest_pos
				_pelvis.quaternion = _u_rot(-3.0, 0.0, 0.0)
			_apply_aim_pose()
		elif _pelvis and not _is_transforming:
			_pelvis.position = _pelvis_rest_pos
		if _torso: _torso.quaternion = _torso_rest_rot * _u_rot(10.0 + 14.0 * surge_wave, 0.0, 0.0)
		_apply_dash_pose()
		return

	if speed > 0.35:
		var gait: Dictionary = SciFiVisual3D.compute_walk_gait(delta, vx, _facing_dir, _run_phase, 1.25, 5.5, 14.0)
		_run_phase = float(gait["phase"])
		var backpedal: bool = gait["backpedal"]
		var stride_sc: float = float(gait["stride_scale"])
		var arm_sc: float = float(gait["arm_scale"])
		var s := sin(_run_phase)
		var c := cos(_run_phase)
		var torso_pitch := -3.5 if backpedal else 8.0
		var torso_yaw := s * (3.5 if backpedal else 5.0)
		var pelvis_bob := 0.045 if backpedal else 0.06
		_blend_rot(_thigh_l, s * 34.0 * stride_sc, _thigh_l_yz.x, _thigh_l_yz.y, limb_blend)
		_blend_rot(_thigh_r, -s * 34.0 * stride_sc, _thigh_r_yz.x, _thigh_r_yz.y, limb_blend)
		_blend_rot(_shin_l, maxf(0.0, -c * 42.0) * stride_sc, 0.0, 0.0, limb_blend)
		_blend_rot(_shin_r, maxf(0.0, c * 42.0) * stride_sc, 0.0, 0.0, limb_blend)
		_blend_rot(_shoulder_l, -s * 26.0 * arm_sc, _shoulder_l_yz.x, _shoulder_l_yz.y, limb_blend)
		_blend_rot(_shoulder_r, s * 26.0 * arm_sc, _shoulder_r_yz.x, _shoulder_r_yz.y, limb_blend)
		_blend_rot(_forearm_l, -50.0, 0.0, 0.0, limb_blend)
		_blend_rot(_forearm_r, -50.0, 0.0, 0.0, limb_blend)
		if shooting:
			if _pelvis:
				_pelvis.position = _pelvis_rest_pos + Vector3(0.0, absf(c) * pelvis_bob, 0.0)
				_pelvis.quaternion = _u_rot(-3.0, 0.0, 0.0)
			_apply_aim_pose()
		elif _pelvis and not _is_transforming:
			_pelvis.position = _pelvis_rest_pos + Vector3(0.0, absf(c) * pelvis_bob, 0.0)
		if _torso: _torso.quaternion = _torso_rest_rot * _u_rot(torso_pitch, torso_yaw, 0.0)
	else:
		var breathe := sin(t_now * 2.2)
		if _thigh_l: _thigh_l.quaternion = _thigh_l_rest_rot if limb_blend >= 0.999 else _thigh_l.quaternion.slerp(_thigh_l_rest_rot, limb_blend)
		if _thigh_r: _thigh_r.quaternion = _thigh_r_rest_rot if limb_blend >= 0.999 else _thigh_r.quaternion.slerp(_thigh_r_rest_rot, limb_blend)
		if _shin_l: _shin_l.quaternion = _shin_l_rest_rot if limb_blend >= 0.999 else _shin_l.quaternion.slerp(_shin_l_rest_rot, limb_blend)
		if _shin_r: _shin_r.quaternion = _shin_r_rest_rot if limb_blend >= 0.999 else _shin_r.quaternion.slerp(_shin_r_rest_rot, limb_blend)
		_blend_rot(_shoulder_l, 10.0 + breathe * 2.0, _shoulder_l_yz.x, _shoulder_l_yz.y, limb_blend)
		_blend_rot(_shoulder_r, 10.0 + breathe * 2.0, _shoulder_r_yz.x, _shoulder_r_yz.y, limb_blend)
		_blend_rot(_forearm_l, -58.0, 0.0, 0.0, limb_blend)
		_blend_rot(_forearm_r, -58.0, 0.0, 0.0, limb_blend)
		if shooting:
			if _pelvis:
				_pelvis.position = _pelvis_rest_pos
				_pelvis.quaternion = _u_rot(-3.0, 0.0, 0.0)
			_apply_aim_pose()
		elif _pelvis and not _is_transforming:
			_pelvis.position = _pelvis_rest_pos
		if _torso: _torso.quaternion = _torso_rest_rot * _u_rot(breathe * 2.0, 0.0, 0.0)
	_apply_dash_pose()

func _apply_dash_pose() -> void:
	var weight := _dash_pose_weight()
	if weight <= 0.01:
		return
	# Overlord uses a full-body dual-cannon ram: both arms sweep forward as the
	# wings and booster pods brace outward around a brief reactor surge.
	_blend_rot(_shoulder_l, -82.0, -12.0, -8.0, weight)
	_blend_rot(_forearm_l, -48.0, 0.0, 0.0, weight)
	_blend_rot(_shoulder_r, -82.0, 12.0, 8.0, weight)
	_blend_rot(_forearm_r, -48.0, 0.0, 0.0, weight)
	_blend_rot(_thigh_l, -46.0, _thigh_l_yz.x, _thigh_l_yz.y, weight)
	_blend_rot(_shin_l, 62.0, 0.0, 0.0, weight)
	_blend_rot(_thigh_r, 22.0, _thigh_r_yz.x, _thigh_r_yz.y, weight)
	_blend_rot(_shin_r, 34.0, 0.0, 0.0, weight)
	if _torso:
		_torso.quaternion = _torso.quaternion.slerp(_torso_rest_rot * _u_rot(22.0, 0.0, 0.0), weight)
	if _wing_l:
		var target_l := _wing_l_rest_rot * _u_rot(-20.0, -22.0, -12.0)
		_wing_l.quaternion = _wing_l.quaternion.slerp(target_l, weight)
	if _wing_r:
		var target_r := _wing_r_rest_rot * _u_rot(-20.0, 22.0, 12.0)
		_wing_r.quaternion = _wing_r.quaternion.slerp(target_r, weight)
	if _pod_l:
		var target_pod_l := _pod_l_rest_rot * _u_rot(22.0, -10.0, 8.0)
		_pod_l.quaternion = _pod_l.quaternion.slerp(target_pod_l, weight)
	if _pod_r:
		var target_pod_r := _pod_r_rest_rot * _u_rot(22.0, 10.0, -8.0)
		_pod_r.quaternion = _pod_r.quaternion.slerp(target_pod_r, weight)
	if _reactor_core:
		_reactor_core.scale = Vector3.ONE * (1.0 + 0.16 * weight)
