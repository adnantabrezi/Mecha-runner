extends Control

class MobilitySlotView extends Control:
	const PANEL_BG := Color(0.03, 0.07, 0.14, 0.62)
	const EMPTY_BG := Color(0.05, 0.09, 0.16, 0.78)
	const COL_JUMP := Color(0.18, 0.96, 0.78, 0.98)
	const COL_JUMP_HYPER := Color(1.0, 0.88, 0.34, 0.98)
	const COL_DASH_READY := Color(0.32, 0.86, 1.0, 0.98)
	const COL_DASH_SURGE := Color(1.0, 0.90, 0.38, 0.98)
	const COL_DASH_CD := Color(0.24, 0.64, 0.92, 0.92)
	const COL_DASH_AIR_LOCK := Color(0.75, 0.56, 0.24, 0.48)

	var actor: Node = null
	var state: Dictionary = {}
	var compact_mode: bool = false
	var tag_prefix: String = ""

	var _prev_jumps: int = -1
	var _prev_max_jumps: int = -1
	var _prev_dash_ready: bool = true
	var _prev_dash_air_spent: bool = false
	var _prev_dash_active: bool = false
	var _prev_hyper_on: bool = false
	var _prev_downed: bool = false
	var _spend_flash_idx: int = -1
	var _spend_flash_t: float = 0.0
	var _refill_flash_t: float = 0.0
	var _dash_ready_flash_t: float = 0.0
	var _dirty: bool = true

	func setup(is_compact: bool, prefix: String) -> void:
		compact_mode = is_compact
		tag_prefix = prefix
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(200.0, 44.0 if compact_mode else 56.0)

	func reset_tracking() -> void:
		_prev_jumps = -1
		_prev_max_jumps = -1
		_prev_dash_ready = true
		_prev_dash_air_spent = false
		_prev_dash_active = false
		_prev_hyper_on = false
		_prev_downed = false
		_spend_flash_idx = -1
		_spend_flash_t = 0.0
		_refill_flash_t = 0.0
		_dash_ready_flash_t = 0.0
		_dirty = true

	func sync_state(new_state: Dictionary, dt: float) -> void:
		state = new_state
		var max_j := int(state.get("max_jumps", 1))
		var cur_j := int(state.get("jumps_left", max_j))
		var dash_r := bool(state.get("dash_ready", false))
		var dash_air := bool(state.get("dash_air_spent", false))
		var dash_act := bool(state.get("dash_active", false))
		var hyper_on := bool(state.get("hyper_bonus_active", false))
		var downed := bool(state.get("downed", false))

		if (
			max_j != _prev_max_jumps
			or cur_j != _prev_jumps
			or dash_r != _prev_dash_ready
			or dash_air != _prev_dash_air_spent
			or dash_act != _prev_dash_active
			or hyper_on != _prev_hyper_on
			or downed != _prev_downed
		):
			_dirty = true

		if _prev_jumps >= 0 and max_j == _prev_max_jumps:
			if cur_j < _prev_jumps:
				_spend_flash_idx = cur_j
				_spend_flash_t = 0.22
				_dirty = true
			elif cur_j > _prev_jumps and cur_j == max_j:
				_refill_flash_t = 0.22
				_dirty = true

		if (not _prev_dash_ready) and dash_r:
			_dash_ready_flash_t = 0.26
			_dirty = true

		_prev_jumps = cur_j
		_prev_max_jumps = max_j
		_prev_dash_ready = dash_r
		_prev_dash_air_spent = dash_air
		_prev_dash_active = dash_act
		_prev_hyper_on = hyper_on
		_prev_downed = downed

		if _spend_flash_t > 0.0:
			_spend_flash_t = maxf(0.0, _spend_flash_t - dt)
			_dirty = true
		if _refill_flash_t > 0.0:
			_refill_flash_t = maxf(0.0, _refill_flash_t - dt)
			_dirty = true
		if _dash_ready_flash_t > 0.0:
			_dash_ready_flash_t = maxf(0.0, _dash_ready_flash_t - dt)
			_dirty = true

		if dash_act or (bool(state.get("has_dash", true)) and not dash_r and not dash_air and not downed):
			_dirty = true

		if _dirty:
			_dirty = false
			queue_redraw()

	func _draw_glass_tray(rect: Rect2, border_col: Color) -> void:
		var bevel := 6.0
		var x0 := rect.position.x
		var y0 := rect.position.y
		var x1 := rect.end.x
		var y1 := rect.end.y
		var pts := PackedVector2Array([
			Vector2(x0 + bevel, y0),
			Vector2(x1, y0),
			Vector2(x1 - bevel, y1),
			Vector2(x0, y1),
		])
		draw_colored_polygon(pts, PANEL_BG)
		var rim := PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]])
		draw_polyline(rim, border_col, 1.2, true)

	func _draw() -> void:
		if state.is_empty():
			return
		var accent: Color = state.get("accent_color", Color(0.18, 0.94, 1.0)) as Color
		var border_col := Color(accent.r, accent.g, accent.b, 0.68)
		var font := CyberUIStyle.get_hud_bold_font()

		var max_j := maxi(1, int(state.get("max_jumps", 1)))
		var cur_j := clampi(int(state.get("jumps_left", max_j)), 0, max_j)
		var hyper_on := bool(state.get("hyper_bonus_active", false))
		var downed := bool(state.get("downed", false))
		var has_dash := bool(state.get("has_dash", true))

		var jump_rect := Rect2(0.0, 0.0, 200.0, 20.0 if compact_mode else 24.0)
		var dash_rect := Rect2(0.0, 24.0 if compact_mode else 28.0, 200.0, 20.0 if compact_mode else 28.0)

		_draw_glass_tray(jump_rect, border_col)
		_draw_glass_tray(dash_rect, border_col)

		# --- Row 1: JUMP badge + N angled jump pips + count ---
		var fsz := 10 if compact_mode else 11
		var j_lbl := (tag_prefix + " JMP") if not tag_prefix.is_empty() else "JUMP"
		if font:
			var text_y := jump_rect.position.y + (13.5 if compact_mode else 16.0)
			draw_string(font, Vector2(9.0, text_y), j_lbl, HORIZONTAL_ALIGNMENT_LEFT, 48.0, fsz, Color(0.75, 0.95, 1.0))

		var px0 := 64.0 if not tag_prefix.is_empty() else 54.0
		var px1 := 160.0
		var bar_w := px1 - px0
		var gap := 4.0 if max_j <= 3 else 3.0
		var pip_w := (bar_w - gap * float(max_j - 1)) / float(max_j)
		var py0 := jump_rect.position.y + (5.5 if compact_mode else 6.5)
		var py1 := jump_rect.end.y - (5.0 if compact_mode else 5.5)
		var skew := 2.8
		var refill_u := clampf(_refill_flash_t / 0.22, 0.0, 1.0)
		var spend_u := clampf(_spend_flash_t / 0.22, 0.0, 1.0)

		for i in max_j:
			var x0 := px0 + float(i) * (pip_w + gap)
			var x1 := x0 + pip_w
			var mid_x := (x0 + x1) * 0.5
			var pip_pts := PackedVector2Array([
				Vector2(x0 + skew, py0),
				Vector2(mid_x + skew * 0.5, py0 - 1.4),
				Vector2(x1 + skew * 0.2, py0),
				Vector2(x1 - skew * 0.6, py1),
				Vector2(x0 - skew * 0.2, py1),
			])
			if (not downed) and i < cur_j:
				var is_hyper_pip := hyper_on and i == (max_j - 1)
				var col := COL_JUMP_HYPER if is_hyper_pip else COL_JUMP.lerp(accent, 0.25)
				if refill_u > 0.01:
					col = col.lerp(Color.WHITE, refill_u * 0.55)
				draw_colored_polygon(pip_pts, col)
				draw_polyline(PackedVector2Array([pip_pts[0], pip_pts[1], pip_pts[2]]), Color(0.92, 1.0, 1.0, 0.85), 1.2, true)
			else:
				draw_colored_polygon(pip_pts, EMPTY_BG)
				var outline_col := Color(accent.r, accent.g, accent.b, 0.35)
				if i == _spend_flash_idx and spend_u > 0.01:
					draw_colored_polygon(pip_pts, Color(0.75, 1.0, 1.0, spend_u * 0.55))
					outline_col = Color(0.95, 1.0, 1.0, spend_u * 0.92)
				draw_polyline(PackedVector2Array([pip_pts[0], pip_pts[1], pip_pts[2], pip_pts[3], pip_pts[4], pip_pts[0]]), outline_col, 1.0, true)

		if font:
			var cnt_txt := "DOWN" if downed else ("%d/%d" % [cur_j, max_j])
			var cnt_col := Color(1.0, 0.42, 0.36) if downed else (COL_JUMP_HYPER if hyper_on else (Color.WHITE if cur_j > 0 else Color(0.55, 0.66, 0.78)))
			var cy := jump_rect.position.y + (13.5 if compact_mode else 16.0)
			draw_string(font, Vector2(162.0, cy), cnt_txt, HORIZONTAL_ALIGNMENT_RIGHT, 31.0, fsz, cnt_col)

		# --- Row 2: 1 Dash meter ---
		var dash_ready := bool(state.get("dash_ready", false))
		var dash_active := bool(state.get("dash_active", false))
		var dash_air_spent := bool(state.get("dash_air_spent", false))
		var dash_frac := clampf(float(state.get("dash_cooldown_frac", 1.0 if dash_ready else 0.0)), 0.0, 1.0)
		var ready_flash_u := clampf(_dash_ready_flash_t / 0.26, 0.0, 1.0)

		var glyph_col := COL_DASH_READY
		var status_txt := "RDY"
		var status_col := Color(0.42, 0.96, 1.0)
		if downed:
			glyph_col = Color(0.85, 0.35, 0.32, 0.7)
			status_txt = "OFF"
			status_col = Color(1.0, 0.42, 0.36)
		elif not has_dash:
			glyph_col = Color(0.24, 1.0, 0.72, 0.90)
			status_txt = "FUSE"
			status_col = Color(0.28, 1.0, 0.75)
		elif dash_active:
			glyph_col = COL_DASH_SURGE
			status_txt = "SURGE"
			status_col = COL_DASH_SURGE
		elif dash_air_spent:
			glyph_col = COL_DASH_AIR_LOCK
			status_txt = "AIR"
			status_col = Color(0.98, 0.75, 0.32)
		elif not dash_ready:
			glyph_col = Color(COL_DASH_CD.r, COL_DASH_CD.g, COL_DASH_CD.b, 0.75)
			status_txt = "%d%%" % int(round(dash_frac * 100.0))
			status_col = Color(0.68, 0.86, 1.0)
		elif ready_flash_u > 0.01:
			glyph_col = glyph_col.lerp(Color.WHITE, ready_flash_u * 0.6)

		# Left chevron + DASH label
		var dmid := dash_rect.position.y + dash_rect.size.y * 0.5
		var gx := 9.0
		draw_polyline(PackedVector2Array([Vector2(gx, dmid - 4.0), Vector2(gx + 3.4, dmid), Vector2(gx, dmid + 4.0)]), glyph_col, 1.4, true)
		draw_polyline(PackedVector2Array([Vector2(gx + 3.8, dmid - 4.0), Vector2(gx + 7.2, dmid), Vector2(gx + 3.8, dmid + 4.0)]), glyph_col, 1.5, true)
		if font:
			var dlbl := (tag_prefix + " DSH") if not tag_prefix.is_empty() else "DASH"
			draw_string(font, Vector2(19.0, dash_rect.position.y + (13.5 if compact_mode else 18.0)), dlbl, HORIZONTAL_ALIGNMENT_LEFT, 42.0, fsz, Color(0.75, 0.92, 1.0))

		# Slanted 1-charge gauge track
		var bx0 := px0
		var bw := 90.0 if not tag_prefix.is_empty() else 94.0
		var bx1 := bx0 + bw
		var by0 := dash_rect.position.y + (5.5 if compact_mode else 8.5)
		var by1 := dash_rect.end.y - (5.0 if compact_mode else 8.0)
		var b_skew := 3.0
		var track_pts := PackedVector2Array([
			Vector2(bx0 + b_skew, by0),
			Vector2(bx1 + b_skew, by0),
			Vector2(bx1, by1),
			Vector2(bx0, by1),
		])
		draw_colored_polygon(track_pts, EMPTY_BG)

		if not downed:
			if not has_dash:
				draw_colored_polygon(track_pts, Color(0.18, 0.85, 0.62, 0.72))
			elif dash_active:
				var fw := bw * clampf(dash_frac, 0.08, 1.0)
				var fill_pts := PackedVector2Array([
					Vector2(bx0 + b_skew, by0),
					Vector2(bx0 + fw + b_skew, by0),
					Vector2(bx0 + fw, by1),
					Vector2(bx0, by1),
				])
				draw_colored_polygon(fill_pts, COL_DASH_SURGE)
				draw_line(fill_pts[0], fill_pts[1], Color(1.0, 1.0, 1.0, 0.92), 1.2, true)
			elif dash_ready:
				var ready_col := COL_DASH_READY.lerp(Color.WHITE, ready_flash_u * 0.55)
				draw_colored_polygon(track_pts, ready_col)
				draw_line(track_pts[0], track_pts[1], Color(0.92, 0.99, 1.0, 0.88), 1.2, true)
			elif dash_air_spent:
				draw_colored_polygon(track_pts, COL_DASH_AIR_LOCK)
			elif dash_frac > 0.01:
				var fw := bw * dash_frac
				var fill_pts := PackedVector2Array([
					Vector2(bx0 + b_skew, by0),
					Vector2(bx0 + fw + b_skew, by0),
					Vector2(bx0 + fw, by1),
					Vector2(bx0, by1),
				])
				draw_colored_polygon(fill_pts, COL_DASH_CD)
				draw_line(fill_pts[1], fill_pts[2], Color(0.95, 1.0, 1.0, 0.95), 1.6, true)

		var track_loop := PackedVector2Array([track_pts[0], track_pts[1], track_pts[2], track_pts[3], track_pts[0]])
		draw_polyline(track_loop, Color(glyph_col.r, glyph_col.g, glyph_col.b, 0.48), 1.0, true)

		if font:
			draw_string(font, Vector2(158.0, dash_rect.position.y + (13.5 if compact_mode else 18.0)), status_txt, HORIZONTAL_ALIGNMENT_RIGHT, 35.0, 9 if compact_mode else 10, status_col)

