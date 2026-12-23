class_name ParallaxCity3D
extends Node3D

## Complete multi-layer 2.5D parallax background system for MECHA-RUNNER.
## Hosts 7 independent ParallaxDepthLayer3D planes under `ParallaxEnvironment`,
## driven directly by PlatformerCamera3D with smooth sector profile transitions,
## custom Blender-crafted .glb models batched via MultiMeshInstance3D,
## procedural sky/planet/atmospheric shaders, lightweight living animations,
## and a production-gated ParallaxDebugOverlay.

signal sector_biome_changed(sector: int, immediate: bool)

const MODEL_DIR := "res://assets/models/parallax/"

var _env_root: Node3D
var _layers: Array[ParallaxDepthLayer3D] = []
var _layer_sky: ParallaxDepthLayer3D
var _layer_celestial: ParallaxDepthLayer3D
var _layer_distant: ParallaxDepthLayer3D
var _layer_midground: ParallaxDepthLayer3D
var _layer_industrial: ParallaxDepthLayer3D
var _layer_foreground: ParallaxDepthLayer3D
var _layer_fg_props: ParallaxDepthLayer3D

var _sky_quad: MeshInstance3D
var _sky_mat: ShaderMaterial
var _planet_mesh: MeshInstance3D
var _planet_mat: ShaderMaterial
var _moon_mesh: MeshInstance3D
var _moon_mat: ShaderMaterial
var _orbital_ring: Node3D
var _space_stations: Array[Node3D] = []
var _satellites: Array[Dictionary] = []

var _mist_mats: Array[ShaderMaterial] = []
var _mist_nodes: Array[Node3D] = []
var _mist_enabled: bool = true
var _detail_level: int = 3
var _layer_mat_sets: Array[Dictionary] = [] # per-layer semantic ShaderMaterial caches
var _time_mats: Array[ShaderMaterial] = []
var _last_layer_base_ys: Dictionary = {}

# Traffic simulation (lightweight MultiMesh, zero per-frame allocations)
var _traffic_mmi: MultiMeshInstance3D
var _traffic_xs: PackedFloat32Array = PackedFloat32Array()
var _traffic_ys: PackedFloat32Array = PackedFloat32Array()
var _traffic_zs: PackedFloat32Array = PackedFloat32Array()
var _traffic_dirs: PackedFloat32Array = PackedFloat32Array()
var _traffic_spds: PackedFloat32Array = PackedFloat32Array()

# Sector profiles & transition state
var _profiles: Array[ParallaxSectorProfile] = []
var _target_sector: int = 1
var _cur_state: Dictionary = {}
var _blended_state: Dictionary = {}
var _target_state: Dictionary = {}
var _transition_blend: float = 1.0
const TRANSITION_DURATION := 2.8

var _mesh_cache: Dictionary = {}
var _anim_time: float = 0.0
var _flash_timer: float = 0.0
var _flash_intensity: float = 0.0
var _last_cam_ref: Camera3D = null
var _debug_overlay: ParallaxDebugOverlay = null

const _SHADED_GLB_EXTS := ".glb"

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_profiles = ParallaxSectorProfile.create_all_profiles()
	_env_root = Node3D.new()
	_env_root.name = "ParallaxEnvironment"
	add_child(_env_root)

	_build_layers()
	_build_layer00_sky()
	_build_layer01_celestial()
	_build_layer02_distant()
	_build_layer03_midground()
	_build_layer04_industrial()
	_build_layer05_foreground()
	_build_layer06_fg_props()

	set_sector_biome(1, true)
	_setup_debug_overlay()

func _setup_debug_overlay() -> void:
	if not OS.is_debug_build():
		return
	_debug_overlay = ParallaxDebugOverlay.new()
	_debug_overlay.parallax_root = self
	add_child(_debug_overlay)
	_debug_overlay.rebuild_layer_list(_layers)
	if OS.has_feature("parallax_debug") or "--parallax-debug" in OS.get_cmdline_args():
		_debug_overlay.set_debug_active(true)

func get_layers() -> Array[ParallaxDepthLayer3D]:
	return _layers

func set_debug_bounds(enabled: bool) -> void:
	for l in _layers:
		l.set_debug_visuals(enabled)

func set_graphics_detail(detail_level: int, mist_enabled: bool) -> void:
	_detail_level = clampi(detail_level, 0, 3)
	_mist_enabled = mist_enabled

	if is_instance_valid(_layer_sky): _layer_sky.visible = true
	if is_instance_valid(_layer_celestial): _layer_celestial.visible = true
	if is_instance_valid(_layer_distant): _layer_distant.visible = _detail_level >= 1
	if is_instance_valid(_layer_midground): _layer_midground.visible = _detail_level >= 1
	if is_instance_valid(_layer_industrial): _layer_industrial.visible = _detail_level >= 1
	if is_instance_valid(_layer_foreground): _layer_foreground.visible = _detail_level >= 2
	if is_instance_valid(_layer_fg_props): _layer_fg_props.visible = _detail_level >= 3

	if is_instance_valid(_traffic_mmi) and _traffic_mmi.multimesh != null:
		_traffic_mmi.visible = _detail_level >= 2
		var total_t := _traffic_xs.size()
		if GraphicsSettings.is_mobile_profile() and _detail_level >= 2:
			_traffic_mmi.multimesh.visible_instance_count = mini(4, total_t)
		else:
			_traffic_mmi.multimesh.visible_instance_count = mini(7, total_t) if _detail_level == 2 else -1

	var fast_mob := 1.0 if (GraphicsSettings.is_mobile_profile() or _detail_level <= 1) else 0.0
	if is_instance_valid(_sky_mat):
		_sky_mat.set_shader_parameter("fast_mobile", fast_mob)
	if is_instance_valid(_planet_mat):
		_planet_mat.set_shader_parameter("fast_mobile", fast_mob)
	if is_instance_valid(_moon_mat):
		_moon_mat.set_shader_parameter("fast_mobile", fast_mob)

	for mn in _mist_nodes:
		if is_instance_valid(mn):
			mn.visible = _mist_enabled

	var mist_mul := 1.0 if _mist_enabled else 0.0
	for mat_set in _layer_mat_sets:
		var layer_ref: ParallaxDepthLayer3D = mat_set["_layer"]
		for sk in ["PX_SteelDark", "PX_SteelMid", "PX_SteelLight", "PX_AccentMoss"]:
			if mat_set.has(sk):
				(mat_set[sk] as ShaderMaterial).set_shader_parameter("mist_strength", layer_ref.mist_strength * mist_mul)
		for gk in ["PX_GlowPrimary", "PX_GlowSecondary", "PX_GlowBeacon", "PX_WindowGrid", "PX_HoloSign"]:
			if mat_set.has(gk):
				(mat_set[gk] as ShaderMaterial).set_shader_parameter("mist_strength", layer_ref.mist_strength * 0.85 * mist_mul)
	if not _blended_state.is_empty():
		_apply_visual_state(_blended_state)

