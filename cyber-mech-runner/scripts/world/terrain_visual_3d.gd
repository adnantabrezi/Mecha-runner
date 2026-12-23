class_name TerrainVisual3D
extends RefCounted

enum TerrainBiome {
	OVERGROWN_RUINS = 0,  # Sector 1: Neon Outskirts
	CANYON_OUTPOST = 1,   # Sector 2: Shield Foundry
	FOREST_FACILITY = 2,  # Sector 3: Plasma Reactor
	MOUNTAIN_RIDGE = 3,   # Sector 4: Orbital Gauntlet
	TITAN_CITADEL = 4,    # Sector 5: Titan Citadel
}

static var _biome_tile_mesh_cache: Dictionary = {}
static var _themed_tile_mesh_cache: Dictionary = {}
static var _transition_shader: Shader = null
static var _transition_mesh_cache: Dictionary = {}
static var _transition_biome_mats: Dictionary = {}
static var _blended_mat_cache: Dictionary = {}
static var _warmup_done: bool = false

static func clear_cache() -> void:
	_biome_tile_mesh_cache.clear()
	_themed_tile_mesh_cache.clear()
	_transition_mesh_cache.clear()
	_transition_biome_mats.clear()
	_blended_mat_cache.clear()
	_transition_shader = null
	_warmup_done = false

static func preload_biome_tiles() -> void:
	const SUFFIXES := ["TopA", "TopB", "CornerL", "CornerR", "SlopeUp", "SlopeDown", "SubA", "SubB", "Plat"]
	_get_transition_shader()
	for sec in range(1, 6):
		var b := sec - 1
		for suf in SUFFIXES:
			var tname := "S%d_%s" % [sec, suf]
			_get_themed_tile_mesh(tname)
			_get_transition_tile_mesh(tname, b)

static func get_biome_for_sector(sector_phase: int) -> int:
	match clampi(sector_phase, 1, 5):
		1: return TerrainBiome.OVERGROWN_RUINS
		2: return TerrainBiome.CANYON_OUTPOST
		3: return TerrainBiome.FOREST_FACILITY
		4: return TerrainBiome.MOUNTAIN_RIDGE
		_: return TerrainBiome.TITAN_CITADEL

static func _theme_prefix(biome: int) -> String:
	return "S%d" % (clampi(biome, 0, 4) + 1)

static func get_theme_colors(biome: int) -> Dictionary:
	match clampi(biome, 0, 4):
		TerrainBiome.CANYON_OUTPOST: # S2: Shield Foundry
			return {
				"dark": Color(0.11, 0.09, 0.11),
				"mid": Color(0.22, 0.17, 0.18),
				"trim": Color(0.40, 0.28, 0.20),
				"glow": Color(1.00, 0.56, 0.10),
				"glow_hdr": Color(1.65, 0.72, 0.08),
				"accent": Color(1.00, 0.26, 0.08),
				"accent_hdr": Color(1.85, 0.35, 0.06),
			}
		TerrainBiome.FOREST_FACILITY: # S3: Plasma Reactor
			return {
				"dark": Color(0.06, 0.10, 0.16),
				"mid": Color(0.12, 0.22, 0.32),
				"trim": Color(0.26, 0.40, 0.52),
				"glow": Color(0.10, 0.96, 1.00),
				"glow_hdr": Color(0.12, 1.75, 1.95),
				"accent": Color(0.48, 0.42, 1.00),
				"accent_hdr": Color(0.65, 0.55, 1.85),
			}
		TerrainBiome.MOUNTAIN_RIDGE: # S4: Orbital Gauntlet
			return {
				"dark": Color(0.07, 0.10, 0.18),
				"mid": Color(0.20, 0.25, 0.36),
				"trim": Color(0.56, 0.62, 0.74),
				"glow": Color(0.14, 0.90, 1.00),
				"glow_hdr": Color(0.18, 1.65, 1.95),
				"accent": Color(0.92, 0.26, 1.00),
				"accent_hdr": Color(1.65, 0.32, 1.85),
			}
		TerrainBiome.TITAN_CITADEL: # S5: Titan Citadel
			return {
				"dark": Color(0.06, 0.05, 0.08),
				"mid": Color(0.16, 0.12, 0.18),
				"trim": Color(0.32, 0.20, 0.24),
				"glow": Color(1.00, 0.14, 0.18),
				"glow_hdr": Color(1.85, 0.18, 0.20),
				"accent": Color(1.00, 0.54, 0.12),
				"accent_hdr": Color(1.75, 0.68, 0.12),
			}
		_: # S1: Neon Outskirts
			return {
				"dark": Color(0.12, 0.15, 0.20),
				"mid": Color(0.22, 0.26, 0.34),
				"trim": Color(0.32, 0.38, 0.48),
				"glow": Color(0.08, 0.92, 1.00),
				"glow_hdr": Color(0.10, 1.65, 1.85),
				"accent": Color(1.00, 0.24, 0.66),
				"accent_hdr": Color(1.65, 0.28, 1.05),
			}

static func _coord_hash(x: int, y: int) -> int:
	var h: int = (x * 374761393 + y * 668265263) & 0xFFFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
	return (h ^ (h >> 16)) & 0x7FFFFFFF

static func _canonical_slot_name(raw: String) -> String:
	var dot := raw.find(".")
	if dot >= 0:
		return raw.substr(0, dot)
	return raw

