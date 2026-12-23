class_name BossArenaPhysics
extends RefCounted

static func raycast_solid_distance(world: World3D, origin: Vector3, dir: Vector2, max_dist: float) -> float:
	if world == null or dir.length_squared() < 0.0001:
		return max_dist
	var d := dir.normalized()
	var from := Vector3(origin.x + d.x * 0.25, origin.y + d.y * 0.25, 0.0)
	var to := Vector3(origin.x + d.x * max_dist, origin.y + d.y * max_dist, 0.0)
	var q := PhysicsRayQueryParameters3D.create(from, to, SciFiVisual3D.LAYER_WORLD)
	var hit := world.direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return max_dist
	var p: Vector3 = hit["position"]
	return maxf(0.25, Vector2(p.x - origin.x, p.y - origin.y).length())

# Unity BossArenaPhysics.ResolveSolidMovement: continuous X-then-Y box sweep against
# non-trigger world geometry, then an overlap push-out that seats the boss on ledges.
static func resolve_solid_movement(
	body: Node3D,
	from_pos: Vector3,
	to_pos: Vector3,
	body_size: Vector2,
	body_offset: Vector2 = Vector2.ZERO,
	bottom_clearance: float = 0.14,
	depth: float = 1.6
) -> Vector3:
	if body == null or not is_instance_valid(body) or absf(to_pos.z) > 0.75:
		return to_pos
	var world := body.get_world_3d()
	if world == null:
		return to_pos

	var col_min_y := body_offset.y - body_size.y * 0.5
	var col_max_y := body_offset.y + body_size.y * 0.5
	var sweep_min_y := bottom_clearance if col_min_y > bottom_clearance else col_min_y + 0.08
	var sweep_height := maxf(0.4, col_max_y - sweep_min_y)
	var sweep_width := maxf(0.4, body_size.x - 0.10)
	var sweep_offset := Vector2(body_offset.x, (sweep_min_y + col_max_y) * 0.5)

	var half_w := sweep_width * 0.5
	var half_h := sweep_height * 0.5
	var box := BoxShape3D.new()
	box.size = Vector3(sweep_width, sweep_height, depth)
	var exclude := _collect_excluded_rids(body)
	var space := world.direct_space_state

	var resolved_x := to_pos.x
	var dx := to_pos.x - from_pos.x
	if absf(dx) > 0.0001:
		var dist_x := absf(dx)
		var dir_x := signf(dx)
		var x_exclude := exclude.duplicate()
		var union_box := BoxShape3D.new()
		union_box.size = Vector3(sweep_width + dist_x + 0.04, sweep_height, depth)
		var uq := PhysicsShapeQueryParameters3D.new()
		uq.shape = union_box
		uq.collision_mask = SciFiVisual3D.LAYER_WORLD
		uq.collide_with_bodies = true
		uq.collide_with_areas = false
		uq.exclude = x_exclude
		uq.transform = Transform3D(Basis.IDENTITY, Vector3((from_pos.x + to_pos.x) * 0.5 + sweep_offset.x, from_pos.y + sweep_offset.y, 0.0))
		for uhit in space.intersect_shape(uq, 32):
			var ucol: Object = uhit.get("collider")
			if ucol != null and _collider_top_y(ucol) <= from_pos.y + sweep_min_y + 0.06:
				_append_exclude_rid(x_exclude, ucol)

		var allowed_dist := dist_x
		var x_origin := Vector3(from_pos.x + sweep_offset.x, from_pos.y + sweep_offset.y, 0.0)
		for _iter in 8:
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = box
			q.collision_mask = SciFiVisual3D.LAYER_WORLD
			q.collide_with_bodies = true
			q.collide_with_areas = false
			q.exclude = x_exclude
			q.transform = Transform3D(Basis.IDENTITY, x_origin)
			q.motion = Vector3(dx, 0.0, 0.0)
			var res := space.cast_motion(q)
			var frac_safe := res[0] if res.size() > 0 else 1.0
			var frac_unsafe := res[1] if res.size() > 1 else frac_safe
			if frac_safe >= 0.9999:
				break

			var probe_t := minf(1.0, maxf(0.0, frac_unsafe) + 0.002)
			var pq := PhysicsShapeQueryParameters3D.new()
			pq.shape = box
			pq.collision_mask = SciFiVisual3D.LAYER_WORLD
			pq.collide_with_bodies = true
			pq.collide_with_areas = false
			pq.exclude = x_exclude
			pq.transform = Transform3D(Basis.IDENTITY, x_origin + Vector3(dx * probe_t, 0.0, 0.0))
			var ignored_any := false
			var has_solid := false
			for phit in space.intersect_shape(pq, 32):
				var pcol: Object = phit.get("collider")
				if pcol == null:
					continue
				if _collider_top_y(pcol) <= from_pos.y + sweep_min_y + 0.06:
					if _append_exclude_rid(x_exclude, pcol):
						ignored_any = true
				else:
					var b := _collider_bounds_xy(pcol)
					var separating := (dir_x > 0.0 and b.end.x <= x_origin.x) or (dir_x < 0.0 and b.position.x >= x_origin.x)
					if frac_safe <= 0.001 and separating:
						if _append_exclude_rid(x_exclude, pcol):
							ignored_any = true
						continue
					has_solid = true
					if frac_safe <= 0.001:
						var stop_x := (b.position.x - half_w - sweep_offset.x - 0.015) if dir_x > 0.0 else (b.end.x + half_w - sweep_offset.x + 0.015)
						if dir_x > 0.0 and stop_x < from_pos.x + allowed_dist:
							allowed_dist = maxf(0.0, stop_x - from_pos.x)
						elif dir_x < 0.0 and stop_x > from_pos.x - allowed_dist:
							allowed_dist = maxf(0.0, from_pos.x - stop_x)
			if not has_solid and ignored_any:
				continue
			if frac_safe > 0.001:
				allowed_dist = minf(allowed_dist, maxf(0.0, dist_x * frac_safe - 0.015))
			elif not has_solid:
				allowed_dist = minf(allowed_dist, maxf(0.0, dist_x * frac_safe))
			break
		resolved_x = from_pos.x + dir_x * allowed_dist

	var resolved_y := to_pos.y
	var dy := to_pos.y - from_pos.y
	if absf(dy) > 0.0001:
		var dist_y := absf(dy)
		var dir_y := signf(dy)
		var allowed_y := dist_y
		var y_exclude := exclude.duplicate()
		var y_origin := Vector3(resolved_x + sweep_offset.x, from_pos.y + sweep_offset.y, 0.0)
		for _iter in 8:
			var q2 := PhysicsShapeQueryParameters3D.new()
			q2.shape = box
			q2.collision_mask = SciFiVisual3D.LAYER_WORLD
			q2.collide_with_bodies = true
			q2.collide_with_areas = false
			q2.exclude = y_exclude
			q2.transform = Transform3D(Basis.IDENTITY, y_origin)
			q2.motion = Vector3(0.0, dy, 0.0)
			var res2 := space.cast_motion(q2)
			var frac2_safe := res2[0] if res2.size() > 0 else 1.0
			var frac2_unsafe := res2[1] if res2.size() > 1 else frac2_safe
			if frac2_safe >= 0.9999:
				break
			if frac2_safe <= 0.001:
				var pq2 := PhysicsShapeQueryParameters3D.new()
				pq2.shape = box
				pq2.collision_mask = SciFiVisual3D.LAYER_WORLD
				pq2.collide_with_bodies = true
				pq2.collide_with_areas = false
				pq2.exclude = y_exclude
				pq2.transform = Transform3D(Basis.IDENTITY, y_origin + Vector3(0.0, dy * minf(1.0, maxf(0.0, frac2_unsafe) + 0.002), 0.0))
				var excluded_any := false
				for phit in space.intersect_shape(pq2, 32):
					var pcol: Object = phit.get("collider")
					if pcol == null:
						continue
					if dir_y < 0.0:
						var top_y := _collider_top_y(pcol)
						if top_y <= from_pos.y + sweep_min_y + 0.35:
							var stand_y := top_y - (sweep_offset.y - half_h) + 0.01
							var d := maxf(0.0, from_pos.y - stand_y)
							allowed_y = minf(allowed_y, d)
					if _append_exclude_rid(y_exclude, pcol):
						excluded_any = true
				if excluded_any:
					continue
				break
			allowed_y = minf(allowed_y, maxf(0.0, dist_y * frac2_safe - 0.015))
			break
		resolved_y = from_pos.y + dir_y * allowed_y

	# Final overlap safety: if a block top is just under the sweep box, lift onto it.
	var q3 := PhysicsShapeQueryParameters3D.new()
	q3.shape = box
	q3.collision_mask = SciFiVisual3D.LAYER_WORLD
	q3.collide_with_bodies = true
	q3.collide_with_areas = false
	q3.exclude = exclude
	q3.transform = Transform3D(Basis.IDENTITY, Vector3(resolved_x + sweep_offset.x, resolved_y + sweep_offset.y, 0.0))
	for hit in space.intersect_shape(q3, 32):
		var collider: Object = hit.get("collider")
		if collider == null:
			continue
		var top := _collider_top_y(collider)
		if top <= resolved_y + sweep_min_y + 0.06:
			continue
		var stand_y := top - sweep_min_y + 0.01
		if stand_y > resolved_y and stand_y <= resolved_y + 0.55:
			resolved_y = stand_y

	return Vector3(resolved_x, resolved_y, to_pos.z)