func get_target_sector() -> int:
	return _target_sector

func get_transition_blend() -> float:
	return _transition_blend

func set_sector_biome(phase: int, immediate: bool = false) -> void:
	var sec := clampi(phase, 1, 5)
	_target_sector = sec
	var prof: ParallaxSectorProfile = _profiles[sec - 1]
	_target_state = _profile_to_dict(prof)

	if immediate or _cur_state.is_empty():
		_cur_state = _target_state.duplicate()
		_blended_state = _cur_state.duplicate()
		_transition_blend = 1.0
		_apply_visual_state(_cur_state)
	else:
		if not _blended_state.is_empty():
			_cur_state = _blended_state.duplicate()
		_transition_blend = 0.0

	for l in _layers:
		l.set_active_sector(sec, immediate)

	sector_biome_changed.emit(sec, immediate)

func _profile_to_dict(p: ParallaxSectorProfile) -> Dictionary:
	return {
		"sky_zenith": p.sky_zenith,
		"sky_upper": p.sky_upper,
		"sky_mid": p.sky_mid,
		"sky_horizon": p.sky_horizon,
		"sky_nadir": p.sky_nadir,
		"nebula_color": p.nebula_color,
		"star_intensity": p.star_intensity,
		"nebula_intensity": p.nebula_intensity,
		"cloud_color": p.cloud_color,
		"cloud_opacity": p.cloud_opacity,
		"planet_lit": p.planet_lit,
		"planet_rim": p.planet_rim,
		"planet_cloud": p.planet_cloud,
		"moon_lit": p.moon_lit,
		"space_station_scale": p.space_station_scale,
		"horizon_fog": p.horizon_fog,
		"valley_mist": p.valley_mist,
		"rim_color": p.rim_color,
		"steel_dark": p.steel_dark,
		"steel_mid": p.steel_mid,
		"steel_light": p.steel_light,
		"moss_color": p.moss_color,
		"glow_primary": p.glow_primary,
		"glow_secondary": p.glow_secondary,
		"glow_beacon": p.glow_beacon,
		"window_warm": p.window_warm,
		"glow_energy": p.glow_energy,
		"traffic_speed_mult": p.traffic_speed_mult,
		"cloud_drift_speed": p.cloud_drift_speed,
		"orbital_spin_speed": p.orbital_spin_speed,
		"mist_opacity": p.mist_opacity,
		"energy_flash_rate": p.energy_flash_rate,
	}

func _build_layers() -> void:
	_layer_sky = _add_layer("Layer00_Sky", 0, Vector2(0.00, 0.00), -124.0, 0.0, 0.0, 0.0, 0.0)
	_layer_celestial = _add_layer("Layer01_Celestial", 1, Vector2(0.02, 0.01), -96.0, 260.0, 0.45, -1.5, 0.25)
	_layer_distant = _add_layer("Layer02_DistantWorld", 2, Vector2(0.07, 0.025), -62.0, 224.0, 0.66, -2.5, 0.85)
	_layer_midground = _add_layer("Layer03_Midground", 3, Vector2(0.18, 0.045), -34.0, 168.0, 0.34, -2.6, 0.72)
	_layer_industrial = _add_layer("Layer04_Industrial", 4, Vector2(0.35, 0.075), -16.0, 128.0, 0.24, -2.5, 0.56)
	_layer_foreground = _add_layer("Layer05_Foreground", 5, Vector2(0.60, 0.11), -6.8, 96.0, 0.06, -2.1, 0.35)
	_layer_fg_props = _add_layer("Layer06_ForegroundProps", 6, Vector2(0.80, 0.15), -3.8, 96.0, 0.02, -2.0, 0.25)

func _add_layer(lname: String, idx: int, sscale: Vector2, z: float, rep: float, aerial: float, horizon_y: float, mist_str: float) -> ParallaxDepthLayer3D:
	var l := ParallaxDepthLayer3D.new()
	l.name = lname
	l.layer_index = idx
	l.scroll_scale = sscale
	l.z_depth = z
	l.repeat_size = rep
	l.aerial_factor = aerial
	l.base_horizon_y = horizon_y
	l.mist_strength = mist_str
	_env_root.add_child(l)
	_layers.append(l)
	return l

func _build_layer00_sky() -> void:
	_sky_quad = MeshInstance3D.new()
	_sky_quad.name = "SkyBackdrop"
	var qm := QuadMesh.new()
	qm.size = Vector2(1.0, 1.0)
	_sky_quad.mesh = qm
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = load("res://shaders/parallax/parallax_sky.gdshader")
	# Draw sky after foreground opaque buildings so Early-Z discards occluded sky pixels.
	_sky_mat.render_priority = 10
	_sky_quad.material_override = _sky_mat
	_sky_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_layer_sky.add_child(_sky_quad)
	_time_mats.append(_sky_mat)

	# Drifting atmospheric cloud bands across upper sky
	var cloud_specs := [
		{ "x": -90.0, "y": 24.0, "w": 115.0, "h": 22.0, "spd": 0.018, "op": 0.26 },
		{ "x": 45.0,  "y": 30.0, "w": 135.0, "h": 24.0, "spd": 0.012, "op": 0.22 },
		{ "x": 160.0, "y": 19.0, "w": 120.0, "h": 18.0, "spd": 0.024, "op": 0.28 },
	]
	for i in cloud_specs.size():
		var cs: Dictionary = cloud_specs[i]
		var cm := _make_mist_quad("SkyCloud_%d" % i, Vector2(float(cs["w"]), float(cs["h"])), float(cs["op"]), float(cs["spd"]), 0.0, -90)
		cm.position = Vector3(float(cs["x"]), float(cs["y"]), 5.0)
		_layer_sky.add_child(cm)