static func get_biome_mat(biome: int, raw_slot_name: String) -> StandardMaterial3D:
	var slot := _canonical_slot_name(raw_slot_name)
	var b := clampi(biome, 0, 4)
	var key := "tv_%d_%s" % [b, slot]
	if SciFiVisual3D._mat_cache.has(key):
		return SciFiVisual3D._mat_cache[key]
	var pal := get_theme_colors(b)
	var base := Color(0.5, 0.5, 0.5)
	var met := 0.0
	var sm := 0.35
	var em := Color.BLACK

	match slot:
		"T_Grass":
			match b:
				TerrainBiome.CANYON_OUTPOST: base = Color(0.32, 0.22, 0.18); sm = 0.40; met = 0.35
				TerrainBiome.FOREST_FACILITY: base = Color(0.12, 0.30, 0.40); sm = 0.48; met = 0.45
				TerrainBiome.MOUNTAIN_RIDGE: base = Color(0.44, 0.50, 0.62); sm = 0.58; met = 0.55
				TerrainBiome.TITAN_CITADEL: base = Color(0.16, 0.12, 0.18); sm = 0.46; met = 0.48
				_: base = Color(0.16, 0.48, 0.24); sm = 0.36; met = 0.04
		"T_Moss":
			match b:
				TerrainBiome.CANYON_OUTPOST: base = Color(0.24, 0.14, 0.12); met = 0.25
				TerrainBiome.FOREST_FACILITY: base = Color(0.08, 0.24, 0.34); met = 0.35
				TerrainBiome.MOUNTAIN_RIDGE: base = Color(0.22, 0.28, 0.42); met = 0.45
				TerrainBiome.TITAN_CITADEL: base = Color(0.10, 0.07, 0.11); met = 0.40
				_: base = Color(0.10, 0.34, 0.18); met = 0.02
			sm = 0.30
		"T_LeafHi":
			match b:
				TerrainBiome.CANYON_OUTPOST: base = Color(0.46, 0.30, 0.20)
				TerrainBiome.FOREST_FACILITY: base = Color(0.16, 0.48, 0.58)
				TerrainBiome.MOUNTAIN_RIDGE: base = Color(0.62, 0.72, 0.86)
				TerrainBiome.TITAN_CITADEL: base = Color(0.32, 0.16, 0.20)
				_: base = Color(0.24, 0.62, 0.28)
			met = 0.08; sm = 0.42
		"T_SoilDark":
			base = (pal["dark"] as Color) * 0.85; met = 0.28; sm = 0.32
		"T_Soil":
			base = pal["mid"]; met = 0.32; sm = 0.36
		"T_Root":
			base = pal["trim"]; met = 0.35; sm = 0.38
		"T_Rock":
			base = pal["dark"]; met = 0.35; sm = 0.38
		"T_Stone":
			base = pal["mid"]; met = 0.38; sm = 0.42
		"T_Steel":
			base = pal["mid"]; met = 0.58; sm = 0.54
		"T_RustSteel":
			match b:
				TerrainBiome.CANYON_OUTPOST: base = Color(0.38, 0.22, 0.14); met = 0.58; sm = 0.44
				TerrainBiome.FOREST_FACILITY: base = Color(0.22, 0.34, 0.46); met = 0.56; sm = 0.50
				TerrainBiome.MOUNTAIN_RIDGE: base = Color(0.48, 0.54, 0.66); met = 0.60; sm = 0.58
				TerrainBiome.TITAN_CITADEL: base = Color(0.26, 0.14, 0.18); met = 0.58; sm = 0.46
				_: base = Color(0.30, 0.18, 0.14); met = 0.55; sm = 0.40
		"T_CyanGlow":
			base = pal["glow"]; met = 0.15; sm = 0.88; em = pal["glow_hdr"]
		"T_MagentaGlow":
			base = pal["accent"]; met = 0.15; sm = 0.85; em = pal["accent_hdr"]
		"T_AmberGlow":
			base = pal["glow"] if b == TerrainBiome.CANYON_OUTPOST or b == TerrainBiome.TITAN_CITADEL else Color(1.0, 0.82, 0.14)
			em = pal["glow_hdr"] if b == TerrainBiome.CANYON_OUTPOST or b == TerrainBiome.TITAN_CITADEL else Color(1.35, 0.95, 0.12)
			met = 0.20; sm = 0.88
		"T_BannerRed":
			base = pal["accent"]; met = 0.15; sm = 0.55; em = (pal["accent_hdr"] as Color) * 0.45
		"T_SnowCap":
			base = pal["trim"]; met = 0.20; sm = 0.55
		"T_Water":
			match b:
				TerrainBiome.CANYON_OUTPOST:
					base = Color(0.95, 0.34, 0.06); met = 0.12; sm = 0.85; em = Color(1.65, 0.42, 0.06)
				TerrainBiome.FOREST_FACILITY:
					base = Color(0.08, 0.84, 1.00); met = 0.20; sm = 0.92; em = Color(0.18, 1.25, 1.65)
				TerrainBiome.MOUNTAIN_RIDGE:
					base = Color(0.26, 0.72, 1.00); met = 0.22; sm = 0.92; em = Color(0.28, 0.95, 1.55)
				TerrainBiome.TITAN_CITADEL:
					base = Color(0.88, 0.10, 0.18); met = 0.18; sm = 0.88; em = Color(1.45, 0.14, 0.22)
				_:
					base = Color(0.06, 0.62, 0.72); met = 0.26; sm = 0.95; em = Color(0.04, 0.34, 0.42)
		"T_WaterFoam":
			match b:
				TerrainBiome.CANYON_OUTPOST:
					base = Color(1.00, 0.74, 0.28); met = 0.05; sm = 0.75; em = Color(1.45, 0.78, 0.18)
				TerrainBiome.TITAN_CITADEL:
					base = Color(1.00, 0.46, 0.38); met = 0.05; sm = 0.75; em = Color(1.35, 0.36, 0.24)
				_:
					base = Color(0.76, 0.96, 1.0); met = 0.05; sm = 0.75; em = Color(0.35, 0.85, 0.95)
		_:
			return null

	return SciFiVisual3D.get_mat(key, base, met, sm, em)

static func _get_t_slots(node: Node) -> Array:
	if node.has_meta("_tv_t_slots"):
		return node.get_meta("_tv_t_slots") as Array
	var slots: Array = []
	for m in node.find_children("*", "MeshInstance3D", true, false):
		if m.is_queued_for_deletion():
			continue
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s)
			if mat and mat.resource_name.begins_with("T_"):
				slots.append([mi, s, _canonical_slot_name(mat.resource_name)])
	node.set_meta("_tv_t_slots", slots)
	return slots

static func remap_model_materials(node: Node, biome: int) -> void:
	var slots := _get_t_slots(node)
	for entry in slots:
		if not is_instance_valid(entry[0]):
			continue
		var mi := entry[0] as MeshInstance3D
		var mapped := get_biome_mat(biome, String(entry[2]))
		if mapped != null:
			mi.set_surface_override_material(int(entry[1]), mapped)

static func _pick_themed_tile_suffix(x: int, y: int, top_y: int, start_x: int, end_x: int, left_open: bool, right_open: bool, allow_grass: bool = true) -> String:
	var h := _coord_hash(x, y)
	if y == top_y and allow_grass:
		if x == start_x and left_open:
			return "CornerL"
		if x == end_x and right_open:
			return "CornerR"
		return "TopA" if (h % 2 == 0) else "TopB"

	if y == top_y and not allow_grass:
		return "SubA" if (h % 3 == 0) else "SubB"

	return "SubB" if ((h % 3 == 0) or ((x + y) % 2 == 0)) else "SubA"

static func _pick_themed_tile_name(x: int, y: int, top_y: int, start_x: int, end_x: int, biome: int, left_open: bool, right_open: bool, allow_grass: bool = true) -> String:
	return "%s_%s" % [_theme_prefix(biome), _pick_themed_tile_suffix(x, y, top_y, start_x, end_x, left_open, right_open, allow_grass)]

