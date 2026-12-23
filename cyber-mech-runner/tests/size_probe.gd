extends Node

# Prints viewport/control sizes under the project's canvas_items stretch mode.

func _ready() -> void:
	var root := get_viewport()
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(c)
	await get_tree().process_frame
	await get_tree().process_frame
	print("window_size=", DisplayServer.window_get_size())
	print("root_size=", root.size)
	print("visible_rect=", root.get_visible_rect())
	print("control_size=", c.size)
	print("final_transform_scale=", root.get_final_transform().get_scale())
	print("content_scale_factor=", root.content_scale_factor)
	print("content_scale_size=", root.content_scale_size)
	get_tree().quit()
