class_name AchievementsCatalog
extends RefCounted

const CATALOG: Array[Dictionary] = [
	{ "id": "first_blood", "title": "HOSTILE PURGE", "desc": "Defeat 25 enemy units.", "reward": 15 },
	{ "id": "boss_hunter", "title": "APEX BREAKER", "desc": "Defeat any Sector Boss.", "reward": 25 },
	{ "id": "scrap_breaker", "title": "SCRAPYARD TITAN", "desc": "Defeat Junk Colossus.", "reward": 40 },
	{ "id": "sector_conqueror", "title": "CITADEL INFILTRATOR", "desc": "Reach Sector 5: Titan Citadel.", "reward": 50 },
	{ "id": "overdrive_loop", "title": "LOOP SURVIVOR", "desc": "Reach 3,000m (Overdrive Loop 2).", "reward": 60 },
	{ "id": "combo_master", "title": "OVERCLOCK FLOW", "desc": "Reach a 5x Combo multiplier.", "reward": 25 },
	{ "id": "shield_shatter", "title": "BARRIER CRACKER", "desc": "Shatter 10 enemy barriers with Dash.", "reward": 30 },
	{ "id": "boss_rush_champ", "title": "GAUNTLET CHAMPION", "desc": "Clear all 6 bosses in Boss Rush.", "reward": 75 },
	{ "id": "arsenal_expert", "title": "ARSENAL ENGINEER", "desc": "Unlock 3 Weapon Modules.", "reward": 35 },
	{ "id": "drip_collector", "title": "CHROME FLEET", "desc": "Unlock 5 Vehicle Skins.", "reward": 35 },
	{ "id": "squad_victory", "title": "GIGA SYNERGY", "desc": "Win a 2P Co-Op Mission.", "reward": 40 },
	{ "id": "daily_ace", "title": "DAILY PROTOCOL", "desc": "Complete a Daily Overdrive run.", "reward": 30 },
]

static func get_spec(ach_id: String) -> Dictionary:
	for a in CATALOG:
		if str(a["id"]) == ach_id:
			return a
	return {}

static func is_satisfied(ach_id: String, stats: Dictionary) -> bool:
	match ach_id:
		"first_blood": return int(stats.get("total_kills", 0)) >= 25
		"boss_hunter": return int(stats.get("total_bosses_defeated", 0)) >= 1
		"scrap_breaker": return (stats.get("defeated_boss_ids", []) as Array).has("junk_colossus")
		"sector_conqueror": return int(stats.get("highest_sector", 1)) >= 5
		"overdrive_loop": return int(stats.get("best_distance", 0)) >= 3000
		"combo_master": return int(stats.get("max_combo_ever", 0)) >= 14
		"shield_shatter": return int(stats.get("total_shield_shatters", 0)) >= 10
		"boss_rush_champ": return int(stats.get("boss_rush_wins", 0)) >= 1
		"arsenal_expert": return int(stats.get("unlocked_weapons_count", 1)) >= 3
		"drip_collector": return int(stats.get("unlocked_skins_count", 1)) >= 5
		"squad_victory": return int(stats.get("coop_wins", 0)) >= 1
		"daily_ace": return str(stats.get("daily_best_date", "")) != ""
	return false