static func _get_themed_tile_mesh(tile_name: String) -> Mesh:
	if _themed_tile_mesh_cache.has(tile_name):
		return _themed_tile_mesh_cache[tile_name]
	var full := "res://assets/models/terrain_themes/%s.glb" % tile_name
	if not SciFiVisual3D._scene_cache.has(full):
		if not ResourceLoader.exists(full):
			_themed_tile_mesh_cache[tile_name] = null
			return null
		SciFiVisual3D._scene_cache[full] = load(full)
	var ps: PackedScene = SciFiVisual3D._scene_cache[full]
	if ps == null:
		return null
	var inst := ps.instantiate() as Node3D
	if inst == null:
		return null
	var meshes := inst.find_children("*", "MeshInstance3D", true, false)
	if meshes.size() != 1:
		inst.free()
		_themed_tile_mesh_cache[tile_name] = null
		return null
	var mi := meshes[0] as MeshInstance3D
	if mi == null or mi.mesh == null:
		inst.free()
		_themed_tile_mesh_cache[tile_name] = null
		return null
	var mesh_res := mi.mesh.duplicate() as Mesh
	inst.free()
	_themed_tile_mesh_cache[tile_name] = mesh_res
	return mesh_res

static func build_ground_span(parent: Node3D, start_x: int, end_x: int, top_y: int, bottom_y: int, biome: int, left_open: bool = false, right_open: bool = false, rng: RandomNumberGenerator = null, block_min_x: int = 999999, block_max_x: int = -999999, decorate: bool = true, allow_grass: bool = true) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "GroundSpan_%d_%d" % [start_x, end_x]
	body.collision_layer = SciFiVisual3D.LAYER_WORLD
	body.collision_mask = 0
	var width := float(end_x - start_x + 1)
	var height := float(top_y - bottom_y + 1)
	var mid_x := (float(start_x) + float(end_x)) * 0.5
	var mid_y := (float(top_y) + float(bottom_y)) * 0.5
	body.position = Vector3(mid_x, mid_y, 0.0)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width, height, 1.4)
	col.shape = box
	body.add_child(col)
	parent.add_child(body)

	var pref := _theme_prefix(biome)
	var tile_batches := {}
	for x in range(start_x, end_x + 1):
		for y in range(bottom_y, top_y + 1):
			var suffix := _pick_themed_tile_suffix(x, y, top_y, start_x, end_x, left_open, right_open, allow_grass)
			var themed_mesh := _get_themed_tile_mesh("%s_%s" % [pref, suffix])
			if themed_mesh != null:
				var is_top := (y == top_y)
				var bkey := "%s|%d" % [suffix, int(is_top)]
				if not tile_batches.has(bkey):
					tile_batches[bkey] = [themed_mesh, is_top, suffix, float(x), float(x), []]
				var entry: Array = tile_batches[bkey]
				entry[3] = minf(float(entry[3]), float(x))
				entry[4] = maxf(float(entry[4]), float(x))
				var local_pos := Vector3(float(x) - mid_x, float(y) - mid_y, 0.0)
				(entry[5] as Array).append(local_pos)

	for bkey in tile_batches:
		var spec: Array = tile_batches[bkey]
		var positions: Array = spec[5]
		var mmi := MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = spec[0] as Mesh
		mm.instance_count = positions.size()
		for i in positions.size():
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, positions[i] as Vector3))
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (bool(spec[1]) and top_y > -2) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.set_meta("terrain_tile_suffix", String(spec[2]))
		mmi.set_meta("terrain_x", 0.5 * (float(spec[3]) + float(spec[4])))
		mmi.set_meta("terrain_top_y", float(top_y) + 0.5)
		mmi.set_meta("terrain_biome", clampi(biome, 0, 4))
		body.add_child(mmi)

	if decorate and rng != null:
		decorate_terrain_span(parent, start_x, end_x, top_y, biome, rng, block_min_x, block_max_x)
	return body

static func build_slope(parent: Node3D, x: int, y: int, up_slope: bool, biome: int, bottom_y: int = -7) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = ("SlopeUp_%d" if up_slope else "SlopeDown_%d") % x
	body.collision_layer = SciFiVisual3D.LAYER_WORLD
	body.collision_mask = 0
	body.position = Vector3(float(x), float(y), 0.0)

	var shape := ConvexPolygonShape3D.new()
	var pts := PackedVector3Array()
	if up_slope:
		for z in [-0.7, 0.7]:
			pts.append(Vector3(-0.5, -0.5, z))
			pts.append(Vector3(0.5, -0.5, z))
			pts.append(Vector3(0.5, 0.5, z))
	else:
		for z in [-0.7, 0.7]:
			pts.append(Vector3(-0.5, -0.5, z))
			pts.append(Vector3(0.5, -0.5, z))
			pts.append(Vector3(-0.5, 0.5, z))
	shape.points = pts
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)

	var pref := _theme_prefix(biome)
	var slope_suffix := "SlopeUp" if up_slope else "SlopeDown"
	var slope_mesh := _get_themed_tile_mesh("%s_%s" % [pref, slope_suffix])
	if slope_mesh != null:
		var mi := MeshInstance3D.new()
		mi.mesh = slope_mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mi.set_meta("terrain_tile_suffix", slope_suffix)
		mi.set_meta("terrain_x", float(x))
		mi.set_meta("terrain_top_y", float(y) + 0.5)
		mi.set_meta("terrain_biome", clampi(biome, 0, 4))
		body.add_child(mi)

	parent.add_child(body)

	# Fill column beneath slope so no gap shows through hill.
	if y - 1 >= bottom_y:
		build_ground_span(parent, x, x, y - 1, bottom_y, biome, false, false, null, 999999, -999999, false, false)
	return body

static func build_mech_platform(parent: Node3D, start_x: int, end_x: int, y: float, biome: int = 0) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "MechPlat_%d_%d" % [start_x, end_x]
	body.collision_layer = SciFiVisual3D.LAYER_WORLD
	body.collision_mask = 0
	var width := float(end_x - start_x + 1)
	var mid_x := (float(start_x) + float(end_x)) * 0.5
	body.position = Vector3(mid_x, y, 0.0)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width, 1.0, 1.3)
	col.shape = box
	body.add_child(col)

	var plat_name := "%s_Plat" % _theme_prefix(biome)
	var plat_mesh := _get_themed_tile_mesh(plat_name)
	if plat_mesh != null:
		var count := end_x - start_x + 1
		var mmi := MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = plat_mesh
		mm.instance_count = count
		for i in count:
			var rx := float(start_x + i) - mid_x
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(rx, 0.0, 0.0)))
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mmi.set_meta("terrain_tile_suffix", "Plat")
		mmi.set_meta("terrain_x", mid_x)
		mmi.set_meta("terrain_top_y", y + 0.5)
		mmi.set_meta("terrain_biome", clampi(biome, 0, 4))
		body.add_child(mmi)
	else:
		var pal := get_theme_colors(biome)
		var deck_mat := SciFiVisual3D.get_mat("plat_dark_%d" % biome, pal["dark"], 0.65, 0.55)
		var trim_mat := SciFiVisual3D.get_mat("plat_glow_%d" % biome, pal["glow"], 0.20, 0.88, pal["glow_hdr"])
		var deck := SciFiVisual3D.make_box(Vector3(width, 0.62, 1.3), deck_mat, true)
		deck.position = Vector3(0.0, 0.18, 0.0)
		deck.set_meta("plat_role", "dark")
		deck.set_meta("terrain_x", mid_x)
		deck.set_meta("terrain_top_y", y + 0.5)
		deck.set_meta("terrain_biome", clampi(biome, 0, 4))
		body.add_child(deck)
		var trim := SciFiVisual3D.make_box(Vector3(width, 0.10, 1.36), trim_mat, false)
		trim.position = Vector3(0.0, 0.45, 0.0)
		trim.set_meta("plat_role", "glow")
		trim.set_meta("terrain_x", mid_x)
		trim.set_meta("terrain_top_y", y + 0.5)
		trim.set_meta("terrain_biome", clampi(biome, 0, 4))
		body.add_child(trim)

	parent.add_child(body)
	return body

