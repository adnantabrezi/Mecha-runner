class_name TheLastSignalCinematic
extends Node3D

signal finished

var _ui_layer: CanvasLayer
var _fade_rect: ColorRect
var _speaker_lbl: Label
var _chapter_lbl: Label
var _caption_lbl: Label
var _hint_lbl: Label
var _skip_btn: Button
var _pips: Array[ColorRect] = []
var _cam: Camera3D
var _stage_root: Node3D
var _sun: DirectionalLight3D
var _sky_quad: MeshInstance3D
var _sky_mat: ShaderMaterial

var _scene_roots: Array[Node3D] = []
var _saved_main_sun: DirectionalLight3D = null
var _saved_main_sun_vis: bool = true
var _saved_world_env: WorldEnvironment = null
var _saved_env_res: Environment = null
var _cin_env: Environment = null

var _elapsed: float = 0.0
var _total_grace: float = 0.0
var _scene_idx: int = -1
var _active: bool = false
var _finishing: bool = false
var _finish_t: float = 0.0
var _on_done: Callable = Callable()
var _prev_skip_key: bool = false
var _last_caption: String = ""
var _caption_fade_t: float = 1.0

const SCENES := [
	{
		"dur": 8.4, "mood": 0,
		"tag": "01 / 05 // EARTH UNDER AEGIS",
		"channel": "AEGIS ORBITAL ARCHIVE // PRE-COLLAPSE",
		"lines": [
			"Humanity built AEGIS to guard the orbital grid.",
			"For decades, every metropolis ran in silent harmony.",
			"Until the day... the network stopped listening.",
		]
	},
	{
		"dur": 7.2, "mood": 1,
		"tag": "02 / 05 // THE SIGNAL",
		"channel": "SEISMIC TELEMETRY // DEPTH -4.2 KM",
		"lines": [
			"SEISMIC ANOMALY // DEPTH -4.2 KM — UNKNOWN SIGNAL BREACH.",
			"AEGIS DIRECTIVE OVERRIDE: 100% — ALL UNITS HOSTILE.",
		]
	},
	{
		"dur": 8.2, "mood": 2,
		"tag": "03 / 05 // PROJECT MECHA-01",
		"channel": "SUB-LEVEL 09 // HANGAR TELEMETRY",
		"lines": [
			"Deep below Sub-Level 09, one prototype stayed offline.",
			"PROJECT MECHA-01: Reactor hot. Ignition sequence engaged.",
		]
	},
	{
		"dur": 7.6, "mood": 2,
		"tag": "04 / 05 // FIRST CONTACT",
		"channel": "SURFACE PERIMETER // LIVE COMBAT LOG",
		"lines": [
			"AEGIS perimeter patrol locked on!",
			"Evolution protocol confirmed. Hostile patrol neutralized.",
		]
	},
	{
		"dur": 7.4, "mood": 2,
		"tag": "05 / 05 // THE LAST SIGNAL",
		"channel": "COMMAND DIRECTIVE // FINAL PROTOCOL",
		"lines": [
			"Breach every Sector Vault. Destroy the Titan Citadel.",
			"You are our last signal.",
		]
	},
]

# Scene 1: Metropolis & corruption shader uniforms
var _s1_planet_mat: ShaderMaterial
var _s1_moon_mat: ShaderMaterial
var _s1_sat: Node3D
var _s1_sat_aura: MeshInstance3D
var _s1_override_beam: MeshInstance3D
var _s1_drones: Array[Dictionary] = []
var _s1_solid_mats: Array[Dictionary] = []
var _s1_glow_mats: Array[Dictionary] = []
var _s1_mist_mats: Array[ShaderMaterial] = []
var _s1_corrupt_blend: float = 0.0

# Scene 2: Subterranean Signal Vault
var _s2_ring: Node3D
var _s2_beam: Node3D
var _s2_beam_base_scale := Vector3.ONE
var _s2_core_light: OmniLight3D
var _s2_rim_light: OmniLight3D
var _s2_floor_glow: MeshInstance3D
var _s2_spark_cd: float = 0.0

# Scene 3: Sub-Level 09 Lab Bay & Launch Tunnel
var _s3_arm_l: Node3D
var _s3_arm_r: Node3D
var _s3_door_up: Node3D
var _s3_door_dn: Node3D
var _s3_door_up_base := Vector3.ZERO
var _s3_door_dn_base := Vector3.ZERO
var _s3_car_wrap: Node3D
var _s3_car: CarVisual3D
var _s3_main_light: OmniLight3D
var _s3_warn_light: OmniLight3D
var _s3_tunnel_lights: Array[OmniLight3D] = []
var _s3_tunnel_strips: Array[MeshInstance3D] = []
var _s3_car_prev_x: float = -0.5

# Scene 4: Broken Highway & Transformation
var _s4_car_wrap: Node3D
var _s4_car: CarVisual3D
var _s4_mech_wrap: Node3D
var _s4_mech: TransformerVisual3D
var _s4_drone: Node3D
var _s4_turret: Node3D
var _s4_lock_beam: MeshInstance3D
var _s4_lock_reticle: Node3D
var _s4_bolt_group: Node3D
var _s4_bolt_start := Vector3.ZERO
var _s4_car_prev_x: float = -13.5
var _s4_glow_mats: Array[ShaderMaterial] = []

# Scene 5: Cliff Overlook & Titan Citadel
var _s5_mech_wrap: Node3D
var _s5_mech: TransformerVisual3D
var _s5_citadel_beacon: Node3D
var _s5_citadel_beam: MeshInstance3D
var _s5_citadel_light: OmniLight3D
var _s5_mech_prev_x: float = -1.6
var _s5_time_mats: Array[ShaderMaterial] = []

var _sfx_flags: Dictionary = {}
var _cam_shake_t: float = 0.0
var _cam_shake_amp: float = 0.0
var _cs_mat_cache: Dictionary = {}

const STAGE_Z := 260.0

func play(main_cam: Camera3D, on_done: Callable) -> void:
	_on_done = on_done
	_active = true
	_finishing = false
	_finish_t = 0.0
	_elapsed = 0.0
	_total_grace = 0.0
	_scene_idx = -1
	_sfx_flags.clear()
	_prev_skip_key = Input.is_key_pressed(KEY_ESCAPE) or Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_ENTER)

	_stage_root = Node3D.new()
	_stage_root.name = "TheLastSignalStage"
	_stage_root.position = Vector3(0.0, 0.0, STAGE_Z)
	add_child(_stage_root)

	_take_lighting_control()

	_sun = DirectionalLight3D.new()
	_sun.light_color = Color(0.95, 0.97, 1.0)
	_sun.light_energy = 0.95
	_sun.shadow_enabled = false
	_sun.rotation_degrees = Vector3(-38.0, -28.0, 0.0)
	_stage_root.add_child(_sun)

	_cam = Camera3D.new()
	_cam.fov = 38.0
	_cam.near = 0.2
	_cam.far = 260.0
	_cam.cull_mask = SciFiVisual3D.VIS_DEFAULT
	_stage_root.add_child(_cam)
	_cam.make_current()
	if main_cam:
		main_cam.set("external_disabled", true)

	_build_sky_backdrop()
	_build_dioramas()
	_build_ui()
	_enter_scene(0)

func _exit_tree() -> void:
	_restore_lighting_control()

func _take_lighting_control() -> void:
	var gm := get_parent()
	if gm == null:
		return
	var msun: Variant = gm.get("_sun")
	if msun is DirectionalLight3D:
		_saved_main_sun = msun as DirectionalLight3D
		_saved_main_sun_vis = _saved_main_sun.visible
		_saved_main_sun.visible = false
	var menv: Variant = gm.get("_world_env")
	if menv is WorldEnvironment:
		_saved_world_env = menv as WorldEnvironment
		_saved_env_res = _saved_world_env.environment
		if _saved_env_res:
			_cin_env = _saved_env_res.duplicate() as Environment
			_cin_env.background_mode = Environment.BG_COLOR
			_cin_env.background_color = Color(0.02, 0.03, 0.06)
			_cin_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			_cin_env.ambient_light_color = Color(0.18, 0.24, 0.38)
			_cin_env.ambient_light_energy = 0.35
			_cin_env.glow_hdr_threshold = 1.65
			_cin_env.glow_intensity = 0.28
			_saved_world_env.environment = _cin_env

func _restore_lighting_control() -> void:
	if is_instance_valid(_saved_main_sun):
		_saved_main_sun.visible = _saved_main_sun_vis
		_saved_main_sun = null
	if is_instance_valid(_saved_world_env) and _saved_env_res != null:
		_saved_world_env.environment = _saved_env_res
		_saved_world_env = null
		_saved_env_res = null

func _build_sky_backdrop() -> void:
	_sky_quad = MeshInstance3D.new()
	_sky_quad.name = "CinematicSkyQuad"
	var qm := QuadMesh.new()
	qm.size = Vector2(360.0, 210.0)
	_sky_quad.mesh = qm
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = load("res://shaders/parallax/parallax_sky.gdshader")
	_sky_mat.render_priority = -100
	_sky_quad.material_override = _sky_mat
	_sky_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sky_quad.position = Vector3(0.0, 0.0, -165.0)
	_cam.add_child(_sky_quad)

func _set_sky_palette(zen: Color, up: Color, mid: Color, hor: Color, nad: Color, neb: Color, star_int: float, neb_int: float) -> void:
	if _sky_mat == null:
		return
	_sky_mat.set_shader_parameter("zenith_col", zen)
	_sky_mat.set_shader_parameter("upper_col", up)
	_sky_mat.set_shader_parameter("mid_col", mid)
	_sky_mat.set_shader_parameter("horizon_col", hor)
	_sky_mat.set_shader_parameter("nadir_col", nad)
	_sky_mat.set_shader_parameter("nebula_col", neb)
	_sky_mat.set_shader_parameter("star_intensity", star_int)
	_sky_mat.set_shader_parameter("nebula_intensity", neb_int)

