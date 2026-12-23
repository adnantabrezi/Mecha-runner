extends SceneTree

# Render the original and the pre-mirrored GLB side by side, both on
# IdleSlither, to verify the mirror import, skinning, and material parity.

const OUT_DIR := "/tmp/opencode/wyrm_mirror"
const MODEL_SCALE := 14.5 / 32.14

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var world := Node3D.new()
	root.add_child(world)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.09, 0.10, 0.14)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.62, 0.78)
	env.ambient_light_energy = 0.6
	we.environment = env
	world.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-28.0, 22.0, 0.0)
	key.light_energy = 1.6
	world.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-12.0, 160.0, 0.0)
	rim.light_energy = 0.8
	rim.light_color = Color(0.35, 0.55, 1.0)
	world.add_child(rim)

	var orig := SciFiVisual3D.instantiate_model("CrimsonWyrmBoss")
	orig.scale = Vector3.ONE * MODEL_SCALE
	orig.position = Vector3(0.0, 3.0, 0.0)
	world.add_child(orig)
	var mir := SciFiVisual3D.instantiate_model("CrimsonWyrmBossMirror")
	mir.scale = Vector3.ONE * MODEL_SCALE
	mir.position = Vector3(0.0, -1.5, 0.0)
	world.add_child(mir)
	for m in [orig, mir]:
		var ap := m.find_child("AnimationPlayer", true, false) as AnimationPlayer
		ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
		ap.play("IdleSlither", 0.0)
		ap.seek(0.5, true)
		ap.pause()

	var cam := Camera3D.new()
	cam.fov = 38.0
	cam.near = 0.2
	cam.far = 120.0
	var focus := Vector3(0.0, 1.2, 0.0)
	var pitch := 4.2
	var dist := 9.0 / tan(deg_to_rad(38.0 * 0.5))
	cam.global_position = focus + Vector3(0.0, dist * sin(deg_to_rad(pitch)), dist * cos(deg_to_rad(pitch)))
	cam.rotation_degrees = Vector3(-pitch, 0.0, 0.0)
	world.add_child(cam)
	cam.current = true

func _process(_d: float) -> bool:
	if Engine.get_process_frames() < 8:
		return false
	var img := root.get_texture().get_image()
	img.save_png(OUT_DIR + "/compare.png")
	print("SAVED ", img.get_size())
	quit()
	return true
