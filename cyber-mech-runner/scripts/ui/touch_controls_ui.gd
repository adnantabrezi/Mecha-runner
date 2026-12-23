class_name TouchControlsUI
extends CanvasLayer

## Sleek custom-drawn cyber-mech mobile & Android touch controls with:
## - Floating Stick, Fixed Stick, or D-Pad Arrow movement modes
## - Vector-drawn Jump, Fire (with optional drag-to-aim), and Dash (live cooldown ring)
## - Full multi-touch + non-emulated desktop mouse testing support
## - Live interactive Drag & Resize Layout Editor launched directly from Settings

const MOUSE_SYNTH_IDX := -999

class _CyberMoveControl extends Control:
	var owner_ui: TouchControlsUI
	var is_active: bool = false
	var puck_offset: Vector2 = Vector2.ZERO
	var pad_dir: int = 0 # -1 left, 0 none, +1 right in D-Pad mode
	var anim_glow: float = 0.0
	var edit_selected: bool = false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func get_base_radius() -> float:
		return 64.0 * TouchControlsConfig.global_scale * TouchControlsConfig.get_element_scale("stick")

	func _process(delta: float) -> void:
		if get_tree() and get_tree().paused:
			return
		var target := 1.0 if (is_active or pad_dir != 0) else 0.0
		if absf(anim_glow - target) > 0.005:
			anim_glow = move_toward(anim_glow, target, delta * 12.0)
			queue_redraw()
		elif owner_ui and owner_ui.is_editing():
			queue_redraw()

	func _draw() -> void:
		var r := get_base_radius()
		var op := 0.96 if (owner_ui and owner_ui.is_editing()) else TouchControlsConfig.button_opacity
		var c := size * 0.5
		var accent := Color(0.20, 0.92, 1.0)
		var font := CyberUIStyle.get_hud_bold_font()

		if TouchControlsConfig.stick_mode == TouchControlsConfig.MoveStyle.DPAD:
			# Dual directional D-Pad pods (<  >)
			var pad_r := r * 0.72
			var sep := pad_r * 1.16
			for side in [-1, 1]:
				var side_i := int(side)
				var pc := c + Vector2(float(side_i) * sep, 0.0)
				var hot: bool = (pad_dir == side_i)
				var fill_c := Color(0.06, 0.24, 0.36, (0.76 if hot else 0.48) * op)
				var rim_c := Color(0.24, 0.96, 1.0, (1.0 if hot else 0.72) * op)
				if hot:
					draw_circle(pc, pad_r + 7.0, Color(0.20, 0.92, 1.0, 0.20 * op))
				draw_circle(pc, pad_r, fill_c)
				draw_arc(pc, pad_r, 0.0, TAU, 40, rim_c, 3.0 if hot else 2.2, true)
				draw_arc(pc, pad_r - 5.0, -PI * 0.82, -PI * 0.18, 20, Color(0.75, 0.98, 1.0, 0.35 * op), 2.0, true)

				var aw := pad_r * 0.34
				var dir_f := float(side)
				var tip := pc + Vector2(dir_f * aw * 0.65, 0.0)
				var top_pt := pc + Vector2(-dir_f * aw * 0.55, -aw * 0.78)
				var bot_pt := pc + Vector2(-dir_f * aw * 0.55, aw * 0.78)
				var chev_c := Color(1.0, 1.0, 1.0, 0.95 * op) if hot else Color(0.65, 0.95, 1.0, 0.85 * op)
				draw_polyline(PackedVector2Array([top_pt, tip, bot_pt]), chev_c, 4.0, true)

			if font:
				var fsz := maxi(10, int(round(11.0 * TouchControlsConfig.global_scale)))
				draw_string(font, Vector2(c.x - 42.0, c.y + pad_r + 16.0), "MOVE", HORIZONTAL_ALIGNMENT_CENTER, 84.0, fsz, Color(0.72, 0.92, 1.0, 0.75 * op))
		else:
			# Virtual Joystick (Floating, Fixed, or Follow)
			var is_dyn := TouchControlsConfig.stick_mode == TouchControlsConfig.MoveStyle.FLOATING or TouchControlsConfig.stick_mode == TouchControlsConfig.MoveStyle.FOLLOW
			var idle_scale := 0.84 if (is_dyn and not is_active and not (owner_ui and owner_ui.is_editing())) else 1.0
			var outer_a := op * idle_scale
			if is_active:
				draw_circle(c, r + 9.0, Color(accent.r, accent.g, accent.b, 0.16 * outer_a))
			if TouchControlsConfig.stick_mode == TouchControlsConfig.MoveStyle.FOLLOW:
				# Follow outer guide ticks show dynamic ring glide
				for a in [0.0, PI * 0.5, PI, PI * 1.5]:
					var av := Vector2(cos(a), sin(a))
					draw_line(c + av * (r + 3.0), c + av * (r + 8.0), Color(0.45, 0.98, 1.0, (0.85 if is_active else 0.42) * outer_a), 2.2, true)
			draw_circle(c, r, Color(0.03, 0.07, 0.14, 0.50 * outer_a))
			draw_arc(c, r, 0.0, TAU, 48, Color(accent.r, accent.g, accent.b, lerpf(0.58, 0.96, anim_glow) * outer_a), 2.8, true)
			# Subtle horizontal axis + guide chevrons
			draw_line(c - Vector2(r * 0.78, 0.0), c + Vector2(r * 0.78, 0.0), Color(accent.r, accent.g, accent.b, 0.18 * outer_a), 1.5, true)
			for side in [-1.0, 1.0]:
				var side_f := float(side)
				var gx := c.x + side_f * (r * 0.76)
				draw_polyline(PackedVector2Array([
					Vector2(gx - side_f * 7.0, c.y - 6.0),
					Vector2(gx, c.y),
					Vector2(gx - side_f * 7.0, c.y + 6.0),
				]), Color(0.75, 0.96, 1.0, 0.55 * outer_a), 2.2, true)

			# Puck + Vector line
			var puck_pos := c + puck_offset
			var puck_r := r * 0.40
			if puck_offset.length_squared() > 16.0:
				draw_line(c, puck_pos, Color(accent.r, accent.g, accent.b, 0.48 * outer_a), 3.0, true)
			draw_circle(puck_pos, puck_r, Color(0.08, 0.24, 0.36, 0.84 * outer_a))
			draw_arc(puck_pos, puck_r, 0.0, TAU, 32, Color(0.45, 0.98, 1.0, 0.95 * outer_a), 2.8, true)
			draw_circle(puck_pos, puck_r * 0.36, Color(0.85, 1.0, 1.0, 0.85 * outer_a))

			if font:
				var lbl := "FLOAT STICK"
				match TouchControlsConfig.stick_mode:
					TouchControlsConfig.MoveStyle.FIXED: lbl = "FIXED STICK"
					TouchControlsConfig.MoveStyle.FOLLOW: lbl = "FOLLOW STICK"
				var fsz := maxi(10, int(round(11.0 * TouchControlsConfig.global_scale)))
				draw_string(font, Vector2(c.x - 60.0, c.y + r + 16.0), lbl, HORIZONTAL_ALIGNMENT_CENTER, 120.0, fsz, Color(0.72, 0.92, 1.0, 0.72 * outer_a))

		if owner_ui and owner_ui.is_editing():
			var half_box := Vector2(r * 1.65 if TouchControlsConfig.stick_mode == TouchControlsConfig.MoveStyle.DPAD else r * 1.15, r * 1.15)
			_draw_edit_reticle(c, half_box, edit_selected, TouchControlsConfig.get_element_scale("stick"))

	func _draw_edit_reticle(center: Vector2, half_ext: Vector2, selected: bool, elem_scale: float) -> void:
		var col := Color(1.0, 0.84, 0.24, 0.95) if selected else Color(0.24, 0.92, 1.0, 0.55)
		var rect := Rect2(center - half_ext, half_ext * 2.0)
		draw_rect(rect, col, false, 2.5 if selected else 1.5)
		if selected:
			var f := CyberUIStyle.get_hud_bold_font()
			if f:
				draw_string(f, Vector2(rect.position.x, rect.position.y - 6.0), "MOVE %d%%" % int(round(elem_scale * 100.0)), HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 12, col)

