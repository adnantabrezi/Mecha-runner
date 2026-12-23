class_name CarVisual3D
extends Node3D

var car_scale: float = 0.40
var yaw_right_deg: float = 84.0
var yaw_left_deg: float = -84.0
var turn_speed: float = 12.0
var wheel_radius: float = 0.33
var max_pitch_deg: float = 18.0
var pitch_speed: float = 10.0

var _sports_root: Node3D
var _super_root: Node3D
var _wheels_sports: Array[Node3D] = []
var _wheels_super: Array[Node3D] = []
var _sports_roof_gun: Node3D
var _sports_gun_barrel: Node3D
var _sports_muzzle: Node3D
var _super_roof_gun: Node3D
var _super_gun_barrel: Node3D
var _super_muzzle: Node3D
var _super_barrel_rest_pos := Vector3(0.0, 0.14, 0.58)
var _exhaust_l: Node3D
var _exhaust_r: Node3D
var _jump_jet_l: Node3D
var _jump_jet_r: Node3D

var _sc_body_gold_mat: Material
var _sc_body_overdrive_mat: Material
var _sc_body_gold_slots: Array = [] # [[MeshInstance3D, surface_idx], ...]

var _is_super_car: bool = false
var _car_stage: int = 1
var _is_armed: bool = false
var _overdrive_gun: bool = false
var _facing_dir: float = 1.0
var _current_yaw: float = 84.0
var _current_pitch: float = 0.0
var _wheel_angle: float = 0.0
var _was_grounded: bool = true
var _land_bounce: float = 0.0
var _recoil_timer: float = 0.0
var _aim_hold_timer: float = 0.0
var _aim_pitch_deg: float = 0.0
var _is_p2: bool = false
var _dash_timer: float = 0.0
var _dash_duration: float = 0.18
var _dash_stage: int = 1

func _ready() -> void:
	position = Vector3(0.0, -0.36, 0.0)
	scale = Vector3.ONE * car_scale

	_sports_root = SciFiVisual3D.instantiate_model("SportsCar")
	if _sports_root:
		add_child(_sports_root)
		_apply_sports_car_materials(_sports_root)
		for n in ["Car_Wheel_FL", "Car_Wheel_FR", "Car_Wheel_RL", "Car_Wheel_RR"]:
			var w := _sports_root.find_child(n, true, false) as Node3D
			if w:
				_wheels_sports.append(w)

	_create_sports_roof_gun()
	_init_super_car()
	_create_thrusters()
	sync_facing_immediate(1.0)
	set_car_stage(1)

func _apply_sports_car_materials(root: Node3D) -> void:
	var mat_map := {
		"Car_Paint_Red": SciFiVisual3D.get_mat("car_paint_red", Color(0.84, 0.14, 0.17), 0.35, 0.58),
		"Car_Alloy_Silver": SciFiVisual3D.get_mat("car_alloy_silver", Color(0.74, 0.77, 0.80), 0.45, 0.54),
		"Car_Chrome": SciFiVisual3D.get_mat("car_chrome", Color(0.76, 0.79, 0.84), 0.55, 0.60),
		"Car_Glass_Tinted": SciFiVisual3D.get_mat("car_glass_tinted", Color(0.14, 0.22, 0.30), 0.20, 0.78),
		"Car_Trim_Dark": SciFiVisual3D.get_mat("car_trim_dark", Color(0.20, 0.22, 0.26), 0.15, 0.38),
		"Car_Tire_Rubber": SciFiVisual3D.get_mat("car_tire_rubber", Color(0.15, 0.16, 0.18), 0.00, 0.20),
		"Car_Brake_Caliper": SciFiVisual3D.get_mat("car_caliper", Color(0.88, 0.16, 0.12), 0.30, 0.52),
		"Car_Headlight": SciFiVisual3D.get_mat("car_headlight", Color(0.92, 0.96, 1.0), 0.0, 0.84, Color(1.45, 1.52, 1.65)),
		"Car_Taillight": SciFiVisual3D.get_mat("car_taillight", Color(0.96, 0.10, 0.10), 0.0, 0.82, Color(1.45, 0.12, 0.08)),
	}
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var orig := mi.mesh.surface_get_material(s)
			if orig and mat_map.has(orig.resource_name):
				mi.set_surface_override_material(s, mat_map[orig.resource_name])