func _build_layer01_celestial() -> void:
	var l := _layer_celestial
	var mat_set := _get_or_create_layer_mats(l, 0.58, 0.35)

	# Giant ringed/clouded planet sweeping upper right-center sky
	_planet_mesh = MeshInstance3D.new()
	_planet_mesh.name = "Planet"
	var p_sph := SphereMesh.new()
	p_sph.radius = 24.5
	p_sph.height = 49.0
	p_sph.radial_segments = 48
	p_sph.rings = 24
	_planet_mesh.mesh = p_sph
	_planet_mat = ShaderMaterial.new()
	_planet_mat.shader = load("res://shaders/parallax/parallax_planet.gdshader")
	_planet_mat.set_shader_parameter("body_mode", 0.0)
	_planet_mat.set_shader_parameter("visibility_alpha", 0.96)
	_planet_mat.render_priority = -85
	_planet_mesh.material_override = _planet_mat
	_planet_mesh.position = Vector3(4.0, 26.5, -8.0)
	_planet_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	l.add_child(_planet_mesh)
	l.register_repeating_node(_planet_mesh, 4.0, 26.5, -8.0)
	_time_mats.append(_planet_mat)

	# Smaller crescent moon
	_moon_mesh = MeshInstance3D.new()
	_moon_mesh.name = "Moon"
	var m_sph := SphereMesh.new()
	m_sph.radius = 4.6
	m_sph.height = 9.2
	m_sph.radial_segments = 32
	m_sph.rings = 16
	_moon_mesh.mesh = m_sph
	_moon_mat = ShaderMaterial.new()
	_moon_mat.shader = load("res://shaders/parallax/parallax_planet.gdshader")
	_moon_mat.set_shader_parameter("body_mode", 1.0)
	_moon_mat.set_shader_parameter("visibility_alpha", 0.94)
	_moon_mat.render_priority = -80
	_moon_mesh.material_override = _moon_mat
	_moon_mesh.position = Vector3(31.0, 36.5, 2.0)
	_moon_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	l.add_child(_moon_mesh)
	l.register_repeating_node(_moon_mesh, 31.0, 36.5, 2.0)

	# Monumental Orbital Ring Megastructure sweeping cleanly above left-center skyline
	var ring_mesh := _prepare_layer_mesh("Celestial_OrbitalRing", l, mat_set)
	if ring_mesh:
		_orbital_ring = MeshInstance3D.new()
		_orbital_ring.name = "OrbitalRing"
		(_orbital_ring as MeshInstance3D).mesh = ring_mesh
		_orbital_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_orbital_ring.scale = Vector3.ONE * 1.38
		_orbital_ring.rotation_degrees = Vector3(8.0, 22.0, -14.0)
		l.add_child(_orbital_ring)
		l.register_repeating_node(_orbital_ring, -36.0, 15.5, 4.0)

	# Orbital Space Stations (visible upper-right & panoramic wrap)
	var st_mesh := _prepare_layer_mesh("Celestial_SpaceStation", l, mat_set)
	if st_mesh:
		for spec in [[-92.0, 30.0, 6.0, 1.15], [44.0, 30.5, 8.0, 1.24]]:
			var st := MeshInstance3D.new()
			st.name = "SpaceStation_%d" % _space_stations.size()
			st.mesh = st_mesh
			st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			st.scale = Vector3.ONE * float(spec[3])
			l.add_child(st)
			l.register_repeating_node(st, float(spec[0]), float(spec[1]), float(spec[2]))
			_space_stations.append(st)

	# Distant Satellites
	var sat_mesh := _prepare_layer_mesh("Celestial_Satellite", l, mat_set)
	if sat_mesh:
		for spec in [[-54.0, 35.0, 10.0, 0.72], [18.0, 41.0, 10.0, 0.65], [108.0, 32.0, 10.0, 0.78]]:
			var sat := MeshInstance3D.new()
			sat.name = "Satellite_%d" % _satellites.size()
			sat.mesh = sat_mesh
			sat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sat.scale = Vector3.ONE * float(spec[3])
			l.add_child(sat)
			l.register_repeating_node(sat, float(spec[0]), float(spec[1]), float(spec[2]))
			_satellites.append({ "node": sat, "base_x": float(spec[0]), "base_y": float(spec[1]), "phase": _satellites.size() * 2.1 })

func _build_layer02_distant() -> void:
	var l := _layer_distant
	var mat_set := _get_or_create_layer_mats(l, 0.25, 0.68)

	# Seamless tiled Mountain ridges across repeat_size = 224.0 (tall alpine silhouette peeking above city!)
	var mtn_a := _prepare_layer_mesh("Distant_MountainRidge_A", l, mat_set)
	var mtn_b := _prepare_layer_mesh("Distant_MountainRidge_B", l, mat_set)
	if mtn_a and mtn_b:
		for pair in [[mtn_a, 0.0, "Mountains_A"], [mtn_b, 56.0, "Mountains_B"]]:
			var xs := PackedFloat32Array([float(pair[1]) - 56.0, float(pair[1]) + 56.0])
			var ys := PackedFloat32Array([0.0, 0.0])
			var zs := PackedFloat32Array([-3.0, -3.5])
			var scs: Array[Vector3] = [Vector3(1.16, 2.15, 1.0), Vector3(1.18, 2.28, 1.0)]
			var rys := PackedFloat32Array([0.0, PI])
			var mmi := _make_mmi(pair[2], pair[0], xs.size())
			l.add_child(mmi)
			l.register_multimesh_batch(mmi, xs, ys, zs, scs, rys)

	# Distant hazy cyberpunk mega-skyline tucked in front of mountains
	var sky_a := _prepare_layer_mesh("Distant_MegaSkyline_A", l, mat_set)
	var sky_b := _prepare_layer_mesh("Distant_MegaSkyline_B", l, mat_set)
	if sky_a and sky_b:
		var xs_a := PackedFloat32Array([-92.0, -18.0, 58.0])
		var xs_b := PackedFloat32Array([-55.0, 20.0, 96.0])
		for pair in [[sky_a, xs_a, "DistantCity_A"], [sky_b, xs_b, "DistantCity_B"]]:
			var xs: PackedFloat32Array = pair[1]
			var ys := PackedFloat32Array([-1.2, -1.6, -1.0])
			var zs := PackedFloat32Array([6.0, 5.2, 6.4])
			var scs: Array[Vector3] = [Vector3(1.12, 1.04, 1.0), Vector3(1.18, 1.12, 1.0), Vector3(1.14, 1.02, 1.0)]
			var rys := PackedFloat32Array([0.0, 0.0, 0.0])
			var mmi := _make_mmi(pair[2], pair[0], xs.size())
			l.add_child(mmi)
			l.register_multimesh_batch(mmi, xs, ys, zs, scs, rys)

	# Wide Horizon Haze band softening DistantWorld -> Midground transition
	var haze := _make_mist_quad("HorizonHaze", Vector2(260.0, 28.0), 0.36, 0.014, 1.0, -55)
	haze.position = Vector3(0.0, 3.0, 8.0)
	l.add_child(haze)
	l.register_repeating_node(haze, 0.0, 3.0, 8.0)