class _CyberActionPad extends Control:
	var owner_ui: TouchControlsUI
	var id: String = "jump"
	var label_txt: String = "JUMP"
	var accent: Color = Color(0.18, 0.96, 0.78)
	var is_pressed: bool = false
	var press_anim: float = 0.0
	var aim_offset: Vector2 = Vector2.ZERO
	var cooldown_frac: float = 0.0
	var extra_ready: bool = false
	var locked_dim: bool = false
	var edit_selected: bool = false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func get_radius() -> float:
		var base := 54.0
		match id:
			"jump": base = 56.0
			"fire": base = 50.0
			"dash": base = 45.0
		return base * TouchControlsConfig.global_scale * TouchControlsConfig.get_element_scale(id)

	func _process(delta: float) -> void:
		if get_tree() and get_tree().paused:
			return
		var target := 1.0 if is_pressed else 0.0
		var need := false
		if absf(press_anim - target) > 0.005:
			press_anim = move_toward(press_anim, target, delta * 14.0)
			need = true
		if owner_ui and is_instance_valid(owner_ui.target_player):
			var p := owner_ui.target_player
			if id == "dash":
				var cd := 0.0
				var total := maxf(0.1, float(p.get("dash_cooldown_duration")) if p.get("dash_cooldown_duration") != null else 0.75)
				var rem := float(p.get("_dash_cooldown_timer")) if p.get("_dash_cooldown_timer") != null else 0.0
				cd = clampf(rem / total, 0.0, 1.0)
				if absf(cd - cooldown_frac) > 0.01:
					cooldown_frac = cd
					need = true
			elif id == "fire":
				var lk := not p.can_shoot
				if lk != locked_dim:
					locked_dim = lk
					need = true
			elif id == "jump":
				var ar := p.air_jumps_remaining > 0
				if ar != extra_ready:
					extra_ready = ar
					need = true
		if need or (owner_ui and owner_ui.is_editing()):
			queue_redraw()

	func _draw() -> void:
		var r := get_radius()
		var op := 0.96 if (owner_ui and owner_ui.is_editing()) else TouchControlsConfig.button_opacity
		if locked_dim and not (owner_ui and owner_ui.is_editing()):
			op *= 0.55
		var c := size * 0.5
		var hot := press_anim

		# Press / toggle outer glow halo
		if hot > 0.02:
			draw_circle(c, r + 6.0 * hot, Color(accent.r, accent.g, accent.b, 0.28 * hot * op))

		# Glass disc + bright inner tint when active
		var base_bg := Color(0.03, 0.075, 0.14, 0.58 * op).lerp(Color(accent.r * 0.34, accent.g * 0.34, accent.b * 0.34, 0.80 * op), hot)
		draw_circle(c, r, base_bg)

		# Inner decorative ring + bright outer neon rim
		draw_arc(c, r * 0.84, 0.0, TAU, 36, Color(accent.r, accent.g, accent.b, (0.22 + 0.32 * hot) * op), 1.4, true)
		draw_arc(c, r, 0.0, TAU, 44, Color(accent.r, accent.g, accent.b, (0.68 + 0.32 * hot) * op), 2.4 + 1.4 * hot, true)
		# Crisp top glass specular highlight
		draw_arc(c, r - 3.5, -PI * 0.80, -PI * 0.20, 22, Color(0.92, 0.98, 1.0, (0.26 + 0.24 * hot) * op), 2.0, true)

		# Cooldown sweep ring on Dash
		if id == "dash" and cooldown_frac > 0.01:
			draw_arc(c, r - 2.0, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - cooldown_frac), 36, Color(0.55, 0.88, 1.0, 0.88 * op), 3.6, true)

		# Air-jump indicator pip on Jump button
		if id == "jump" and extra_ready and not (owner_ui and owner_ui.is_editing()):
			draw_circle(c + Vector2(0.0, -r * 0.72), 4.2, Color(0.35, 1.0, 0.88, 0.92 * op))

		# Custom geometric vector icon shifted slightly above label
		var ic := c + Vector2(0.0, -r * 0.14)
		var ir := r * 0.36
		var icon_col := Color(0.95, 0.99, 1.0, 0.95 * op) if hot > 0.3 else Color(accent.r, accent.g, accent.b, 0.95 * op).lerp(Color.WHITE, 0.35)

		match id:
			"jump":
				# Twin upward boost chevrons
				draw_polyline(PackedVector2Array([
					ic + Vector2(-ir * 0.72, ir * 0.12),
					ic + Vector2(0.0, -ir * 0.68),
					ic + Vector2(ir * 0.72, ir * 0.12),
				]), icon_col, 3.4, true)
				draw_polyline(PackedVector2Array([
					ic + Vector2(-ir * 0.56, ir * 0.68),
					ic + Vector2(0.0, -ir * 0.06),
					ic + Vector2(ir * 0.56, ir * 0.68),
				]), icon_col, 3.0, true)
			"fire":
				if TouchControlsConfig.fire_mode != TouchControlsConfig.FireStyle.BUTTON:
					# Right Aim & Fire Joystick (Fixed or Follow)
					if TouchControlsConfig.fire_mode == TouchControlsConfig.FireStyle.FOLLOW_STICK:
						for a in [0.0, PI * 0.5, PI, PI * 1.5]:
							var av := Vector2(cos(a), sin(a))
							draw_line(c + av * (r + 3.0), c + av * (r + 8.0), Color(1.0, 0.65, 0.35, (0.85 if is_pressed else 0.45) * op), 2.2, true)
					draw_line(c - Vector2(r * 0.72, 0.0), c + Vector2(r * 0.72, 0.0), Color(accent.r, accent.g, accent.b, 0.22 * op), 1.5, true)
					draw_line(c - Vector2(0.0, r * 0.72), c + Vector2(0.0, r * 0.72), Color(accent.r, accent.g, accent.b, 0.22 * op), 1.5, true)
					var puck_c := c + aim_offset.limit_length(r * 0.72)
					var puck_r := r * 0.34
					if aim_offset.length_squared() > 16.0:
						draw_line(c, puck_c, Color(1.0, 0.80, 0.35, 0.60 * op), 2.8, true)
					draw_circle(puck_c, puck_r, Color(0.28, 0.10, 0.06, 0.86 * op))
					draw_arc(puck_c, puck_r, 0.0, TAU, 28, icon_col, 2.5, true)
					draw_circle(puck_c, puck_r * 0.36, Color(1.0, 0.88, 0.45, 0.96 * op))
				else:
					# Plasma precision reticle + live drag-aim indicator
					draw_arc(ic, ir * 0.66, 0.0, TAU, 28, icon_col, 2.4, true)
					for a in [0.0, PI * 0.5, PI, PI * 1.5]:
						var dir_v := Vector2(cos(a), sin(a))
						draw_line(ic + dir_v * ir * 0.42, ic + dir_v * ir * 0.98, icon_col, 2.4, true)
					if aim_offset.length() > 6.0:
						var clamped_aim := aim_offset.limit_length(r * 0.62)
						draw_line(c, c + clamped_aim, Color(1.0, 0.85, 0.35, 0.95 * op), 2.8, true)
						draw_circle(c + clamped_aim, 5.5, Color(1.0, 0.92, 0.45, 0.98 * op))
					else:
						draw_circle(ic, ir * 0.22, Color(1.0, 0.75, 0.35, 0.95 * op))
			"dash":
				# Forward lightning / afterburner twin chevrons
				draw_polyline(PackedVector2Array([
					ic + Vector2(-ir * 0.58, -ir * 0.54),
					ic + Vector2(ir * 0.04, 0.0),
					ic + Vector2(-ir * 0.58, ir * 0.54),
				]), icon_col, 3.2, true)
				draw_polyline(PackedVector2Array([
					ic + Vector2(-ir * 0.04, -ir * 0.58),
					ic + Vector2(ir * 0.66, 0.0),
					ic + Vector2(-ir * 0.04, ir * 0.58),
				]), icon_col, 3.4, true)

		# Crisp uppercase micro-label
		var font := CyberUIStyle.get_hud_bold_font()
		if font:
			var disp_lbl := label_txt
			if id == "fire":
				if locked_dim and not (owner_ui and owner_ui.is_editing()):
					disp_lbl = "LOCKED"
				elif TouchControlsConfig.fire_mode == TouchControlsConfig.FireStyle.FIXED_STICK:
					disp_lbl = "FIXED AIM"
				elif TouchControlsConfig.fire_mode == TouchControlsConfig.FireStyle.FOLLOW_STICK:
					disp_lbl = "FOLLOW AIM"
			var fsz := clampi(int(round(r * 0.22)), 9, 15)
			draw_string(font, Vector2(c.x - r, c.y + r * 0.54), disp_lbl, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, fsz, Color(0.95, 0.98, 1.0, 0.92 * op))

		if owner_ui and owner_ui.is_editing():
			var col := Color(1.0, 0.84, 0.24, 0.95) if edit_selected else Color(accent.r, accent.g, accent.b, 0.55)
			var rect := Rect2(c - Vector2(r + 6.0, r + 6.0), Vector2(r + 6.0, r + 6.0) * 2.0)
			draw_rect(rect, col, false, 2.5 if edit_selected else 1.5)
			if edit_selected and font:
				var sc_pct := int(round(TouchControlsConfig.get_element_scale(id) * 100.0))
				draw_string(font, Vector2(rect.position.x - 10.0, rect.position.y - 6.0), "%s %d%%" % [label_txt, sc_pct], HORIZONTAL_ALIGNMENT_CENTER, rect.size.x + 20.0, 12, col)