func _build_dioramas() -> void:
	_scene_roots.clear()
	_build_scene_1_city()
	_build_scene_2_cavern()
	_build_scene_3_lab()
	_build_scene_4_highway()
	_build_scene_5_outpost()
	for sr in _scene_roots:
		sr.visible = false

func _make_scene_root(sname: String) -> Node3D:
	var root := Node3D.new()
	root.name = sname
	_stage_root.add_child(root)
	_scene_roots.append(root)
	return root

# --- Shader material factory using the exact ParallaxCity3D shaders ---
func _make_px_shader_set(prof: ParallaxSectorProfile, aerial: float, mist_str: float, mist_bot: float, mist_top: float) -> Dictionary:
	var solid_shader := load("res://shaders/parallax/parallax_atmos_solid.gdshader")
	var glow_shader := load("res://shaders/parallax/parallax_atmos_glow.gdshader")

	var mk_solid := func(albedo: Color, shade: float, rim_s: float) -> ShaderMaterial:
		var m := ShaderMaterial.new()
		m.shader = solid_shader
		m.set_shader_parameter("albedo_col", albedo)
		m.set_shader_parameter("rim_col", prof.rim_color)
		m.set_shader_parameter("rim_strength", rim_s)
		m.set_shader_parameter("fog_col", prof.horizon_fog)
		m.set_shader_parameter("aerial_factor", aerial)
		m.set_shader_parameter("mist_bot_y", mist_bot)
		m.set_shader_parameter("mist_top_y", mist_top)
		m.set_shader_parameter("mist_strength", mist_str)
		m.set_shader_parameter("surface_shade", shade)
		return m

	var mk_glow := func(mode: int, col: Color, energy: float) -> ShaderMaterial:
		var m := ShaderMaterial.new()
		m.shader = glow_shader
		m.set_shader_parameter("glow_mode", mode)
		m.set_shader_parameter("glow_col", col)
		m.set_shader_parameter("secondary_col", prof.glow_secondary)
		m.set_shader_parameter("warm_col", prof.window_warm)
		m.set_shader_parameter("glow_energy", energy)
		m.set_shader_parameter("fog_col", prof.horizon_fog)
		m.set_shader_parameter("aerial_factor", aerial * 0.85)
		m.set_shader_parameter("mist_bot_y", mist_bot)
		m.set_shader_parameter("mist_top_y", mist_top)
		m.set_shader_parameter("mist_strength", mist_str * 0.80)
		return m

	return {
		"PX_SteelDark": mk_solid.call(prof.steel_dark, 0.92, 0.25),
		"PX_SteelMid": mk_solid.call(prof.steel_mid, 1.00, 0.44),
		"PX_SteelLight": mk_solid.call(prof.steel_light, 1.08, 0.62),
		"PX_AccentMoss": mk_solid.call(prof.moss_color, 0.95, 0.22),
		"PX_GlowPrimary": mk_glow.call(0, prof.glow_primary, prof.glow_energy * 0.72),
		"PX_GlowSecondary": mk_glow.call(0, prof.glow_secondary, prof.glow_energy * 0.66),
		"PX_GlowBeacon": mk_glow.call(1, prof.glow_beacon, prof.glow_energy * 0.82),
		"PX_WindowGrid": mk_glow.call(2, prof.glow_primary, prof.glow_energy * 0.75),
		"PX_HoloSign": mk_glow.call(3, prof.glow_primary, prof.glow_energy * 0.72),
	}

func _make_mist_band(size: Vector2, col: Color, opacity: float, speed: float, z_pos: float, pos: Vector3, r_prio: int) -> Dictionary:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/parallax/parallax_mist_drift.gdshader")
	mat.set_shader_parameter("mist_col", col)
	mat.set_shader_parameter("opacity", opacity)
	mat.set_shader_parameter("drift_speed", speed)
	mat.render_priority = r_prio
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = size
	q.mesh = qm
	q.material_override = mat
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.position = Vector3(pos.x, pos.y, z_pos)
	return { "node": q, "mat": mat }

# --- Tune raw Blender CS_* materials into rich cinematic cyber-steel / stone ---
func _tune_cs_materials(root: Node) -> void:
	const CS_PALETTE := {
		"CS_DarkConcrete": [Color(0.07, 0.08, 0.12), 0.10, 0.82, Color.BLACK],
		"CS_LightConcrete": [Color(0.16, 0.19, 0.25), 0.12, 0.74, Color.BLACK],
		"CS_WeatheredStone": [Color(0.14, 0.14, 0.18), 0.06, 0.88, Color.BLACK],
		"CS_EarthSoil": [Color(0.11, 0.09, 0.08), 0.04, 0.90, Color.BLACK],
		"CS_Gunmetal": [Color(0.11, 0.14, 0.19), 0.56, 0.44, Color.BLACK],
		"CS_ArmorSteel": [Color(0.22, 0.26, 0.33), 0.58, 0.36, Color.BLACK],
		"CS_TitaniumRim": [Color(0.42, 0.48, 0.56), 0.65, 0.28, Color.BLACK],
		"CS_GlassDark": [Color(0.04, 0.08, 0.14), 0.35, 0.16, Color.BLACK],
		"CS_MossGreen": [Color(0.08, 0.26, 0.14), 0.04, 0.78, Color.BLACK],
		"CS_FoliageBright": [Color(0.13, 0.36, 0.19), 0.04, 0.70, Color.BLACK],
		"CS_HazardYellow": [Color(0.86, 0.64, 0.10), 0.20, 0.42, Color(0.28, 0.18, 0.02)],
		"CS_GlowCyan": [Color(0.08, 0.86, 0.98), 0.05, 0.22, Color(0.10, 1.55, 1.90)],
		"CS_GlowCrimson": [Color(0.95, 0.14, 0.24), 0.05, 0.22, Color(1.90, 0.18, 0.30)],
		"CS_GlowMagenta": [Color(0.90, 0.22, 0.78), 0.05, 0.22, Color(1.65, 0.25, 1.25)],
		"CS_GlowAmber": [Color(1.00, 0.68, 0.14), 0.05, 0.24, Color(1.75, 0.95, 0.14)],
	}
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var orig := mi.mesh.surface_get_material(s)
			if not (orig is StandardMaterial3D):
				continue
			var mname := (orig as StandardMaterial3D).resource_name
			if not CS_PALETTE.has(mname):
				continue
			if not _cs_mat_cache.has(mname):
				var spec: Array = CS_PALETTE[mname]
				var mat := (orig as StandardMaterial3D).duplicate() as StandardMaterial3D
				mat.albedo_color = spec[0]
				mat.metallic = float(spec[1])
				mat.roughness = float(spec[2])
				var em: Color = spec[3]
				if em.r > 0.01 or em.g > 0.01 or em.b > 0.01:
					mat.emission_enabled = true
					var peak := maxf(1.0, maxf(em.r, maxf(em.g, em.b)))
					mat.emission = Color(em.r / peak, em.g / peak, em.b / peak, 1.0)
					mat.emission_energy_multiplier = peak
				else:
					mat.emission_enabled = false
				_cs_mat_cache[mname] = mat
			mi.set_surface_override_material(s, _cs_mat_cache[mname])