func _build_layer03_midground() -> void:
	var l := _layer_midground
	var mat_set := _get_or_create_layer_mats(l, 0.50, 0.34)

	# 4 varied non-identical skyscraper archetypes tiled across repeat_size = 168.0
	# Scaled with natural breathing room so Sky, Planet, Orbital Ring & Mountains stay prominent!
	var tower_specs := {
		"Mid_ArcologyTower": {
			"xs": [-78.0, -34.0, 14.0, 60.0],
			"ys": [-1.2, -0.8, -1.0, -0.6],
			"zs": [-3.0, -1.5, -2.5, -1.0],
			"sc": [0.84, 0.94, 0.78, 0.88],
		},
		"Mid_TwinSpireHolo": {
			"xs": [-62.0, -16.0, 32.0, 76.0],
			"ys": [-0.8, -1.2, -0.8, -1.0],
			"zs": [-2.0, -3.5, -1.8, -2.8],
			"sc": [0.82, 0.92, 0.86, 0.78],
		},
		"Mid_CyberDomeTower": {
			"xs": [-48.0, -4.0, 44.0],
			"ys": [-1.4, -1.0, -1.2],
			"zs": [-4.2, -2.2, -3.6],
			"sc": [0.88, 0.78, 0.92],
		},
		"Mid_NeonBillboardTower": {
			"xs": [-25.0, 22.0, 68.0],
			"ys": [-0.6, -1.0, -0.8],
			"zs": [-1.2, -0.8, -1.6],
			"sc": [0.86, 0.92, 0.82],
		},
	}

	for mname in tower_specs:
		var mesh := _prepare_layer_mesh(mname, l, mat_set)
		if mesh == null:
			continue
		var spec: Dictionary = tower_specs[mname]
		var xs := PackedFloat32Array(spec["xs"])
		var ys := PackedFloat32Array(spec["ys"])
		var zs := PackedFloat32Array(spec["zs"])
		var scs: Array[Vector3] = []
		var rys := PackedFloat32Array()
		for i in xs.size():
			var s := float(spec["sc"][i])
			scs.append(Vector3(s, s, s))
			rys.append(0.0)
		var mmi := _make_mmi("Skyscrapers_" + mname, mesh, xs.size())
		l.add_child(mmi)
		l.register_multimesh_batch(mmi, xs, ys, zs, scs, rys)

	# Sector-specific Hero Landmarks (seamless off-screen swapping across 3 hero slots!)
	var hero_xs := PackedFloat32Array([-70.0, -10.0, 48.0])
	var hero_ys := PackedFloat32Array([-1.0, -0.8, -1.0])
	var hero_zs := PackedFloat32Array([0.6, 0.8, 0.5])
	var hero_scs: Array[Vector3] = [Vector3(0.86, 0.86, 0.86), Vector3(0.92, 0.92, 0.92), Vector3(0.84, 0.84, 0.84)]
	var hero_rys := PackedFloat32Array([0.0, 0.0, 0.0])

	var sector_hero_models := {
		1: "Hero_S1_OvergrownRuin",
		2: "Hero_S2_ShieldFoundry",
		3: "Hero_S3_PlasmaReactor",
		4: "Hero_S4_OrbitalTower",
		5: "Hero_S5_TitanCitadel",
	}
	var hero_mmis: Dictionary = {}
	for sid in sector_hero_models:
		var mesh := _prepare_layer_mesh(sector_hero_models[sid], l, mat_set)
		if mesh == null:
			continue
		var mmi := _make_mmi("SectorLandmark_S%d" % sid, mesh, hero_xs.size())
		mmi.visible = (sid == 1)
		l.add_child(mmi)
		hero_mmis[sid] = mmi
	l.register_sector_hero_group(hero_mmis, hero_xs, hero_ys, hero_zs, hero_scs, hero_rys)

	# Lightweight Flying Traffic Drones (pooled MultiMesh along two sky lanes)
	var drone_mesh := _prepare_layer_mesh("Fg_DroneTraffic", l, mat_set)
	if drone_mesh:
		const TRAFFIC_COUNT := 14
		_traffic_mmi = _make_mmi("FlyingTraffic", drone_mesh, TRAFFIC_COUNT)
		l.add_child(_traffic_mmi)
		var rng := RandomNumberGenerator.new()
		rng.seed = 7711
		for i in TRAFFIC_COUNT:
			var dir := 1.0 if (i % 2 == 0) else -1.0
			_traffic_xs.append(rng.randf_range(-84.0, 84.0))
			_traffic_ys.append(9.5 if (i % 2 == 0) else 15.2 + rng.randf_range(-1.5, 2.0))
			_traffic_zs.append(rng.randf_range(0.8, 3.2))
			_traffic_dirs.append(dir)
			_traffic_spds.append(rng.randf_range(4.2, 7.6))

	# Valley Mist Ribbon
	var mid_haze := _make_mist_quad("MidgroundHaze", Vector2(210.0, 22.0), 0.30, 0.022, 1.0, -25)
	mid_haze.position = Vector3(0.0, 0.5, 4.0)
	l.add_child(mid_haze)
	l.register_repeating_node(mid_haze, 0.0, 0.5, 4.0)