var _root: Control
var _move_ctrl: _CyberMoveControl
var _pads: Dictionary = {} # id -> _CyberActionPad

var _stick_touch_idx: int = -1
var _stick_anchor_center: Vector2 = Vector2.ZERO
var _stick_live_center: Vector2 = Vector2.ZERO
var _fire_touch_idx: int = -1
var _fire_anchor_center: Vector2 = Vector2.ZERO
var _fire_live_center: Vector2 = Vector2.ZERO
var _fire_origin: Vector2 = Vector2.ZERO
var _jump_touch_idx: int = -1
var _dash_touch_idx: int = -1
var _touch_seen: bool = false
var _want_gameplay_active: bool = false

# Interactive Layout Editor state
var _edit_mode: bool = false
var _edit_snapshot: Dictionary = {}
var _edit_selected_id: String = "jump"
var _edit_drag_id: String = ""
var _edit_drag_idx: int = -1
var _edit_drag_offset: Vector2 = Vector2.ZERO
var _edit_backdrop: ColorRect
var _edit_toolbar: PanelContainer
var _edit_sel_lbl: Label
var _edit_scale_slider: HSlider
var _edit_scale_val_lbl: Label
var _edit_preset_btns: Array[Button] = []
var _edit_closed_cb: Callable = Callable()

