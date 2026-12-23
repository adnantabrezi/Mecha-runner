class_name SciFiVisual3D
extends RefCounted

# Physics layer bits (1-indexed in project.godot -> 0-indexed bitmask)
const LAYER_WORLD := 1 << 0
const LAYER_PLAYER := 1 << 1
const LAYER_ENEMY := 1 << 2
const LAYER_PLAYER_PROJ := 1 << 3
const LAYER_ENEMY_PROJ := 1 << 4
const LAYER_PICKUP := 1 << 5
const LAYER_TRIGGER := 1 << 6
const LAYER_DESTRUCTIBLE := 1 << 7

# Visual render layers (Camera3D cull_mask)
const VIS_DEFAULT := 1 << 0
const VIS_P2_OUTLINE := 1 << 17     # Layer 18
const VIS_SHIELD_OUTLINE := 1 << 18 # Layer 19
const VIS_BG_PARALLAX := 1 << 19    # Layer 20

static var _mat_cache: Dictionary = {}
static var _unlit_mat_cache: Dictionary = {}
static var _prim_mesh_cache: Dictionary = {}
static var _scene_cache: Dictionary = {}
static var _p2_mat_cache: Dictionary = {}
static var _unity_mat_cache: Dictionary = {}

static func clear_cache() -> void:
	_mat_cache.clear()
	_unlit_mat_cache.clear()
	_prim_mesh_cache.clear()
	_scene_cache.clear()
	_p2_mat_cache.clear()
	_unity_mat_cache.clear()

static func preload_common_assets() -> void:
	const PRELOAD_GLBS := [
		"terrain/Tile_GrassTop", "terrain/Tile_GrassTopB", "terrain/Tile_CornerTR",
		"terrain/Tile_CornerTL", "terrain/Tile_CliffEdge", "terrain/Tile_CliffTall",
		"terrain/Tile_CornerInnerL", "terrain/Tile_CornerInnerR", "terrain/Tile_MossyRock",
		"terrain/Tile_Dirt", "terrain/Tile_DirtB", "terrain/Tile_Rock",
		"terrain/Tile_SlopeUp", "terrain/Tile_SlopeDown",
		"terrain/Prop_RuinedArch", "terrain/Prop_Tree", "terrain/Prop_BrokenWalkway",
		"terrain/Prop_DeadGenerator", "terrain/Prop_RuinedPillar", "terrain/Prop_CanyonGantry",
		"terrain/Prop_OutpostPod", "terrain/Prop_DamagedNeonSign", "terrain/Prop_TechRuin",
		"terrain/Prop_Fern", "terrain/Prop_GrassTuft", "terrain/Prop_RockCluster",
		"terrain/Prop_Boulder", "terrain/Prop_Bush", "terrain/Prop_GlowMushroom",
		"terrain/Prop_AlienPlant", "terrain/Prop_BuriedPipe",
		"terrain/Prop_Waterfall", "terrain/Prop_WaterPool", "terrain/Prop_Vines",
		"terrain/Bg_MountainPeak", "terrain/Bg_RuinsMesa", "terrain/Bg_CanyonMesa",
		"terrain_themes/S2_Prop_Smelter", "terrain_themes/S3_Prop_PlasmaCoil",
		"terrain_themes/S4_Prop_HoloBeacon", "terrain_themes/S5_Prop_CitadelSpikes",
		"BomberDrone", "CrawlerDrone", "HeavyMech", "HunterDrone",
		"LaserTurret", "MineBot", "ShieldBot", "ShockMine",
		"SupplyPod", "UpgradePod", "CyberBrick", "JunkColossusBoss",
		"SportsCar", "SuperCar", "TransformerMech", "ApexTitanMech", "OmegaOverlordMech",
	]
	for p in PRELOAD_GLBS:
		var full := "res://assets/models/%s.glb" % p
		if not _scene_cache.has(full) and ResourceLoader.exists(full):
			_scene_cache[full] = load(full)
	TerrainVisual3D.preload_biome_tiles()

static func is_near_camera_x(node: Node3D, max_dx: float = 22.0) -> bool:
	if node == null or not node.is_inside_tree():
		return true
	var vp := node.get_viewport()
	var cam := vp.get_camera_3d() if vp else null
	return cam == null or absf(node.global_position.x - cam.global_position.x) <= max_dx

static func get_mat(key: String, base_col: Color, metallic: float = 0.0, smoothness: float = 0.5, emission_hdr: Color = Color.BLACK, transparent: bool = false, additive: bool = false) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = base_col
	m.metallic = metallic
	m.roughness = clampf(1.0 - smoothness, 0.04, 1.0)
	if emission_hdr.r > 0.001 or emission_hdr.g > 0.001 or emission_hdr.b > 0.001:
		m.emission_enabled = true
		var peak := maxf(1.0, maxf(emission_hdr.r, maxf(emission_hdr.g, emission_hdr.b)))
		m.emission = Color(emission_hdr.r / peak, emission_hdr.g / peak, emission_hdr.b / peak, 1.0)
		m.emission_energy_multiplier = peak
	elif smoothness < 0.75:
		m.metallic_specular = 0.34
	if additive:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	elif transparent or base_col.a < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_mat_cache[key] = m
	return m

