extends Node3D

# Reproduces the hill pattern to inspect terrain gaps under the slope columns.

const OUT := "/tmp/opencode/terrain_gap_before.png"

func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.12, 0.3, 0.6)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.7, 0.8)
	env.ambient_light_energy = 1.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-44.0, -32.0, 0.0)
	sun.light_energy = 1.6
	add_child(sun)

	var world := Node3D.new()
	add_child(world)
	var biome := TerrainVisual3D.TerrainBiome.OVERGROWN_RUINS
	var sx := 0
	TerrainVisual3D.build_ground_span(world, sx, sx + 3, -2, -7, biome, false, false)
	TerrainVisual3D.build_slope(world, sx + 4, -1, true, biome)
	TerrainVisual3D.build_ground_span(world, sx + 5, sx + 5, -1, -7, biome, false, false)
	TerrainVisual3D.build_slope(world, sx + 6, 0, true, biome)
	TerrainVisual3D.build_ground_span(world, sx + 7, sx + 13, 0, -7, biome, false, false)
	TerrainVisual3D.build_slope(world, sx + 14, 0, false, biome)
	TerrainVisual3D.build_ground_span(world, sx + 15, sx + 15, -1, -7, biome, false, false)
	TerrainVisual3D.build_slope(world, sx + 16, -1, false, biome)
	TerrainVisual3D.build_ground_span(world, sx + 17, sx + 21, -2, -7, biome, false, false)

	var cam := Camera3D.new()
	cam.fov = 38.0
	cam.near = 0.2
	cam.far = 180.0
	cam.position = Vector3(8.0, 2.43, 18.8)
	cam.rotation_degrees = Vector3(-4.2, 0.0, 0.0)
	add_child(cam)
	cam.make_current()

	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT)
	print("saved ", OUT)
	get_tree().quit()