var target_player: PlayerController = null
var hud_button_hit_check: Callable = Callable()

func _ready() -> void:
	layer = 52
	process_mode = Node.PROCESS_MODE_ALWAYS
	TouchControlsConfig.ensure_loaded()
	TouchControlsConfig.add_changed_callback(Callable(self, "_on_config_changed"))
	_build_ui()
	_build_editor_overlay()
	get_viewport().size_changed.connect(_relayout)
	_relayout()
	_refresh_visibility()

func _exit_tree() -> void:
	TouchControlsConfig.remove_changed_callback(Callable(self, "_on_config_changed"))

func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_move_ctrl = _CyberMoveControl.new()
	_move_ctrl.owner_ui = self
	_root.add_child(_move_ctrl)

	var specs := [
		["jump", "JUMP", Color(0.18, 0.96, 0.78)],
		["fire", "FIRE", Color(1.0, 0.45, 0.24)],
		["dash", "DASH", Color(0.45, 0.72, 1.0)],
	]
	for sp in specs:
		var pad := _CyberActionPad.new()
		pad.owner_ui = self
		pad.id = sp[0]
		pad.label_txt = sp[1]
		pad.accent = sp[2]
		_root.add_child(pad)
		_pads[sp[0]] = pad

func _build_editor_overlay() -> void:
	_edit_backdrop = ColorRect.new()
	_edit_backdrop.color = Color(0.01, 0.03, 0.06, 0.48)
	_edit_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_edit_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edit_backdrop.visible = false
	_root.add_child(_edit_backdrop)
	_root.move_child(_edit_backdrop, 0)

	_edit_toolbar = PanelContainer.new()
	var sb := CyberUIStyle.make_panel_box(Color(0.03, 0.06, 0.12, 0.94), CyberUIStyle.CYAN_BRIGHT, 10, 2)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	_edit_toolbar.add_theme_stylebox_override("panel", sb)
	_edit_toolbar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_edit_toolbar.offset_left = -380.0
	_edit_toolbar.offset_right = 380.0
	_edit_toolbar.offset_top = 10.0
	_edit_toolbar.offset_bottom = 114.0
	_edit_toolbar.visible = false
	_root.add_child(_edit_toolbar)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_edit_toolbar.add_child(v)

	# Row 1: Title, Selected Element, Individual Scale Slider, Reset Btn
	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 10)
	v.add_child(r1)

	r1.add_child(CyberUIStyle.make_label("DRAG & RESIZE LAYOUT", 14, CyberUIStyle.CYAN_BRIGHT, true))
	_edit_sel_lbl = CyberUIStyle.make_label("SELECTED: JUMP", 13, CyberUIStyle.GOLD_RIM, true)
	_edit_sel_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r1.add_child(_edit_sel_lbl)

	r1.add_child(CyberUIStyle.make_label("BTN SIZE", 12, Color(0.8, 0.9, 1.0), true))
	_edit_scale_slider = HSlider.new()
	_edit_scale_slider.min_value = 0.65
	_edit_scale_slider.max_value = 1.50
	_edit_scale_slider.step = 0.05
	_edit_scale_slider.custom_minimum_size = Vector2(140, 22)
	_edit_scale_slider.value_changed.connect(func(val: float):
		if _edit_selected_id == "":
			return
		var pos := TouchControlsConfig.get_element_pos(_edit_selected_id)
		TouchControlsConfig.set_element_layout(_edit_selected_id, pos, val, false)
		_refresh_editor_bar()
	)
	r1.add_child(_edit_scale_slider)

	_edit_scale_val_lbl = CyberUIStyle.make_label("108%", 12, CyberUIStyle.CYAN_BRIGHT, true)
	_edit_scale_val_lbl.custom_minimum_size = Vector2(44, 0)
	r1.add_child(_edit_scale_val_lbl)

	var rst_one := Button.new()
	rst_one.text = "RESET BTN"
	rst_one.custom_minimum_size = Vector2(96, 28)
	CyberUIStyle.style_button(rst_one, CyberUIStyle.STEEL_FILL, CyberUIStyle.STEEL_RIM, 11)
	rst_one.pressed.connect(func():
		RetroAudio.play_ui_click()
		TouchControlsConfig.reset_element(_edit_selected_id, false)
		_refresh_editor_bar()
	)
	r1.add_child(rst_one)

	# Row 2: Quick Layout Presets + Reset All + Cancel + Save
	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", 6)
	v.add_child(r2)

	_edit_preset_btns.clear()
	for pid in TouchControlsConfig.PRESET_NAMES.size():
		var pb := Button.new()
		pb.text = TouchControlsConfig.PRESET_NAMES[pid]
		pb.custom_minimum_size = Vector2(82, 30)
		var cap_pid: int = pid
		pb.pressed.connect(func():
			RetroAudio.play_ui_click()
			TouchControlsConfig.apply_preset(cap_pid, false)
			_refresh_editor_bar()
		)
		r2.add_child(pb)
		_edit_preset_btns.append(pb)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r2.add_child(sp)

	var cancel_b := Button.new()
	cancel_b.text = "CANCEL"
	cancel_b.custom_minimum_size = Vector2(100, 32)
	CyberUIStyle.style_button(cancel_b, CyberUIStyle.CRIMSON_FILL, CyberUIStyle.CRIMSON_RIM, 12)
	cancel_b.pressed.connect(func():
		RetroAudio.play_ui_click()
		exit_layout_editor(false)
	)
	r2.add_child(cancel_b)

	var save_b := Button.new()
	save_b.text = "SAVE LAYOUT"
	save_b.custom_minimum_size = Vector2(130, 32)
	CyberUIStyle.style_button(save_b, CyberUIStyle.EMERALD_FILL, CyberUIStyle.EMERALD_RIM, 12)
	save_b.pressed.connect(func():
		RetroAudio.play_ui_click()
		exit_layout_editor(true)
	)
	r2.add_child(save_b)