func _build_layer04_industrial() -> void:
	var l := _layer_industrial
	var mat_set := _get_or_create_layer_mats(l, 0.58, 0.25)

	# Continuous Elevated Mag-Lev Viaduct Bridge (8 segments x 16m = 128m)
	var via_mesh := _prepare_layer_mesh("Ind_ViaductBridge", l, mat_set)
	if via_mesh:
		var xs := PackedFloat32Array()
		var ys := PackedFloat32Array()
		var zs := PackedFloat32Array()
		var scs: Array[Vector3] = []
		var rys := PackedFloat32Array()
		for i in 8:
			xs.append(-56.0 + float(i) * 16.0)
			ys.append(-1.15)
			zs.append(1.2)
			scs.append(Vector3(1.0, 0.85, 1.0))
			rys.append(0.0)
		var mmi := _make_mmi("Bridges_Viaduct", via_mesh, xs.size())
		l.add_child(mmi)
		l.register_multimesh_batch(mmi, xs, ys, zs, scs, rys)

	# Industrial Factories, Gantry Cranes & Conduit Towers
	var ind_specs := {
		"Ind_FactoryComplex": {
			"xs": [-52.0, -4.0, 44.0],
			"ys": [-1.5, -1.3, -1.5],
			"zs": [-1.8, -2.2, -1.8],
			"sc": [0.70, 0.74, 0.68],
		},
		"Ind_GantryCrane": {
			"xs": [-28.0, 22.0],
			"ys": [-1.4, -1.4],
			"zs": [-1.2, -1.4],
			"sc": [0.74, 0.76],
		},
		"Ind_ConduitTower": {
			"xs": [-38.0, 10.0, 56.0],
			"ys": [-1.5, -1.3, -1.5],
			"zs": [-2.0, -1.6, -2.0],
			"sc": [0.70, 0.74, 0.68],
		},
	}
	for mname in ind_specs:
		var mesh := _prepare_layer_mesh(mname, l, mat_set)
		if mesh == null:
			continue
		var spec: Dictionary = ind_specs[mname]
		var xs := PackedFloat32Array(spec["xs"])
		var ys := PackedFloat32Array(spec["ys"])
		var zs := PackedFloat32Array(spec["zs"])
		var scs: Array[Vector3] = []
		var rys := PackedFloat32Array()
		for i in xs.size():
			var s := float(spec["sc"][i])
			scs.append(Vector3(s, s, s))
			rys.append(0.0)
		var mmi := _make_mmi("Ind_" + mname, mesh, xs.size())
		l.add_child(mmi)
		l.register_multimesh_batch(mmi, xs, ys, zs, scs, rys)

	# Sector-specific Industrial Props (e.g., floating platforms in S4 Orbital Gauntlet!)
	var sec_ind_xs := PackedFloat32Array([-46.0, -14.0, 18.0, 50.0])
	var sec_ind_ys := PackedFloat32Array([4.8, 6.2, 5.2, 6.6])
	var sec_ind_zs := PackedFloat32Array([0.4, 0.8, 0.4, 0.8])
	var sec_ind_scs: Array[Vector3] = [Vector3(0.76,0.76,0.76), Vector3(0.84,0.84,0.84), Vector3(0.78,0.78,0.78), Vector3(0.82,0.82,0.82)]
	var sec_ind_rys := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var float_plat_mesh := _prepare_layer_mesh("Hero_S4_FloatingPlatform", l, mat_set)
	if float_plat_mesh:
		var s4_mmi := _make_mmi("Sector4_FloatingPlatforms", float_plat_mesh, sec_ind_xs.size())
		s4_mmi.visible = false
		l.add_child(s4_mmi)
		l.register_sector_hero_group({ 4: s4_mmi }, sec_ind_xs, sec_ind_ys, sec_ind_zs, sec_ind_scs, sec_ind_rys)

	# Drifting Industrial Smoke / Steam Plumes
	for i in 4:
		var sx := -48.0 + float(i) * 32.0
		var sm := _make_mist_quad("IndSmoke_%d" % i, Vector2(26.0, 11.0), 0.24, 0.036, 0.0, -12)
		l.add_child(sm)
		l.register_repeating_node(sm, sx, 7.2 + float(i % 2) * 1.4, -0.4)

func _build_layer05_foreground() -> void:
	var l := _layer_foreground
	var mat_set := _get_or_create_layer_mats(l, 0.78, 0.05)

	# Modular Pipe Racks behind track pits & horizon (8 x 12m = 96m)
	var pipe_mesh := _prepare_layer_mesh("Fg_PipeRack", l, mat_set)
	if pipe_mesh:
		var xs := PackedFloat32Array()
		var ys := PackedFloat32Array()
		var zs := PackedFloat32Array()
		var scs: Array[Vector3] = []
		var rys := PackedFloat32Array()
		for i in 8:
			xs.append(-42.0 + float(i) * 12.0)
			ys.append(0.55)
			zs.append(0.0)
			scs.append(Vector3.ONE)
			rys.append(0.0)
		var mmi := _make_mmi("FgPipes", pipe_mesh, xs.size())
		l.add_child(mmi)
		l.register_multimesh_batch(mmi, xs, ys, zs, scs, rys)

	# Dark High-Contrast Gantry Pylons & Catenary Cables
	var pylon_mesh := _prepare_layer_mesh("Fg_GantryPylon", l, mat_set)
	if pylon_mesh:
		var xs := PackedFloat32Array([-36.0, -12.0, 12.0, 36.0])
		var ys := PackedFloat32Array([-0.2, -0.2, -0.2, -0.2])
		var zs := PackedFloat32Array([-0.8, -0.8, -0.8, -0.8])
		var scs: Array[Vector3] = [Vector3(0.68,0.68,0.68), Vector3(0.72,0.72,0.72), Vector3(0.66,0.66,0.66), Vector3(0.70,0.70,0.70)]
		var rys := PackedFloat32Array([0.0, PI, 0.0, PI])
		var mmi := _make_mmi("FgStructures", pylon_mesh, xs.size())
		l.add_child(mmi)
		l.register_multimesh_batch(mmi, xs, ys, zs, scs, rys)

