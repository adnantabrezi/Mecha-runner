extends SceneTree

func _initialize() -> void:
	for p in ["Tower_Spire", "Tower_Dome", "Tower_Mega"]:
		var inst := SciFiVisual3D.instantiate_model(p)
		var aabb := AABB()
		var first := true
		for m in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			if mi.mesh == null:
				continue
			var bb := mi.get_aabb()
			if first:
				aabb = bb
				first = false
			else:
				aabb = aabb.merge(bb)
		print(p, " aabb pos=", aabb.position, " size=", aabb.size)
		inst.free()
	quit()