func _create_sports_roof_gun() -> void:
	_sports_roof_gun = Node3D.new()
	_sports_roof_gun.name = "CarRoofGun"
	_sports_roof_gun.position = Vector3(0.0, 1.44, -0.18)
	add_child(_sports_roof_gun)

	var mount_mat := SciFiVisual3D.get_mat("car_gun_mount", Color(0.18, 0.20, 0.25), 0.55, 0.60)
	var barrel_mat := SciFiVisual3D.get_mat("car_gun_barrel", Color(0.78, 0.82, 0.89), 0.65, 0.75)
	var glow_mat := SciFiVisual3D.get_mat("cyan_glow", Color(0.2, 0.95, 1.0), 0.15, 0.90, Color(0.0, 1.4, 1.7))

	var mount := SciFiVisual3D.make_box(Vector3(0.55, 0.32, 0.65), mount_mat, false)
	_sports_roof_gun.add_child(mount)

	_sports_gun_barrel = Node3D.new()
	_sports_gun_barrel.position = Vector3(0.0, 0.05, 0.55)
	_sports_roof_gun.add_child(_sports_gun_barrel)

	var cyl := SciFiVisual3D.make_cylinder(0.16, 1.1, barrel_mat, false)
	cyl.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_sports_gun_barrel.add_child(cyl)

	_sports_muzzle = SciFiVisual3D.make_sphere(0.16, glow_mat, false)
	_sports_muzzle.position = Vector3(0.0, 0.0, 0.58)
	_sports_gun_barrel.add_child(_sports_muzzle)
	_sports_roof_gun.visible = false

