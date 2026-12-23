class_name PowerupTypes
extends RefCounted

enum Kind {
	OVERDRIVE = 0,
	HYPER = 1,
	AEGIS = 2,
	MAGNET = 3,
	OVERCLOCK = 4,
}

const ALL_KINDS := [
	Kind.OVERDRIVE,
	Kind.HYPER,
	Kind.AEGIS,
	Kind.MAGNET,
	Kind.OVERCLOCK,
]

const SPECS: Dictionary = {
	Kind.OVERDRIVE: {
		"kind": Kind.OVERDRIVE,
		"id": "overdrive",
		"name": "OVERDRIVE",
		"hud_tag": "OVRDRV",
		"world_tag": "OVERDRIVE",
		"pickup_banner": "OVERDRIVE // TRIPLE PLASMA",
		"icon_tex": "icon_powerup_overdrive",
		"duration": 10.0,
		"color": Color(1.00, 0.48, 0.14, 1.0),
		"glow": Color(2.40, 1.05, 0.20, 1.0),
		"weight": 1.0,
	},
	Kind.HYPER: {
		"kind": Kind.HYPER,
		"id": "hyper",
		"name": "HYPER SURGE",
		"hud_tag": "HYPER",
		"world_tag": "HYPER",
		"pickup_banner": "HYPER SURGE // SPEED + JET",
		"icon_tex": "icon_powerup_hyper",
		"duration": 10.0,
		"color": Color(0.18, 1.00, 0.62, 1.0),
		"glow": Color(0.30, 2.40, 1.35, 1.0),
		"weight": 1.0,
	},
	Kind.AEGIS: {
		"kind": Kind.AEGIS,
		"id": "aegis",
		"name": "AEGIS MATRIX",
		"hud_tag": "AEGIS",
		"world_tag": "AEGIS",
		"pickup_banner": "AEGIS MATRIX // INVINCIBLE",
		"icon_tex": "icon_powerup_aegis",
		"duration": 8.0,
		"color": Color(1.00, 0.84, 0.18, 1.0),
		"glow": Color(2.60, 2.00, 0.30, 1.0),
		"weight": 0.85,
	},
	Kind.MAGNET: {
		"kind": Kind.MAGNET,
		"id": "magnet",
		"name": "FLUX MAGNET",
		"hud_tag": "MAGNET",
		"world_tag": "MAGNET",
		"pickup_banner": "FLUX MAGNET // WIDE PULL",
		"icon_tex": "icon_powerup_magnet",
		"duration": 14.0,
		"color": Color(0.84, 0.32, 1.00, 1.0),
		"glow": Color(2.00, 0.55, 2.60, 1.0),
		"weight": 1.0,
	},
	Kind.OVERCLOCK: {
		"kind": Kind.OVERCLOCK,
		"id": "overclock",
		"name": "2X OVERCLOCK",
		"hud_tag": "2X FLUX",
		"world_tag": "2X FLUX",
		"pickup_banner": "2X OVERCLOCK // DOUBLE REWARDS",
		"icon_tex": "icon_powerup_overclock",
		"duration": 15.0,
		"color": Color(0.14, 0.90, 1.00, 1.0),
		"glow": Color(0.25, 2.20, 2.60, 1.0),
		"weight": 0.95,
	},
}

static func get_spec(kind: int) -> Dictionary:
	if SPECS.has(kind):
		return SPECS[kind]
	return SPECS[Kind.OVERDRIVE]

static func get_duration(kind: int) -> float:
	return float(get_spec(kind)["duration"])

static func get_color(kind: int) -> Color:
	return get_spec(kind)["color"] as Color

static func pick_weighted_kind(rng: RandomNumberGenerator = null, exclude_kind: int = -1) -> int:
	var candidates: Array[int] = []
	var total_w := 0.0
	for k in ALL_KINDS:
		if k == exclude_kind and ALL_KINDS.size() > 1:
			continue
		candidates.append(k)
		total_w += float(SPECS[k]["weight"])
	var roll := (rng.randf() if rng != null else randf()) * total_w
	var accum := 0.0
	for k in candidates:
		accum += float(SPECS[k]["weight"])
		if roll <= accum:
			return k
	return candidates[0] if not candidates.is_empty() else Kind.OVERDRIVE
