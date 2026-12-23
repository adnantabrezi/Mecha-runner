class_name WeaponModules
extends RefCounted

enum Kind {
	PLASMA_PULSE = 0,
	TWIN_SCATTER = 1,
	RAIL_LANCE = 2,
	SEEKER_POD = 3,
}

const CATALOG: Array[Dictionary] = [
	{
		"id": "plasma_pulse",
		"kind": Kind.PLASMA_PULSE,
		"name": "PLASMA PULSE",
		"short": "STANDARD",
		"desc": "Balanced rapid-fire plasma stream. Pierces targets at Stage 6.",
		"cost": 0,
		"cooldown_mult": 1.0,
		"speed": 18.0,
		"damage_bonus": 0,
		"spread_deg": [0.0],
		"force_pierce": false,
		"homing": false,
		"bolt_scale": 1.0,
		"tint": Color(0.20, 0.94, 1.0),
	},
	{
		"id": "twin_scatter",
		"kind": Kind.TWIN_SCATTER,
		"name": "TRI-SCATTER",
		"short": "3-WAY FAN",
		"desc": "Fires a 3-bolt plasma fan (-11°, 0°, +11°) to clear aerial swarms.",
		"cost": 50,
		"cooldown_mult": 1.28,
		"speed": 17.0,
		"damage_bonus": 0,
		"spread_deg": [-11.0, 0.0, 11.0],
		"force_pierce": false,
		"homing": false,
		"bolt_scale": 0.88,
		"tint": Color(1.0, 0.72, 0.18),
	},
	{
		"id": "rail_lance",
		"kind": Kind.RAIL_LANCE,
		"name": "RAIL LANCE",
		"short": "PIERCE +1",
		"desc": "Hyper-velocity piercing rail slug (+1 DMG) that punches through lines.",
		"cost": 85,
		"cooldown_mult": 1.45,
		"speed": 28.0,
		"damage_bonus": 1,
		"spread_deg": [0.0],
		"force_pierce": true,
		"homing": false,
		"bolt_scale": 1.22,
		"tint": Color(0.42, 0.98, 1.0),
	},
	{
		"id": "seeker_pod",
		"kind": Kind.SEEKER_POD,
		"name": "SEEKER POD",
		"short": "HOMING",
		"desc": "Launches smart micro-seekers that curve toward the nearest threat.",
		"cost": 110,
		"cooldown_mult": 1.22,
		"speed": 15.5,
		"damage_bonus": 0,
		"spread_deg": [0.0],
		"force_pierce": false,
		"homing": true,
		"bolt_scale": 1.05,
		"tint": Color(0.28, 1.0, 0.56),
	},
]

static func get_spec(kind: int) -> Dictionary:
	for s in CATALOG:
		if int(s["kind"]) == kind:
			return s
	return CATALOG[0]

static func get_spec_by_id(wid: String) -> Dictionary:
	for s in CATALOG:
		if str(s["id"]) == wid:
			return s
	return CATALOG[0]

static func has_weapon_id(wid: String) -> bool:
	for s in CATALOG:
		if str(s["id"]) == wid:
			return true
	return false