func _on_config_changed() -> void:
	_relayout()
	_refresh_visibility()

func _relayout() -> void:
	if _root == null:
		return
	var vp_sz := get_viewport().get_visible_rect().size
	if vp_sz.x < 10.0 or vp_sz.y < 10.0:
		return

	if _move_ctrl:
		var mr := _move_ctrl.get_base_radius()
		var box_w := mr * 3.8 if TouchControlsConfig.stick_mode == TouchControlsConfig.MoveStyle.DPAD else mr * 2.6
		var box_h := mr * 2.6
		_stick_anchor_center = TouchControlsConfig.get_element_pos("stick") * vp_sz
		if _stick_touch_idx == -1:
			_stick_live_center = _stick_anchor_center
		_move_ctrl.size = Vector2(box_w, box_h)
		_move_ctrl.position = _stick_live_center - _move_ctrl.size * 0.5
		_move_ctrl.queue_redraw()

	for id in _pads:
		var pad: _CyberActionPad = _pads[id]
		var r := pad.get_radius()
		var side := r * 2.6
		var center := TouchControlsConfig.get_element_pos(id) * vp_sz
		pad.size = Vector2(side, side)
		if id == "fire":
			_fire_anchor_center = center
			if _fire_touch_idx == -1:
				_fire_live_center = _fire_anchor_center
			pad.position = _fire_live_center - pad.size * 0.5
		else:
			pad.position = center - pad.size * 0.5
		pad.queue_redraw()

func is_editing() -> bool:
	return _edit_mode

func enter_layout_editor(on_closed: Callable = Callable()) -> void:
	TouchControlsConfig.ensure_loaded()
	_edit_snapshot = TouchControlsConfig.export_elements_snapshot()
	_edit_closed_cb = on_closed
	_edit_mode = true
	_edit_drag_id = ""
	_edit_drag_idx = -1
	layer = 92
	_clear_active_inputs()
	_edit_backdrop.visible = true
	_edit_toolbar.visible = true
	select_edit_element("jump")
	_relayout()
	_refresh_visibility()

func exit_layout_editor(save_changes: bool) -> void:
	if not _edit_mode:
		return
	_edit_mode = false
	_edit_drag_id = ""
	_edit_drag_idx = -1
	layer = 52
	if _edit_backdrop:
		_edit_backdrop.visible = false
	if _edit_toolbar:
		_edit_toolbar.visible = false
	if save_changes:
		TouchControlsConfig.save_settings()
		TouchControlsConfig.notify_changed()
	else:
		TouchControlsConfig.restore_elements_snapshot(_edit_snapshot, false)
	_relayout()
	_refresh_visibility()
	if _edit_closed_cb.is_valid():
		var cb := _edit_closed_cb
		_edit_closed_cb = Callable()
		cb.call()