static func _collect_excluded_rids(body: Node3D) -> Array[RID]:
	var exclude: Array[RID] = []
	if body is CollisionObject3D:
		exclude.append((body as CollisionObject3D).get_rid())
	for child in body.find_children("*", "CollisionObject3D", true, false):
		if child is CollisionObject3D:
			var r := (child as CollisionObject3D).get_rid()
			if not exclude.has(r):
				exclude.append(r)
	return exclude

static func _append_exclude_rid(exclude: Array[RID], collider: Object) -> bool:
	var co := collider as CollisionObject3D
	if co == null:
		return false
	var r := co.get_rid()
	if exclude.has(r):
		return false
	exclude.append(r)
	return true

static func _collider_bounds_xy(collider: Object) -> Rect2:
	var body := collider as CollisionObject3D
	if body == null:
		return Rect2()
	var has_any := false
	var merged := Rect2()
	for owner_id in body.get_shape_owners():
		var xform := body.global_transform * body.shape_owner_get_transform(owner_id)
		for i in body.shape_owner_get_shape_count(owner_id):
			var shape := body.shape_owner_get_shape(owner_id, i)
			var r := _shape_bounds_xy(shape, xform)
			if not has_any:
				merged = r
				has_any = true
			else:
				merged = merged.merge(r)
	return merged