static func build_pipe(parent: Node3D, x: float, base_y: float, height: int, biome: int = 0) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Barrier_%s" % str(x)
	body.collision_layer = SciFiVisual3D.LAYER_WORLD
	body.collision_mask = 0
	var h := float(height)
	body.position = Vector3(x, base_y + h * 0.5, 0.0)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.85, h, 1.4)
	col.shape = box
	body.add_child(col)

	var b := clampi(biome, 0, 4)
	var pal := get_theme_colors(b)
	var armor_dark := SciFiVisual3D.get_mat("barrier_dark_%d" % b, pal["dark"], 0.68, 0.56)
	var steel_mat := SciFiVisual3D.get_mat("barrier_trim_%d" % b, pal["trim"], 0.72, 0.60)
	var glow_mat := SciFiVisual3D.get_mat("barrier_glow_%d" % b, pal["glow"], 0.20, 0.88, pal["glow_hdr"])

	var shaft := SciFiVisual3D.make_cylinder(0.76, h - 0.15, armor_dark, true)
	shaft.set_meta("barrier_role", "dark")
	body.add_child(shaft)
	var footing := SciFiVisual3D.make_cylinder(0.88, 0.22, steel_mat, true)
	footing.position = Vector3(0.0, -h * 0.5 + 0.11, 0.0)
	footing.set_meta("barrier_role", "trim")
	body.add_child(footing)

	for r_i in 4:
		var ang := float(r_i) * PI * 0.5 + PI * 0.25
		var rib := SciFiVisual3D.make_box(Vector3(0.14, h - 0.55, 0.14), steel_mat, false)
		rib.position = Vector3(cos(ang) * 0.74, -0.1, sin(ang) * 0.74)
		rib.rotation.y = -ang
		rib.set_meta("barrier_role", "trim")
		body.add_child(rib)

	for s_i in range(height - 1):
		var sy := -h * 0.5 + 0.65 + float(s_i) * 0.95
		var band := SciFiVisual3D.make_cylinder(0.81, 0.10, steel_mat, false)
		band.position = Vector3(0.0, sy, 0.0)
		band.set_meta("barrier_role", "trim")
		body.add_child(band)

	var top_neck := SciFiVisual3D.make_cylinder(0.88, 0.18, armor_dark, true)
	top_neck.position = Vector3(0.0, h * 0.5 - 0.48, 0.0)
	top_neck.set_meta("barrier_role", "dark")
	body.add_child(top_neck)
	var glow_ring := SciFiVisual3D.make_cylinder(0.95, 0.12, glow_mat, false)
	glow_ring.position = Vector3(0.0, h * 0.5 - 0.34, 0.0)
	glow_ring.set_meta("barrier_role", "glow")
	body.add_child(glow_ring)
	var top_collar := SciFiVisual3D.make_cylinder(0.98, 0.34, steel_mat, true)
	top_collar.position = Vector3(0.0, h * 0.5 - 0.14, 0.0)
	top_collar.set_meta("barrier_role", "trim")
	body.add_child(top_collar)
	var top_cap := SciFiVisual3D.make_cylinder(0.76, 0.08, armor_dark, false)
	top_cap.position = Vector3(0.0, h * 0.5 + 0.02, 0.0)
	top_cap.set_meta("barrier_role", "dark")
	body.add_child(top_cap)

	body.set_meta("barrier_body", true)
	body.set_meta("terrain_x", x)
	body.set_meta("terrain_top_y", base_y + h)
	body.set_meta("terrain_biome", b)
	parent.add_child(body)
	return body

static func _in_excluded_range(px: float, block_min_x: int, block_max_x: int, margin: float) -> bool:
	if block_min_x > block_max_x:
		return false
	return px >= float(block_min_x) - margin and px <= float(block_max_x) + margin

static func _instantiate_prop(prop_rel: String, biome: int) -> Node3D:
	if prop_rel.begins_with("terrain_themes/"):
		var full := "res://assets/models/%s.glb" % prop_rel
		if not SciFiVisual3D._scene_cache.has(full):
			if ResourceLoader.exists(full):
				SciFiVisual3D._scene_cache[full] = load(full)
		var ps: PackedScene = SciFiVisual3D._scene_cache.get(full, null)
		return ps.instantiate() as Node3D if ps else null
	var inst := SciFiVisual3D.instantiate_model("terrain/" + prop_rel)
	if inst:
		remap_model_materials(inst, biome)
	return inst

static func _landmark_list_for_biome(b: int) -> Array[String]:
	match clampi(b, 0, 4):
		TerrainBiome.OVERGROWN_RUINS:
			return ["Prop_RuinedArch", "Prop_Tree", "Prop_BrokenWalkway", "Prop_DeadGenerator"]
		TerrainBiome.CANYON_OUTPOST:
			return ["terrain_themes/S2_Prop_Smelter", "Prop_CanyonGantry", "Prop_BrokenWalkway", "Prop_DeadGenerator"]
		TerrainBiome.FOREST_FACILITY:
			return ["terrain_themes/S3_Prop_PlasmaCoil", "Prop_OutpostPod", "Prop_DamagedNeonSign", "Prop_TechRuin"]
		TerrainBiome.MOUNTAIN_RIDGE:
			return ["terrain_themes/S4_Prop_HoloBeacon", "Prop_OutpostPod", "Prop_DamagedNeonSign", "Prop_TechRuin"]
		_:
			return ["terrain_themes/S5_Prop_CitadelSpikes", "Prop_RuinedPillar", "Prop_DeadGenerator", "Prop_TechRuin"]

static func _micro_list_for_biome(b: int) -> Array[String]:
	match clampi(b, 0, 4):
		TerrainBiome.OVERGROWN_RUINS:
			return ["Prop_Fern", "Prop_GrassTuft", "Prop_RockCluster", "Prop_Boulder", "Prop_Bush", "Prop_GlowMushroom", "Prop_AlienPlant", "Prop_BuriedPipe"]
		TerrainBiome.CANYON_OUTPOST:
			return ["Prop_BuriedPipe", "Prop_RockCluster", "Prop_Boulder", "Prop_TechRuin", "terrain_themes/S2_Prop_Smelter"]
		TerrainBiome.FOREST_FACILITY:
			return ["Prop_GlowMushroom", "Prop_BuriedPipe", "Prop_TechRuin", "terrain_themes/S3_Prop_PlasmaCoil"]
		TerrainBiome.MOUNTAIN_RIDGE:
			return ["terrain_themes/S4_Prop_HoloBeacon", "Prop_TechRuin", "Prop_BuriedPipe"]
		_:
			return ["terrain_themes/S5_Prop_CitadelSpikes", "Prop_Boulder", "Prop_RockCluster", "Prop_TechRuin"]