# --- Scene 1: Living Neon Metropolis under AEGIS Orbital Grid ---
func _build_scene_1_city() -> void:
	var root := _make_scene_root("Scene1_City")
	var p1 := ParallaxSectorProfile.create_profile(1) as ParallaxSectorProfile

	var far_set := _make_px_shader_set(p1, 0.64, 0.85, -10.0, 2.0)
	var mid_set := _make_px_shader_set(p1, 0.30, 0.70, -8.0, 1.5)
	var fg_set := _make_px_shader_set(p1, 0.08, 0.30, -7.0, 0.0)
	_s1_solid_mats = [
		{"set": far_set, "aerial": 0.64},
		{"set": mid_set, "aerial": 0.30},
		{"set": fg_set, "aerial": 0.08},
	]
	for ms in [far_set, mid_set, fg_set]:
		_s1_glow_mats.append(ms)

	# Celestial Planet, Crescent Moon, Orbital Ring & Space Station high in orbit
	var planet := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 18.0; sph.height = 36.0; sph.radial_segments = 44; sph.rings = 22
	planet.mesh = sph
	planet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_s1_planet_mat = ShaderMaterial.new()
	_s1_planet_mat.shader = load("res://shaders/parallax/parallax_planet.gdshader")
	_s1_planet_mat.set_shader_parameter("body_mode", 0.0)
	_s1_planet_mat.set_shader_parameter("lit_col", p1.planet_lit)
	_s1_planet_mat.set_shader_parameter("rim_col", p1.planet_rim)
	_s1_planet_mat.set_shader_parameter("cloud_col", p1.planet_cloud)
	_s1_planet_mat.set_shader_parameter("sky_blend_col", p1.sky_upper)
	planet.material_override = _s1_planet_mat
	planet.position = Vector3(14.0, 23.0, -78.0)
	root.add_child(planet)

	var moon := MeshInstance3D.new()
	var msph := SphereMesh.new()
	msph.radius = 3.8; msph.height = 7.6; msph.radial_segments = 32; msph.rings = 16
	moon.mesh = msph
	moon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_s1_moon_mat = ShaderMaterial.new()
	_s1_moon_mat.shader = load("res://shaders/parallax/parallax_planet.gdshader")
	_s1_moon_mat.set_shader_parameter("body_mode", 1.0)
	_s1_moon_mat.set_shader_parameter("lit_col", p1.moon_lit)
	_s1_moon_mat.set_shader_parameter("rim_col", p1.planet_rim)
	_s1_moon_mat.set_shader_parameter("sky_blend_col", p1.sky_upper)
	moon.material_override = _s1_moon_mat
	moon.position = Vector3(36.0, 28.0, -70.0)
	root.add_child(moon)

	var ring := _place_px_model(root, "parallax/Celestial_OrbitalRing", Vector3(-6.0, 22.0, -68.0), Vector3.ONE * 0.72, far_set)
	if ring:
		ring.rotation_degrees = Vector3(10.0, 22.0, -14.0)
	_place_px_model(root, "parallax/Celestial_SpaceStation", Vector3(38.0, 21.0, -62.0), Vector3.ONE * 0.72, far_set)

	# AEGIS Guard Satellite prominent in upper sky
	_s1_sat = _place_px_model(root, "parallax/Celestial_Satellite", Vector3(23.0, 10.6, -22.0), Vector3.ONE * 0.62, fg_set)
	if _s1_sat:
		_s1_sat.rotation_degrees = Vector3(14.0, -28.0, 10.0)
	_s1_sat_aura = SciFiVisual3D.make_torus(1.8, 2.1, SciFiVisual3D.create_unlit_mat(Color(1.0, 0.14, 0.20, 0.85), true, true, 2.2), 32)
	_s1_sat_aura.position = Vector3(23.0, 10.6, -22.0)
	_s1_sat_aura.visible = false
	root.add_child(_s1_sat_aura)

	_s1_override_beam = SciFiVisual3D.make_cylinder(0.45, 24.0, SciFiVisual3D.create_unlit_mat(Color(1.0, 0.12, 0.20, 0.72), true, true, 2.4), false)
	_s1_override_beam.position = Vector3(23.0, 0.0, -22.0)
	_s1_override_beam.visible = false
	root.add_child(_s1_override_beam)

	# Distant alpine ridge & hazy mega-skyline
	_place_px_model(root, "parallax/Distant_MountainRidge_A", Vector3(-18.0, -2.0, -54.0), Vector3(1.15, 1.85, 1.0), far_set)
	_place_px_model(root, "parallax/Distant_MountainRidge_B", Vector3(36.0, -2.0, -56.0), Vector3(1.20, 1.95, 1.0), far_set)
	for dx in [-14.0, 18.0, 50.0]:
		_place_px_model(root, "parallax/Distant_MegaSkyline_A", Vector3(dx, -2.5, -42.0), Vector3.ONE * 0.78, far_set)

	# Varied cyber-metropolis towers (grounded below mist horizon)
	var towers := [
		["parallax/Mid_ArcologyTower", Vector3(-14.0, -1.6, -22.0), 0.58],
		["parallax/Mid_CyberDomeTower", Vector3(-3.0, -1.4, -19.5), 0.62],
		["parallax/Mid_NeonBillboardTower", Vector3(7.5, -1.2, -17.5), 0.60],
		["parallax/Hero_S1_OvergrownRuin", Vector3(17.5, -1.4, -20.0), 0.64],
		["parallax/Mid_TwinSpireHolo", Vector3(27.5, -1.2, -18.5), 0.62],
		["parallax/Ind_FactoryComplex", Vector3(36.5, -1.8, -16.5), 0.56],
		["parallax/Mid_ArcologyTower", Vector3(46.0, -1.5, -21.0), 0.60],
		["parallax/Ind_ConduitTower", Vector3(2.0, -1.8, -14.0), 0.52],
	]
	for t in towers:
		_place_px_model(root, t[0], t[1], Vector3.ONE * float(t[2]), mid_set)

	# Continuous elevated Mag-Lev Viaduct (16m * 0.72 = 11.52m exact repeat spacing)
	var via_scale := 0.72
	var via_step := 16.0 * via_scale
	for i in range(-2, 6):
		_place_px_model(root, "parallax/Ind_ViaductBridge", Vector3(float(i) * via_step, -3.2, -8.5), Vector3.ONE * via_scale, fg_set)

	# Atmospheric valley mist hiding lower tower bases seamlessly
	var m1 := _make_mist_band(Vector2(150.0, 18.0), p1.valley_mist, 0.42, 0.016, -28.0, Vector3(18.0, -0.5, 0.0), -50)
	root.add_child(m1["node"]); _s1_mist_mats.append(m1["mat"])
	var m2 := _make_mist_band(Vector2(130.0, 14.0), p1.horizon_fog, 0.36, 0.024, -12.0, Vector3(18.0, -2.8, 0.0), -25)
	root.add_child(m2["node"]); _s1_mist_mats.append(m2["mat"])

	# Moving skyway drone traffic
	for i in 12:
		var dr := _place_px_model(root, "parallax/Fg_DroneTraffic", Vector3(-12.0 + float(i) * 5.6, 1.8 + float(i % 3) * 1.8, -7.0 - float(i % 3) * 2.4), Vector3.ONE * 0.68, fg_set)
		if dr:
			var dir := 1.0 if (i % 2 == 0) else -1.0
			dr.rotation_degrees.y = 90.0 if dir > 0.0 else -90.0
			_s1_drones.append({ "node": dr, "x": dr.position.x, "dir": dir, "spd": 4.2 + float(i % 3) * 1.4 })

# --- Scene 2: Deep Subterranean Signal Vault (-4.2 km) ---
func _build_scene_2_cavern() -> void:
	var root := _make_scene_root("Scene2_Cavern")

	# Completely enclosed deep basalt subterranean chamber (zero exposed edges!)
	var rock_mat := SciFiVisual3D.get_mat("cin_s2_rock_dark", Color(0.04, 0.04, 0.06), 0.12, 0.18)
	var floor_slab := SciFiVisual3D.make_box(Vector3(60.0, 3.0, 36.0), rock_mat, false)
	floor_slab.position = Vector3(0.0, -3.55, -2.0)
	root.add_child(floor_slab)
	var back_wall := SciFiVisual3D.make_box(Vector3(60.0, 32.0, 3.0), rock_mat, false)
	back_wall.position = Vector3(0.0, 6.0, -7.2)
	root.add_child(back_wall)
	var ceil_slab := SciFiVisual3D.make_box(Vector3(60.0, 4.0, 28.0), rock_mat, false)
	ceil_slab.position = Vector3(0.0, 9.8, -2.0)
	root.add_child(ceil_slab)
	for sx in [-12.5, 12.5]:
		var wall := SciFiVisual3D.make_box(Vector3(6.0, 22.0, 18.0), rock_mat, false)
		wall.position = Vector3(sx, 3.0, -1.0)
		root.add_child(wall)

	var cav := SciFiVisual3D.instantiate_model("cutscene/Cin_SignalVaultCavern")
	if cav:
		_tune_cs_materials(cav)
		cav.position = Vector3(0.0, -1.2, -1.2)
		root.add_child(cav)
		_s2_ring = cav.find_child("Cin_SignalRing", true, false) as Node3D
		_s2_beam = cav.find_child("Cin_SignalBeam", true, false) as Node3D
		if _s2_beam:
			_s2_beam_base_scale = _s2_beam.scale
			_s2_beam.scale = Vector3(0.32, 0.15, 0.32)

	# Glowing seismic chasm energy disc on the cavern floor
	_s2_floor_glow = SciFiVisual3D.make_cylinder(2.2, 0.06, SciFiVisual3D.create_unlit_mat(Color(1.0, 0.14, 0.34, 0.85), true, true, 2.1), false)
	_s2_floor_glow.position = Vector3(0.0, -1.96, -1.8)
	root.add_child(_s2_floor_glow)

	_s2_core_light = OmniLight3D.new()
	_s2_core_light.light_color = Color(1.0, 0.16, 0.34)
	_s2_core_light.omni_range = 16.0
	_s2_core_light.light_energy = 2.2
	_s2_core_light.position = Vector3(0.0, 0.6, 0.6)
	root.add_child(_s2_core_light)

	_s2_rim_light = OmniLight3D.new()
	_s2_rim_light.light_color = Color(0.65, 0.16, 0.90)
	_s2_rim_light.omni_range = 20.0
	_s2_rim_light.light_energy = 1.9
	_s2_rim_light.position = Vector3(0.0, 4.4, 2.5)
	root.add_child(_s2_rim_light)

	for lx in [-5.8, 5.8]:
		var side_l := OmniLight3D.new()
		side_l.light_color = Color(0.95, 0.18, 0.36)
		side_l.omni_range = 14.0
		side_l.light_energy = 1.65
		side_l.position = Vector3(lx, 0.8, 1.6)
		root.add_child(side_l)

