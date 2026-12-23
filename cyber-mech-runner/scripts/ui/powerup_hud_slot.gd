class_name PowerupHudSlot
extends Control

const BADGE_SIZE := Vector2(60.0, 74.0)
const RING_CENTER := Vector2(30.0, 29.0)
const RING_RADIUS := 24.5
const ICON_SIZE := Vector2(34.0, 34.0)

var powerup_kind: int = PowerupTypes.Kind.OVERDRIVE
var time_left: float = 0.0
var duration: float = 10.0

var _color: Color = Color.CYAN
var _icon_rect: TextureRect
var _time_lbl: Label
var _pop_t: float = 0.0
var _pulse_t: float = 0.0
var _cutscene_paused: bool = false
var _drawn_left: float = -1.0
var _drawn_paused: bool = false

func setup(kind: int, left_sec: float, dur_sec: float) -> void:
	powerup_kind = kind
	time_left = left_sec
	duration = maxf(0.1, dur_sec)
	custom_minimum_size = BADGE_SIZE
	size = BADGE_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var spec := PowerupTypes.get_spec(kind)
	_color = spec["color"] as Color

	_icon_rect = TextureRect.new()
	_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon_rect.texture = CyberUIStyle.get_ui_tex(str(spec["icon_tex"]))
	_icon_rect.size = ICON_SIZE
	_icon_rect.position = RING_CENTER - ICON_SIZE * 0.5
	_icon_rect.pivot_offset = ICON_SIZE * 0.5
	_icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_icon_rect)

	_time_lbl = CyberUIStyle.make_label(_format_time(left_sec), 11, Color.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER)
	_time_lbl.position = Vector2(2.0, 55.0)
	_time_lbl.size = Vector2(56.0, 17.0)
	_time_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_time_lbl)

	trigger_pop()

func trigger_pop() -> void:
	_pop_t = 0.28

func set_timer_state(left_sec: float, dur_sec: float, is_paused: bool = false) -> void:
	if left_sec > time_left + 0.35:
		trigger_pop()
	time_left = maxf(0.0, left_sec)
	duration = maxf(0.1, dur_sec)
	_cutscene_paused = is_paused
	var txt := "HOLD" if is_paused else _format_time(time_left)
	if _time_lbl:
		if _time_lbl.text != txt:
			_time_lbl.text = txt
		if is_paused:
			_time_lbl.add_theme_color_override("font_color", Color(0.55, 0.96, 1.0))
		elif time_left <= 2.5:
			var warn := 0.5 + 0.5 * sin(_pulse_t * 14.0)
			_time_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.30).lerp(Color(1.0, 0.35, 0.28), warn))
		else:
			_time_lbl.add_theme_color_override("font_color", Color(0.95, 0.99, 1.0))
	if absf(time_left - _drawn_left) >= 0.04 or _drawn_paused != is_paused:
		_drawn_left = time_left
		_drawn_paused = is_paused
		queue_redraw()

func _format_time(sec: float) -> String:
	if sec >= 9.95:
		return "%.0fs" % ceilf(sec)
	return "%.1fs" % maxf(0.0, sec)

func _process(delta: float) -> void:
	if get_tree() and get_tree().paused:
		return
	if _cutscene_paused:
		if _icon_rect:
			_icon_rect.scale = Vector2.ONE
			_icon_rect.modulate.a = 0.88
		return
	_pulse_t += delta
	var need_redraw := time_left <= 2.5
	if _pop_t > 0.0:
		_pop_t = maxf(0.0, _pop_t - delta)
		var u := _pop_t / 0.28
		var sc := 1.0 + sin(u * PI) * 0.24
		if _icon_rect:
			_icon_rect.scale = Vector2(sc, sc)
		need_redraw = true
	elif _icon_rect and _icon_rect.scale != Vector2.ONE:
		_icon_rect.scale = Vector2.ONE

	if _icon_rect:
		if time_left <= 2.2:
			_icon_rect.modulate.a = 0.62 + 0.38 * absf(sin(_pulse_t * 9.0))
		else:
			_icon_rect.modulate.a = 1.0

	if need_redraw:
		queue_redraw()

func _draw() -> void:
	var c := RING_CENTER
	var r := RING_RADIUS
	var frac := clampf(time_left / maxf(0.1, duration), 0.0, 1.0)
	var pop_u := (_pop_t / 0.28) if _pop_t > 0.0 else 0.0
	var warn_u := (0.5 + 0.5 * sin(_pulse_t * 12.0)) if time_left <= 2.5 else 0.0

	var ring_col := _color.lerp(Color(1.0, 0.32, 0.24), warn_u * 0.65)
	var glow_a := 0.16 + 0.14 * pop_u

	# Soft ambient backing halo
	draw_circle(c, r + 4.5, Color(ring_col.r, ring_col.g, ring_col.b, glow_a))

	# Dark cyber glass circular disc
	draw_circle(c, r - 1.5, Color(0.03, 0.065, 0.13, 0.88))
	draw_arc(c, r - 4.2, 0.0, TAU, 48, Color(0.85, 0.96, 1.0, 0.12), 1.2, true)

	# Full circumference loader track (dim outline showing capacity)
	draw_arc(c, r, 0.0, TAU, 64, Color(_color.r, _color.g, _color.b, 0.20), 4.0, true)

	# 4 subtle tactical quadrant ticks around the perimeter
	for i in 4:
		var ta := float(i) * PI * 0.5 - PI * 0.5
		var dvec := Vector2(cos(ta), sin(ta))
		draw_line(c + dvec * (r + 1.8), c + dvec * (r + 4.6), Color(_color.r, _color.g, _color.b, 0.45), 1.5, true)

	# Active radial loader outline (drains clockwise from 12 o'clock as time expires)
	if frac > 0.005:
		var end_ang := -PI * 0.5 + TAU
		var start_ang := end_ang - TAU * frac
		var pts_count := maxi(8, int(ceil(64.0 * frac)))
		# Soft outer glow arc
		draw_arc(c, r, start_ang, end_ang, pts_count, Color(ring_col.r, ring_col.g, ring_col.b, 0.30), 7.2, true)
		# Crisp bright loader outline
		draw_arc(c, r, start_ang, end_ang, pts_count, ring_col, 3.8, true)
		# Glowing leading-edge dot at moving tip
		if frac < 0.995:
			var tip := c + Vector2(cos(start_ang), sin(start_ang)) * r
			draw_circle(tip, 3.4, Color(ring_col.r, ring_col.g, ring_col.b, 0.90))
			draw_circle(tip, 1.7, Color(1.0, 1.0, 1.0, 0.98))

	# Compact bottom countdown pill
	var pill_rect := Rect2(Vector2(6.0, 54.0), Vector2(48.0, 18.0))
	draw_rect(pill_rect, Color(0.03, 0.065, 0.13, 0.90), true)
	draw_rect(pill_rect, Color(ring_col.r, ring_col.g, ring_col.b, 0.85), false, 1.5)