static func _shape_bounds_xy(shape: Shape3D, xform: Transform3D) -> Rect2:
	var b := xform.basis
	if shape is BoxShape3D:
		var h: Vector3 = (shape as BoxShape3D).size * 0.5
		var hx := absf(b.x.x) * h.x + absf(b.y.x) * h.y + absf(b.z.x) * h.z
		var hy := absf(b.x.y) * h.x + absf(b.y.y) * h.y + absf(b.z.y) * h.z
		return Rect2(xform.origin.x - hx, xform.origin.y - hy, hx * 2.0, hy * 2.0)
	if shape is ConvexPolygonShape3D:
		var pts: PackedVector3Array = (shape as ConvexPolygonShape3D).points
		if pts.is_empty():
			return Rect2(xform.origin.x, xform.origin.y, 0.0, 0.0)
		var min_x := INF
		var max_x := -INF
		var min_y := INF
		var max_y := -INF
		for p in pts:
			var wp := xform * p
			min_x = minf(min_x, wp.x)
			max_x = maxf(max_x, wp.x)
			min_y = minf(min_y, wp.y)
			max_y = maxf(max_y, wp.y)
		return Rect2(min_x, min_y, max_x - min_x, max_y - min_y)
	if shape is SphereShape3D:
		var r := (shape as SphereShape3D).radius
		return Rect2(xform.origin.x - r, xform.origin.y - r, r * 2.0, r * 2.0)
	if shape is CapsuleShape3D:
		var cap := shape as CapsuleShape3D
		var r := cap.radius
		var hy := cap.height * 0.5 + r
		return Rect2(xform.origin.x - r, xform.origin.y - hy, r * 2.0, hy * 2.0)
	if shape is CylinderShape3D:
		var cyl := shape as CylinderShape3D
		var hx := absf(b.y.x) * cyl.height * 0.5 + cyl.radius * sqrt(maxf(0.0, 1.0 - b.y.x * b.y.x))
		var hy := absf(b.y.y) * cyl.height * 0.5 + cyl.radius * sqrt(maxf(0.0, 1.0 - b.y.y * b.y.y))
		return Rect2(xform.origin.x - hx, xform.origin.y - hy, hx * 2.0, hy * 2.0)
	return Rect2(xform.origin.x, xform.origin.y, 0.0, 0.0)