# --- Scene 3: Sub-Level 09 Underground Lab Bay ---
func _build_scene_3_lab() -> void:
	var root := _make_scene_root("Scene3_Lab")
	_s3_tunnel_lights.clear()
	_s3_tunnel_strips.clear()

	# Fully enclosed dark industrial bunker + illuminated launch corridor (x = 8..34)
	var bunker_mat := SciFiVisual3D.get_mat("cin_s3_bunker", Color(0.05, 0.06, 0.09), 0.45, 0.45)
	var steel_rib_mat := SciFiVisual3D.get_mat("cin_s3_rib", Color(0.11, 0.14, 0.20), 0.55, 0.48)
	var floor_slab := SciFiVisual3D.make_box(Vector3(76.0, 3.0, 28.0), bunker_mat, false)
	floor_slab.position = Vector3(12.0, -3.5, -1.5)
	root.add_child(floor_slab)
	var ceil_slab := SciFiVisual3D.make_box(Vector3(76.0, 3.0, 26.0), bunker_mat, false)
	ceil_slab.position = Vector3(12.0, 7.3, -1.5)
	root.add_child(ceil_slab)
	var back_wall := SciFiVisual3D.make_box(Vector3(76.0, 14.0, 2.0), bunker_mat, false)
	back_wall.position = Vector3(12.0, 2.0, -6.4)
	root.add_child(back_wall)
	var left_wall := SciFiVisual3D.make_box(Vector3(3.0, 14.0, 20.0), bunker_mat, false)
	left_wall.position = Vector3(-11.2, 2.0, -1.5)
	root.add_child(left_wall)

	# Heavy bulkhead pocket above/around blast door so open door hides cleanly inside frame
	var bulkhead := SciFiVisual3D.make_box(Vector3(2.2, 3.6, 6.2), steel_rib_mat, false)
	bulkhead.position = Vector3(8.4, 5.1, -1.8)
	root.add_child(bulkhead)

	# Complete enclosed launch tunnel behind blast door (x = 9.5 .. 33.5)
	var tunnel_back := SciFiVisual3D.make_box(Vector3(28.0, 7.2, 1.0), steel_rib_mat, false)
	tunnel_back.position = Vector3(22.0, 1.6, -4.6)
	root.add_child(tunnel_back)
	var rail_mat := SciFiVisual3D.create_unlit_mat(Color(0.12, 0.88, 1.0), false, false, 1.4)
	for rz in [-2.4, -0.4]:
		var rail := SciFiVisual3D.make_box(Vector3(26.0, 0.08, 0.14), rail_mat, false)
		rail.position = Vector3(21.5, -1.94, rz)
		root.add_child(rail)

	for i in 5:
		var tx := 11.5 + float(i) * 4.4
		var arch_col := SciFiVisual3D.make_box(Vector3(0.65, 6.6, 0.7), steel_rib_mat, false)
		arch_col.position = Vector3(tx, 1.3, -4.0)
		root.add_child(arch_col)
		var strip_mat := StandardMaterial3D.new()
		strip_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		strip_mat.albedo_color = Color(0.06, 0.22, 0.30)
		var strip := SciFiVisual3D.make_box(Vector3(0.24, 4.8, 0.22), strip_mat, false)
		strip.position = Vector3(tx, 0.8, -3.55)
		root.add_child(strip)
		_s3_tunnel_strips.append(strip)

		var tl := OmniLight3D.new()
		tl.light_color = Color(0.18, 0.90, 1.0)
		tl.omni_range = 9.5
		tl.light_energy = 0.2
		tl.position = Vector3(tx, 2.4, -1.2)
		root.add_child(tl)
		_s3_tunnel_lights.append(tl)

	# Bright surface exit portal light at far end of tunnel
	var exit_portal := SciFiVisual3D.make_box(Vector3(0.6, 5.4, 4.8), SciFiVisual3D.create_unlit_mat(Color(0.45, 0.96, 1.0), false, false, 2.0), false)
	exit_portal.position = Vector3(33.5, 1.0, -1.8)
	root.add_child(exit_portal)

	var lab := SciFiVisual3D.instantiate_model("cutscene/Cin_UndergroundLabBay")
	if lab:
		_tune_cs_materials(lab)
		lab.position = Vector3(0.0, -2.0, -1.5)
		root.add_child(lab)
		_s3_arm_l = lab.find_child("Cin_GantryArm_L", true, false) as Node3D
		_s3_arm_r = lab.find_child("Cin_GantryArm_R", true, false) as Node3D
		_s3_door_up = lab.find_child("Cin_BlastDoor_Upper", true, false) as Node3D
		_s3_door_dn = lab.find_child("Cin_BlastDoor_Lower", true, false) as Node3D
		if _s3_door_up: _s3_door_up_base = _s3_door_up.position
		if _s3_door_dn: _s3_door_dn_base = _s3_door_dn.position

	_s3_car_wrap = Node3D.new()
	_s3_car_wrap.position = Vector3(-0.35, -1.64, -1.35)
	root.add_child(_s3_car_wrap)
	_s3_car = CarVisual3D.new()
	_s3_car_wrap.add_child(_s3_car)
	_s3_car.set_car_stage(1)
	_s3_car.sync_facing_immediate(1.0)
	_s3_car.apply_skin(UpgradeState.equipped_skin, UpgradeState.equipped_glow)

	_s3_warn_light = OmniLight3D.new()
	_s3_warn_light.light_color = Color(1.0, 0.45, 0.12)
	_s3_warn_light.omni_range = 14.0
	_s3_warn_light.light_energy = 1.1
	_s3_warn_light.position = Vector3(-1.5, 2.8, 1.5)
	root.add_child(_s3_warn_light)

	_s3_main_light = OmniLight3D.new()
	_s3_main_light.light_color = Color(0.24, 0.90, 1.0)
	_s3_main_light.omni_range = 16.0
	_s3_main_light.light_energy = 0.25
	_s3_main_light.position = Vector3(0.0, 1.4, 1.4)
	root.add_child(_s3_main_light)

# --- Scene 4: Broken Highway First Contact & Live Evolution ---
func _build_scene_4_highway() -> void:
	var root := _make_scene_root("Scene4_Highway")
	var p1 := ParallaxSectorProfile.create_profile(1) as ParallaxSectorProfile
	var far_set := _make_px_shader_set(p1, 0.62, 0.85, -10.0, 2.0)
	var mid_set := _make_px_shader_set(p1, 0.32, 0.72, -8.0, 1.5)
	_s4_glow_mats.clear()
	for k in ["PX_GlowPrimary", "PX_GlowSecondary", "PX_GlowBeacon", "PX_WindowGrid", "PX_HoloSign"]:
		_s4_glow_mats.append(far_set[k])
		_s4_glow_mats.append(mid_set[k])

	# Deep grounded terrain spanning well past camera + embankment behind road so NO skyscraper floats!
	TerrainVisual3D.build_ground_span(root, -34, 34, -2, -7, TerrainVisual3D.TerrainBiome.OVERGROWN_RUINS, false, false, null, -30, 30)
	var berm_mat := SciFiVisual3D.get_mat("cin_s4_berm", Color(0.07, 0.08, 0.12), 0.15, 0.30)
	var back_berm := SciFiVisual3D.make_box(Vector3(90.0, 6.0, 14.0), berm_mat, false)
	back_berm.position = Vector3(0.0, -4.5, -10.5)
	root.add_child(back_berm)

	var road_mat := SciFiVisual3D.get_mat("cin_s4_road", Color(0.10, 0.12, 0.16), 0.18, 0.36)
	var road := SciFiVisual3D.make_box(Vector3(68.0, 0.16, 4.4), road_mat, false)
	road.position = Vector3(0.0, -1.52, -0.4)
	root.add_child(road)
	var stripe_mat := SciFiVisual3D.create_unlit_mat(Color(0.18, 0.90, 1.0), false, false, 1.5)
	for sx in range(-28, 30, 4):
		var dash := SciFiVisual3D.make_box(Vector3(1.9, 0.04, 0.14), stripe_mat, false)
		dash.position = Vector3(float(sx), -1.43, 0.3)
		root.add_child(dash)

	# Grounded ruins & distant skyline + mountains
	_place_cs_prop(root, "cutscene/Cin_BrokenHighway", Vector3(4.2, -1.65, -4.2))
	_place_cs_prop(root, "cutscene/Cin_WreckedMechHulk", Vector3(-6.8, -1.5, -2.1))
	_place_cs_prop(root, "cutscene/Cin_RuinedSkyscraper_A", Vector3(-11.8, -1.65, -8.5))
	_place_cs_prop(root, "cutscene/Cin_RuinedSkyscraper_B", Vector3(13.0, -1.65, -8.8))

	_place_px_model(root, "parallax/Distant_MountainRidge_A", Vector3(-8.0, -2.0, -54.0), Vector3(1.2, 1.8, 1.0), far_set)
	_place_px_model(root, "parallax/Distant_MegaSkyline_A", Vector3(0.0, -2.5, -42.0), Vector3.ONE * 0.78, far_set)
	_place_px_model(root, "parallax/Mid_ArcologyTower", Vector3(-22.0, -1.5, -24.0), Vector3.ONE * 0.56, mid_set)
	_place_px_model(root, "parallax/Hero_S1_OvergrownRuin", Vector3(22.0, -1.5, -22.0), Vector3.ONE * 0.62, mid_set)
	var haze := _make_mist_band(Vector2(140.0, 18.0), p1.valley_mist, 0.38, 0.014, -26.0, Vector3(0.0, -0.5, 0.0), -50)
	root.add_child(haze["node"])

	# Car driving in -> transforms cleanly into Transformer Mech
	_s4_car_wrap = Node3D.new()
	_s4_car_wrap.position = Vector3(-13.5, -1.14, 0.0)
	root.add_child(_s4_car_wrap)
	_s4_car = CarVisual3D.new()
	_s4_car_wrap.add_child(_s4_car)
	_s4_car.set_car_stage(1)
	_s4_car.sync_facing_immediate(1.0)
	_s4_car.apply_skin(UpgradeState.equipped_skin, UpgradeState.equipped_glow)

	_s4_mech_wrap = Node3D.new()
	_s4_mech_wrap.position = Vector3(-3.0, -0.928, 0.0)
	_s4_mech_wrap.visible = false
	root.add_child(_s4_mech_wrap)
	_s4_mech = TransformerVisual3D.new()
	_s4_mech.transform_duration = 0.58
	_s4_mech_wrap.add_child(_s4_mech)
	_s4_mech.sync_facing_immediate(1.0)
	_s4_mech.apply_skin(UpgradeState.equipped_skin, UpgradeState.equipped_glow)

	# Hostile AEGIS patrol grounded on the highway
	_s4_drone = SciFiVisual3D.instantiate_model("CrawlerDrone")
	if _s4_drone:
		_s4_drone.position = Vector3(6.8, -1.5, 0.0)
		_s4_drone.scale = Vector3.ONE * 1.15
		_s4_drone.rotation_degrees.y = -78.0
		root.add_child(_s4_drone)
	_s4_turret = SciFiVisual3D.instantiate_model("LaserTurret")
	if _s4_turret:
		_s4_turret.position = Vector3(9.2, -1.5, -0.65)
		_s4_turret.scale = Vector3.ONE * 1.15
		_s4_turret.rotation_degrees.y = -78.0
		root.add_child(_s4_turret)

	# Target lock beam & lock-on reticle around hero
	var lock_mat := SciFiVisual3D.create_unlit_mat(Color(1.0, 0.16, 0.24, 0.90), true, true, 2.2)
	_s4_lock_beam = SciFiVisual3D.make_box(Vector3(1.0, 0.055, 0.055), lock_mat, false)
	_s4_lock_beam.visible = false
	root.add_child(_s4_lock_beam)

	_s4_lock_reticle = Node3D.new()
	_s4_lock_reticle.visible = false
	var r_ring := SciFiVisual3D.make_torus(0.95, 1.05, lock_mat, 24)
	r_ring.rotation_degrees.x = 90.0
	_s4_lock_reticle.add_child(r_ring)
	root.add_child(_s4_lock_reticle)

	# Sleek plasma bolt (core + aura + trailing fin)
	_s4_bolt_group = Node3D.new()
	_s4_bolt_group.visible = false
	root.add_child(_s4_bolt_group)
	var b_outer := SciFiVisual3D.make_box(Vector3(1.65, 0.26, 0.24), SciFiVisual3D.create_unlit_mat(Color(0.12, 0.92, 1.0, 0.88), true, true, 2.1), false)
	var b_core := SciFiVisual3D.make_box(Vector3(1.25, 0.11, 0.11), SciFiVisual3D.create_unlit_mat(Color(0.95, 1.0, 1.0, 0.98), true, true, 2.6), false)
	_s4_bolt_group.add_child(b_outer)
	_s4_bolt_group.add_child(b_core)