func select_edit_element(id: String) -> void:
	_edit_selected_id = id
	if _move_ctrl:
		_move_ctrl.edit_selected = (id == "stick")
		_move_ctrl.queue_redraw()
	for pid in _pads:
		var p: _CyberActionPad = _pads[pid]
		p.edit_selected = (pid == id)
		p.queue_redraw()
	_refresh_editor_bar()

func _refresh_editor_bar() -> void:
	if not _edit_mode or _edit_sel_lbl == null:
		return
	var lbl := str(TouchControlsConfig.ELEMENT_LABELS.get(_edit_selected_id, _edit_selected_id.to_upper()))
	_edit_sel_lbl.text = "SELECTED: %s" % lbl
	var sc := TouchControlsConfig.get_element_scale(_edit_selected_id)
	_edit_scale_slider.set_value_no_signal(sc)
	_edit_scale_val_lbl.text = "%d%%" % int(round(sc * 100.0))

	var cur_p := TouchControlsConfig.detect_preset()
	for i in _edit_preset_btns.size():
		if i == cur_p:
			CyberUIStyle.style_button(_edit_preset_btns[i], CyberUIStyle.EMERALD_FILL, CyberUIStyle.EMERALD_RIM, 12)
		else:
			CyberUIStyle.style_button(_edit_preset_btns[i], CyberUIStyle.STEEL_FILL, CyberUIStyle.STEEL_RIM, 12)

func get_element_center(id: String) -> Vector2:
	if id == "stick" and _move_ctrl:
		return _move_ctrl.position + _move_ctrl.size * 0.5
	if _pads.has(id):
		var pad: Control = _pads[id]
		return pad.position + pad.size * 0.5
	return Vector2.ZERO

func get_element_widget(id: String) -> Control:
	if id == "stick":
		return _move_ctrl
	return _pads.get(id, null)

func _refresh_visibility() -> void:
	TouchControlsConfig.ensure_loaded()
	var ov := TouchControlsConfig.enabled_mode
	var show_ui := false
	if _edit_mode:
		show_ui = true
	else:
		if ov == 1:
			show_ui = true
		elif ov == 0:
			show_ui = false
		else:
			show_ui = OS.has_feature("mobile") or _touch_seen
		show_ui = show_ui and _want_gameplay_active and not CoopSessionConfig.is_local_coop
	if _root:
		_root.visible = show_ui
	if is_instance_valid(target_player):
		target_player.touch_controls_active = show_ui and not _edit_mode
	if not show_ui:
		_clear_active_inputs()

func set_active(active: bool) -> void:
	_want_gameplay_active = active
	_refresh_visibility()

func clear_active_inputs() -> void:
	_clear_active_inputs()

func _clear_active_inputs() -> void:
	_stick_touch_idx = -1
	_fire_touch_idx = -1
	_jump_touch_idx = -1
	_dash_touch_idx = -1
	_stick_live_center = _stick_anchor_center
	_fire_live_center = _fire_anchor_center
	if _move_ctrl:
		_move_ctrl.is_active = false
		_move_ctrl.pad_dir = 0
		_move_ctrl.puck_offset = Vector2.ZERO
		_move_ctrl.position = _stick_anchor_center - _move_ctrl.size * 0.5
		_move_ctrl.queue_redraw()
	for id in _pads:
		var p: _CyberActionPad = _pads[id]
		p.is_pressed = false
		p.aim_offset = Vector2.ZERO
		if id == "fire":
			p.position = _fire_anchor_center - p.size * 0.5
		p.queue_redraw()
	if is_instance_valid(target_player):
		target_player.touch_move_x = 0.0
		target_player.touch_jump_held = false
		target_player.touch_fire_held = false
		target_player.touch_aim_vec = Vector2.ZERO

func _trigger_haptic(ms: int = 14) -> void:
	if TouchControlsConfig.haptic_feedback and OS.has_feature("mobile") and Input.has_method("vibrate_handset"):
		Input.call("vibrate_handset", ms, 0.35)

func _hit_element_at(pos: Vector2) -> String:
	# Check action buttons first so overlapping floating stick never steals action taps
	for id in ["jump", "fire", "dash"]:
		var pad: _CyberActionPad = _pads.get(id)
		if pad == null:
			continue
		var c := pad.position + pad.size * 0.5
		var hit_r := pad.get_radius() * 1.15
		if pos.distance_to(c) <= hit_r:
			return id
	if _move_ctrl:
		var mc := _move_ctrl.position + _move_ctrl.size * 0.5
		var mr := _move_ctrl.get_base_radius()
		if TouchControlsConfig.stick_mode == TouchControlsConfig.MoveStyle.DPAD:
			var rect := Rect2(mc - Vector2(mr * 1.75, mr * 0.95), Vector2(mr * 3.5, mr * 1.9))
			if rect.has_point(pos):
				return "stick"
		elif pos.distance_to(mc) <= mr * 1.25:
			return "stick"
	return ""

func _is_in_movement_zone(pos: Vector2, vp_sz: Vector2) -> bool:
	if pos.y < vp_sz.y * 0.22:
		return false
	var stick_on_right := TouchControlsConfig.get_element_pos("stick").x >= 0.5
	if stick_on_right:
		return pos.x >= vp_sz.x * 0.54
	return pos.x <= vp_sz.x * 0.46