static func _collider_top_y(collider: Object) -> float:
	var body := collider as CollisionObject3D
	if body == null:
		return -INF
	var top := -INF
	for owner_id in body.get_shape_owners():
		var xform := body.global_transform * body.shape_owner_get_transform(owner_id)
		for i in body.shape_owner_get_shape_count(owner_id):
			var shape := body.shape_owner_get_shape(owner_id, i)
			top = maxf(top, _shape_top_y(shape, xform))
	return top

static func _shape_top_y(shape: Shape3D, xform: Transform3D) -> float:
	var b := xform.basis
	if shape is BoxShape3D:
		var h: Vector3 = (shape as BoxShape3D).size * 0.5
		return xform.origin.y + absf(b.x.y) * h.x + absf(b.y.y) * h.y + absf(b.z.y) * h.z
	if shape is ConvexPolygonShape3D:
		var pts: PackedVector3Array = (shape as ConvexPolygonShape3D).points
		var top := xform.origin.y
		for p in pts:
			top = maxf(top, (xform * p).y)
		return top
	if shape is SphereShape3D:
		return xform.origin.y + (shape as SphereShape3D).radius
	if shape is CapsuleShape3D:
		var cap := shape as CapsuleShape3D
		return xform.origin.y + cap.height * 0.5 + cap.radius
	if shape is CylinderShape3D:
		var cyl := shape as CylinderShape3D
		return xform.origin.y + absf(b.y.y) * cyl.height * 0.5 + cyl.radius * sqrt(maxf(0.0, 1.0 - b.y.y * b.y.y))
	return xform.origin.y

static func create_trap_barrier(parent: Node3D, x: float, ground_y: float, height: float = 16.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "ArenaTrapBarrier"
	body.collision_layer = SciFiVisual3D.LAYER_WORLD
	body.collision_mask = 0
	body.add_to_group("respawn_barriers")
	body.position = Vector3(x, ground_y + height * 0.5, 0.0)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.1, height, 2.0)
	col.shape = box
	body.add_child(col)

	var steel := SciFiVisual3D.get_mat("reactor_trap_steel", Color(0.20, 0.24, 0.30), 0.80, 0.72)
	var plasma_mat := SciFiVisual3D.create_unlit_mat(Color(1.0, 0.26, 0.10, 0.88), true, true, 2.4)
	var core_mat := SciFiVisual3D.create_unlit_mat(Color(1.0, 0.90, 0.58, 0.95), true, true, 3.0)
	var base_y := -height * 0.5
	var pylon := SciFiVisual3D.make_cylinder(0.38, 0.90, steel, true)
	pylon.position = Vector3(0.0, base_y + 0.45, 0.0)
	body.add_child(pylon)

	var beam := SciFiVisual3D.make_cylinder(0.10, height * 0.78, plasma_mat, false)
	beam.position = Vector3(0.0, base_y + height * 0.40, 0.0)
	body.add_child(beam)
	var inner := SciFiVisual3D.make_cylinder(0.05, height * 0.76, core_mat, false)
	inner.position = beam.position
	body.add_child(inner)
	for r in 5:
		var ring := SciFiVisual3D.make_cylinder(0.28, 0.14, plasma_mat, false)
		ring.position = Vector3(0.0, base_y + 1.1 + float(r) * 2.2, 0.0)
		body.add_child(ring)
	parent.add_child(body)
	return body