func _init_super_car() -> void:
	_super_root = SciFiVisual3D.instantiate_model("SuperCar")
	if _super_root == null:
		return
	add_child(_super_root)
	_sc_body_gold_mat = SciFiVisual3D.get_mat("sc_body_gold", Color(0.96, 0.58, 0.08), 0.48, 0.72, Color(0.14, 0.07, 0.0))
	_sc_body_overdrive_mat = SciFiVisual3D.get_mat("sc_body_crimson", Color(0.84, 0.14, 0.20), 0.45, 0.72, Color(0.14, 0.01, 0.03))
	var mat_cyan := SciFiVisual3D.get_mat("sc_glow_cyan", Color(0.05, 0.95, 1.0), 0.10, 0.90, Color(0.10, 1.65, 1.95))
	var mat_amber := SciFiVisual3D.get_mat("sc_glow_amber", Color(1.0, 0.72, 0.10), 0.15, 0.88, Color(1.40, 0.90, 0.08))
	var mat_red := SciFiVisual3D.get_mat("sc_glow_red", Color(1.0, 0.15, 0.20), 0.15, 0.85, Color(1.45, 0.12, 0.16))
	var mat_glass := SciFiVisual3D.get_mat("sc_glass_canopy", Color(0.09, 0.30, 0.48), 0.25, 0.92, Color(0.0, 0.18, 0.32))
	var mat_rim := SciFiVisual3D.get_mat("sc_rim_alloy", Color(0.86, 0.90, 0.95), 0.58, 0.84)
	var mat_obs := SciFiVisual3D.get_mat("sc_armor_obsidian", Color(0.24, 0.27, 0.34), 0.40, 0.66)
	var mat_steel := SciFiVisual3D.get_mat("sc_trim_steel", Color(0.46, 0.51, 0.58), 0.52, 0.74)
	var mat_tire := SciFiVisual3D.get_mat("sc_tire_rubber", Color(0.16, 0.17, 0.19), 0.02, 0.18)
	var mat_caliper := SciFiVisual3D.get_mat("sc_brake_caliper", Color(0.92, 0.16, 0.18), 0.30, 0.68)

	for m in _super_root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var orig := mi.mesh.surface_get_material(s)
			if orig == null:
				continue
			var n := orig.resource_name
			if n.begins_with("SC_Glow_Cyan"):
				mi.set_surface_override_material(s, mat_cyan)
			elif n.begins_with("SC_Glow_Amber"):
				mi.set_surface_override_material(s, mat_amber)
			elif n.begins_with("SC_Glow_Red"):
				mi.set_surface_override_material(s, mat_red)
			elif n.begins_with("SC_Body_Gold"):
				_sc_body_gold_slots.append([mi, s])
				mi.set_surface_override_material(s, _sc_body_gold_mat)
			elif n.begins_with("SC_Glass_Canopy"):
				mi.set_surface_override_material(s, mat_glass)
			elif n.begins_with("SC_Rim_Alloy"):
				mi.set_surface_override_material(s, mat_rim)
			elif n.begins_with("SC_Armor_Obsidian"):
				mi.set_surface_override_material(s, mat_obs)
			elif n.begins_with("SC_Trim_Steel"):
				mi.set_surface_override_material(s, mat_steel)
			elif n.begins_with("SC_Tire_Rubber"):
				mi.set_surface_override_material(s, mat_tire)
			elif n.begins_with("SC_Brake_Caliper"):
				mi.set_surface_override_material(s, mat_caliper)

	for n in ["Car_Wheel_FL", "Car_Wheel_FR", "Car_Wheel_RL", "Car_Wheel_RR"]:
		var w := _super_root.find_child(n, true, false) as Node3D
		if w:
			_wheels_super.append(w)

	# Use SuperCar.glb's built-in twin-rail CarRoofGun instead of spawning a second gun on top
	var embedded_gun := _super_root.find_child("CarRoofGun", true, false) as Node3D
	if embedded_gun:
		_super_roof_gun = embedded_gun
		_super_gun_barrel = embedded_gun.find_child("GunBarrel", true, false) as Node3D
		if _super_gun_barrel:
			_super_barrel_rest_pos = _super_gun_barrel.position
			_super_muzzle = _super_gun_barrel.find_child("GunMuzzleGlow", true, false) as Node3D
	else:
		_super_roof_gun = Node3D.new()
		_super_roof_gun.position = Vector3(0.0, 1.38, -0.18)
		_super_root.add_child(_super_roof_gun)
		var mount := SciFiVisual3D.make_box(Vector3(0.58, 0.30, 0.68), SciFiVisual3D.get_mat("car_gun_mount", Color(0.18, 0.20, 0.25), 0.55, 0.60), false)
		_super_roof_gun.add_child(mount)
		_super_gun_barrel = Node3D.new()
		_super_gun_barrel.position = Vector3(0.0, 0.06, 0.58)
		_super_roof_gun.add_child(_super_gun_barrel)
		_super_barrel_rest_pos = _super_gun_barrel.position
		var cyl := SciFiVisual3D.make_cylinder(0.17, 1.15, SciFiVisual3D.get_mat("car_gun_barrel", Color(0.78, 0.82, 0.89), 0.65, 0.75), false)
		cyl.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		_super_gun_barrel.add_child(cyl)
		_super_muzzle = SciFiVisual3D.make_sphere(0.16, SciFiVisual3D.get_mat("cyan_glow", Color(0.2, 0.95, 1.0), 0.15, 0.90, Color(0.0, 1.4, 1.7)), false)
		_super_muzzle.position = Vector3(0.0, 0.0, 0.60)
		_super_gun_barrel.add_child(_super_muzzle)

	if _super_roof_gun:
		_super_roof_gun.visible = false
	_super_root.visible = false

func _create_thrusters() -> void:
	_exhaust_l = SciFiVisual3D.create_jet_thruster(self, "TurboExhaustL", Color(0.18, 0.88, 1.0), 1.4, 0.22)
	_exhaust_l.position = Vector3(-0.50, 0.25, -2.15)
	_exhaust_l.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_exhaust_l.visible = false
	_exhaust_r = SciFiVisual3D.create_jet_thruster(self, "TurboExhaustR", Color(0.18, 0.88, 1.0), 1.4, 0.22)
	_exhaust_r.position = Vector3(0.50, 0.25, -2.15)
	_exhaust_r.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_exhaust_r.visible = false

	_jump_jet_l = SciFiVisual3D.create_jet_thruster(self, "CarJumpThruster_L", Color(0.22, 0.92, 1.0), 1.15, 0.22)
	_jump_jet_l.position = Vector3(-0.55, 0.15, -0.35)
	_jump_jet_l.visible = false
	_jump_jet_r = SciFiVisual3D.create_jet_thruster(self, "CarJumpThruster_R", Color(0.22, 0.92, 1.0), 1.15, 0.22)
	_jump_jet_r.position = Vector3(0.55, 0.15, -0.35)
	_jump_jet_r.visible = false

func set_p2_style() -> void:
	_is_p2 = true
	SciFiVisual3D.apply_p2_emerald_remap(self)

