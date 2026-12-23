extends Node

# Capture the parallax background at multiple sectors and camera positions.

const OUT_DIR := "/tmp/opencode/bg_current"

var gm: Node
var t := 0.0
var sector := 1
var shots_taken := 0
var pos_i := 0
var settle := 0.0

const POSITIONS := [4.0, 34.0, 64.0, 94.0, 124.0]

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("%s/s%d" % [OUT_DIR, sector])
	UpgradeState.has_seen_intro = true
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	gm = main
	await get_tree().process_frame
	await get_tree().process_frame
	gm.start_endless_run(sector)
	await get_tree().process_frame
	await get_tree().process_frame
	_hide_ui()

func _hide_ui() -> void:
	for n in [gm._hud, gm._touch_ui, gm._narrative_hud]:
		if is_instance_valid(n):
			n.visible = false

func _process(delta: float) -> void:
	t += delta
	if gm == null:
		return
	if t < 1.0:
		return
	if settle > 0.0:
		settle -= delta
		if settle <= 0.0:
			var img := get_viewport().get_texture().get_image()
			img.save_png("%s/s%d/p%d_x%d.png" % [OUT_DIR, sector, pos_i, int(POSITIONS[pos_i - 1])])
			print("shot s%d p%d x=%.0f camx=%.1f" % [sector, pos_i, POSITIONS[pos_i - 1], gm._camera._focus_x])
			# next sector or position
			pos_i += 1
			if pos_i > POSITIONS.size():
				sector += 1
				if sector > 5:
					get_tree().quit()
					return
				DirAccess.make_dir_recursive_absolute("%s/s%d" % [OUT_DIR, sector])
				pos_i = 1
				settle = 0.0
				t = 0.0
				gm.start_endless_run(sector)
				await get_tree().process_frame
				await get_tree().process_frame
		return
	if t > 1.0:
		if pos_i == 0:
			pos_i = 1
		var target_x: float = POSITIONS[pos_i - 1]
		var p = gm._player1
		if p:
			p.global_position = Vector3(target_x, -0.82, 0.0)
			p.reset_physics_interpolation()
			gm._camera.snap_to_pose(target_x, 1.05, 6.5)
		gm._camera._focus_x = target_x
		settle = 0.35