func _input(event: InputEvent) -> void:
	var idx := -1
	var pos := Vector2.ZERO
	var kind := "" # "down", "up", "drag"

	if event is InputEventScreenTouch:
		var te := event as InputEventScreenTouch
		_touch_seen = true
		idx = te.index
		pos = te.position
		kind = "down" if te.pressed else "up"
		if te.pressed and not _root.visible and not _edit_mode:
			_refresh_visibility()
	elif event is InputEventScreenDrag:
		var de := event as InputEventScreenDrag
		idx = de.index
		pos = de.position
		kind = "drag"
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION or mb.button_index != MOUSE_BUTTON_LEFT:
			return
		idx = MOUSE_SYNTH_IDX
		pos = mb.position
		kind = "down" if mb.pressed else "up"
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if mm.device == InputEvent.DEVICE_ID_EMULATION or (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
			return
		idx = MOUSE_SYNTH_IDX
		pos = mm.position
		kind = "drag"
	else:
		return

	if not _root.visible:
		return

	if _edit_mode:
		_handle_editor_pointer(idx, pos, kind)
		return

	if get_tree().paused:
		return

	_handle_gameplay_pointer(idx, pos, kind)

func _handle_editor_pointer(idx: int, pos: Vector2, kind: String) -> void:
	if _edit_toolbar and _edit_toolbar.visible and _edit_toolbar.get_global_rect().has_point(pos) and _edit_drag_idx != idx:
		return
	var vp_sz := get_viewport().get_visible_rect().size
	if vp_sz.x < 10.0 or vp_sz.y < 10.0:
		return

	match kind:
		"down":
			if _edit_drag_idx != -1:
				return
			var hit := _hit_element_at(pos)
			if hit != "":
				select_edit_element(hit)
				_edit_drag_id = hit
				_edit_drag_idx = idx
				_edit_drag_offset = get_element_center(hit) - pos
				get_viewport().set_input_as_handled()
		"drag":
			if idx == _edit_drag_idx and _edit_drag_id != "":
				var new_center := pos + _edit_drag_offset
				new_center.x = clampf(new_center.x, vp_sz.x * 0.06, vp_sz.x * 0.94)
				new_center.y = clampf(new_center.y, maxf(130.0, vp_sz.y * 0.20), vp_sz.y * 0.90)
				TouchControlsConfig.set_element_layout(_edit_drag_id, new_center / vp_sz, -1.0, false)
				_refresh_editor_bar()
				get_viewport().set_input_as_handled()
		"up":
			if idx == _edit_drag_idx:
				_edit_drag_idx = -1
				_edit_drag_id = ""
				get_viewport().set_input_as_handled()

func _handle_gameplay_pointer(idx: int, pos: Vector2, kind: String) -> void:
	var vp_sz := get_viewport().get_visible_rect().size
	match kind:
		"down":
			if hud_button_hit_check.is_valid() and bool(hud_button_hit_check.call(pos)):
				return
			var hit := _hit_element_at(pos)
			if hit != "":
				match hit:
					"jump":
						if _jump_touch_idx == -1:
							_jump_touch_idx = idx
							(_pads["jump"] as _CyberActionPad).is_pressed = true
							(_pads["jump"] as _CyberActionPad).queue_redraw()
							if is_instance_valid(target_player):
								target_player.touch_jump_held = true
								target_player.touch_jump_queued = true
							_trigger_haptic(14)
							get_viewport().set_input_as_handled()
							return
					"fire":
						if _fire_touch_idx == -1:
							_fire_touch_idx = idx
							var fpad := _pads["fire"] as _CyberActionPad
							if TouchControlsConfig.fire_mode == TouchControlsConfig.FireStyle.FOLLOW_STICK:
								_fire_live_center = pos
								fpad.position = _fire_live_center - fpad.size * 0.5
							else:
								_fire_live_center = _fire_anchor_center
							_fire_origin = _fire_live_center
							fpad.is_pressed = true
							if TouchControlsConfig.fire_mode != TouchControlsConfig.FireStyle.BUTTON:
								_update_fire_stick(pos, vp_sz)
							else:
								fpad.queue_redraw()
							if is_instance_valid(target_player):
								target_player.touch_fire_held = true
							_trigger_haptic(10)
							get_viewport().set_input_as_handled()
							return
					"dash":
						if _dash_touch_idx == -1:
							_dash_touch_idx = idx
							(_pads["dash"] as _CyberActionPad).is_pressed = true
							(_pads["dash"] as _CyberActionPad).queue_redraw()
							if is_instance_valid(target_player):
								target_player.trigger_touch_dash()
							_trigger_haptic(18)
							get_viewport().set_input_as_handled()
							return
					"stick":
						if _stick_touch_idx == -1:
							_capture_stick_down(idx, pos)
							get_viewport().set_input_as_handled()
							return

			# Floating & Follow stick allow capture anywhere in movement half (except top HUD)
			if (TouchControlsConfig.stick_mode == TouchControlsConfig.MoveStyle.FLOATING or TouchControlsConfig.stick_mode == TouchControlsConfig.MoveStyle.FOLLOW) and _stick_touch_idx == -1 and _is_in_movement_zone(pos, vp_sz):
				_capture_stick_down(idx, pos)
				get_viewport().set_input_as_handled()

		"drag":
			if idx == _stick_touch_idx:
				_update_stick_drag(pos)
				get_viewport().set_input_as_handled()
			elif idx == _fire_touch_idx:
				if TouchControlsConfig.fire_mode != TouchControlsConfig.FireStyle.BUTTON:
					_update_fire_stick(pos, vp_sz)
					get_viewport().set_input_as_handled()
				elif TouchControlsConfig.drag_fire_aim:
					var fpad := _pads["fire"] as _CyberActionPad
					var delta := pos - _fire_origin
					fpad.aim_offset = delta
					fpad.queue_redraw()
					if is_instance_valid(target_player):
						if delta.length() > 14.0:
							# Screen +Y is down, world aim +Y is up
							target_player.touch_aim_vec = Vector2(delta.x, -delta.y).normalized()
						else:
							target_player.touch_aim_vec = Vector2.ZERO
					get_viewport().set_input_as_handled()

		"up":
			if idx == _stick_touch_idx:
				_stick_touch_idx = -1
				_stick_live_center = _stick_anchor_center
				_move_ctrl.is_active = false
				_move_ctrl.pad_dir = 0
				_move_ctrl.puck_offset = Vector2.ZERO
				_move_ctrl.position = _stick_live_center - _move_ctrl.size * 0.5
				_move_ctrl.queue_redraw()
				if is_instance_valid(target_player):
					target_player.touch_move_x = 0.0
				get_viewport().set_input_as_handled()
			elif idx == _jump_touch_idx:
				_jump_touch_idx = -1
				(_pads["jump"] as _CyberActionPad).is_pressed = false
				(_pads["jump"] as _CyberActionPad).queue_redraw()
				if is_instance_valid(target_player):
					target_player.touch_jump_held = false
				get_viewport().set_input_as_handled()
			elif idx == _fire_touch_idx:
				_fire_touch_idx = -1
				_fire_live_center = _fire_anchor_center
				var fpad := _pads["fire"] as _CyberActionPad
				fpad.is_pressed = false
				fpad.aim_offset = Vector2.ZERO
				fpad.position = _fire_anchor_center - fpad.size * 0.5
				fpad.queue_redraw()
				if is_instance_valid(target_player):
					target_player.touch_fire_held = false
					target_player.touch_aim_vec = Vector2.ZERO
				get_viewport().set_input_as_handled()
			elif idx == _dash_touch_idx:
				_dash_touch_idx = -1
				(_pads["dash"] as _CyberActionPad).is_pressed = false
				(_pads["dash"] as _CyberActionPad).queue_redraw()
				get_viewport().set_input_as_handled()

func _capture_stick_down(idx: int, pos: Vector2) -> void:
	_stick_touch_idx = idx
	_move_ctrl.is_active = true
	if TouchControlsConfig.stick_mode == TouchControlsConfig.MoveStyle.FLOATING or TouchControlsConfig.stick_mode == TouchControlsConfig.MoveStyle.FOLLOW:
		_stick_live_center = pos
		_move_ctrl.position = _stick_live_center - _move_ctrl.size * 0.5
	else:
		_stick_live_center = _stick_anchor_center
	_update_stick_drag(pos)

func _update_stick_drag(pos: Vector2) -> void:
	var r := _move_ctrl.get_base_radius()
	if TouchControlsConfig.stick_mode == TouchControlsConfig.MoveStyle.DPAD:
		var dx := pos.x - _stick_live_center.x
		var ddir := 0
		if dx < -8.0:
			ddir = -1
		elif dx > 8.0:
			ddir = 1
		_move_ctrl.pad_dir = ddir
		_move_ctrl.queue_redraw()
		if is_instance_valid(target_player):
			target_player.touch_move_x = float(ddir)
		return

	var vp_sz := get_viewport().get_visible_rect().size
	var delta := pos - _stick_live_center
	var max_r := r * 0.92
	if TouchControlsConfig.stick_mode == TouchControlsConfig.MoveStyle.FOLLOW and delta.length() > max_r:
		_stick_live_center = pos - delta.normalized() * max_r
		_stick_live_center.x = clampf(_stick_live_center.x, r * 0.65, vp_sz.x - r * 0.65)
		_stick_live_center.y = clampf(_stick_live_center.y, maxf(120.0, vp_sz.y * 0.22), vp_sz.y - r * 0.65)
		_move_ctrl.position = _stick_live_center - _move_ctrl.size * 0.5
		delta = pos - _stick_live_center

	var clamped := delta.limit_length(max_r)
	_move_ctrl.puck_offset = clamped
	_move_ctrl.queue_redraw()

	if is_instance_valid(target_player):
		var dead_px := max_r * TouchControlsConfig.stick_deadzone
		if absf(clamped.x) > dead_px:
			var norm := clampf((absf(clamped.x) - dead_px) / maxf(1.0, max_r - dead_px), 0.0, 1.0)
			target_player.touch_move_x = signf(clamped.x) * lerpf(0.42, 1.0, norm)
		else:
			target_player.touch_move_x = 0.0

func _update_fire_stick(pos: Vector2, vp_sz: Vector2) -> void:
	var fpad := _pads.get("fire") as _CyberActionPad
	if fpad == null:
		return
	var fr := fpad.get_radius()
	var max_r := fr * 0.88
	var delta := pos - _fire_live_center
	if TouchControlsConfig.fire_mode == TouchControlsConfig.FireStyle.FOLLOW_STICK and delta.length() > max_r:
		_fire_live_center = pos - delta.normalized() * max_r
		_fire_live_center.x = clampf(_fire_live_center.x, fr * 0.65, vp_sz.x - fr * 0.65)
		_fire_live_center.y = clampf(_fire_live_center.y, maxf(120.0, vp_sz.y * 0.22), vp_sz.y - fr * 0.65)
		fpad.position = _fire_live_center - fpad.size * 0.5
		delta = pos - _fire_live_center
	var clamped := delta.limit_length(max_r)
	fpad.aim_offset = clamped
	fpad.queue_redraw()
	if is_instance_valid(target_player):
		if clamped.length() > fr * TouchControlsConfig.stick_deadzone:
			target_player.touch_aim_vec = Vector2(clamped.x, -clamped.y).normalized()
		else:
			target_player.touch_aim_vec = Vector2.ZERO