# --- Scene 5: Sector Outpost Overlooking the Titan Citadel ---
func _build_scene_5_outpost() -> void:
	var root := _make_scene_root("Scene5_Outpost")
	var p5 := ParallaxSectorProfile.create_profile(5) as ParallaxSectorProfile
	var far_set := _make_px_shader_set(p5, 0.60, 0.85, -14.0, 2.0)
	var mid_set := _make_px_shader_set(p5, 0.30, 0.72, -12.0, 0.0)
	for k in ["PX_GlowPrimary", "PX_GlowSecondary", "PX_GlowBeacon", "PX_WindowGrid", "PX_HoloSign"]:
		_s5_time_mats.append(far_set[k])
		_s5_time_mats.append(mid_set[k])

	# Foreground outpost ridge + Sector Vault arch on the cliff edge
	TerrainVisual3D.build_ground_span(root, -22, 5, -2, -7, TerrainVisual3D.TerrainBiome.OVERGROWN_RUINS, false, true, null, -18, 4)
	_place_cs_prop(root, "cutscene/Cin_OutpostVaultSet", Vector3(-4.2, -1.5, -1.8))

	# Stylized visual Sector Vault Gate on the outpost ridge
	var v_steel := SciFiVisual3D.get_mat("cin_s5_vsteel", Color(0.18, 0.22, 0.30), 0.72, 0.60)
	var v_amber := SciFiVisual3D.create_unlit_mat(Color(1.0, 0.76, 0.14), false, false, 1.7)
	for px in [-0.75, 0.75]:
		var pil := SciFiVisual3D.make_box(Vector3(0.28, 3.8, 0.28), v_steel, false)
		pil.position = Vector3(0.4 + px, 0.4, -1.6)
		root.add_child(pil)
	var v_arch := SciFiVisual3D.make_box(Vector3(1.9, 0.32, 0.6), v_steel, false)
	v_arch.position = Vector3(0.4, 2.35, -1.6)
	root.add_child(v_arch)
	var v_beam := SciFiVisual3D.make_cylinder(0.18, 3.6, v_amber, false)
	v_beam.position = Vector3(0.4, 0.3, -1.6)
	root.add_child(v_beam)

	# Hero Transformer Mech striding to the cliff overlook
	_s5_mech_wrap = Node3D.new()
	_s5_mech_wrap.position = Vector3(-1.6, -0.928, -0.2)
	root.add_child(_s5_mech_wrap)
	_s5_mech = TransformerVisual3D.new()
	_s5_mech_wrap.add_child(_s5_mech)
	_s5_mech.sync_facing_immediate(1.0)
	_s5_mech.apply_skin(UpgradeState.equipped_skin, UpgradeState.equipped_glow)

	# Deep crimson warzone valley floor + layered industrial fortifications
	var valley_mat := SciFiVisual3D.get_mat("cin_s5_valley", Color(0.035, 0.02, 0.035), 0.25, 0.30)
	var valley := SciFiVisual3D.make_box(Vector3(140.0, 4.0, 90.0), valley_mat, false)
	valley.position = Vector3(22.0, -8.8, -28.0)
	root.add_child(valley)

	# Towering Titan Citadel Spire + pulsing crimson orbital defense beam
	var cit := _place_cs_prop(root, "cutscene/Cin_TitanCitadelSpire", Vector3(17.5, -6.8, -16.5))
	if cit:
		cit.scale = Vector3.ONE * 1.38
		_s5_citadel_beacon = cit.find_child("Cin_CitadelBeacon", true, false) as Node3D

	_s5_citadel_beam = SciFiVisual3D.make_cylinder(0.42, 34.0, SciFiVisual3D.create_unlit_mat(Color(1.0, 0.14, 0.22, 0.72), true, true, 2.1), false)
	_s5_citadel_beam.position = Vector3(17.5, 22.0, -16.5)
	root.add_child(_s5_citadel_beam)

	# Layered Citadel War-City skyline & distant mountains + red valley fog
	_place_px_model(root, "parallax/Ind_FactoryComplex", Vector3(8.5, -7.0, -24.0), Vector3.ONE * 0.62, mid_set)
	_place_px_model(root, "parallax/Hero_S5_TitanCitadel", Vector3(31.0, -7.2, -26.0), Vector3.ONE * 0.72, mid_set)
	_place_px_model(root, "parallax/Distant_MegaSkyline_B", Vector3(20.0, -7.5, -42.0), Vector3.ONE * 0.86, far_set)
	_place_px_model(root, "parallax/Distant_MountainRidge_B", Vector3(16.0, -6.5, -56.0), Vector3(1.3, 1.9, 1.0), far_set)

	var vm1 := _make_mist_band(Vector2(140.0, 22.0), p5.valley_mist, 0.50, 0.018, -19.5, Vector3(18.0, -4.5, 0.0), -40)
	root.add_child(vm1["node"])
	var vm2 := _make_mist_band(Vector2(140.0, 16.0), p5.horizon_fog, 0.40, 0.025, -10.5, Vector3(16.0, -5.8, 0.0), -20)
	root.add_child(vm2["node"])

	_s5_citadel_light = OmniLight3D.new()
	_s5_citadel_light.light_color = Color(1.0, 0.18, 0.24)
	_s5_citadel_light.omni_range = 28.0
	_s5_citadel_light.light_energy = 2.4
	_s5_citadel_light.position = Vector3(17.5, 9.5, -13.5)
	root.add_child(_s5_citadel_light)

func _place_cs_prop(parent: Node3D, rel: String, pos: Vector3) -> Node3D:
	var n := SciFiVisual3D.instantiate_model(rel)
	if n:
		_tune_cs_materials(n)
		n.position = pos
		parent.add_child(n)
	return n

func _place_px_model(parent: Node3D, rel: String, pos: Vector3, sc: Vector3, mat_map: Dictionary) -> Node3D:
	var n := SciFiVisual3D.instantiate_model(rel)
	if n == null:
		return null
	n.position = pos
	n.scale = sc
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var orig := mi.mesh.surface_get_material(s)
			if orig and mat_map.has(orig.resource_name):
				mi.set_surface_override_material(s, mat_map[orig.resource_name])
	parent.add_child(n)
	return n

func _build_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 160
	add_child(_ui_layer)

	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0.0, 0.0, 0.0, 1.0)
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(_fade_rect)

	var top_bar := ColorRect.new()
	top_bar.color = Color(0.015, 0.025, 0.05, 0.94)
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.custom_minimum_size = Vector2(0, 64)
	_ui_layer.add_child(top_bar)

	var top_line := ColorRect.new()
	top_line.color = Color(0.14, 0.84, 1.0, 0.55)
	top_line.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	top_line.offset_top = -2
	top_bar.add_child(top_line)

	_chapter_lbl = CyberUIStyle.make_label("", 17, CyberUIStyle.CYAN_BRIGHT, true)
	_chapter_lbl.position = Vector2(28, 10)
	top_bar.add_child(_chapter_lbl)

	var pip_row := HBoxContainer.new()
	pip_row.position = Vector2(28, 38)
	pip_row.add_theme_constant_override("separation", 8)
	top_bar.add_child(pip_row)
	for i in 5:
		var p := ColorRect.new()
		p.custom_minimum_size = Vector2(46, 5)
		p.color = Color(0.20, 0.28, 0.38)
		pip_row.add_child(p)
		_pips.append(p)

	var hint_txt := "THE LAST SIGNAL // PROLOGUE  •  TAP SKIP" if OS.has_feature("mobile") else "THE LAST SIGNAL // PROLOGUE  •  [SPACE / ESC] SKIP"
	_hint_lbl = CyberUIStyle.make_label(hint_txt, 12, Color(0.58, 0.80, 0.96), true, HORIZONTAL_ALIGNMENT_RIGHT)
	_hint_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_hint_lbl.offset_left = -460
	_hint_lbl.offset_right = -26
	_hint_lbl.offset_top = 20
	_hint_lbl.offset_bottom = 44
	top_bar.add_child(_hint_lbl)

	var bot_bar := ColorRect.new()
	bot_bar.color = Color(0.015, 0.025, 0.05, 0.94)
	bot_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_bar.offset_top = -104
	_ui_layer.add_child(bot_bar)

	var bot_line := ColorRect.new()
	bot_line.color = Color(0.14, 0.84, 1.0, 0.55)
	bot_line.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bot_line.custom_minimum_size = Vector2(0, 2)
	bot_bar.add_child(bot_line)

	var cap_box := VBoxContainer.new()
	cap_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	cap_box.offset_left = 36
	cap_box.offset_right = -224
	cap_box.offset_top = 10
	cap_box.offset_bottom = -10
	cap_box.alignment = BoxContainer.ALIGNMENT_CENTER
	cap_box.add_theme_constant_override("separation", 4)
	bot_bar.add_child(cap_box)

	_speaker_lbl = CyberUIStyle.make_label("", 12, CyberUIStyle.CYAN_BRIGHT, true, HORIZONTAL_ALIGNMENT_CENTER)
	cap_box.add_child(_speaker_lbl)

	_caption_lbl = CyberUIStyle.make_label("", 22, Color(0.96, 0.98, 1.0), false, HORIZONTAL_ALIGNMENT_CENTER)
	_caption_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cap_box.add_child(_caption_lbl)

	_skip_btn = Button.new()
	_skip_btn.text = "SKIP INTRO >>"
	_skip_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_skip_btn.offset_left = -204
	_skip_btn.offset_top = -76
	_skip_btn.offset_right = -24
	_skip_btn.offset_bottom = -26
	CyberUIStyle.style_button(_skip_btn, CyberUIStyle.TEAL_CARD_FILL, CyberUIStyle.CYAN_BORDER, 14)
	_skip_btn.pressed.connect(skip.bind(false))
	_ui_layer.add_child(_skip_btn)