func apply_skin(skin_id: String, glow_id: String = VehicleSkins.DEFAULT_GLOW_ID) -> void:
	if _is_p2:
		return
	var skin := VehicleSkins.get_skin(skin_id)
	var glow := VehicleSkins.get_effective_glow(skin_id, glow_id)
	var tag := skin_id + "_" + glow_id

	var primary_mat := VehicleSkins.get_primary_material(skin_id, glow_id, 1)
	var accent_col: Color = VehicleSkins.soft_albedo(skin["accent"] as Color, 0.88)
	var alloy_col: Color = VehicleSkins.soft_albedo(skin["alloy"] as Color, 0.76)
	var dark_col: Color = skin["dark"] as Color
	var glass_col: Color = skin["glass"] as Color

	if _sports_root:
		var sp_map := {
			"Car_Paint_Red": primary_mat,
			"Car_Alloy_Silver": SciFiVisual3D.get_mat("skin_sp_alloy_%s" % skin_id, alloy_col, 0.45, 0.54),
			"Car_Chrome": SciFiVisual3D.get_mat("car_chrome", Color(0.76, 0.79, 0.84), 0.55, 0.60),
			"Car_Glass_Tinted": SciFiVisual3D.get_mat("skin_sp_glass_%s" % tag, glass_col, 0.20, 0.78),
			"Car_Trim_Dark": SciFiVisual3D.get_mat("skin_sp_dark_%s" % skin_id, dark_col, 0.18, 0.42),
			"Car_Tire_Rubber": SciFiVisual3D.get_mat("car_tire_rubber", Color(0.15, 0.16, 0.18), 0.00, 0.20),
			"Car_Brake_Caliper": SciFiVisual3D.get_mat("skin_sp_caliper_%s" % skin_id, accent_col, 0.30, 0.52),
			"Car_Headlight": SciFiVisual3D.get_mat("car_headlight", Color(0.92, 0.96, 1.0), 0.0, 0.84, Color(1.45, 1.52, 1.65)),
			"Car_Taillight": SciFiVisual3D.get_mat("car_taillight", Color(0.96, 0.10, 0.10), 0.0, 0.82, Color(1.45, 0.12, 0.08)),
		}
		for m in _sports_root.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			if mi.mesh == null:
				continue
			for s in mi.mesh.get_surface_count():
				var orig := mi.mesh.surface_get_material(s)
				if orig and sp_map.has(orig.resource_name):
					mi.set_surface_override_material(s, sp_map[orig.resource_name])

	_sc_body_gold_mat = VehicleSkins.get_primary_material(skin_id, glow_id, 2)
	_sc_body_overdrive_mat = VehicleSkins.get_primary_material(skin_id, glow_id, 3)

	if _super_root:
		var mat_glow := SciFiVisual3D.get_mat("skin_sc_glow_%s" % tag, glow, 0.10, 0.82, Color(glow.r * 1.45, glow.g * 1.45, glow.b * 1.45))
		var mat_glass := SciFiVisual3D.get_mat("skin_sc_glass_%s" % tag, glass_col, 0.25, 0.78, Color(glow.r * 0.24, glow.g * 0.24, glow.b * 0.24))
		var mat_rim := SciFiVisual3D.get_mat("skin_sc_rim_%s" % skin_id, alloy_col, 0.45, 0.56)
		var mat_obs := SciFiVisual3D.get_mat("skin_sc_obs_%s" % skin_id, dark_col, 0.40, 0.66)
		var mat_steel := SciFiVisual3D.get_mat("sc_trim_steel", Color(0.46, 0.51, 0.58), 0.52, 0.74)
		var mat_caliper := SciFiVisual3D.get_mat("skin_sc_cal_%s" % skin_id, accent_col, 0.30, 0.68)
		var target_body := _sc_body_overdrive_mat if _car_stage >= 3 else _sc_body_gold_mat
		for m in _super_root.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			if mi.mesh == null:
				continue
			for s in mi.mesh.get_surface_count():
				var orig := mi.mesh.surface_get_material(s)
				if orig == null:
					continue
				var n := orig.resource_name
				if n.begins_with("SC_Glow_Cyan"):
					mi.set_surface_override_material(s, mat_glow)
				elif n.begins_with("SC_Body_Gold"):
					mi.set_surface_override_material(s, target_body)
				elif n.begins_with("SC_Glass_Canopy"):
					mi.set_surface_override_material(s, mat_glass)
				elif n.begins_with("SC_Rim_Alloy"):
					mi.set_surface_override_material(s, mat_rim)
				elif n.begins_with("SC_Armor_Obsidian"):
					mi.set_surface_override_material(s, mat_obs)
				elif n.begins_with("SC_Trim_Steel"):
					mi.set_surface_override_material(s, mat_steel)
				elif n.begins_with("SC_Brake_Caliper"):
					mi.set_surface_override_material(s, mat_caliper)

	var muzzle_mat := SciFiVisual3D.get_mat("skin_muzzle_%s" % tag, glow, 0.15, 0.90, Color(glow.r * 1.6, glow.g * 1.6, glow.b * 1.6))
	if _sports_muzzle is MeshInstance3D:
		(_sports_muzzle as MeshInstance3D).material_override = muzzle_mat
	set_car_stage(_car_stage)

