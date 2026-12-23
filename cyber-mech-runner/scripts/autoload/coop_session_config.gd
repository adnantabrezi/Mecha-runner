extends Node

enum CoopPlayMode {
	SOLO = 0,
	LOCAL_COOP = 1,
	ONLINE_COOP = 2,
}

enum CoopTransportKind {
	RELAY_ROOM_CODE = 0,
	DIRECT_IP = 1,
	WEBSOCKET_RELAY = 2,
}

var mode: CoopPlayMode = CoopPlayMode.SOLO
var transport: CoopTransportKind = CoopTransportKind.DIRECT_IP
var is_host: bool = false
var coop_endless: bool = false
var target_ip: String = "127.0.0.1"
var target_port: int = 7777
var relay_url: String = ""
var room_code: String = ""
var run_seed: int = 11337

var is_coop: bool:
	get: return mode != CoopPlayMode.SOLO

var is_local_coop: bool:
	get: return mode == CoopPlayMode.LOCAL_COOP

var is_online_coop: bool:
	get: return mode == CoopPlayMode.ONLINE_COOP

func reset_to_solo() -> void:
	mode = CoopPlayMode.SOLO
	is_host = false
	coop_endless = false
	room_code = ""