static func spawn_blast_sphere(parent: Node, pos: Vector3, col: Color, max_scale: float = 5.0, dur: float = 0.45) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var b := _BlastSphereVisual.new()
	b.setup(pos, col, max_scale, dur)
	parent.add_child(b)

class _BlastSphereVisual extends Node3D:
	var _mesh: MeshInstance3D
	var _mat: StandardMaterial3D
	var _t: float = 0.0
	var _dur: float = 0.45
	var _max_s: float = 5.0
	var _base_a: float = 0.55

	func setup(pos: Vector3, col: Color, max_s: float, dur: float) -> void:
		position = pos
		_max_s = max_s
		_dur = maxf(0.1, dur)
		_base_a = clampf(col.a if col.a < 0.98 else 0.58, 0.18, 0.85)
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_mat.albedo_color = Color(col.r * 2.2, col.g * 2.2, col.b * 2.2, _base_a)
		_mesh = SciFiVisual3D.make_sphere(0.5, _mat, false)
		scale = Vector3.ONE * 0.4
		add_child(_mesh)

	func _process(delta: float) -> void:
		_t += delta
		var u := _t / _dur
		if u >= 1.0:
			queue_free()
			return
		var e := 1.0 - (1.0 - u) * (1.0 - u)
		scale = Vector3.ONE * lerpf(0.4, _max_s, e)
		_mat.albedo_color.a = _base_a * (1.0 - u)

static func spawn_shockwave_ring(parent: Node, pos: Vector3, max_radius: float, col: Color, dur: float = 0.45) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var ring := _ShockwaveVisual.new()
	ring.setup(pos, max_radius, col, dur)
	parent.add_child(ring)

class _ShockwaveVisual extends Node3D:
	var _mesh: MeshInstance3D
	var _mat: StandardMaterial3D
	var _t: float = 0.0
	var _dur: float = 0.45
	var _max_r: float = 6.0
	var _base_a: float = 0.85

	func setup(pos: Vector3, max_r: float, col: Color, dur: float) -> void:
		position = pos
		_max_r = max_r
		_dur = maxf(0.1, dur)
		_base_a = clampf(col.a if col.a < 0.98 else 0.88, 0.25, 0.95)
		_mat = SciFiVisual3D.create_unlit_mat(Color(col.r, col.g, col.b, _base_a), true, true, 2.2)
		_mesh = MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.88
		torus.outer_radius = 1.0
		torus.rings = 32
		torus.ring_segments = 10
		_mesh.mesh = torus
		_mesh.material_override = _mat
		_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_mesh)

	func _process(delta: float) -> void:
		_t += delta
		var u := _t / _dur
		if u >= 1.0:
			queue_free()
			return
		var r := lerpf(0.6, _max_r, Ease.out_cubic(u))
		_mesh.scale = Vector3(r, lerpf(0.28, 0.08, u), r)
		_mat.albedo_color.a = _base_a * (1.0 - u)