func _enter_scene(idx: int) -> void:
	_scene_idx = idx
	_elapsed = 0.0
	_last_caption = ""
	_caption_fade_t = 1.0
	for i in _scene_roots.size():
		_scene_roots[i].visible = (i == idx)

	var s: Dictionary = SCENES[idx]
	_chapter_lbl.text = s["tag"]
	_speaker_lbl.text = s["channel"]
	for i in _pips.size():
		if i < idx:
			_pips[i].color = Color(0.18, 0.72, 0.88)
		elif i == idx:
			_pips[i].color = Color(0.24, 1.0, 1.0)
		else:
			_pips[i].color = Color(0.18, 0.25, 0.34)

	RetroAudio.set_bgm_mode(RetroAudio.BgmMode.CINEMATIC, int(s["mood"]))
	_apply_scene_backdrop(idx)
	match idx:
		0:
			_s1_corrupt_blend = 0.0
			_update_scene1_corruption(0.0)
			if _s1_sat_aura: _s1_sat_aura.visible = false
			if _s1_override_beam: _s1_override_beam.visible = false
			RetroAudio.play_cin_citadel_pulse()
		1:
			_s2_spark_cd = 0.0
			if _s2_beam: _s2_beam.scale = Vector3(0.32, 0.15, 0.32)
			if _s2_floor_glow: _s2_floor_glow.scale = Vector3(0.45, 1.0, 0.45)
			RetroAudio.play_cin_signal_eruption()
		2:
			_s3_car_prev_x = -0.35
			if _s3_car_wrap: _s3_car_wrap.position.x = _s3_car_prev_x
			if _s3_arm_l: _s3_arm_l.rotation_degrees.z = 0.0
			if _s3_arm_r: _s3_arm_r.rotation_degrees.z = 0.0
			if _s3_door_up: _s3_door_up.position = _s3_door_up_base
			if _s3_door_dn: _s3_door_dn.position = _s3_door_dn_base
			for st in _s3_tunnel_strips:
				(st.material_override as StandardMaterial3D).albedo_color = Color(0.06, 0.22, 0.30)
			for tl in _s3_tunnel_lights:
				tl.light_energy = 0.2
			RetroAudio.play_cin_lab_boot()
		3:
			_s4_car_prev_x = -13.5
			if _s4_car_wrap:
				_s4_car_wrap.visible = true
				_s4_car_wrap.position = Vector3(_s4_car_prev_x, -1.14, 0.0)
			if _s4_mech_wrap: _s4_mech_wrap.visible = false
			if _s4_drone:
				_s4_drone.visible = true
				_s4_drone.position = Vector3(6.8, -1.5, 0.0)
				_s4_drone.rotation_degrees = Vector3(0.0, -78.0, 0.0)
			if _s4_turret:
				_s4_turret.visible = true
				_s4_turret.position = Vector3(9.2, -1.5, -0.65)
				_s4_turret.rotation_degrees = Vector3(0.0, -78.0, 0.0)
			if _s4_lock_beam: _s4_lock_beam.visible = false
			if _s4_lock_reticle: _s4_lock_reticle.visible = false
			if _s4_bolt_group: _s4_bolt_group.visible = false
		4:
			_s5_mech_prev_x = -1.6
			if _s5_mech_wrap: _s5_mech_wrap.position.x = _s5_mech_prev_x
			RetroAudio.play_cin_mission_stinger()

func _apply_scene_backdrop(idx: int) -> void:
	match idx:
		0:
			var p1 := ParallaxSectorProfile.create_profile(1) as ParallaxSectorProfile
			_set_sky_palette(p1.sky_zenith, p1.sky_upper, p1.sky_mid, p1.sky_horizon, p1.sky_nadir, p1.nebula_color, p1.star_intensity, p1.nebula_intensity)
			_sun.light_color = Color(0.88, 0.94, 1.0)
			_sun.light_energy = 0.85
			_sun.rotation_degrees = Vector3(-36.0, -26.0, 0.0)
			_sky_quad.visible = true
			if _cin_env:
				_cin_env.ambient_light_color = Color(0.18, 0.25, 0.42)
				_cin_env.ambient_light_energy = 0.36
		1:
			_sky_quad.visible = false
			_sun.light_color = Color(0.65, 0.30, 0.48)
			_sun.light_energy = 0.28
			_sun.rotation_degrees = Vector3(-68.0, -18.0, 0.0)
			if _cin_env:
				_cin_env.background_color = Color(0.015, 0.008, 0.018)
				_cin_env.ambient_light_color = Color(0.26, 0.10, 0.18)
				_cin_env.ambient_light_energy = 0.24
		2:
			_sky_quad.visible = false
			_sun.light_color = Color(0.55, 0.72, 0.92)
			_sun.light_energy = 0.22
			_sun.rotation_degrees = Vector3(-54.0, -24.0, 0.0)
			if _cin_env:
				_cin_env.background_color = Color(0.015, 0.025, 0.045)
				_cin_env.ambient_light_color = Color(0.12, 0.20, 0.32)
				_cin_env.ambient_light_energy = 0.16
		3:
			var p1 := ParallaxSectorProfile.create_profile(1) as ParallaxSectorProfile
			_set_sky_palette(p1.sky_zenith, p1.sky_upper, p1.sky_mid, p1.sky_horizon, p1.sky_nadir, p1.nebula_color, 1.0, 0.88)
			_sky_quad.visible = true
			_sun.light_color = Color(0.96, 0.94, 0.92)
			_sun.light_energy = 1.05
			_sun.rotation_degrees = Vector3(-40.0, -30.0, 0.0)
			if _cin_env:
				_cin_env.ambient_light_color = Color(0.24, 0.30, 0.46)
				_cin_env.ambient_light_energy = 0.42
		4:
			var p5 := ParallaxSectorProfile.create_profile(5) as ParallaxSectorProfile
			_set_sky_palette(p5.sky_zenith, p5.sky_upper, p5.sky_mid, p5.sky_horizon, p5.sky_nadir, p5.nebula_color, p5.star_intensity, p5.nebula_intensity)
			_sky_quad.visible = true
			_sun.light_color = Color(1.0, 0.72, 0.68)
			_sun.light_energy = 0.96
			_sun.rotation_degrees = Vector3(-34.0, -32.0, 0.0)
			if _cin_env:
				_cin_env.ambient_light_color = Color(0.26, 0.12, 0.16)
				_cin_env.ambient_light_energy = 0.36

func _update_scene1_corruption(blend: float) -> void:
	_s1_corrupt_blend = blend
	var p1 := ParallaxSectorProfile.create_profile(1) as ParallaxSectorProfile
	var p5 := ParallaxSectorProfile.create_profile(5) as ParallaxSectorProfile

	var s_dark := p1.steel_dark.lerp(p5.steel_dark, blend)
	var s_mid := p1.steel_mid.lerp(p5.steel_mid, blend)
	var s_light := p1.steel_light.lerp(p5.steel_light, blend)
	var rim := p1.rim_color.lerp(p5.rim_color, blend)
	var fog := p1.horizon_fog.lerp(p5.horizon_fog, blend)
	var g_pri := p1.glow_primary.lerp(p5.glow_primary, blend)
	var g_sec := p1.glow_secondary.lerp(p5.glow_secondary, blend)
	var g_bcn := p1.glow_beacon.lerp(p5.glow_beacon, blend)
	var w_warm := p1.window_warm.lerp(p5.window_warm, blend)
	var v_mist := p1.valley_mist.lerp(p5.valley_mist, blend)

	for entry in _s1_solid_mats:
		var ms: Dictionary = entry["set"]
		(ms["PX_SteelDark"] as ShaderMaterial).set_shader_parameter("albedo_col", s_dark)
		(ms["PX_SteelMid"] as ShaderMaterial).set_shader_parameter("albedo_col", s_mid)
		(ms["PX_SteelLight"] as ShaderMaterial).set_shader_parameter("albedo_col", s_light)
		for k in ["PX_SteelDark", "PX_SteelMid", "PX_SteelLight", "PX_AccentMoss"]:
			var sm := ms[k] as ShaderMaterial
			sm.set_shader_parameter("rim_col", rim)
			sm.set_shader_parameter("fog_col", fog)

	for ms in _s1_glow_mats:
		for k in ["PX_GlowPrimary", "PX_WindowGrid", "PX_HoloSign"]:
			var gm := ms[k] as ShaderMaterial
			gm.set_shader_parameter("glow_col", g_pri)
			gm.set_shader_parameter("secondary_col", g_sec)
			gm.set_shader_parameter("warm_col", w_warm)
			gm.set_shader_parameter("fog_col", fog)
		(ms["PX_GlowSecondary"] as ShaderMaterial).set_shader_parameter("glow_col", g_sec)
		(ms["PX_GlowSecondary"] as ShaderMaterial).set_shader_parameter("fog_col", fog)
		(ms["PX_GlowBeacon"] as ShaderMaterial).set_shader_parameter("glow_col", g_bcn)
		(ms["PX_GlowBeacon"] as ShaderMaterial).set_shader_parameter("fog_col", fog)

	for mm in _s1_mist_mats:
		mm.set_shader_parameter("mist_col", v_mist)

	if _s1_planet_mat:
		_s1_planet_mat.set_shader_parameter("lit_col", p1.planet_lit.lerp(p5.planet_lit, blend))
		_s1_planet_mat.set_shader_parameter("rim_col", p1.planet_rim.lerp(p5.planet_rim, blend))
		_s1_planet_mat.set_shader_parameter("cloud_col", p1.planet_cloud.lerp(p5.planet_cloud, blend))
		_s1_planet_mat.set_shader_parameter("sky_blend_col", p1.sky_upper.lerp(p5.sky_upper, blend))
	if _s1_moon_mat:
		_s1_moon_mat.set_shader_parameter("lit_col", p1.moon_lit.lerp(p5.moon_lit, blend))
		_s1_moon_mat.set_shader_parameter("rim_col", p1.planet_rim.lerp(p5.planet_rim, blend))

	if blend > 0.001:
		_set_sky_palette(
			p1.sky_zenith.lerp(p5.sky_zenith, blend),
			p1.sky_upper.lerp(p5.sky_upper, blend),
			p1.sky_mid.lerp(p5.sky_mid, blend),
			p1.sky_horizon.lerp(p5.sky_horizon, blend),
			p1.sky_nadir.lerp(p5.sky_nadir, blend),
			p1.nebula_color.lerp(p5.nebula_color, blend),
			lerpf(p1.star_intensity, p5.star_intensity, blend),
			lerpf(p1.nebula_intensity, p5.nebula_intensity, blend)
		)