static func _configure_prop_instance(inst: Node3D, pname: String, role: String, base_scale: float, base_rot_y: float) -> void:
	if pname.begins_with("terrain_themes/"):
		inst.scale = Vector3.ONE * (1.0 if role == "landmark" else 0.62)
		inst.rotation_degrees.y = 0.0 if role == "landmark" else base_rot_y
	else:
		inst.scale = Vector3.ONE * base_scale
		inst.rotation_degrees.y = 180.0 + base_rot_y
	if role == "micro" or GraphicsSettings.is_mobile_profile():
		SciFiVisual3D.set_shadows_enabled(inst, false)
	if role == "micro":
		for gm in inst.find_children("*", "GeometryInstance3D", true, false):
			(gm as GeometryInstance3D).visibility_range_end = 36.0

static func _spawn_prop_holder(parent: Node3D, pos: Vector3, role: String, idx: int, biome: int, base_scale: float, base_rot_y: float) -> void:
	var plist := _landmark_list_for_biome(biome) if role == "landmark" else _micro_list_for_biome(biome)
	var pname: String = plist[idx % plist.size()]
	var inst := _instantiate_prop(pname, biome)
	if inst == null:
		return
	var holder := Node3D.new()
	holder.position = pos
	holder.set_meta("prop_role", role)
	holder.set_meta("prop_idx", idx)
	holder.set_meta("prop_scale", base_scale)
	holder.set_meta("prop_rot_y", base_rot_y)
	holder.set_meta("prop_model_name", pname)
	holder.set_meta("terrain_x", pos.x)
	holder.set_meta("terrain_top_y", pos.y)
	holder.set_meta("terrain_biome", biome)
	_configure_prop_instance(inst, pname, role, base_scale, base_rot_y)
	holder.add_child(inst)
	parent.add_child(holder)

static func decorate_terrain_span(parent: Node3D, start_x: int, end_x: int, top_y: int, biome: int, rng: RandomNumberGenerator, block_min_x: int = 999999, block_max_x: int = -999999) -> void:
	var span_w := end_x - start_x + 1
	var surf_y := float(top_y) + 0.5
	var b := clampi(biome, 0, 4)

	if span_w >= 5:
		var lm_list := _landmark_list_for_biome(b)
		var lx := float(start_x) + float(span_w) * rng.randf_range(0.32, 0.68)
		if _in_excluded_range(lx, block_min_x, block_max_x, 0.7):
			var alt_l := float(start_x) + 1.5
			var alt_r := float(end_x) - 1.5
			if not _in_excluded_range(alt_l, block_min_x, block_max_x, 0.7) and alt_l < float(end_x):
				lx = alt_l
			elif not _in_excluded_range(alt_r, block_min_x, block_max_x, 0.7) and alt_r > float(start_x):
				lx = alt_r
			else:
				lx = -999999.0
		if lx > -900000.0:
			var lm_idx := rng.randi_range(0, lm_list.size() - 1)
			var lm_name := lm_list[lm_idx]
			var s := 0.95 if lm_name.contains("Pod") or lm_name.contains("Gantry") else 1.0
			_spawn_prop_holder(parent, Vector3(lx, surf_y, -0.95), "landmark", lm_idx, b, s, 0.0)

	var micro := _micro_list_for_biome(b)
	var micro_chance := 0.22 if GraphicsSettings.is_mobile_profile() else 0.40
	var x_cur := float(start_x) + 1.0
	while x_cur < float(end_x) - 0.5:
		if rng.randf() < micro_chance:
			var px := x_cur + rng.randf_range(-0.3, 0.3)
			if not _in_excluded_range(px, block_min_x, block_max_x, 0.5):
				var p_idx := rng.randi_range(0, micro.size() - 1)
				var ry := rng.randf_range(-14.0, 14.0)
				_spawn_prop_holder(parent, Vector3(px, surf_y, rng.randf_range(-1.04, -0.62)), "micro", p_idx, b, 1.0, ry)
		x_cur += rng.randf_range(1.7, 2.9)

static func spawn_waterfall(parent: Node3D, x: float, top_y: float, biome: int) -> void:
	var wf := SciFiVisual3D.instantiate_model("terrain/Prop_Waterfall")
	if wf:
		wf.position = Vector3(x, top_y - 3.5, -1.85)
		wf.rotation_degrees.y = 180.0
		wf.scale = Vector3.ONE * 1.10
		SciFiVisual3D.set_shadows_enabled(wf, false)
		remap_model_materials(wf, biome)
		wf.set_meta("prop_role", "waterfall")
		wf.set_meta("terrain_x", x)
		wf.set_meta("terrain_top_y", top_y)
		wf.set_meta("terrain_biome", clampi(biome, 0, 4))
		parent.add_child(wf)

static func spawn_hanging_vines(parent: Node3D, x: float, y: float, biome: int) -> void:
	if biome != TerrainBiome.OVERGROWN_RUINS:
		return
	var v := SciFiVisual3D.instantiate_model("terrain/Prop_Vines")
	if v:
		v.position = Vector3(x, y, -0.42)
		v.rotation_degrees.y = 180.0
		v.scale = Vector3.ONE * 0.90
		SciFiVisual3D.set_shadows_enabled(v, false)
		remap_model_materials(v, biome)
		v.set_meta("prop_role", "vines")
		v.set_meta("terrain_x", x)
		v.set_meta("terrain_top_y", y)
		v.set_meta("terrain_biome", clampi(biome, 0, 4))
		parent.add_child(v)

static func collect_chunk_theme_items(root: Node, out_items: Array[Dictionary]) -> void:
	if root == null or not is_instance_valid(root):
		return
	for ch in root.get_children():
		if ch == null or not is_instance_valid(ch):
			continue
		if ch.has_meta("is_theme_overlay"):
			continue
		if ch.has_meta("terrain_tile_suffix") or ch.has_meta("plat_role") or ch.has_meta("barrier_body") or ch.has_meta("prop_role") or ch.has_method("set_theme_biome"):
			var wx := float(ch.get_meta("terrain_x", 0.0))
			var wy := float(ch.get_meta("terrain_top_y", 0.0))
			if not ch.has_meta("terrain_x") and ch is Node3D:
				wx = (ch as Node3D).global_position.x
				wy = (ch as Node3D).global_position.y
			out_items.append({"node": ch, "x": wx, "y": wy})
			continue
		if ch is StaticBody3D or ch is Node3D:
			collect_chunk_theme_items(ch, out_items)