var _actors: Array = []
var _active: bool = false
var _p1_slot: MobilitySlotView
var _p2_slot: MobilitySlotView

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_p1_slot = MobilitySlotView.new()
	_p1_slot.setup(false, "")
	_p1_slot.position = Vector2(194.0, 90.0)
	_p1_slot.visible = false
	add_child(_p1_slot)

	_p2_slot = MobilitySlotView.new()
	_p2_slot.setup(true, "P2")
	_p2_slot.position = Vector2(194.0, 152.0)
	_p2_slot.visible = false
	add_child(_p2_slot)

func set_targets(actors: Array, active: bool) -> void:
	_actors = actors
	_active = active
	if not _active:
		_p1_slot.visible = false
		_p2_slot.visible = false

func get_slot_for_actor(actor_node: Node) -> MobilitySlotView:
	if _p1_slot.visible and _p1_slot.actor == actor_node:
		return _p1_slot
	if _p2_slot.visible and _p2_slot.actor == actor_node:
		return _p2_slot
	return null

func get_primary_slot() -> MobilitySlotView:
	return _p1_slot

func get_secondary_slot() -> MobilitySlotView:
	return _p2_slot

func refresh_now(delta: float = 0.0) -> void:
	_sync_slots(delta)

func _process(delta: float) -> void:
	_sync_slots(delta)

func _sync_slots(delta: float) -> void:
	if not _active:
		_p1_slot.visible = false
		_p2_slot.visible = false
		return

	var valid_states: Array[Dictionary] = []
	var valid_actors: Array[Node] = []
	for actor in _actors:
		if not is_instance_valid(actor) or not actor.has_method("get_mobility_indicator_state"):
			continue
		var st: Dictionary = actor.call("get_mobility_indicator_state")
		if not bool(st.get("visible", false)):
			continue
		valid_actors.append(actor)
		valid_states.append(st)

	var slots := [_p1_slot, _p2_slot]
	for idx in slots.size():
		var slot: MobilitySlotView = slots[idx]
		if idx < valid_actors.size():
			if slot.actor != valid_actors[idx]:
				slot.actor = valid_actors[idx]
				slot.reset_tracking()
			slot.visible = true
			slot.sync_state(valid_states[idx], delta)
		else:
			slot.visible = false
			slot.actor = null