static func create_unlit_mat(col: Color, transparent: bool = false, additive: bool = false, emission_energy: float = 1.0) -> StandardMaterial3D:
	var key := "u_%d_%d_%d_%d" % [col.to_rgba32(), int(transparent), int(additive), int(round(emission_energy * 100.0))]
	if _unlit_mat_cache.has(key):
		return _unlit_mat_cache[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col * emission_energy
	m.albedo_color.a = col.a
	if additive:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	elif transparent or col.a < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_unlit_mat_cache[key] = m
	return m

static func instantiate_model(rel_path: String) -> Node3D:
	var full := "res://assets/models/" + rel_path
	if not full.ends_with(".glb"):
		full += ".glb"
	if not _scene_cache.has(full):
		if not ResourceLoader.exists(full):
			push_warning("SciFiVisual3D: Missing model " + full)
			return null
		_scene_cache[full] = load(full)
	var ps: PackedScene = _scene_cache[full]
	if ps == null:
		return null
	var inst := ps.instantiate() as Node3D
	if inst and not rel_path.begins_with("terrain"):
		_apply_unity_material_parity(inst)
	return inst

const _UNITY_EXACT_MATS := {
	# Stage 2 Boss (AegisSkyLancerBoss)
	"Armor | Bone Grey": [Color(0.68, 0.71, 0.74), 0.28, 0.62, Color.BLACK],
	"Armor | Dirty White": [Color(0.56, 0.59, 0.61), 0.25, 0.56, Color.BLACK],
	"Armor | Warm Off-White": [Color(0.84, 0.86, 0.88), 0.22, 0.68, Color.BLACK],
	"Detail | Recess Black": [Color(0.05, 0.06, 0.08), 0.18, 0.38, Color.BLACK],
	"Emission | Blood Red": [Color(1.0, 0.06, 0.08), 0.0, 0.80, Color(2.6, 0.10, 0.14)],
	"Emission | Core Orange": [Color(1.0, 0.28, 0.04), 0.0, 0.82, Color(3.4, 0.52, 0.05)],
	"Emission | Rotor Scarlet": [Color(1.0, 0.08, 0.12), 0.0, 0.78, Color(2.5, 0.10, 0.16)],
	"Emission | Sensor Blue": [Color(0.18, 0.45, 1.0), 0.0, 0.85, Color(0.3, 1.35, 4.2)],
	"Emission | White Hot": [Color(1.0, 0.65, 0.22), 0.0, 0.90, Color(4.5, 1.25, 0.22)],
	"FX | Exhaust Hot": [Color(1.0, 0.68, 0.22), 0.0, 0.60, Color(5.2, 1.65, 0.22)],
	"FX | Exhaust Red": [Color(1.0, 0.14, 0.04), 0.0, 0.65, Color(3.8, 0.28, 0.06)],
	"Hull | Black Gunmetal": [Color(0.14, 0.17, 0.21), 0.48, 0.68, Color.BLACK],
	"Hull | Exposed Steel": [Color(0.60, 0.63, 0.67), 0.52, 0.74, Color.BLACK],
	"Hull | Titanium": [Color(0.34, 0.38, 0.42), 0.50, 0.66, Color.BLACK],
	"Paint | Aegis Red": [Color(0.76, 0.08, 0.12), 0.32, 0.76, Color.BLACK],
	"Paint | Deep Red": [Color(0.42, 0.04, 0.07), 0.36, 0.70, Color.BLACK],
	"Paint | Hazard Amber": [Color(1.0, 0.52, 0.08), 0.22, 0.72, Color.BLACK],
	# Stage 3 Boss (CrimsonWyrmBoss)
	"Wyrm | Armor White": [Color(0.85, 0.87, 0.90), 0.36, 0.70, Color.BLACK],
	"Wyrm | Crimson Trim": [Color(0.62, 0.07, 0.11), 0.48, 0.74, Color.BLACK],
	"Wyrm | Deep Alloy": [Color(0.09, 0.10, 0.13), 0.40, 0.48, Color.BLACK],
	"Wyrm | Energy Red": [Color(1.0, 0.12, 0.18), 0.04, 0.82, Color(2.8, 0.10, 0.14)],
	"Wyrm | Gunmetal": [Color(0.17, 0.19, 0.22), 0.52, 0.70, Color.BLACK],
	"Wyrm | Hot Core": [Color(1.0, 0.88, 0.55), 0.0, 0.92, Color(4.8, 1.55, 0.30)],
	"Wyrm | Metal Accents": [Color(0.42, 0.46, 0.51), 0.52, 0.72, Color.BLACK],
	"Wyrm | Reactor Glow": [Color(1.0, 0.42, 0.04), 0.04, 0.86, Color(3.8, 0.58, 0.06)],
	# Stage 4 Boss (VoidHarvesterBoss)
	"Armor | Bone Silver": [Color(0.72, 0.76, 0.81), 0.48, 0.72, Color.BLACK],
	"Armor | Pearl White": [Color(0.88, 0.90, 0.93), 0.36, 0.72, Color.BLACK],
	"Armor | Slate Grey": [Color(0.38, 0.42, 0.47), 0.50, 0.68, Color.BLACK],
	"Detail | Cable Black": [Color(0.08, 0.09, 0.11), 0.15, 0.35, Color.BLACK],
	"Emission | Blood Glow": [Color(1.0, 0.10, 0.18), 0.04, 0.84, Color(2.9, 0.10, 0.18)],
	"Emission | Crimson Core": [Color(1.0, 0.22, 0.14), 0.04, 0.88, Color(3.9, 0.36, 0.16)],
	"Emission | Hot Plasma": [Color(1.0, 0.86, 0.50), 0.0, 0.94, Color(4.9, 1.50, 0.28)],
	"Hull | Dark Gunmetal": [Color(0.16, 0.18, 0.22), 0.52, 0.70, Color.BLACK],
	"Hull | Obsidian Frame": [Color(0.09, 0.10, 0.13), 0.42, 0.52, Color.BLACK],
	"Hull | Steel Hydraulic": [Color(0.54, 0.58, 0.64), 0.58, 0.80, Color.BLACK],
	"Paint | Aegis Crimson": [Color(0.66, 0.07, 0.12), 0.42, 0.74, Color.BLACK],
	"Paint | Stencil Dark": [Color(0.12, 0.14, 0.18), 0.30, 0.45, Color.BLACK],
	# Stage 1 Boss (LaserMechaBoss)
	"Mech_Steel": [Color(0.26, 0.28, 0.32), 0.50, 0.66, Color.BLACK],
	"Mech_DarkSteel": [Color(0.17, 0.19, 0.22), 0.45, 0.62, Color.BLACK],
	"Mech_LightSteel": [Color(0.42, 0.45, 0.50), 0.54, 0.70, Color.BLACK],
	"Mech_RedPaint": [Color(0.56, 0.12, 0.14), 0.38, 0.56, Color.BLACK],
	"Mech_Rubber": [Color(0.10, 0.10, 0.12), 0.10, 0.25, Color.BLACK],
	"Mech_GlowRed": [Color(1.0, 0.08, 0.08), 0.0, 0.85, Color(3.2, 0.12, 0.12)],
	"Mech_GlowCore": [Color(1.0, 0.14, 0.08), 0.0, 0.90, Color(4.0, 0.25, 0.12)],
	"Mech_GlowDim": [Color(0.85, 0.12, 0.12), 0.0, 0.80, Color(1.6, 0.12, 0.12)],
	"Mech_Ember": [Color(1.0, 0.35, 0.08), 0.0, 0.85, Color(3.6, 0.65, 0.12)],
	"VFX_Glow": [Color(1.0, 0.12, 0.08), 0.0, 0.90, Color(3.4, 0.20, 0.10)],
}

static func _apply_unity_material_parity(root: Node) -> void:
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var orig := mi.mesh.surface_get_material(s)
			if not (orig is StandardMaterial3D):
				continue
			var src := orig as StandardMaterial3D
			var mname := src.resource_name
			if mname.is_empty():
				continue
			if mname.begins_with("T_"):
				continue
			var tuned := _get_unity_tuned_mat(src)
			if tuned != src:
				mi.set_surface_override_material(s, tuned)

static func _get_unity_tuned_mat(src: StandardMaterial3D) -> StandardMaterial3D:
	var id := src.get_instance_id()
	if _unity_mat_cache.has(id):
		return _unity_mat_cache[id]
	var mname := src.resource_name
	if _UNITY_EXACT_MATS.has(mname):
		var spec: Array = _UNITY_EXACT_MATS[mname]
		var mat := src.duplicate() as StandardMaterial3D
		mat.resource_name = mname
		mat.albedo_color = spec[0]
		mat.metallic = spec[1]
		mat.roughness = clampf(1.0 - float(spec[2]), 0.04, 1.0)
		var em_hdr: Color = spec[3]
		if em_hdr.r > 0.001 or em_hdr.g > 0.001 or em_hdr.b > 0.001:
			mat.emission_enabled = true
			var peak := maxf(1.0, maxf(em_hdr.r, maxf(em_hdr.g, em_hdr.b)))
			mat.emission = Color(em_hdr.r / peak, em_hdr.g / peak, em_hdr.b / peak, 1.0)
			mat.emission_energy_multiplier = peak
		_unity_mat_cache[id] = mat
		return mat

	# Raw Blender GLB exports have metallic=0.65..0.95 which crushes diffuse albedo compared to Unity URP.
	var needs_tune := src.metallic > 0.45 or (src.emission_enabled and src.emission_energy_multiplier < 1.6)
	if not needs_tune:
		_unity_mat_cache[id] = src
		return src

	var dup := src.duplicate() as StandardMaterial3D
	dup.resource_name = mname
	if mname.contains("Chrome"):
		dup.metallic = minf(src.metallic, 0.70)
	elif src.metallic > 0.45:
		dup.metallic = clampf(src.metallic * 0.54, 0.28, 0.50)
	if src.emission_enabled and (src.emission.r > 0.02 or src.emission.g > 0.02 or src.emission.b > 0.02):
		dup.emission_energy_multiplier = maxf(src.emission_energy_multiplier, 2.0)
	_unity_mat_cache[id] = dup
	return dup

static func set_visual_layers(root: Node, mask: int) -> void:
	if root is VisualInstance3D:
		(root as VisualInstance3D).layers = mask
	for c in root.get_children():
		set_visual_layers(c, mask)

static func set_shadows_enabled(root: Node, enabled: bool) -> void:
	if root is GeometryInstance3D:
		(root as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if enabled else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in root.get_children():
		set_shadows_enabled(c, enabled)

static func apply_p2_emerald_remap(root: Node) -> void:
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(s)
			if mat is StandardMaterial3D:
				var sm := mat as StandardMaterial3D
				var remapped := _get_p2_mat(sm)
				if remapped != sm:
					mi.set_surface_override_material(s, remapped)

static func _get_p2_mat(src: StandardMaterial3D) -> StandardMaterial3D:
	var id := src.get_instance_id()
	if _p2_mat_cache.has(id):
		return _p2_mat_cache[id]
	var c := src.albedo_color
	var em := src.emission if src.emission_enabled else Color.BLACK
	var changed := false
	var dup := src.duplicate() as StandardMaterial3D
	# Remap crimson -> emerald-teal
	if c.r > 0.42 and c.g < 0.30 and c.b < 0.35:
		dup.albedo_color = Color(0.10, 0.70, 0.46, c.a)
		changed = true
	elif c.b > 0.25 and c.r < 0.22 and c.g < 0.28:
		dup.albedo_color = Color(0.08, 0.24, 0.22, c.a)
		changed = true
	if src.emission_enabled and em.b > 0.60 and em.g > 0.45 and em.r < 0.45:
		dup.albedo_color = Color(0.24, 1.0, 0.56, c.a)
		dup.emission = Color(0.14, 1.0, 0.42, 1.0)
		dup.emission_energy_multiplier = maxf(2.0, src.emission_energy_multiplier)
		changed = true
	var res := dup if changed else src
	_p2_mat_cache[id] = res
	return res

static func make_box(size: Vector3, mat: Material = null, shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var key := "box_%d_%d_%d" % [int(round(size.x * 1000.0)), int(round(size.y * 1000.0)), int(round(size.z * 1000.0))]
	var bm: BoxMesh = _prim_mesh_cache.get(key, null)
	if bm == null:
		bm = BoxMesh.new()
		bm.size = size
		_prim_mesh_cache[key] = bm
	mi.mesh = bm
	if mat:
		mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

static func make_sphere(radius: float, mat: Material = null, shadow: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var key := "sph_%d" % int(round(radius * 1000.0))
	var sm: SphereMesh = _prim_mesh_cache.get(key, null)
	if sm == null:
		sm = SphereMesh.new()
		sm.radius = radius
		sm.height = radius * 2.0
		sm.radial_segments = 16
		sm.rings = 10
		_prim_mesh_cache[key] = sm
	mi.mesh = sm
	if mat:
		mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

static func make_cylinder(radius: float, height: float, mat: Material = null, shadow: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var key := "cyl_%d_%d" % [int(round(radius * 1000.0)), int(round(height * 1000.0))]
	var cm: CylinderMesh = _prim_mesh_cache.get(key, null)
	if cm == null:
		cm = CylinderMesh.new()
		cm.top_radius = radius
		cm.bottom_radius = radius
		cm.height = height
		cm.radial_segments = 14
		_prim_mesh_cache[key] = cm
	mi.mesh = cm
	if mat:
		mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

static func make_cone(bottom_r: float, top_r: float, height: float, mat: Material = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var key := "cone_%d_%d_%d" % [int(round(bottom_r * 1000.0)), int(round(top_r * 1000.0)), int(round(height * 1000.0))]
	var cm: CylinderMesh = _prim_mesh_cache.get(key, null)
	if cm == null:
		cm = CylinderMesh.new()
		cm.bottom_radius = bottom_r
		cm.top_radius = top_r
		cm.height = height
		cm.radial_segments = 12
		_prim_mesh_cache[key] = cm
	mi.mesh = cm
	if mat:
		mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

static func create_jet_thruster(parent: Node3D, node_name: String, col: Color, length: float = 0.75, radius: float = 0.14) -> Node3D:
	var root := Node3D.new()
	root.name = node_name
	parent.add_child(root)
	var outer_mat := create_unlit_mat(Color(col.r, col.g, col.b, 0.72), true, true, 1.4)
	var core_mat := create_unlit_mat(Color(0.95, 0.99, 1.0, 0.92), true, true, 1.8)
	var outer := make_cone(radius, 0.01, length, outer_mat)
	outer.position = Vector3(0.0, -length * 0.5, 0.0)
	outer.rotation_degrees = Vector3(180.0, 0.0, 0.0)
	root.add_child(outer)
	var core := make_cone(radius * 0.55, 0.01, length * 0.68, core_mat)
	core.position = Vector3(0.0, -length * 0.34, 0.0)
	core.rotation_degrees = Vector3(180.0, 0.0, 0.0)
	root.add_child(core)
	return root

static func spawn_impact_sparks(parent: Node, world_pos: Vector3, col: Color = Color(0.2, 0.92, 1.0), count: int = 8) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var scaled_count := maxi(1, int(round(float(count) * GraphicsSettings.vfx_particle_scale)))
	var burst := _SparkBurst.new()
	burst.setup(world_pos, col, scaled_count)
	parent.add_child(burst)

static func make_quad(size: Vector2, mat: Material = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var key := "quad_%d_%d" % [int(round(size.x * 1000.0)), int(round(size.y * 1000.0))]
	var qm: QuadMesh = _prim_mesh_cache.get(key, null)
	if qm == null:
		qm = QuadMesh.new()
		qm.size = size
		_prim_mesh_cache[key] = qm
	mi.mesh = qm
	if mat:
		mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

static func make_torus(inner_r: float, outer_r: float, mat: Material = null, rings: int = 24) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var key := "torus_%d_%d_%d" % [int(round(inner_r * 1000.0)), int(round(outer_r * 1000.0)), rings]
	var tm: TorusMesh = _prim_mesh_cache.get(key, null)
	if tm == null:
		tm = TorusMesh.new()
		tm.inner_radius = inner_r
		tm.outer_radius = outer_r
		tm.rings = rings
		tm.ring_segments = 12
		_prim_mesh_cache[key] = tm
	mi.mesh = tm
	if mat:
		mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

static func attach_cloud_3d(parent: Node3D, pos: Vector3, scale_val: float = 1.4) -> Node3D:
	var root := Node3D.new()
	root.name = "Cloud3D"
	root.position = pos
	root.scale = Vector3.ONE * scale_val
	parent.add_child(root)
	var cloud_mat := get_mat("cloud_3d", Color(0.90, 0.96, 1.0), 0.04, 0.12, Color(0.30, 0.40, 0.52))
	var puffs := [
		["PuffCenter", Vector3(0.0, 0.14, 0.0), Vector3(1.32, 0.92, 0.95)],
		["PuffLeft", Vector3(-0.68, -0.04, 0.05), Vector3(0.98, 0.72, 0.80)],
		["PuffRight", Vector3(0.70, -0.05, -0.04), Vector3(0.96, 0.70, 0.78)],
		["PuffLowLeft", Vector3(-0.34, -0.14, 0.02), Vector3(1.05, 0.54, 0.82)],
		["PuffLowRight", Vector3(0.36, -0.14, -0.02), Vector3(1.02, 0.52, 0.80)],
	]
	for p in puffs:
		var m := make_sphere(0.5, cloud_mat, false)
		m.name = p[0]
		m.position = p[1]
		m.scale = p[2]
		root.add_child(m)
	return root

static var _chevron_mesh: ArrayMesh = null
static var _holo_scanline_tex: ImageTexture = null
static var _holo_veil_tex: ImageTexture = null

static func _get_holo_scanline_texture() -> ImageTexture:
	if _holo_scanline_tex != null:
		return _holo_scanline_tex
	const W := 4
	const H := 32
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	for y in H:
		var scan := 0.80 + 0.20 * sin((float(y) / float(H)) * PI * 8.0)
		var alpha := 0.90 + 0.10 * scan
		var col := Color(scan, scan, scan, alpha)
		for x in W:
			img.set_pixel(x, y, col)
	_holo_scanline_tex = ImageTexture.create_from_image(img)
	return _holo_scanline_tex

static func _get_holo_veil_texture() -> ImageTexture:
	if _holo_veil_tex != null:
		return _holo_veil_tex
	const W := 32
	const H := 32
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	for y in H:
		var v := float(y) / float(H - 1)
		var bot_fade := smoothstep(0.0, 0.14, 1.0 - v)
		var top_fade := pow(v, 1.15)
		var scan := 0.65 + 0.35 * sin((1.0 - v) * PI * 10.0)
		for x in W:
			var u := float(x) / float(W - 1)
			var edge_fade := pow(sin(u * PI), 1.35)
			var a := clampf(bot_fade * top_fade * edge_fade * scan, 0.0, 1.0) * 0.58
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	_holo_veil_tex = ImageTexture.create_from_image(img)
	return _holo_veil_tex

static func get_holo_chevron_mesh() -> ArrayMesh:
	if _chevron_mesh != null:
		return _chevron_mesh
	# Exact Unity SciFiVisual3D.GetHoloChevronMesh profile pointing along +Y
	var profile: Array[Vector2] = [
		Vector2(0.0, 0.26),
		Vector2(-0.42, -0.16),
		Vector2(-0.315, -0.265),
		Vector2(0.0, 0.05),
		Vector2(0.315, -0.265),
		Vector2(0.42, -0.16),
	]
	const Z_F := 0.04
	const Z_B := -0.04
	var front: Array[Vector3] = []
	var back: Array[Vector3] = []
	var uvs: Array[Vector2] = []
	for p in profile:
		front.append(Vector3(p.x, p.y, Z_F))
		back.append(Vector3(p.x, p.y, Z_B))
		uvs.append(Vector2((p.x + 0.45) / 0.90, 1.0 - ((p.y + 0.30) / 0.60)))

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in [[0, 1, 2, 3], [0, 3, 4, 5]]:
		for idx in [q[0], q[1], q[2], q[0], q[2], q[3]]:
			st.set_uv(uvs[idx]); st.add_vertex(front[idx])
		for idx in [q[0], q[2], q[1], q[0], q[3], q[2]]:
			st.set_uv(uvs[idx]); st.add_vertex(back[idx])
	for i in profile.size():
		var nxt := (i + 1) % profile.size()
		st.set_uv(uvs[i]); st.add_vertex(front[i])
		st.set_uv(uvs[i]); st.add_vertex(back[i])
		st.set_uv(uvs[nxt]); st.add_vertex(back[nxt])
		st.set_uv(uvs[i]); st.add_vertex(front[i])
		st.set_uv(uvs[nxt]); st.add_vertex(back[nxt])
		st.set_uv(uvs[nxt]); st.add_vertex(front[nxt])
	st.generate_normals()
	_chevron_mesh = st.commit()
	return _chevron_mesh

class HoloArrowIndicator3D extends Node3D:
	var _pivot: Node3D
	var _chevrons: Array[MeshInstance3D] = []
	var _chev_mats: Array[StandardMaterial3D] = []
	var _veil_mat: StandardMaterial3D = null
	var _base_color: Color = Color.CYAN
	var _start_offset: float = 0.0
	var _travel_span: float = 1.5
	var _base_scale: float = 0.85
	var _cycle_speed: float = 1.25
	var _phase: float = 0.0
	var _surge_timer: float = 0.0
	var _sim_t: float = 0.0
	var _current_angle_deg: float = 0.0
	var _target_angle_deg: float = 0.0

	func configure(
		angle_deg: float,
		col: Color,
		count: int,
		start_offset: float,
		travel_span: float,
		chevron_scale: float,
		cycle_speed: float,
		include_veil: bool,
		veil_width: float
	) -> void:
		_base_color = col
		_start_offset = start_offset
		_travel_span = travel_span
		_base_scale = chevron_scale
		_cycle_speed = cycle_speed
		_current_angle_deg = angle_deg
		_target_angle_deg = angle_deg

		_pivot = Node3D.new()
		_pivot.name = "Pivot"
		_pivot.rotation_degrees = Vector3(0.0, 0.0, angle_deg)
		add_child(_pivot)

		if include_veil:
			_veil_mat = StandardMaterial3D.new()
			_veil_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_veil_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_veil_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			_veil_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			_veil_mat.albedo_texture = SciFiVisual3D._get_holo_veil_texture()
			_veil_mat.albedo_color = col
			var veil := SciFiVisual3D.make_quad(Vector2(veil_width, maxf(0.4, travel_span + 0.2)), _veil_mat)
			veil.name = "HoloVeil"
			veil.position = Vector3(0.0, start_offset + travel_span * 0.5, -0.06)
			_pivot.add_child(veil)

		var mesh := SciFiVisual3D.get_holo_chevron_mesh()
		var scan_tex := SciFiVisual3D._get_holo_scanline_texture()
		for i in count:
			var cmat := StandardMaterial3D.new()
			cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			cmat.cull_mode = BaseMaterial3D.CULL_DISABLED
			cmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			cmat.albedo_texture = scan_tex
			cmat.albedo_color = col

			var mi := MeshInstance3D.new()
			mi.name = "Chevron_%d" % i
			mi.mesh = mesh
			mi.material_override = cmat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_pivot.add_child(mi)
			_chevrons.append(mi)
			_chev_mats.append(cmat)

		_apply_visual_step(0.0)

	func set_angle(angle_deg: float, instant: bool = false) -> void:
		_target_angle_deg = angle_deg
		if instant and _pivot != null:
			_current_angle_deg = fposmod(angle_deg + 180.0, 360.0) - 180.0
			_pivot.rotation_degrees = Vector3(0.0, 0.0, _current_angle_deg)

	func set_color(col: Color) -> void:
		_base_color = col
		if _veil_mat:
			_veil_mat.albedo_color = col
		for cm in _chev_mats:
			if cm:
				cm.albedo_color = col

	func trigger_surge(duration: float = 0.35) -> void:
		if duration > _surge_timer:
			_surge_timer = duration

	func _process(delta: float) -> void:
		if not is_physics_interpolated_and_enabled():
			_apply_visual_step(delta)

	func _physics_process(delta: float) -> void:
		if is_physics_interpolated_and_enabled():
			_apply_visual_step(delta)

	func _apply_visual_step(delta: float) -> void:
		if _chevrons.is_empty() or _pivot == null:
			return
		if not SciFiVisual3D.is_near_camera_x(self, 22.0):
			return
		_sim_t += delta
		# Match Unity Mathf.MoveTowardsAngle / DeltaAngle: repeat(target - current, 360), wrap > 180 by -360.
		var diff := fposmod(_target_angle_deg - _current_angle_deg, 360.0)
		if diff > 180.0:
			diff -= 360.0
		if absf(diff) > 0.01:
			var step := 720.0 * delta
			if absf(diff) <= step:
				_current_angle_deg = _target_angle_deg
			else:
				_current_angle_deg += signf(diff) * step
			_current_angle_deg = fposmod(_current_angle_deg + 180.0, 360.0) - 180.0
			_pivot.rotation_degrees = Vector3(0.0, 0.0, _current_angle_deg)

		var surge := 0.0
		if _surge_timer > 0.0:
			_surge_timer = maxf(0.0, _surge_timer - delta)
			surge = clampf(_surge_timer / 0.25, 0.0, 1.0)

		_phase = fposmod(_phase + delta * _cycle_speed * (1.0 + surge * 1.4), 1.0)
		var n := _chevrons.size()
		var bright_tint := _base_color.lerp(Color.WHITE, 0.25 + surge * 0.55)
		for i in n:
			var t := fposmod(_phase + float(i) / float(n), 1.0)
			var fade_in := clampf(t / 0.16, 0.0, 1.0)
			var fade_out := clampf((1.0 - t) / 0.30, 0.0, 1.0)
			var alpha := fade_in * fade_out * (0.86 + surge * 0.14)
			var tr := _chevrons[i]
			tr.position = Vector3(0.0, _start_offset + t * _travel_span, 0.0)
			var pulse_scale := _base_scale * (0.86 + 0.22 * sin(t * PI)) * (1.0 + surge * 0.24)
			tr.scale = Vector3(pulse_scale, pulse_scale, 1.0)
			_chev_mats[i].albedo_color = Color(bright_tint.r, bright_tint.g, bright_tint.b, alpha)

		if _veil_mat != null:
			var veil_pulse := 0.72 + 0.28 * sin(_sim_t * 4.5) + surge * 0.45
			_veil_mat.albedo_color = Color(_base_color.r, _base_color.g, _base_color.b, clampf(veil_pulse, 0.0, 1.0))

static func attach_holo_arrows(
	parent: Node3D,
	count: int,
	col: Color,
	start_offset: float = 0.0,
	travel_span: float = 1.5,
	dir_deg: float = 0.0,
	chevron_scale: float = 0.85,
	cycle_speed: float = 1.25,
	include_veil: bool = true,
	veil_width: float = 0.95
) -> HoloArrowIndicator3D:
	var ind := HoloArrowIndicator3D.new()
	parent.add_child(ind)
	ind.configure(dir_deg, col, count, start_offset, travel_span, chevron_scale, cycle_speed, include_veil, veil_width)
	return ind

## Advances a biped gait phase forward or in reverse when vx opposes facing_dir.
static func compute_walk_gait(
	delta: float,
	vx: float,
	facing_dir: float,
	run_phase: float,
	fwd_rate_mult: float,
	min_rate: float,
	max_rate: float,
	base_rate: float = 0.0
) -> Dictionary:
	var backpedal := (vx * facing_dir) < -0.25
	var spd := absf(vx)
	var rate := clampf(base_rate + spd * fwd_rate_mult, min_rate, max_rate) * (0.90 if backpedal else 1.0)
	return {
		"phase": run_phase + (-rate if backpedal else rate) * delta,
		"backpedal": backpedal,
		"stride_scale": 0.85 if backpedal else 1.0,
		"arm_scale": 0.65 if backpedal else 1.0,
	}

static func _make_pickup_sphere_query(radius: float, mask: int) -> PhysicsShapeQueryParameters3D:
	var sph := SphereShape3D.new()
	sph.radius = radius
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sph
	q.collision_mask = mask
	q.collide_with_bodies = true
	q.collide_with_areas = false
	return q

## Moves a pickup in XY while preventing clipping through blocks, TNT, terrain, or living enemies.
static func move_pickup_with_collision(
	node: Node3D,
	step: Vector3,
	radius: float,
	mask: int = LAYER_WORLD | LAYER_DESTRUCTIBLE | LAYER_ENEMY
) -> void:
	var xy_step := Vector3(step.x, step.y, 0.0)
	if node == null or not node.is_inside_tree() or xy_step.length_squared() < 1e-8:
		return
	var world := node.get_world_3d()
	if world == null or world.direct_space_state == null:
		node.global_position += xy_step
		node.global_position.z = 0.0
		return
	var space := world.direct_space_state
	var pos := Vector3(node.global_position.x, node.global_position.y, 0.0)
	var q := _make_pickup_sphere_query(radius, mask)

	q.transform = Transform3D(Basis.IDENTITY, pos)
	q.motion = Vector3.ZERO
	var start_ri := space.get_rest_info(q)
	var start_n := Vector3.ZERO
	if not start_ri.is_empty():
		var n0 := start_ri.get("normal", Vector3.ZERO) as Vector3
		n0.z = 0.0
		if n0.length_squared() > 0.001:
			start_n = n0.normalized()
			var pt0 := start_ri.get("point", pos) as Vector3
			var pen := radius - Vector2(pos.x - pt0.x, pos.y - pt0.y).dot(Vector2(start_n.x, start_n.y))
			if pen > 0.001:
				var depen := start_n * minf(pen + 0.01, radius)
				q.transform = Transform3D(Basis.IDENTITY, pos)
				q.motion = depen
				var cm_dep := space.cast_motion(q)
				if float(cm_dep[0]) > 0.001:
					pos += depen * float(cm_dep[0])
				else:
					pos += depen

	q.transform = Transform3D(Basis.IDENTITY, pos)
	q.motion = xy_step
	var cm := space.cast_motion(q)
	var safe_t := float(cm[0])
	var unsafe_t := float(cm[1])
	if safe_t >= 0.999:
		pos += xy_step
		pos.z = 0.0
		node.global_position = pos
		return

	pos += xy_step * safe_t
	var rem := xy_step * (1.0 - safe_t)
	var hit_n := start_n
	if safe_t > 0.0001 or hit_n.length_squared() <= 0.001:
		var probe_t := maxf(safe_t, unsafe_t)
		q.transform = Transform3D(Basis.IDENTITY, pos + xy_step * (probe_t - safe_t) + xy_step.normalized() * 0.005)
		q.motion = Vector3.ZERO
		var ri := space.get_rest_info(q)
		if not ri.is_empty():
			var rn := ri.get("normal", Vector3.ZERO) as Vector3
			rn.z = 0.0
			if rn.length_squared() > 0.001:
				hit_n = rn.normalized()

	if hit_n.length_squared() > 0.001:
		var vn := rem.dot(hit_n)
		if vn < 0.0:
			var slide := rem - hit_n * vn
			slide.z = 0.0
			if slide.length_squared() > 1e-8:
				q.transform = Transform3D(Basis.IDENTITY, pos)
				q.motion = slide
				var cm2 := space.cast_motion(q)
				pos += slide * float(cm2[0])

	pos.z = 0.0
	node.global_position = pos

## Resolves spawn overlap and sweeps downward with a sphere to pick a clean resting Y above solid geometry.
static func resolve_pickup_settle_y(
	node: Node3D,
	radius: float,
	hover_clear: float,
	max_drop: float = 10.0,
	mask: int = LAYER_WORLD | LAYER_DESTRUCTIBLE
) -> Dictionary:
	if node == null or not node.is_inside_tree():
		return { "hit": false, "start_pos": Vector3.ZERO, "target_y": 0.0 }
	var pos := Vector3(node.global_position.x, node.global_position.y, 0.0)
	var world := node.get_world_3d()
	if world == null or world.direct_space_state == null:
		return { "hit": false, "start_pos": pos, "target_y": pos.y }
	var space := world.direct_space_state
	var q := _make_pickup_sphere_query(radius, mask)

	for _iter in 3:
		q.transform = Transform3D(Basis.IDENTITY, pos)
		q.motion = Vector3.ZERO
		var ri := space.get_rest_info(q)
		if ri.is_empty():
			break
		var n := ri.get("normal", Vector3.ZERO) as Vector3
		n.z = 0.0
		if n.length_squared() <= 0.001:
			break
		n = n.normalized()
		var pt := ri.get("point", pos) as Vector3
		var pen := radius - Vector2(pos.x - pt.x, pos.y - pt.y).dot(Vector2(n.x, n.y))
		if pen <= 0.001:
			break
		pos += n * minf(pen + 0.02, radius * 1.2)

	q.transform = Transform3D(Basis.IDENTITY, pos)
	q.motion = Vector3(0.0, -max_drop, 0.0)
	var cm := space.cast_motion(q)
	var safe_t := float(cm[0])
	if safe_t < 0.999:
		return { "hit": true, "start_pos": pos, "target_y": pos.y - max_drop * safe_t + hover_clear }
	return { "hit": false, "start_pos": pos, "target_y": pos.y }

class _SparkBurst extends Node3D:
	var _parts: Array[MeshInstance3D] = []
	var _vels: Array[Vector3] = []
	var _t: float = 0.0
	const LIFE := 0.34

	func setup(wpos: Vector3, col: Color, count: int) -> void:
		position = wpos
		var mat := SciFiVisual3D.create_unlit_mat(col, true, true, 1.6)
		for i in count:
			var m := SciFiVisual3D.make_box(Vector3(0.11, 0.11, 0.11), mat, false)
			add_child(m)
			_parts.append(m)
			var ang := randf_range(0.0, TAU)
			var spd := randf_range(3.2, 8.5)
			_vels.append(Vector3(cos(ang) * spd, sin(ang) * spd + 2.2, randf_range(-1.5, 1.5)))

	func _process(delta: float) -> void:
		_t += delta
		if _t >= LIFE:
			queue_free()
			return
		var u := _t / LIFE
		var s := 1.0 - u
		for i in _parts.size():
			_vels[i].y -= 16.0 * delta
			_parts[i].position += _vels[i] * delta
			_parts[i].scale = Vector3.ONE * s
			_parts[i].rotation += Vector3(6.0, 8.0, 5.0) * delta