static func get_blended_mat(slot_key: String, col: Color, met: float, smooth: float, em_hdr: Color = Color.BLACK, transparent: bool = false) -> StandardMaterial3D:
	var m: StandardMaterial3D = _blended_mat_cache.get(slot_key, null)
	if m == null:
		m = StandardMaterial3D.new()
		_blended_mat_cache[slot_key] = m
	m.albedo_color = col
	m.metallic = met
	m.roughness = clampf(1.0 - smooth, 0.04, 1.0)
	var want_em := em_hdr.r > 0.001 or em_hdr.g > 0.001 or em_hdr.b > 0.001
	if want_em:
		if not m.emission_enabled:
			m.emission_enabled = true
		var peak := maxf(1.0, maxf(em_hdr.r, maxf(em_hdr.g, em_hdr.b)))
		m.emission = Color(em_hdr.r / peak, em_hdr.g / peak, em_hdr.b / peak, 1.0)
		m.emission_energy_multiplier = peak
	elif m.emission_enabled:
		m.emission_enabled = false
	var want_trans := BaseMaterial3D.TRANSPARENCY_ALPHA if (transparent or col.a < 0.99) else BaseMaterial3D.TRANSPARENCY_DISABLED
	if m.transparency != want_trans:
		m.transparency = want_trans
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED if want_trans == BaseMaterial3D.TRANSPARENCY_ALPHA else BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
	return m

static func _get_blended_biome_mat(from_b: int, to_b: int, raw_slot_name: String, t: float, key_prefix: String = "tbm") -> StandardMaterial3D:
	var m_from := get_biome_mat(from_b, raw_slot_name)
	var m_to := get_biome_mat(to_b, raw_slot_name)
	if m_from == null or m_to == null:
		return null
	var slot := _canonical_slot_name(raw_slot_name)
	var col := m_from.albedo_color.lerp(m_to.albedo_color, t)
	var met := lerpf(m_from.metallic, m_to.metallic, t)
	var smooth := 1.0 - lerpf(m_from.roughness, m_to.roughness, t)
	var em_a := m_from.emission * m_from.emission_energy_multiplier if m_from.emission_enabled else Color.BLACK
	var em_b := m_to.emission * m_to.emission_energy_multiplier if m_to.emission_enabled else Color.BLACK
	var em := em_a.lerp(em_b, t)
	return get_blended_mat("%s_%s" % [key_prefix, slot], col, met, smooth, em, false)

static func remap_model_materials_blended(node: Node, from_b: int, to_b: int, t: float, key_prefix: String = "tbm") -> void:
	var slots := _get_t_slots(node)
	for entry in slots:
		if not is_instance_valid(entry[0]):
			continue
		var mi := entry[0] as MeshInstance3D
		var mapped := _get_blended_biome_mat(from_b, to_b, String(entry[2]), t, key_prefix)
		if mapped != null:
			mi.set_surface_override_material(int(entry[1]), mapped)

static func _get_transition_shader() -> Shader:
	if _transition_shader == null:
		_transition_shader = load("res://shaders/terrain_biome_transition.gdshader") as Shader
	return _transition_shader

class _ShaderWarmupNode extends Node3D:
	var _frames_left: int = 2
	func _process(_delta: float) -> void:
		_frames_left -= 1
		if _frames_left <= 0:
			TerrainVisual3D._warmup_done = true
			queue_free()

static func warmup_transition_shader(parent: Node3D) -> void:
	if _warmup_done or parent == null or not is_instance_valid(parent):
		return
	if parent.get_node_or_null("TerrainTransitionShaderWarmup") != null:
		return
	if DisplayServer.get_name() == "headless":
		_warmup_done = true
		return
	var sh := _get_transition_shader()
	if sh == null:
		return
	var wmat := ShaderMaterial.new()
	wmat.shader = sh
	wmat.set_shader_parameter("base_albedo", Color(0.12, 0.15, 0.20, 1.0))
	wmat.set_shader_parameter("target_tint", Color(0.12, 0.15, 0.20, 1.0))
	wmat.set_shader_parameter("progress", 0.0)
	var box := BoxMesh.new()
	box.size = Vector3(0.002, 0.002, 0.002)
	box.material = wmat

	var root := _ShaderWarmupNode.new()
	root.name = "TerrainTransitionShaderWarmup"
	root.position = Vector3(4.0, -3.5, -0.2)

	var mi := MeshInstance3D.new()
	mi.mesh = box
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)

	var mmi := MultiMeshInstance3D.new()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = box
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D.IDENTITY)
	mmi.multimesh = mm
	root.add_child(mmi)

	parent.add_child(root)

static func _get_transition_biome_mat(biome: int, orig: StandardMaterial3D, surf_idx: int) -> ShaderMaterial:
	var b := clampi(biome, 0, 4)
	if not _transition_biome_mats.has(b):
		_transition_biome_mats[b] = {}
	var bdict: Dictionary = _transition_biome_mats[b]
	var mname := orig.resource_name if not orig.resource_name.is_empty() else ("surf_%d" % surf_idx)
	if bdict.has(mname):
		return bdict[mname] as ShaderMaterial

	var sh := _get_transition_shader()
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var lum := orig.albedo_color.r * 0.299 + orig.albedo_color.g * 0.587 + orig.albedo_color.b * 0.114
	var tier := "glow" if orig.emission_enabled else ("dark" if lum < 0.34 else ("mid" if lum < 0.50 else "trim"))
	mat.set_meta("_tv_tier", tier)
	mat.set_shader_parameter("base_albedo", orig.albedo_color)
	mat.set_shader_parameter("target_tint", orig.albedo_color)
	mat.set_shader_parameter("metallic_val", orig.metallic)
	mat.set_shader_parameter("roughness_val", orig.roughness)
	mat.set_shader_parameter("base_emission", orig.emission if orig.emission_enabled else Color.BLACK)
	mat.set_shader_parameter("emission_energy", orig.emission_energy_multiplier if orig.emission_enabled else 0.0)
	mat.set_shader_parameter("is_emissive", 1.0 if orig.emission_enabled else 0.0)
	mat.set_shader_parameter("progress", 0.0)
	bdict[mname] = mat
	return mat

static func _get_transition_tile_mesh(tile_name: String, biome: int) -> Mesh:
	if _transition_mesh_cache.has(tile_name):
		return _transition_mesh_cache[tile_name]
	var src_mesh := _get_themed_tile_mesh(tile_name)
	if src_mesh == null:
		return null
	var sh := _get_transition_shader()
	if sh == null:
		return src_mesh
	var dup := src_mesh.duplicate() as Mesh
	for s in dup.get_surface_count():
		var orig := dup.surface_get_material(s)
		if orig is StandardMaterial3D:
			dup.surface_set_material(s, _get_transition_biome_mat(biome, orig as StandardMaterial3D, s))
	_transition_mesh_cache[tile_name] = dup
	return dup