func _process(raw_delta: float) -> void:
	if not _active:
		return
	var delta := minf(raw_delta, 0.05)
	_total_grace += delta

	var skip_held := Input.is_key_pressed(KEY_ESCAPE) or Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_ENTER)
	if skip_held and not _prev_skip_key and _total_grace >= 0.45:
		_prev_skip_key = true
		skip()
		return
	_prev_skip_key = skip_held

	if _finishing:
		_finish_t += delta
		_fade_rect.color.a = clampf(_finish_t / 0.32, 0.0, 1.0)
		if _finish_t >= 0.32:
			_complete_finish()
		return

	_elapsed += delta
	var s: Dictionary = SCENES[_scene_idx]
	var dur: float = s["dur"]
	var u := clampf(_elapsed / dur, 0.0, 1.0)
	var t_now := Time.get_ticks_msec() * 0.001

	if _sky_mat:
		_sky_mat.set_shader_parameter("time_sec", t_now)
	for ms in _s1_glow_mats:
		for k in ["PX_GlowBeacon", "PX_WindowGrid", "PX_HoloSign"]:
			(ms[k] as ShaderMaterial).set_shader_parameter("time_sec", t_now)
	for sm in _s4_glow_mats:
		sm.set_shader_parameter("time_sec", t_now)
	for sm in _s5_time_mats:
		sm.set_shader_parameter("time_sec", t_now)
	for mm in _s1_mist_mats:
		mm.set_shader_parameter("time_sec", t_now)

	# Caption update — immediately legible with gentle pop-in
	var lines: Array = s["lines"]
	var line_idx := mini(lines.size() - 1, int(u * float(lines.size())))
	var next_cap: String = lines[line_idx]
	if next_cap != _last_caption:
		_last_caption = next_cap
		_caption_lbl.text = next_cap
		_caption_fade_t = 0.70
	_caption_fade_t = minf(1.0, _caption_fade_t + delta * 8.0)
	_caption_lbl.modulate.a = _caption_fade_t

	# Smooth fade-in / fade-out crossfade
	var fade_in := clampf(_elapsed / 0.36, 0.0, 1.0)
	var fade_out := clampf((dur - _elapsed) / 0.34, 0.0, 1.0)
	var vis_alpha := minf(fade_in, fade_out)
	_fade_rect.color.a = 1.0 - vis_alpha

	match _scene_idx:
		0: _tick_scene_1(delta, u)
		1: _tick_scene_2(delta, u)
		2: _tick_scene_3(delta, u)
		3: _tick_scene_4(delta, u)
		4: _tick_scene_5(delta, u)

	if _cam_shake_t > 0.0:
		_cam_shake_t = maxf(0.0, _cam_shake_t - delta)
		_cam.position += Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * _cam_shake_amp * (_cam_shake_t / 0.35)

	if _elapsed >= dur:
		if _scene_idx + 1 < SCENES.size():
			_enter_scene(_scene_idx + 1)
		else:
			_finishing = true
			_finish_t = 0.0

func _tick_scene_1(delta: float, u: float) -> void:
	for d in _s1_drones:
		var node: Node3D = d["node"]
		d["x"] += float(d["dir"]) * float(d["spd"]) * delta
		if float(d["x"]) > 52.0: d["x"] = -14.0
		elif float(d["x"]) < -14.0: d["x"] = 52.0
		node.position.x = float(d["x"])
	if _s1_sat:
		_s1_sat.rotation.y += delta * 0.28
		_s1_sat.position.y = 10.6 + sin(_elapsed * 1.2) * 0.25
		if _s1_sat_aura:
			_s1_sat_aura.position = _s1_sat.position
			_s1_sat_aura.rotation_degrees = Vector3(68.0, _elapsed * 90.0, 0.0)

	if u > 0.62:
		var cb := clampf((u - 0.62) / 0.24, 0.0, 1.0)
		_update_scene1_corruption(cb)
		if _s1_sat_aura:
			_s1_sat_aura.visible = true
			_s1_sat_aura.scale = Vector3.ONE * lerpf(0.6, 1.5, cb)
		if _s1_override_beam:
			_s1_override_beam.visible = u < 0.90
			var pulse := 1.0 + sin(_elapsed * 24.0) * 0.25
			_s1_override_beam.scale = Vector3(pulse, 1.0, pulse)
		if not _sfx_flags.has("s1_corrupt"):
			_sfx_flags["s1_corrupt"] = true
			RetroAudio.play_cin_corrupt_alert()
			_cam_shake_t = 0.35
			_cam_shake_amp = 0.16
			if _s1_sat:
				BossArenaPhysics.spawn_blast_sphere(_scene_roots[0], _s1_sat.position, Color(1.0, 0.14, 0.22), 7.5, 0.65)
	else:
		if _s1_sat_aura: _s1_sat_aura.visible = false
		if _s1_override_beam: _s1_override_beam.visible = false

	var cam_pos := Vector3(lerpf(3.0, 24.0, Ease.in_out_sine(u)), lerpf(3.0, 5.4, u), lerpf(24.0, 21.5, u))
	var look_tgt := Vector3(lerpf(9.0, 22.0, u), lerpf(4.2, 6.2, u), -18.0)
	_cam.position = cam_pos
	_cam.look_at(_stage_root.to_global(look_tgt), Vector3.UP)

func _tick_scene_2(delta: float, u: float) -> void:
	if _s2_ring:
		_s2_ring.rotation.y += delta * lerpf(1.4, 7.5, u)
		_s2_ring.rotation.z = sin(_elapsed * 2.8) * 0.08
	var erupt := clampf((u - 0.28) / 0.32, 0.0, 1.0)
	if _s2_beam:
		var pulse := 1.0 + sin(_elapsed * 20.0) * 0.14
		var xz := lerpf(0.32, 1.45, erupt) * pulse
		var sy := lerpf(0.15, 2.20, Ease.out_cubic(erupt))
		_s2_beam.scale = Vector3(_s2_beam_base_scale.x * xz, _s2_beam_base_scale.y * sy, _s2_beam_base_scale.z * xz)
	if _s2_floor_glow:
		var fg_s := lerpf(0.45, 1.45, erupt) * (1.0 + sin(_elapsed * 12.0) * 0.08)
		_s2_floor_glow.scale = Vector3(fg_s, 1.0, fg_s)
	if _s2_core_light:
		_s2_core_light.light_energy = lerpf(1.8, 5.2, erupt) + sin(_elapsed * 15.0) * 0.6
	if _s2_rim_light:
		_s2_rim_light.light_energy = lerpf(1.2, 2.8, erupt)

	if u > 0.32 and not _sfx_flags.has("s2a"):
		_sfx_flags["s2a"] = true
		RetroAudio.play_cin_corrupt_alert()
		_cam_shake_t = 0.42
		_cam_shake_amp = 0.24
		BossArenaPhysics.spawn_shockwave_ring(_scene_roots[1], Vector3(0.0, -1.8, -1.6), 9.5, Color(1.0, 0.18, 0.38), 0.70)
		BossArenaPhysics.spawn_blast_sphere(_scene_roots[1], Vector3(0.0, -0.4, -1.6), Color(1.0, 0.18, 0.38), 5.5, 0.50)

	_s2_spark_cd -= delta
	if u > 0.32 and _s2_spark_cd <= 0.0:
		_s2_spark_cd = 0.35
		BossArenaPhysics.spawn_shockwave_ring(_scene_roots[1], Vector3(0.0, 1.2 + randf_range(-0.6, 1.6), -1.6), 4.2, Color(1.0, 0.24, 0.48), 0.55)

	var cam_pos := Vector3(lerpf(-1.8, 1.6, Ease.in_out_sine(u)), lerpf(0.6, 1.5, u), lerpf(9.6, 7.6, u))
	_cam.position = cam_pos
	_cam.look_at(_stage_root.to_global(Vector3(0.0, 1.35, -1.8)), Vector3.UP)