class BossWaveProjectile extends Area3D:
	var dir_x: float = 1.0
	var speed: float = 12.0
	var _life: float = 3.8
	var non_lethal: bool = false

	var _wave_col: Color = Color(1.0, 0.28, 0.16)
	var _vis_root: Node3D
	var _pulse_t: float = 0.0

	func setup(pos: Vector3, dx: float, spd: float, col: Color, w: float = 0.85, h: float = 1.35, non_leth: bool = false) -> void:
		position = pos
		dir_x = 1.0 if dx >= 0.0 else -1.0
		speed = spd
		non_lethal = non_leth
		_wave_col = col
		set_meta("wave_col", col)
		set_meta("wave_sz", Vector3(w, h, 0.8))

	func _ready() -> void:
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
		reset_physics_interpolation()
		collision_layer = SciFiVisual3D.LAYER_ENEMY_PROJ
		collision_mask = SciFiVisual3D.LAYER_PLAYER | SciFiVisual3D.LAYER_WORLD | SciFiVisual3D.LAYER_DESTRUCTIBLE
		var sz: Vector3 = get_meta("wave_sz", Vector3(0.85, 1.35, 0.8))
		var col_shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = sz
		col_shape.shape = box
		add_child(col_shape)

		var col: Color = get_meta("wave_col", Color(1.0, 0.28, 0.16))
		_wave_col = col
		_vis_root = Node3D.new()
		add_child(_vis_root)
		var outer_mat := SciFiVisual3D.create_unlit_mat(Color(col.r, col.g, col.b, 0.90), true, true, 2.4)
		var core_mat := SciFiVisual3D.create_unlit_mat(Color(1.0, 0.92, 0.52, 0.96), true, true, 3.2)
		var fin := SciFiVisual3D.make_box(Vector3(sz.x * 0.56, sz.y * 0.92, 0.52), outer_mat, false)
		fin.rotation_degrees.z = -dir_x * 18.0
		_vis_root.add_child(fin)
		var spine := SciFiVisual3D.make_box(Vector3(sz.x * 0.26, sz.y * 0.72, 0.34), core_mat, false)
		spine.position = Vector3(dir_x * 0.12, 0.04, 0.0)
		spine.rotation_degrees.z = -dir_x * 18.0
		_vis_root.add_child(spine)
		var trail := SciFiVisual3D.make_box(Vector3(sz.x * 1.4, sz.y * 0.38, 0.22), SciFiVisual3D.create_unlit_mat(Color(col.r, col.g, col.b, 0.42), true, true, 1.8), false)
		trail.position = Vector3(-dir_x * sz.x * 0.65, -sz.y * 0.18, 0.0)
		_vis_root.add_child(trail)
		body_entered.connect(_on_body_entered)

	func _physics_process(delta: float) -> void:
		_life -= delta
		_pulse_t += delta
		if _life <= 0.0:
			queue_free()
			return
		position.x += dir_x * speed * delta
		if _vis_root:
			_vis_root.scale.y = 1.0 + sin(_pulse_t * 32.0) * 0.14
		if Engine.get_physics_frames() % 4 == 0 and SciFiVisual3D.is_near_camera_x(self, 22.0):
			SciFiVisual3D.spawn_impact_sparks(get_parent(), global_position - Vector3(0.0, 0.35, 0.0), _wave_col, 2)

	func _on_body_entered(body: Node3D) -> void:
		if body == null or not is_instance_valid(body):
			return
		if body is PlayerController:
			if not non_lethal:
				(body as PlayerController).take_damage()
			SciFiVisual3D.spawn_impact_sparks(get_parent(), global_position, _wave_col, 6)
			return
		if body.has_method("take_hazard_hit"):
			if not non_lethal:
				body.call("take_hazard_hit")
			SciFiVisual3D.spawn_impact_sparks(get_parent(), global_position, _wave_col, 6)
			return
		if not non_lethal:
			if body.has_method("detonate"):
				body.call("detonate")
				return
			if body is InteractiveBlock3D and (body as InteractiveBlock3D).kind == InteractiveBlock3D.BlockKind.BRICK:
				(body as InteractiveBlock3D).break_brick()
				return
		if body.name.contains("Barrier") or body.name.contains("Vault"):
			SciFiVisual3D.spawn_impact_sparks(get_parent(), global_position, _wave_col, 6)
			queue_free()

static func is_vertical_corridor_clear(
	world: World3D,
	x: float,
	min_y: float,
	max_y: float,
	half_width: float = 2.0
) -> bool:
	if world == null:
		return true
	var space := world.direct_space_state
	if space == null:
		return true
	var h := maxf(0.4, max_y - min_y)
	var shape := BoxShape3D.new()
	shape.size = Vector3(maxf(0.4, half_width * 2.0), h, 1.8)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis.IDENTITY, Vector3(x, (min_y + max_y) * 0.5, 0.0))
	q.collision_mask = SciFiVisual3D.LAYER_WORLD
	q.collide_with_bodies = true
	q.collide_with_areas = false
	var hits := space.intersect_shape(q, 4)
	return hits.is_empty()