static func prepare_transition_pair(from_b: int, to_b: int) -> void:
	var fb := clampi(from_b, 0, 4)
	var tb := clampi(to_b, 0, 4)
	var to_pal := get_theme_colors(tb)
	var edge_hdr: Color = to_pal["glow_hdr"]
	var edge_peak := maxf(1.0, maxf(edge_hdr.r, maxf(edge_hdr.g, edge_hdr.b)))
	var edge_col := Color(edge_hdr.r / edge_peak, edge_hdr.g / edge_peak, edge_hdr.b / edge_peak, 1.0)

	for b in [fb, tb]:
		var incoming_val := 1.0 if b == tb else 0.0
		var bdict: Dictionary = _transition_biome_mats.get(b, {})
		for mat_val in bdict.values():
			var sm := mat_val as ShaderMaterial
			if sm == null:
				continue
			var tier := String(sm.get_meta("_tv_tier", "mid"))
			sm.set_shader_parameter("target_tint", to_pal.get(tier, to_pal["mid"]))
			sm.set_shader_parameter("edge_glow", edge_col)
			sm.set_shader_parameter("edge_energy", edge_peak)
			sm.set_shader_parameter("is_incoming", incoming_val)
			sm.set_shader_parameter("progress", 0.0)

static func update_transition_shader_params(from_b: int, to_b: int, progress: float, sweep_center_x: float, sweep_half_w: float) -> void:
	var fb := clampi(from_b, 0, 4)
	var tb := clampi(to_b, 0, 4)
	for b in [fb, tb]:
		var bdict: Dictionary = _transition_biome_mats.get(b, {})
		for mat_val in bdict.values():
			var sm := mat_val as ShaderMaterial
			if sm:
				sm.set_shader_parameter("progress", progress)
				sm.set_shader_parameter("sweep_center_x", sweep_center_x)
				sm.set_shader_parameter("sweep_half_w", sweep_half_w)

static func _clear_item_overlay(item: Node) -> void:
	if item != null and is_instance_valid(item):
		item.remove_meta("trans_from_biome")
		item.remove_meta("trans_to_biome")
		item.remove_meta("trans_mid_swapped")
		item.remove_meta("prop_swapped")

static func begin_item_transition(item: Node, target_biome: int, current_progress: float = 0.0) -> bool:
	if item == null or not is_instance_valid(item):
		return false
	var to_b := clampi(target_biome, 0, 4)

	# If interrupting an earlier transition on this item, settle cleanly to its closer state first.
	if item.has_meta("trans_from_biome") and item.has_meta("trans_to_biome"):
		var prev_from := int(item.get_meta("trans_from_biome"))
		var prev_to := int(item.get_meta("trans_to_biome"))
		var settle_b := prev_to if current_progress >= 0.5 else prev_from
		finish_item_transition(item, settle_b)

	var from_b := int(item.get_meta("terrain_biome", 0))
	if from_b == to_b:
		return false

	item.set_meta("trans_from_biome", from_b)
	item.set_meta("trans_to_biome", to_b)

	if item.has_meta("terrain_tile_suffix"):
		var suf := String(item.get_meta("terrain_tile_suffix"))
		var out_mesh := _get_transition_tile_mesh("%s_%s" % [_theme_prefix(from_b), suf], from_b)
		if item is MultiMeshInstance3D and (item as MultiMeshInstance3D).multimesh != null:
			(item as MultiMeshInstance3D).multimesh.mesh = out_mesh
		elif item is MeshInstance3D:
			(item as MeshInstance3D).mesh = out_mesh
		item.set_meta("trans_mid_swapped", false)
		return true

	return true

static func swap_tile_to_incoming(item: Node) -> bool:
	if item == null or not is_instance_valid(item):
		return false
	if not item.has_meta("terrain_tile_suffix") or bool(item.get_meta("trans_mid_swapped", false)):
		return false
	var to_b := int(item.get_meta("trans_to_biome", 0))
	var suf := String(item.get_meta("terrain_tile_suffix"))
	var in_mesh := _get_transition_tile_mesh("%s_%s" % [_theme_prefix(to_b), suf], to_b)
	if in_mesh != null:
		if item is MultiMeshInstance3D and (item as MultiMeshInstance3D).multimesh != null:
			(item as MultiMeshInstance3D).multimesh.mesh = in_mesh
		elif item is MeshInstance3D:
			(item as MeshInstance3D).mesh = in_mesh
	item.set_meta("trans_mid_swapped", true)
	return true

static func update_item_transition(item: Node, t: float, allow_prop_swap: bool = true) -> bool:
	if item == null or not is_instance_valid(item):
		return false
	if not item.has_meta("trans_from_biome") or not item.has_meta("trans_to_biome"):
		return false
	var from_b := int(item.get_meta("trans_from_biome"))
	var to_b := int(item.get_meta("trans_to_biome"))
	if from_b == to_b:
		return false
	var st := clampf(t, 0.0, 1.0)
	st = st * st * (3.0 - 2.0 * st)

	if item.has_meta("terrain_tile_suffix"):
		return false

	if item.has_meta("plat_role"):
		var pal_a := get_theme_colors(from_b)
		var pal_b := get_theme_colors(to_b)
		var role := String(item.get_meta("plat_role"))
		if item is MeshInstance3D:
			if role == "dark":
				(item as MeshInstance3D).material_override = get_blended_mat("tr_plat_dark", (pal_a["dark"] as Color).lerp(pal_b["dark"], st), 0.65, 0.55)
			else:
				(item as MeshInstance3D).material_override = get_blended_mat("tr_plat_glow", (pal_a["glow"] as Color).lerp(pal_b["glow"], st), 0.20, 0.88, (pal_a["glow_hdr"] as Color).lerp(pal_b["glow_hdr"], st))
		return false

	if item.has_meta("barrier_body"):
		var pal_a := get_theme_colors(from_b)
		var pal_b := get_theme_colors(to_b)
		var mats := {
			"dark": get_blended_mat("tr_bar_dark", (pal_a["dark"] as Color).lerp(pal_b["dark"], st), 0.68, 0.56),
			"trim": get_blended_mat("tr_bar_trim", (pal_a["trim"] as Color).lerp(pal_b["trim"], st), 0.72, 0.60),
			"glow": get_blended_mat("tr_bar_glow", (pal_a["glow"] as Color).lerp(pal_b["glow"], st), 0.20, 0.88, (pal_a["glow_hdr"] as Color).lerp(pal_b["glow_hdr"], st)),
		}
		for ch in item.get_children():
			if ch is MeshInstance3D and ch.has_meta("barrier_role"):
				(ch as MeshInstance3D).material_override = mats.get(String(ch.get_meta("barrier_role")), null)
		return false

	if item.has_meta("prop_role"):
		var role := String(item.get_meta("prop_role"))
		if role == "vines":
			if item is Node3D:
				var n := item as Node3D
				if from_b == TerrainBiome.OVERGROWN_RUINS and to_b != TerrainBiome.OVERGROWN_RUINS:
					n.visible = true
					n.scale = Vector3.ONE * (0.90 * maxf(0.001, 1.0 - st))
				elif from_b != TerrainBiome.OVERGROWN_RUINS and to_b == TerrainBiome.OVERGROWN_RUINS:
					n.visible = true
					n.scale = Vector3.ONE * (0.90 * maxf(0.001, st))
			return false
		if role == "waterfall":
			remap_model_materials_blended(item, from_b, to_b, st, "tr_wf")
			return false
		if item is Node3D:
			var n := item as Node3D
			var idx := int(item.get_meta("prop_idx", 0))
			var old_list := _landmark_list_for_biome(from_b) if role == "landmark" else _micro_list_for_biome(from_b)
			var new_list := _landmark_list_for_biome(to_b) if role == "landmark" else _micro_list_for_biome(to_b)
			var old_pname: String = old_list[idx % old_list.size()]
			var new_pname: String = new_list[idx % new_list.size()]
			if old_pname == new_pname:
				item.set_meta("prop_swapped", true)
				if not old_pname.begins_with("terrain_themes/"):
					remap_model_materials_blended(item, from_b, to_b, st, "tr_prop")
				return false
			if st < 0.5:
				var s := maxf(0.001, 1.0 - st * 2.0)
				n.scale = Vector3.ONE * s
				if not old_pname.begins_with("terrain_themes/"):
					remap_model_materials_blended(item, from_b, to_b, st * 0.8, "tr_prop_out")
				return false
			else:
				var did_swap := false
				if not bool(item.get_meta("prop_swapped", false)):
					if not allow_prop_swap:
						n.scale = Vector3.ONE * 0.001
						return false
					item.set_meta("prop_swapped", true)
					_replace_prop_child(item, new_pname, role, to_b, float(item.get_meta("prop_scale", 1.0)), float(item.get_meta("prop_rot_y", 0.0)))
					did_swap = true
				var s := maxf(0.001, (st - 0.5) * 2.0)
				n.scale = Vector3.ONE * s
				if not new_pname.begins_with("terrain_themes/"):
					remap_model_materials_blended(item, from_b, to_b, 0.2 + st * 0.8, "tr_prop_in")
				return did_swap
		return false

	if item.has_method("set_theme_blend"):
		item.call("set_theme_blend", from_b, to_b, st)
	return false

