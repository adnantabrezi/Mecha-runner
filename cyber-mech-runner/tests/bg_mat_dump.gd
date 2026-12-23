extends SceneTree

func _initialize() -> void:
	for p in ["terrain/Bg_RuinsMesa", "terrain/Bg_CanyonMesa", "terrain/Bg_MountainPeak", "Tower_Dome", "Tower_Spire", "Tower_Mega"]:
		var inst := SciFiVisual3D.instantiate_model(p)
		print("== ", p, " inst=", inst)
		if inst == null:
			continue
		for m in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			if mi.mesh == null:
				continue
			print("  mesh ", mi.name, " surfaces=", mi.mesh.get_surface_count())
			for s in mi.mesh.get_surface_count():
				var sm := mi.mesh.surface_get_material(s) as StandardMaterial3D
				if sm == null:
					print("    s", s, " mat=", mi.mesh.surface_get_material(s))
					continue
				print("    s", s, " name=", sm.resource_name, " albedo=", sm.albedo_color, " tex=", sm.albedo_texture, " em=", sm.emission_enabled, " emcol=", sm.emission, " emtex=", sm.emission_texture, " emenergy=", sm.emission_energy_multiplier)
		inst.free()
	quit()
