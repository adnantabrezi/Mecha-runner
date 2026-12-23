extends Node

# Rough perf probe: run the story scene while the camera moves so the parallax
# render target updates every frame, then report frame rate and draw calls.

var gm: Node
var frames := 0
var t := 0.0
var fps_sum := 0.0
var fps_n := 0
var draw_max := 0
var draw_sum := 0.0
var prim_max := 0
var obj_max := 0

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

func _process(delta: float) -> void:
	frames += 1
	t += delta
	if frames > 15 && gm != null:
		fps_sum += Engine.get_frames_per_second()
		fps_n += 1
		var dc := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var pc := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		var oc := int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
		draw_max = maxi(draw_max, dc)
		prim_max = maxi(prim_max, pc)
		obj_max = maxi(obj_max, oc)
		draw_sum += dc
	if gm != null and frames > 15:
		var p = gm._player1
		if p:
			p.global_position.x += 7.0 * delta
			p.reset_physics_interpolation()
	if frames > 315:
		print("avg_fps=%.1f draw_avg=%.1f draw_max=%d prim_max=%d obj_max=%d" % [fps_sum / maxf(1.0, fps_n), draw_sum / maxf(1.0, fps_n), draw_max, prim_max, obj_max])
		get_tree().quit()
