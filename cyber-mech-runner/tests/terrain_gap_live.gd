extends Node

# Live visual check for the slope-column terrain fill fix.

const OUT := "/tmp/opencode/terrain_gap_live.png"

var gm: Node
var t := 0.0
var stage := 0
var target_x := 20.0
var slope_x := 0.0
var done := false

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
	for n in [gm._hud, gm._touch_ui, gm._narrative_hud]:
		if is_instance_valid(n):
			n.visible = false

func _find_slopes_near(x: float, radius: float) -> Array[Node3D]:
	var result: Array[Node3D] = []
	for n in get_tree().root.find_children("*", "", true, false):
		if n is Node3D and (n.name.begins_with("SlopeUp_") or n.name.begins_with("SlopeDown_")):
			var n3 := n as Node3D
			if absf(n3.global_position.x - x) < radius and n3.is_inside_tree():
				result.append(n3)
	return result

func _process(delta: float) -> void:
	if done or gm == null:
		return
	t += delta
	if t > 30.0:
		get_tree().quit()
		return
	if stage == 0 and t > 0.5:
		stage = 1
		t = 0.0
	elif stage == 1:
		# Walk the lead forward in steps so many chunks generate.
		if t > 0.08:
			t = 0.0
			target_x += 18.0
			gm._player1.global_position = Vector3(target_x, 1.0, 0.0)
			gm._player1.reset_physics_interpolation()
			gm._camera.snap_to_pose(target_x, 1.05, 6.5)
			var slopes := _find_slopes_near(target_x, 26.0)
			if slopes.size() > 0:
				var best: Node3D = slopes[0]
				for s in slopes:
					if absf(s.global_position.x - target_x) < absf(best.global_position.x - target_x):
						best = s
				slope_x = best.global_position.x
				print("slope found ", best.name, " at x=", slope_x, " y=", best.global_position.y, " target=", target_x)
				gm._player1.global_position = Vector3(slope_x - 2.5, 1.0, 0.0)
				gm._player1.reset_physics_interpolation()
				gm._camera.snap_to_pose(slope_x - 1.5, 1.6, 5.0)
				t = 0.0
				stage = 2
			if target_x > 420.0:
				print("no hill chunk found while walking")
				get_tree().quit()
	elif stage == 2 and t > 0.8:
		var img := get_viewport().get_texture().get_image()
		img.save_png(OUT)
		print("saved ", OUT, " slope_x=", slope_x)
		done = true
		get_tree().quit()
