class_name RunModesConfig
extends RefCounted

enum RunMode {
	ENDLESS = 0,
	BOSS_RUSH = 1,
	DAILY = 2,
}

enum Mutator {
	NONE = 0,
	OVERCHARGE = 1,
	GLASS_CANNON = 2,
	TITAN_GAUNTLET = 3,
	IRONMAN = 4,
}

const BOSS_RUSH_ORDER: Array[int] = [1, 2, 3, 4, 5, 6]

const MUTATOR_SPECS: Array[Dictionary] = [
	{
		"id": Mutator.NONE,
		"name": "STANDARD",
		"short": "DEFAULT RULES",
		"desc": "Balanced progression across all sectors & bosses.",
		"cell_mult": 1.0,
		"dmg_mult": 1.0,
		"fire_cd_mult": 1.0,
		"speed_mult": 1.0,
		"enemy_speed_mult": 1.0,
		"start_stage": 1,
		"no_shield": false,
		"allow_revive": true,
		"elite_boost": false,
	},
	{
		"id": Mutator.OVERCHARGE,
		"name": "OVERCHARGE",
		"short": "+50% FIRE & SPEED • +25% CELLS",
		"desc": "Faster movement & rapid plasma fire, but enemies accelerate +25%.",
		"cell_mult": 1.25,
		"dmg_mult": 1.0,
		"fire_cd_mult": 0.67,
		"speed_mult": 1.20,
		"enemy_speed_mult": 1.25,
		"start_stage": 1,
		"no_shield": false,
		"allow_revive": true,
		"elite_boost": false,
	},
	{
		"id": Mutator.GLASS_CANNON,
		"name": "GLASS CANNON",
		"short": "2X DMG • NO SHIELD • +50% CELLS",
		"desc": "Double weapon power from Stage 1, but Energy Shields cannot be held.",
		"cell_mult": 1.50,
		"dmg_mult": 2.0,
		"fire_cd_mult": 0.85,
		"speed_mult": 1.05,
		"enemy_speed_mult": 1.10,
		"start_stage": 2,
		"no_shield": true,
		"allow_revive": true,
		"elite_boost": false,
	},
	{
		"id": Mutator.TITAN_GAUNTLET,
		"name": "TITAN GAUNTLET",
		"short": "START STAGE 5 • ELITES • +35% CELLS",
		"desc": "Deploy immediately as Apex Titan against heightened Endgame Elite density.",
		"cell_mult": 1.35,
		"dmg_mult": 1.0,
		"fire_cd_mult": 1.0,
		"speed_mult": 1.0,
		"enemy_speed_mult": 1.15,
		"start_stage": 5,
		"no_shield": false,
		"allow_revive": true,
		"elite_boost": true,
	},
	{
		"id": Mutator.IRONMAN,
		"name": "IRONMAN",
		"short": "NO REVIVES • +60% CELLS",
		"desc": "Emergency Revives are locked offline. One run, maximum Vault yield.",
		"cell_mult": 1.60,
		"dmg_mult": 1.0,
		"fire_cd_mult": 1.0,
		"speed_mult": 1.0,
		"enemy_speed_mult": 1.10,
		"start_stage": 1,
		"no_shield": false,
		"allow_revive": false,
		"elite_boost": false,
	},
]

static func get_mutator_spec(mut_id: int) -> Dictionary:
	for s in MUTATOR_SPECS:
		if int(s["id"]) == mut_id:
			return s
	return MUTATOR_SPECS[0]

static func get_daily_seed_info(date_dict: Dictionary = {}) -> Dictionary:
	var d := Time.get_date_dict_from_system(true) if date_dict.is_empty() else date_dict
	var y := int(d.get("year", 2026))
	var m := int(d.get("month", 12))
	var day := int(d.get("day", 16))
	var seed_val := y * 10000 + m * 100 + day
	var sec := 1 + (seed_val % 5)
	var mut := 1 + ((seed_val / 7) % 4)
	var date_str := "%04d-%02d-%02d" % [y, m, day]
	return {
		"seed": seed_val,
		"sector": sec,
		"mutator": mut,
		"date_str": date_str,
		"mutator_name": str(get_mutator_spec(mut)["name"]),
	}

static func get_boss_rush_title(boss_sec: int) -> String:
	match boss_sec:
		1: return "APEX LASER-MECH"
		2: return "AEGIS SKY-LANCER"
		3: return "CRIMSON WYRM"
		4: return "VOID HARVESTER"
		5: return "MEGA-WARDEN"
		6: return "JUNK COLOSSUS"
		_: return "GUARDIAN"