func set_visual_layers(mask: int) -> void:
	SciFiVisual3D.set_visual_layers(self, mask)

func set_car_stage(stage: int) -> void:
	_car_stage = clampi(stage, 1, 3)
	_is_super_car = stage >= 2 and _super_root != null
	_is_armed = stage >= 2
	if _sports_root:
		_sports_root.visible = not _is_super_car
	if _super_root:
		_super_root.visible = _is_super_car
		var target_mat := _sc_body_overdrive_mat if stage >= 3 else _sc_body_gold_mat
		if not _is_p2 and target_mat:
			for slot in _sc_body_gold_slots:
				var mi: MeshInstance3D = slot[0]
				var s_idx: int = slot[1]
				if is_instance_valid(mi):
					mi.set_surface_override_material(s_idx, target_mat)
	if _sports_roof_gun:
		_sports_roof_gun.visible = (_is_armed or _overdrive_gun) and not _is_super_car
	if _super_roof_gun:
		_super_roof_gun.visible = (_is_armed or _overdrive_gun) and _is_super_car
	scale = Vector3.ONE * car_scale

func set_overdrive_gun(active: bool) -> void:
	_overdrive_gun = active
	if _sports_roof_gun:
		_sports_roof_gun.visible = (_is_armed or _overdrive_gun) and not _is_super_car
	if _super_roof_gun:
		_super_roof_gun.visible = (_is_armed or _overdrive_gun) and _is_super_car

func trigger_dash_pose(duration: float, stage: int, _dash_color: Color) -> void:
	_dash_stage = clampi(stage, 1, 3)
	_dash_duration = maxf(0.28, duration * 1.55)
	_dash_timer = _dash_duration
	# A dash is a short ram strike: punch the suspension down and light the afterburners.
	_land_bounce = maxf(_land_bounce, 0.62)

func _dash_pose_weight() -> float:
	if _dash_timer <= 0.0:
		return 0.0
	var progress := clampf(1.0 - _dash_timer / maxf(0.06, _dash_duration), 0.0, 1.0)
	return sin(progress * PI)

func sync_facing_immediate(dir: float) -> void:
	_facing_dir = -1.0 if dir < 0.0 else 1.0
	_current_yaw = yaw_left_deg if _facing_dir < 0.0 else yaw_right_deg
	rotation_degrees = Vector3(_current_pitch, _current_yaw, 0.0)

func trigger_shoot_pose(aim_dir: Vector2) -> void:
	_recoil_timer = 0.14
	_aim_hold_timer = 0.26
	if aim_dir.x > 0.05:
		_facing_dir = 1.0
	elif aim_dir.x < -0.05:
		_facing_dir = -1.0
	sync_facing_immediate(_facing_dir)
	var horiz := maxf(0.05, absf(aim_dir.x))
	_aim_pitch_deg = clampf(rad_to_deg(atan2(aim_dir.y, horiz)), -45.0, 65.0)
	var gun := _super_roof_gun if _is_super_car else _sports_roof_gun
	if gun and gun.visible:
		gun.rotation_degrees.x = -_aim_pitch_deg

func get_muzzle_world_position() -> Vector3:
	var m := _super_muzzle if (_is_super_car and _super_muzzle) else _sports_muzzle
	if is_instance_valid(m) and m.is_inside_tree():
		var p := m.global_position
		return Vector3(p.x, p.y, 0.0)
	return global_position + Vector3(_facing_dir * 0.65, 0.45, 0.0)

