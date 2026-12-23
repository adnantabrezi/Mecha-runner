extends Node

# Captures an Energy Trench jump gap to inspect the parallax city behind it.

var out_path := "/tmp/opencode/pit_before.png"
var pat_tag := "P1"
var sector := 1

var gm: Node
var t := 0.0
var stage := 0
var target_x := 6.0
var pit_x := 0.0

func _ready() -> void:
	var env_pat := OS.get_environment("PIT_PAT")
	if env_pat != "":
		pat_tag = env_pat
	var env_sec := OS.get_environment("PIT_SECTOR")
	if env_sec != "":
		sector = int(env_sec)
	out_path = "/tmp/opencode/pit_s%d_%s.png" % [sector, pat_tag]
	UpgradeState.has_seen_intro = true
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	gm = main
	await get_tree().process_frame
	await get_tree().process_frame
	gm.start_endless_run(sector)
	await get_tree().process_frame
	await get_tree().process_frame
	for n in [gm._touch_ui, gm._narrative_hud, gm._menus]:
		if is_instance_valid(n):
			n.visible = false
	if is_instance_valid(gm._hud) and is_instance_valid(gm._hud._root):
		gm._hud._root.visible = false
	gm._player1.set_physics_process(false)

func _find_trench() -> bool:
	var chunks: Array = gm._level_gen._chunks
	for ce in chunks:
		var node: Node3D = ce.node
		if not is_instance_valid(node):
			continue
		var name_parts := String(node.name).split("_")
		if name_parts.is_empty() or name_parts[name_parts.size() - 1] != pat_tag:
			continue
		var spans: Array[StaticBody3D] = []
		for c in node.get_children():
			if c is StaticBody3D and String(c.name).begins_with("GroundSpan_"):
				spans.append(c)
		if spans.size() < 2:
			continue
		var a := String(spans[0].name).split("_")
		var b := String(spans[1].name).split("_")
		var a_end := float(a[2])
		var b_start := float(b[1])
		if b_start <= a_end:
			continue
		pit_x = (a_end + b_start) * 0.5
		print("trench ", node.name, " pit_x=", pit_x, " spans=", spans[0].name, ",", spans[1].name)
		return true
	return false

func _process(delta: float) -> void:
	if gm == null:
		return
	t += delta
	if t > 30.0:
		get_tree().quit()
		return
	if stage == 0 and t > 0.5:
		stage = 1
		t = 0.0
	elif stage == 1:
		if t > 0.1:
			t = 0.0
			target_x += 18.0
			gm._player1.global_position = Vector3(target_x, 1.5, 0.0)
			gm._player1.reset_physics_interpolation()
			if _find_trench() and pit_x < target_x - 4.0:
				gm._camera.snap_to_pose(pit_x, 1.2, 5.0)
				gm._camera._current_half_height = 5.0
				gm._player1.global_position = Vector3(pit_x, 1.5, 0.0)
				gm._player1.reset_physics_interpolation()
				print("camera at pit ", pit_x)
				stage = 2
				t = 0.0
			if target_x > 560.0:
				print("no trench found")
				get_tree().quit()
	elif stage == 2:
		if t > 0.9:
			var img := get_viewport().get_texture().get_image()
			img.save_png(out_path)
			print("saved ", out_path, " pit_x=", pit_x)
			get_tree().quit()
