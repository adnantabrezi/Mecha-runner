extends Node

# Captures the player energy-shield rim to verify outline sharpness.

const OUT := "/tmp/opencode/shield_outline_640.png"

var gm: Node
var t := 0.0
var stage := 0

func _ready() -> void:
	UpgradeState.has_seen_intro = true
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	gm = main
	await get_tree().process_frame
	await get_tree().process_frame
	gm.start_endless_run(1)
	await get_tree().process_frame
	await get_tree().process_frame
	for n in [gm._touch_ui, gm._narrative_hud, gm._menus]:
		if is_instance_valid(n):
			n.visible = false
	if is_instance_valid(gm._hud) and is_instance_valid(gm._hud._root):
		gm._hud._root.visible = false
	gm._player1.set_physics_process(false)
	gm._player1.grant_training_energy_shield()

func _process(delta: float) -> void:
	if gm == null:
		return
	t += delta
	if stage == 0 and t > 0.6:
		gm._player1.global_position = Vector3(30.0, 1.0, 0.0)
		gm._player1.reset_physics_interpolation()
		gm._player1.velocity = Vector3.ZERO
		gm._camera.snap_to_pose(30.0, 1.0, 4.0)
		gm._camera.zoom_to_focus(Vector3(30.0, 1.0, 0.0), 3.0, 8.0)
		stage = 1
		t = 0.0
	elif stage == 1 and t > 1.0:
		var hud = gm._hud
		var p = gm._player1
		print("root_size=", get_viewport().size, " shield_vp=", hud._shield_vp.size, " active=", hud._shield_outline_active,
			" radius=", hud._shield_mat.get_shader_parameter("outline_radius"),
			" shield=", p.has_energy_shield, " slot=", p.player_slot,
			" downed=", p.is_downed, " dead=", p.is_dead, " vis=", p.visible,
			" pos=", p.global_position, " state=", gm.state)
		var img := get_viewport().get_texture().get_image()
		img.save_png(OUT)
		print("saved ", OUT)
		get_tree().quit()
	if t > 20.0:
		get_tree().quit()