static func find_clear_vertical_x(
	world: World3D,
	desired_x: float,
	min_x: float,
	max_x: float,
	ground_top_y: float,
	half_width: float = 2.2,
	clear_top_y: float = INF
) -> float:
	var lo := minf(min_x, max_x)
	var hi := maxf(min_x, max_x)
	var clamped := clampf(desired_x, lo, hi)
	var min_y := ground_top_y + 0.30
	var max_y := ground_top_y + 5.20 if is_inf(clear_top_y) else clear_top_y
	if is_vertical_corridor_clear(world, clamped, min_y, max_y, half_width):
		return clamped
	var max_span := maxf(12.0, hi - lo)
	var step := 0.75
	var d := step
	while d <= max_span:
		for sgn in [-1.0, 1.0]:
			var cand: float = clamped + float(sgn) * d
			if cand >= lo and cand <= hi:
				if is_vertical_corridor_clear(world, cand, min_y, max_y, half_width):
					return cand
		d += step
	return clampf((lo + hi) * 0.5, lo, hi)

static func set_players_cutscene_hold(all_players_provider: Callable, hold: bool, gm: Node = null) -> void:
	var seen: Dictionary = {}
	if all_players_provider.is_valid():
		for p in all_players_provider.call():
			if is_instance_valid(p) and p.has_method("set_external_cutscene_hold"):
				p.call("set_external_cutscene_hold", hold)
				seen[p.get_instance_id()] = true
	if gm != null and is_instance_valid(gm):
		for n in [gm.get("_player1"), gm.get("_coop_mgr")]:
			if not is_instance_valid(n):
				continue
			if n.has_method("set_external_cutscene_hold") and not seen.has(n.get_instance_id()):
				n.call("set_external_cutscene_hold", hold)
				seen[n.get_instance_id()] = true
			elif n.get("player2") != null or n.get("active_combiner") != null:
				for sub in [n.get("player2"), n.get("active_combiner")]:
					if is_instance_valid(sub) and sub.has_method("set_external_cutscene_hold") and not seen.has(sub.get_instance_id()):
						sub.call("set_external_cutscene_hold", hold)
						seen[sub.get_instance_id()] = true

static func corral_players_into_arena(all_players_provider: Callable, arena_min_x: float, arena_max_x: float, ground_top_y: float) -> void:
	if not all_players_provider.is_valid():
		return
	for p in all_players_provider.call():
		if is_instance_valid(p) and p is Node3D:
			var n := p as Node3D
			if n.global_position.x < arena_min_x + 1.8 or n.global_position.x > arena_max_x - 1.8:
				var nx := clampf(n.global_position.x, arena_min_x + 2.4, arena_max_x - 2.4)
				var ny := maxf(n.global_position.y, ground_top_y + 0.85)
				n.global_position = Vector3(nx, ny, 0.0)
				n.reset_physics_interpolation()

static func check_beam_hit_players(all_players_provider: Callable, muzzle: Vector3, b_dir: Vector2, dist: float, radius: float = 0.58) -> bool:
	if not all_players_provider.is_valid():
		return false
	var hit_any := false
	for p in all_players_provider.call():
		if is_instance_valid(p) and p is PlayerController:
			var pc := p as PlayerController
			if pc.is_dead or pc.is_downed or pc.is_suspended_in_fusion:
				continue
			var p2 := Vector2(pc.global_position.x - muzzle.x, pc.global_position.y - muzzle.y)
			var proj := clampf(p2.dot(b_dir), 0.0, dist)
			if (p2 - b_dir * proj).length() <= radius:
				pc.take_damage()
				hit_any = true
		elif is_instance_valid(p) and p.has_method("take_hazard_hit"):
			var n := p as Node3D
			var p2 := Vector2(n.global_position.x - muzzle.x, n.global_position.y - muzzle.y)
			var proj := clampf(p2.dot(b_dir), 0.0, dist)
			if (p2 - b_dir * proj).length() <= radius + 0.35:
				n.call("take_hazard_hit")
				hit_any = true
	return hit_any
