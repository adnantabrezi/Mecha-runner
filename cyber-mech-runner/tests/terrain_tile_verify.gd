extends Node

const SCRATCH_DIR := "/home/adnan/.t3/userdata/providers/antigravity/dcf638f6acb03abd4359c18641bc024a0ed91d02f1574c2880def3b2a75689aa/antigravity-acp/brain/f6d19de9-cd05-4909-b226-271ccfe99e0f/scratch"

var _failures: Array[String] = []

func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append("FAIL: " + msg)
		printerr("FAIL: ", msg)
	else:
		print("PASS: ", msg)

func _check_no_front_zfight(fname: String) -> void:
	var ps := load("res://assets/models/terrain_themes/" + fname) as PackedScene
	_assert(ps != null, "Loaded %s" % fname)
	if ps == null:
		return
	var inst := ps.instantiate() as Node3D
	var hit_count := 0
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var mesh := mi.mesh
		var quads := []
		for surf_i in mesh.get_surface_count():
			var mat := mesh.surface_get_material(surf_i)
			var mname := mat.resource_name if mat else "none"
			var arr := mesh.surface_get_arrays(surf_i)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var tris: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			var idx_count := tris.size() if tris.size() > 0 else verts.size()
			for k in range(0, idx_count, 3):
				var i0 := tris[k] if tris.size() > 0 else k
				var i1 := tris[k + 1] if tris.size() > 0 else k + 1
				var i2 := tris[k + 2] if tris.size() > 0 else k + 2
				var v0 := verts[i0]
				var v1 := verts[i1]
				var v2 := verts[i2]
				var fn := normals[i0] if normals.size() > i0 else (v1 - v0).cross(v2 - v0).normalized()
				if fn.z > 0.9:
					var bmin := Vector3(minf(v0.x, minf(v1.x, v2.x)), minf(v0.y, minf(v1.y, v2.y)), v0.z)
					var bmax := Vector3(maxf(v0.x, maxf(v1.x, v2.x)), maxf(v0.y, maxf(v1.y, v2.y)), v0.z)
					quads.append({"surf": surf_i, "mat": mname, "min": bmin, "max": bmax})
		for i in quads.size():
			var a: Dictionary = quads[i]
			for j in range(i + 1, quads.size()):
				var b: Dictionary = quads[j]
				if a["surf"] == b["surf"]:
					continue
				if absf(a["max"].z - b["max"].z) < 0.004:
					var ox := minf(a["max"].x, b["max"].x) - maxf(a["min"].x, b["min"].x)
					var oy := minf(a["max"].y, b["max"].y) - maxf(a["min"].y, b["min"].y)
					if ox > 0.002 and oy > 0.002:
						hit_count += 1
	inst.free()
	_assert(hit_count == 0, "%s has zero coplanar +Z front-face overlaps (hits=%d)" % [fname, hit_count])

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dir := DirAccess.open("res://assets/models/terrain_themes")
	var files := dir.get_files()
	files.sort()
	for fname in files:
		if fname.ends_with(".glb"):
			_check_no_front_zfight(fname)

	# Visual verification while scrolling horizontally across Sector 1 ground span
	if DisplayServer.get_name() != "headless":
		var prev_intro := UpgradeState.has_seen_intro
		var prev_sandbox := UpgradeState.training_sandbox
		UpgradeState.has_seen_intro = true
		UpgradeState.training_sandbox = true
		var main_ps := load("res://scenes/main.tscn") as PackedScene
		var gm := main_ps.instantiate()
		add_child(gm)
		for _i in 6:
			await get_tree().process_frame
		gm.start_endless_run(1)
		var p1 := gm.get("_player1") as PlayerController
		p1.touch_move_x = 1.0
		for _i in 45:
			await get_tree().physics_frame
		for _i in 3:
			await get_tree().process_frame
		var vp := get_viewport()
		if vp and vp.get_texture():
			DirAccess.make_dir_recursive_absolute(SCRATCH_DIR)
			var img := vp.get_texture().get_image()
			if img != null and img.get_width() > 0:
				var err := img.save_png(SCRATCH_DIR + "/04_sector1_terrain_fixed.png")
				print("Saved screenshot 04_sector1_terrain_fixed.png (err=%d)" % err)
		UpgradeState.has_seen_intro = prev_intro
		UpgradeState.training_sandbox = prev_sandbox

	print("=== TERRAIN TILE VERIFY SUMMARY: %d failures ===" % _failures.size())
	get_tree().quit(1 if _failures.size() > 0 else 0)