static func finish_item_transition(item: Node, target_biome: int) -> void:
	if item == null or not is_instance_valid(item):
		return
	var b := clampi(target_biome, 0, 4)
	var was_swapped := bool(item.get_meta("prop_swapped", false))
	_clear_item_overlay(item)
	if item.has_meta("prop_role"):
		var role := String(item.get_meta("prop_role"))
		if role == "vines" and item is Node3D:
			(item as Node3D).scale = Vector3.ONE * 0.90
		elif role != "waterfall" and item is Node3D:
			(item as Node3D).scale = Vector3.ONE
			var idx := int(item.get_meta("prop_idx", 0))
			var plist := _landmark_list_for_biome(b) if role == "landmark" else _micro_list_for_biome(b)
			var pname: String = plist[idx % plist.size()]
			if was_swapped or String(item.get_meta("prop_model_name", "")) == pname:
				# Already on target model; just normalize biome & materials.
				item.set_meta("terrain_biome", b)
				if not pname.begins_with("terrain_themes/"):
					remap_model_materials(item, b)
				return
	item.set_meta("terrain_biome", -1)
	apply_biome_to_item(item, b)

static func _replace_prop_child(item: Node, pname: String, role: String, b: int, base_scale: float, base_rot_y: float) -> void:
	var inst := _instantiate_prop(pname, b)
	if inst == null:
		return
	item.remove_meta("_tv_t_slots")
	item.set_meta("prop_model_name", pname)
	for old_c in item.get_children():
		item.remove_child(old_c)
		old_c.queue_free()
	_configure_prop_instance(inst, pname, role, base_scale, base_rot_y)
	item.add_child(inst)

static func apply_biome_to_item(item: Node, target_biome: int) -> bool:
	if item == null or not is_instance_valid(item):
		return false
	var b := clampi(target_biome, 0, 4)
	_clear_item_overlay(item)
	if int(item.get_meta("terrain_biome", -1)) == b:
		return false
	item.set_meta("terrain_biome", b)

	if item.has_meta("terrain_tile_suffix"):
		var suf := String(item.get_meta("terrain_tile_suffix"))
		var new_mesh := _get_themed_tile_mesh("%s_%s" % [_theme_prefix(b), suf])
		if new_mesh != null:
			if item is MultiMeshInstance3D and (item as MultiMeshInstance3D).multimesh != null:
				(item as MultiMeshInstance3D).multimesh.mesh = new_mesh
			elif item is MeshInstance3D:
				(item as MeshInstance3D).mesh = new_mesh
		return true

	if item.has_meta("plat_role"):
		var pal := get_theme_colors(b)
		var role := String(item.get_meta("plat_role"))
		if item is MeshInstance3D:
			if role == "dark":
				(item as MeshInstance3D).material_override = SciFiVisual3D.get_mat("plat_dark_%d" % b, pal["dark"], 0.65, 0.55)
			else:
				(item as MeshInstance3D).material_override = SciFiVisual3D.get_mat("plat_glow_%d" % b, pal["glow"], 0.20, 0.88, pal["glow_hdr"])
		return true

	if item.has_meta("barrier_body"):
		var pal := get_theme_colors(b)
		var mats := {
			"dark": SciFiVisual3D.get_mat("barrier_dark_%d" % b, pal["dark"], 0.68, 0.56),
			"trim": SciFiVisual3D.get_mat("barrier_trim_%d" % b, pal["trim"], 0.72, 0.60),
			"glow": SciFiVisual3D.get_mat("barrier_glow_%d" % b, pal["glow"], 0.20, 0.88, pal["glow_hdr"]),
		}
		for ch in item.get_children():
			if ch is MeshInstance3D and ch.has_meta("barrier_role"):
				(ch as MeshInstance3D).material_override = mats.get(String(ch.get_meta("barrier_role")), null)
		return true

	if item.has_meta("prop_role"):
		var role := String(item.get_meta("prop_role"))
		if role == "vines":
			if item is Node3D:
				(item as Node3D).visible = (b == TerrainBiome.OVERGROWN_RUINS)
				(item as Node3D).scale = Vector3.ONE * 0.90
			return true
		if role == "waterfall":
			remap_model_materials(item, b)
			return true
		if item is Node3D:
			(item as Node3D).scale = Vector3.ONE
		var idx := int(item.get_meta("prop_idx", 0))
		var base_scale := float(item.get_meta("prop_scale", 1.0))
		var base_rot_y := float(item.get_meta("prop_rot_y", 0.0))
		var plist := _landmark_list_for_biome(b) if role == "landmark" else _micro_list_for_biome(b)
		var pname: String = plist[idx % plist.size()]
		if String(item.get_meta("prop_model_name", "")) == pname:
			if not pname.begins_with("terrain_themes/"):
				remap_model_materials(item, b)
		else:
			_replace_prop_child(item, pname, role, b, base_scale, base_rot_y)
		return true

	if item.has_method("set_theme_biome"):
		item.call("set_theme_biome", b)
		return true

	return false