func _build_layer06_fg_props() -> void:
	var l := _layer_fg_props
	var mat_set := _get_or_create_layer_mats(l, 0.85, 0.02)

	# High overhead edge-framing beams & cables (clear above gameplay zone!)
	var beam_mesh := _prepare_layer_mesh("Fg_OverheadBeam", l, mat_set)
	if beam_mesh:
		var xs := PackedFloat32Array([-32.0, 16.0])
		var ys := PackedFloat32Array([15.2, 15.5])
		var zs := PackedFloat32Array([0.0, 0.0])
		var scs: Array[Vector3] = [Vector3.ONE, Vector3.ONE]
		var rys := PackedFloat32Array([0.0, PI])
		var mmi := _make_mmi("OverheadBeams", beam_mesh, xs.size())
		l.add_child(mmi)
		l.register_multimesh_batch(mmi, xs, ys, zs, scs, rys)

	# Low pit-framing pipes visible through chasms & cliff edges
	var low_pipe := _prepare_layer_mesh("Fg_PipeRack", l, mat_set)
	if low_pipe:
		var xs := PackedFloat32Array([-36.0, -12.0, 12.0, 36.0])
		var ys := PackedFloat32Array([-2.6, -2.6, -2.6, -2.6])
		var zs := PackedFloat32Array([-0.2, -0.2, -0.2, -0.2])
		var scs: Array[Vector3] = [Vector3(1.1,0.9,1.0), Vector3(1.1,0.9,1.0), Vector3(1.1,0.9,1.0), Vector3(1.1,0.9,1.0)]
		var rys := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
		var mmi := _make_mmi("LowPitPipes", low_pipe, xs.size())
		l.add_child(mmi)
		l.register_multimesh_batch(mmi, xs, ys, zs, scs, rys)

	# Subtle fast-drifting atmospheric mist wisps close behind the track
	for i in 4:
		var mx := -36.0 + float(i) * 24.0
		var wisp := _make_mist_quad("CloseMist_%d" % i, Vector2(22.0, 6.5), 0.16, 0.055, 0.0, -4)
		l.add_child(wisp)
		l.register_repeating_node(wisp, mx, 1.4 + float(i % 2) * 1.1, 0.4)

func _make_mmi(mname: String, mesh: Mesh, count: int) -> MultiMeshInstance3D:
	var mmi := MultiMeshInstance3D.new()
	mmi.name = mname
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	mmi.multimesh = mm
	return mmi

