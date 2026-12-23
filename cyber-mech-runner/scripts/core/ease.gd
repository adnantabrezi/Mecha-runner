class_name Ease
extends RefCounted

static func out_cubic(t: float) -> float:
	var u := 1.0 - clampf(t, 0.0, 1.0)
	return 1.0 - u * u * u

static func in_cubic(t: float) -> float:
	var u := clampf(t, 0.0, 1.0)
	return u * u * u

static func out_quad(t: float) -> float:
	var u := 1.0 - clampf(t, 0.0, 1.0)
	return 1.0 - u * u

static func in_out_sine(t: float) -> float:
	return 0.5 * (1.0 - cos(clampf(t, 0.0, 1.0) * PI))

static func out_back(t: float) -> float:
	var u := clampf(t, 0.0, 1.0) - 1.0
	const C1 := 1.70158
	const C3 := C1 + 1.0
	return 1.0 + C3 * u * u * u + C1 * u * u

static func smooth_step(t: float) -> float:
	var u := clampf(t, 0.0, 1.0)
	return u * u * (3.0 - 2.0 * u)