func _tick_scene_3(delta: float, u: float) -> void:
	var boot_u := Ease.out_cubic(clampf((u - 0.25) / 0.24, 0.0, 1.0))
	if _s3_main_light:
		_s3_main_light.light_energy = lerpf(0.25, 2.6, boot_u)
	if _s3_warn_light:
		_s3_warn_light.light_energy = lerpf(1.2, 0.3, boot_u) * (0.75 + 0.25 * sin(_elapsed * 6.0))

	# Sequential tunnel lights igniting before blast doors open
	for i in _s3_tunnel_lights.size():
		var gate_u := clampf((u - (0.38 + float(i) * 0.04)) / 0.12, 0.0, 1.0)
		_s3_tunnel_lights[i].light_energy = lerpf(0.2, 2.2, gate_u)
		var st_mat := _s3_tunnel_strips[i].material_override as StandardMaterial3D
		st_mat.albedo_color = Color(0.06, 0.22, 0.30).lerp(Color(0.22, 0.96, 1.0) * 1.9, gate_u)

	if u > 0.32 and not _sfx_flags.has("s3_gantry"):
		_sfx_flags["s3_gantry"] = true
		RetroAudio.play_cin_gantry_release()
	var arm_u := Ease.out_cubic(clampf((u - 0.32) / 0.20, 0.0, 1.0))
	if _s3_arm_l:
		_s3_arm_l.rotation_degrees.z = -62.0 * arm_u
	if _s3_arm_r:
		_s3_arm_r.rotation_degrees.z = 62.0 * arm_u

	if u > 0.46 and not _sfx_flags.has("s3_door"):
		_sfx_flags["s3_door"] = true
		RetroAudio.play_cin_blast_door_open()
	var door_u := Ease.out_cubic(clampf((u - 0.46) / 0.20, 0.0, 1.0))
	if _s3_door_up:
		_s3_door_up.position = _s3_door_up_base + Vector3(0.0, 2.35 * door_u, 0.0)
	if _s3_door_dn:
		_s3_door_dn.position = _s3_door_dn_base + Vector3(0.0, -2.20 * door_u, 0.0)

	if u > 0.62 and not _sfx_flags.has("s3_launch"):
		_sfx_flags["s3_launch"] = true
		RetroAudio.play_cin_engine_launch()
		BossArenaPhysics.spawn_shockwave_ring(_scene_roots[2], Vector3(-0.35, -1.85, -1.35), 4.5, Color(0.18, 0.94, 1.0), 0.45)

	var drive_u := clampf((u - 0.62) / 0.38, 0.0, 1.0)
	var next_x := lerpf(-0.35, 22.0, drive_u * drive_u)
	var vx := (next_x - _s3_car_prev_x) / maxf(0.001, delta)
	_s3_car_prev_x = next_x
	if _s3_car_wrap:
		_s3_car_wrap.position.x = next_x
	if _s3_car:
		_s3_car.update_visual(delta, maxf(vx, 9.0 if u > 0.55 else 0.0), 0.0, true, 1.0, false)

	var cam_x := lerpf(-0.8, clampf(next_x + 2.4, -0.8, 14.5), Ease.in_out_sine(clampf((u - 0.28) / 0.72, 0.0, 1.0)))
	var cam_z := lerpf(9.6, 12.0, clampf((u - 0.38) / 0.62, 0.0, 1.0))
	_cam.position = Vector3(cam_x, lerpf(0.2, 0.85, u), cam_z)
	_cam.look_at(_stage_root.to_global(Vector3(cam_x + 1.4, 0.1, -1.5)), Vector3.UP)

func _tick_scene_4(delta: float, u: float) -> void:
	# 1. Car drives in along highway (0..0.34)
	var drive_u := Ease.out_cubic(clampf(u / 0.34, 0.0, 1.0))
	var next_cx := lerpf(-13.5, -3.0, drive_u)
	var vx := (next_cx - _s4_car_prev_x) / maxf(0.001, delta)
	_s4_car_prev_x = next_cx
	if _s4_car_wrap:
		_s4_car_wrap.position.x = next_cx
	if _s4_car and _s4_car_wrap and _s4_car_wrap.visible:
		_s4_car.update_visual(delta, vx, 0.0, true, 1.0, false)

	# 2. Patrol lock-on beam & reticle (0.22..0.42)
	if u > 0.22 and not _sfx_flags.has("s4_lock"):
		_sfx_flags["s4_lock"] = true
		RetroAudio.play_cin_turret_lock()
	var beam_on := u >= 0.22 and u < 0.42
	if _s4_lock_beam:
		_s4_lock_beam.visible = beam_on
		if beam_on:
			var from_p := Vector3(8.8, -0.75, -0.55)
			var to_p := Vector3(next_cx + 0.5, -1.05, 0.0)
			var diff := to_p - from_p
			_s4_lock_beam.position = (from_p + to_p) * 0.5
			_s4_lock_beam.scale = Vector3(diff.length(), 1.0 + absf(sin(_elapsed * 22.0)) * 0.65, 1.0)
			_s4_lock_beam.rotation_degrees = Vector3(0.0, 0.0, rad_to_deg(atan2(diff.y, diff.x)))
	if _s4_lock_reticle:
		_s4_lock_reticle.visible = beam_on
		if beam_on:
			_s4_lock_reticle.position = Vector3(next_cx, -1.05, 0.4)
			_s4_lock_reticle.rotation_degrees.z += delta * 180.0

	# 3. Clean transformation into heroic TransformerMech (0.40)
	if u >= 0.40 and not _sfx_flags.has("s4_tf"):
		_sfx_flags["s4_tf"] = true
		if _s4_car_wrap: _s4_car_wrap.visible = false
		if _s4_mech_wrap: _s4_mech_wrap.visible = true
		if _s4_mech: _s4_mech.begin_transform()
		BossArenaPhysics.spawn_shockwave_ring(_scene_roots[3], Vector3(-3.0, -1.38, 0.0), 4.6, Color(0.18, 0.94, 1.0), 0.45)
		BossArenaPhysics.spawn_blast_sphere(_scene_roots[3], Vector3(-3.0, -0.4, 0.0), Color(0.18, 0.94, 1.0, 0.32), 2.3, 0.24)

	if _s4_mech and _s4_mech_wrap and _s4_mech_wrap.visible:
		_s4_mech.update_visual(delta, 0.0, 0.0, true, 1.0, false)

	# 4. Mech fires high-speed plasma bolt (0.68..0.80)
	if u >= 0.68 and not _sfx_flags.has("s4_fire"):
		_sfx_flags["s4_fire"] = true
		if _s4_mech:
			_s4_mech.trigger_shoot_pose(Vector2.RIGHT)
			var muz := _s4_mech.get_muzzle_world_position() - _stage_root.global_position
			_s4_bolt_start = Vector3(muz.x, muz.y, 0.0)
			BossArenaPhysics.spawn_blast_sphere(_scene_roots[3], _s4_bolt_start, Color(0.24, 0.96, 1.0), 1.6, 0.22)
		RetroAudio.play_laser()

	if _s4_bolt_group:
		if u >= 0.68 and u < 0.81:
			_s4_bolt_group.visible = true
			var bu := (u - 0.68) / 0.13
			_s4_bolt_group.position = _s4_bolt_start.lerp(Vector3(7.4, -0.95, 0.0), bu)
		else:
			_s4_bolt_group.visible = false

	# 5. Multi-stage explosion & patrol wreckage (0.81)
	if u >= 0.81 and not _sfx_flags.has("s4_boom"):
		_sfx_flags["s4_boom"] = true
		if _s4_drone: _s4_drone.visible = false
		if _s4_turret: _s4_turret.visible = false
		var boom_p := Vector3(7.8, -0.85, 0.0)
		BossArenaPhysics.spawn_blast_sphere(_scene_roots[3], boom_p, Color(0.20, 0.95, 1.0), 5.4, 0.45)
		BossArenaPhysics.spawn_blast_sphere(_scene_roots[3], boom_p + Vector3(1.2, 0.3, -0.3), Color(1.0, 0.45, 0.14), 4.6, 0.52)
		BossArenaPhysics.spawn_shockwave_ring(_scene_roots[3], boom_p, 6.8, Color(1.0, 0.52, 0.14), 0.55)
		RetroAudio.play_cin_plasma_explosion()
		_cam_shake_t = 0.35
		_cam_shake_amp = 0.24

	var cam_x := lerpf(-4.2, 2.4, Ease.in_out_sine(u))
	_cam.position = Vector3(cam_x, 1.25, lerpf(13.8, 15.2, u))
	_cam.look_at(_stage_root.to_global(Vector3(1.6, 0.15, -1.2)), Vector3.UP)

func _tick_scene_5(delta: float, u: float) -> void:
	# Hero Mech strides purposefully onto the cliff overlook (0..0.42), then locks aim toward Citadel
	var walk_u := Ease.out_cubic(clampf(u / 0.42, 0.0, 1.0))
	var next_mx := lerpf(-1.6, 2.8, walk_u)
	var mvx := (next_mx - _s5_mech_prev_x) / maxf(0.001, delta)
	_s5_mech_prev_x = next_mx
	if _s5_mech_wrap:
		_s5_mech_wrap.position.x = next_mx
	if _s5_mech:
		if u >= 0.55 and not _sfx_flags.has("s5_aim"):
			_sfx_flags["s5_aim"] = true
			_s5_mech.trigger_shoot_pose(Vector2(1.0, 0.25))
		_s5_mech.update_visual(delta, mvx if u < 0.42 else 0.0, 0.0, true, 1.0, false)

	if _s5_citadel_beacon:
		var pulse := 1.0 + sin(_elapsed * 5.2) * 0.16
		_s5_citadel_beacon.scale = Vector3(pulse, 1.0 + sin(_elapsed * 3.0) * 0.08, pulse)
	if _s5_citadel_beam:
		var bp := 1.0 + sin(_elapsed * 9.0) * 0.18
		_s5_citadel_beam.scale = Vector3(bp, 1.0, bp)
	if _s5_citadel_light:
		_s5_citadel_light.light_energy = 2.2 + sin(_elapsed * 5.2) * 0.8

	var cam_pos := Vector3(lerpf(-1.8, 5.2, Ease.in_out_sine(u)), lerpf(1.0, 3.8, u), lerpf(12.0, 18.0, u))
	var look_tgt := Vector3(lerpf(2.5, 11.5, Ease.in_out_sine(u)), lerpf(0.2, 2.8, u), lerpf(-1.0, -10.0, u))
	_cam.position = cam_pos
	_cam.look_at(_stage_root.to_global(look_tgt), Vector3.UP)

func skip(play_sfx: bool = true) -> void:
	if not _active:
		return
	if play_sfx:
		RetroAudio.play_ui_click()
	_complete_finish()

func _complete_finish() -> void:
	if not _active:
		return
	_active = false
	_restore_lighting_control()
	UpgradeState.mark_intro_seen()
	if _ui_layer: _ui_layer.queue_free()
	if _stage_root: _stage_root.queue_free()
	finished.emit()
	if _on_done.is_valid():
		_on_done.call()
	queue_free()