func update_visual(delta: float, vx: float, vy: float, grounded: bool, facing_dir: float, blinking_off: bool) -> void:
	_dash_timer = maxf(0.0, _dash_timer - delta)
	_facing_dir = -1.0 if facing_dir < 0.0 else 1.0
	var target_yaw := yaw_left_deg if _facing_dir < 0.0 else yaw_right_deg
	_current_yaw = lerpf(_current_yaw, target_yaw, minf(1.0, turn_speed * delta))

	var target_pitch := 0.0 if grounded else clampf(-vy * 1.15, -max_pitch_deg, max_pitch_deg)
	_current_pitch = lerpf(_current_pitch, target_pitch, minf(1.0, pitch_speed * delta))

	if grounded and not _was_grounded and vy <= 0.1:
		_land_bounce = 1.0
	_was_grounded = grounded
	_land_bounce = move_toward(_land_bounce, 0.0, delta * 5.0)

	var squash_y := 1.0 - sin(_land_bounce * PI) * 0.12
	var stretch_xz := 1.0 + sin(_land_bounce * PI) * 0.06
	var dash_weight := _dash_pose_weight()
	var dash_pitch := 0.0
	var dash_roll := 0.0
	match _dash_stage:
		1:
			dash_pitch = -11.0
			dash_roll = 2.0 * _facing_dir
		2:
			dash_pitch = -16.0
			dash_roll = 3.5 * _facing_dir
		3:
			dash_pitch = -22.0
			dash_roll = 5.0 * _facing_dir
	scale = Vector3(
		car_scale * stretch_xz * (1.0 + 0.08 * dash_weight),
		car_scale * squash_y * (1.0 - 0.13 * dash_weight),
		car_scale * stretch_xz * (1.0 + 0.16 * dash_weight)
	)
	rotation_degrees = Vector3(_current_pitch + dash_pitch * dash_weight, _current_yaw, dash_roll * dash_weight)
	position = Vector3(0.0, -0.36, 0.0)

	# Wheel spin (+X rotation rolls +Z forward)
	var dir_sign := 1.0 if _current_yaw >= 0.0 else -1.0
	var angular_vel := (vx * dir_sign) / maxf(0.1, wheel_radius * car_scale)
	_wheel_angle += angular_vel * delta
	var active_wheels := _wheels_super if _is_super_car else _wheels_sports
	for w in active_wheels:
		w.rotation.x = _wheel_angle

	# Roof gun aim & recoil
	if _recoil_timer > 0.0:
		_recoil_timer = maxf(0.0, _recoil_timer - delta)
	if _aim_hold_timer > 0.0:
		_aim_hold_timer = maxf(0.0, _aim_hold_timer - delta)
	else:
		_aim_pitch_deg = move_toward(_aim_pitch_deg, 0.0, delta * 180.0)
	var gun := _super_roof_gun if _is_super_car else _sports_roof_gun
	var barrel := _super_gun_barrel if _is_super_car else _sports_gun_barrel
	if gun and gun.visible:
		gun.rotation_degrees.x = -_aim_pitch_deg
	if barrel:
		var kick := ((_recoil_timer / 0.14) * 0.25 if _recoil_timer > 0.0 else 0.0) + dash_weight * (0.10 + 0.025 * float(_dash_stage))
		if _is_super_car:
			barrel.position = Vector3(_super_barrel_rest_pos.x, _super_barrel_rest_pos.y, _super_barrel_rest_pos.z - kick)
		else:
			barrel.position = Vector3(0.0, 0.05, 0.55 - kick)

	# Thrusters
	var turbo := absf(vx) > 7.2
	var jet_pulse := 0.85 + 0.25 * sin(Time.get_ticks_msec() * 0.04) + dash_weight * 1.35
	if _exhaust_l:
		_exhaust_l.visible = turbo or dash_weight > 0.01
		_exhaust_l.scale = Vector3(1.0, jet_pulse, 1.0)
	if _exhaust_r:
		_exhaust_r.visible = turbo or dash_weight > 0.01
		_exhaust_r.scale = Vector3(1.0, jet_pulse, 1.0)
	if _jump_jet_l:
		_jump_jet_l.visible = not grounded
		_jump_jet_l.scale = Vector3(1.0, jet_pulse, 1.0)
	if _jump_jet_r:
		_jump_jet_r.visible = not grounded
		_jump_jet_r.scale = Vector3(1.0, jet_pulse, 1.0)

	if _sports_root:
		_sports_root.visible = (not _is_super_car) and (not blinking_off)
	if _super_root:
		_super_root.visible = _is_super_car and (not blinking_off)