func _make_mist_quad(qname: String, qsize: Vector2, opacity: float, drift_spd: float, vmode: float, prio: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = qname
	var qm := QuadMesh.new()
	qm.size = qsize
	mi.mesh = qm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/parallax/parallax_mist_drift.gdshader")
	sm.set_shader_parameter("opacity", opacity)
	sm.set_shader_parameter("drift_speed", drift_spd)
	sm.set_shader_parameter("vertical_fade_mode", vmode)
	sm.render_priority = prio
	mi.material_override = sm
	_mist_mats.append(sm)
	_mist_nodes.append(mi)
	_time_mats.append(sm)
	return mi

func _get_or_create_layer_mats(layer: ParallaxDepthLayer3D, rim_strength: float, aerial: float) -> Dictionary:
	var solid_sh := load("res://shaders/parallax/parallax_atmos_solid.gdshader") as Shader
	var glow_sh := load("res://shaders/parallax/parallax_atmos_glow.gdshader") as Shader

	var dict: Dictionary = { "_layer": layer }
	for sname in ["PX_SteelDark", "PX_SteelMid", "PX_SteelLight", "PX_AccentMoss"]:
		var m := ShaderMaterial.new()
		m.shader = solid_sh
		m.set_shader_parameter("aerial_factor", aerial)
		m.set_shader_parameter("rim_strength", rim_strength)
		m.set_shader_parameter("mist_bot_y", layer.mist_bot_y)
		m.set_shader_parameter("mist_top_y", layer.mist_top_y)
		m.set_shader_parameter("mist_strength", layer.mist_strength)
		dict[sname] = m

	var glow_modes := {
		"PX_GlowPrimary": 0,
		"PX_GlowSecondary": 0,
		"PX_GlowBeacon": 1,
		"PX_WindowGrid": 2,
		"PX_HoloSign": 3,
	}
	for gname in glow_modes:
		var gm := ShaderMaterial.new()
		gm.shader = glow_sh
		gm.set_shader_parameter("glow_mode", glow_modes[gname])
		gm.set_shader_parameter("aerial_factor", aerial)
		gm.set_shader_parameter("mist_bot_y", layer.mist_bot_y)
		gm.set_shader_parameter("mist_top_y", layer.mist_top_y)
		gm.set_shader_parameter("mist_strength", layer.mist_strength * 0.85)
		dict[gname] = gm
		_time_mats.append(gm)

	_layer_mat_sets.append(dict)
	return dict

func _prepare_layer_mesh(model_name: String, layer: ParallaxDepthLayer3D, mat_set: Dictionary) -> Mesh:
	var cache_key := "%d_%s" % [layer.layer_index, model_name]
	if _mesh_cache.has(cache_key):
		return _mesh_cache[cache_key]

	var path := MODEL_DIR + model_name + _SHADED_GLB_EXTS
	if not ResourceLoader.exists(path):
		push_warning("ParallaxCity3D: Missing model " + path)
		return null
	var ps := load(path) as PackedScene
	if ps == null:
		return null
	var inst := ps.instantiate()
	var meshes := inst.find_children("*", "MeshInstance3D", true, false)
	if meshes.is_empty():
		inst.free()
		return null
	var mi := meshes[0] as MeshInstance3D
	if mi == null or mi.mesh == null:
		inst.free()
		return null

	var dup := mi.mesh.duplicate() as Mesh
	for s in dup.get_surface_count():
		var orig := dup.surface_get_material(s)
		if orig == null:
			continue
		var mname := orig.resource_name
		if mat_set.has(mname):
			dup.surface_set_material(s, mat_set[mname])
	inst.free()
	_mesh_cache[cache_key] = dup
	return dup

func _apply_visual_state(st: Dictionary) -> void:
	if _sky_mat:
		_sky_mat.set_shader_parameter("zenith_col", st["sky_zenith"])
		_sky_mat.set_shader_parameter("upper_col", st["sky_upper"])
		_sky_mat.set_shader_parameter("mid_col", st["sky_mid"])
		_sky_mat.set_shader_parameter("horizon_col", st["sky_horizon"])
		_sky_mat.set_shader_parameter("nadir_col", st["sky_nadir"])
		_sky_mat.set_shader_parameter("nebula_col", st["nebula_color"])
		_sky_mat.set_shader_parameter("star_intensity", float(st["star_intensity"]))
		_sky_mat.set_shader_parameter("nebula_intensity", float(st["nebula_intensity"]))

	if _planet_mat:
		_planet_mat.set_shader_parameter("lit_col", st["planet_lit"])
		_planet_mat.set_shader_parameter("rim_col", st["planet_rim"])
		_planet_mat.set_shader_parameter("cloud_col", st["planet_cloud"])
		_planet_mat.set_shader_parameter("sky_blend_col", st["sky_mid"])

	if _moon_mat:
		_moon_mat.set_shader_parameter("lit_col", st["moon_lit"])
		_moon_mat.set_shader_parameter("rim_col", st["planet_rim"])
		_moon_mat.set_shader_parameter("sky_blend_col", st["sky_upper"])

	var st_sc := float(st.get("space_station_scale", 1.0))
	for i in _space_stations.size():
		if is_instance_valid(_space_stations[i]):
			var base_s := 1.15 if i == 0 else 1.32
			_space_stations[i].scale = Vector3.ONE * base_s * st_sc

	var fog_col: Color = st["horizon_fog"]
	var valley_col: Color = st["valley_mist"]
	var rim_col: Color = st["rim_color"]
	var glow_p: Color = st["glow_primary"]
	var glow_s: Color = st["glow_secondary"]
	var glow_b: Color = st["glow_beacon"]
	var win_w: Color = st["window_warm"]
	var energy := float(st["glow_energy"]) + _flash_intensity

	for mat_set in _layer_mat_sets:
		var layer_ref: ParallaxDepthLayer3D = mat_set["_layer"]
		if not layer_ref.visible:
			continue
		var lf := fog_col.lerp(valley_col, 0.35 if layer_ref.layer_index >= 3 else 0.10)
		(mat_set["PX_SteelDark"] as ShaderMaterial).set_shader_parameter("albedo_col", st["steel_dark"])
		(mat_set["PX_SteelMid"] as ShaderMaterial).set_shader_parameter("albedo_col", st["steel_mid"])
		(mat_set["PX_SteelLight"] as ShaderMaterial).set_shader_parameter("albedo_col", st["steel_light"])
		(mat_set["PX_AccentMoss"] as ShaderMaterial).set_shader_parameter("albedo_col", st["moss_color"])

		for sk in ["PX_SteelDark", "PX_SteelMid", "PX_SteelLight", "PX_AccentMoss"]:
			var sm := mat_set[sk] as ShaderMaterial
			sm.set_shader_parameter("fog_col", lf)
			sm.set_shader_parameter("rim_col", rim_col)

		(mat_set["PX_GlowPrimary"] as ShaderMaterial).set_shader_parameter("glow_col", glow_p)
		(mat_set["PX_GlowSecondary"] as ShaderMaterial).set_shader_parameter("glow_col", glow_s)
		(mat_set["PX_GlowBeacon"] as ShaderMaterial).set_shader_parameter("glow_col", glow_b)
		(mat_set["PX_WindowGrid"] as ShaderMaterial).set_shader_parameter("glow_col", glow_p)
		(mat_set["PX_WindowGrid"] as ShaderMaterial).set_shader_parameter("secondary_col", glow_s)
		(mat_set["PX_WindowGrid"] as ShaderMaterial).set_shader_parameter("warm_col", win_w)
		(mat_set["PX_HoloSign"] as ShaderMaterial).set_shader_parameter("glow_col", glow_p)
		(mat_set["PX_HoloSign"] as ShaderMaterial).set_shader_parameter("secondary_col", glow_s)

		for gk in ["PX_GlowPrimary", "PX_GlowSecondary", "PX_GlowBeacon", "PX_WindowGrid", "PX_HoloSign"]:
			var gm := mat_set[gk] as ShaderMaterial
			gm.set_shader_parameter("fog_col", lf)
			var g_mul := energy * (1.28 if gk == "PX_GlowBeacon" else (0.58 if gk == "PX_WindowGrid" else 1.0))
			gm.set_shader_parameter("glow_energy", g_mul)

	if _mist_enabled:
		for i in _mist_mats.size():
			if i < _mist_nodes.size() and is_instance_valid(_mist_nodes[i]):
				var mn := _mist_nodes[i]
				var par := mn.get_parent() as Node3D
				if not mn.visible or (par != null and not par.visible):
					continue
			var mm := _mist_mats[i]
			var is_sky := mm.render_priority <= -80
			mm.set_shader_parameter("mist_col", st["cloud_color"] if is_sky else valley_col)
			mm.set_shader_parameter("opacity", float(st["cloud_opacity"]) if is_sky else float(st["mist_opacity"]))

func _lerp_state_into(a: Dictionary, b: Dictionary, t: float, out: Dictionary) -> void:
	for k in a:
		var va = a[k]
		var vb = b[k]
		if va is Color:
			out[k] = (va as Color).lerp(vb as Color, t)
		elif va is float or va is int:
			out[k] = lerpf(float(va), float(vb), t)
		else:
			out[k] = vb

func _lerp_state(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var out := {}
	_lerp_state_into(a, b, t, out)
	return out

func _process(delta: float) -> void:
	if not visible:
		return

	_anim_time += delta
	for tm in _time_mats:
		tm.set_shader_parameter("time_sec", _anim_time)

	# Smooth Sector Profile Transition
	if _transition_blend < 1.0:
		_transition_blend = minf(1.0, _transition_blend + delta / TRANSITION_DURATION)
		var smooth_t := _transition_blend * _transition_blend * (3.0 - 2.0 * _transition_blend)
		_lerp_state_into(_cur_state, _target_state, smooth_t, _blended_state)
		_apply_visual_state(_blended_state)
		if _transition_blend >= 1.0:
			_cur_state = _target_state.duplicate()
			_blended_state = _cur_state.duplicate()

	# Subtle distant energy pulse (Sector 3 Plasma / Sector 5 Citadel storm)
	var flash_rate := float(_cur_state.get("energy_flash_rate", 0.0))
	if flash_rate > 0.05:
		_flash_timer -= delta
		if _flash_timer <= 0.0:
			_flash_timer = randf_range(2.2, 5.5) / maxf(0.25, flash_rate)
			_flash_intensity = 0.65 * flash_rate
		if _flash_intensity > 0.001:
			_flash_intensity = maxf(0.0, _flash_intensity - delta * 1.4)
			if _sky_mat:
				_sky_mat.set_shader_parameter("nebula_intensity", float(_cur_state.get("nebula_intensity", 0.9)) + _flash_intensity * 0.55)

	# Lightweight background animations (Orbital structure rotation, Satellites, Traffic)
	if is_instance_valid(_orbital_ring):
		var spin := float(_cur_state.get("orbital_spin_speed", 0.04))
		_orbital_ring.rotation.y = deg_to_rad(22.0) + sin(_anim_time * spin) * 0.08

	for s in _satellites:
		var sat: Node3D = s["node"]
		if is_instance_valid(sat):
			var ph := float(s["phase"])
			sat.position.y = float(s["base_y"]) + sin(_anim_time * 0.45 + ph) * 1.2
			sat.rotation.z = sin(_anim_time * 0.25 + ph) * 0.14

	if is_instance_valid(_traffic_mmi) and _traffic_mmi.visible and _traffic_mmi.multimesh != null:
		var mm := _traffic_mmi.multimesh
		var spd_mult := float(_cur_state.get("traffic_speed_mult", 1.0))
		var half_span := _layer_midground.repeat_size * 0.5
		var cam_local_x := _layer_midground.get_cam_local_x()
		var active_t := mm.visible_instance_count if mm.visible_instance_count >= 0 else _traffic_xs.size()
		for i in mini(active_t, _traffic_xs.size()):
			_traffic_xs[i] += _traffic_dirs[i] * _traffic_spds[i] * spd_mult * delta
			var wx := cam_local_x + fposmod(_traffic_xs[i] - cam_local_x + half_span, _layer_midground.repeat_size) - half_span
			var yaw := 0.0 if _traffic_dirs[i] > 0.0 else PI
			var bob := sin(_anim_time * 1.6 + float(i)) * 0.25
			var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3.ONE * 0.92)
			mm.set_instance_transform(i, Transform3D(basis, Vector3(wx, _traffic_ys[i] + bob, _traffic_zs[i])))

func sync_parallax(main_cam: Camera3D) -> void:
	if main_cam == null or not visible:
		return
	_last_cam_ref = main_cam
	if _debug_overlay and _debug_overlay.target_camera == null:
		_debug_overlay.target_camera = main_cam

	var cam_pos := main_cam.global_position
	var cam_fwd := -main_cam.global_basis.z
	var vp := get_viewport().get_visible_rect().size
	var aspect := maxf(1.0, vp.x / maxf(1.0, vp.y))

	var half_h := 6.5
	if main_cam.has_method("get_current_view_half_height"):
		half_h = float(main_cam.call("get_current_view_half_height"))
	var focus_pt := Vector2(cam_pos.x, 1.05)
	if main_cam.has_method("get_focus_point"):
		focus_pt = main_cam.call("get_focus_point")
	var pitch_deg: float = float(main_cam.get("perspective_pitch_deg")) if main_cam.get("perspective_pitch_deg") != null else 4.2

	# Layer00_Sky fills entire frustum cleanly at any aspect ratio or zoom
	var sky_dist := 142.0
	var sky_half_h := sky_dist * tan(deg_to_rad(main_cam.fov * 0.5))
	_layer_sky.global_position = Vector3.ZERO
	if is_instance_valid(_sky_quad):
		_sky_quad.global_position = cam_pos + cam_fwd * sky_dist
		_sky_quad.global_rotation = main_cam.global_rotation
		_sky_quad.scale = Vector3(sky_half_h * 2.0 * maxf(aspect, 2.6) * 1.25, sky_half_h * 2.0 * 1.25, 1.0)
	if _sky_mat:
		_sky_mat.set_shader_parameter("sky_scroll_u", (cam_pos.x - 4.0) * 0.0008)

	# Keep high sky clouds drifting softly in front of SkyBackdrop
	for c in _layer_sky.get_children():
		if c != _sky_quad and c is Node3D:
			var n := c as Node3D
			var idx := n.name.to_int()
			var base_x := -80.0 + float(idx) * 85.0
			var span := 260.0
			var cloud_x := cam_pos.x + fposmod(base_x - _anim_time * 0.55 - cam_pos.x + span * 0.5, span) - span * 0.5
			var cloud_y := cam_pos.y + 16.0 + float(idx % 2) * 8.0
			n.global_position = Vector3(cloud_x, cloud_y, cam_pos.z - 132.0)
			n.global_rotation = main_cam.global_rotation

	# Update independent depth layers (Layer01 .. Layer06)
	for i in range(1, _layers.size()):
		var l := _layers[i]
		if l.visible:
			l.update_parallax(cam_pos, focus_pt, half_h, main_cam.fov, pitch_deg, 4.0, 1.05)

	# Sync horizon mist base Y per layer only when layer Y changes to avoid ~54 redundant uniform uploads/frame
	for mat_set in _layer_mat_sets:
		var layer_ref: ParallaxDepthLayer3D = mat_set["_layer"]
		if not layer_ref.visible:
			continue
		var by := layer_ref.global_position.y
		var lid := layer_ref.layer_index
		if _last_layer_base_ys.has(lid) and absf(by - float(_last_layer_base_ys[lid])) < 0.0005:
			continue
		_last_layer_base_ys[lid] = by
		for k in mat_set:
			if k != "_layer":
				(mat_set[k] as ShaderMaterial).set_shader_parameter("layer_base_y", by)
