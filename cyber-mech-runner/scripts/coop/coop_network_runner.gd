class_name CoopNetworkRunner
extends Node

const GAME_PORT := 7777
const WS_PORT := 7778
const DISCOVERY_PORT := 47778
const BEACON_INTERVAL := 0.75

signal status_changed(msg: String)
signal peer_connected_changed(count: int)
signal lan_host_discovered(ip: String, host_name: String)
signal match_started(seed_val: int, endless_coop: bool)

var _peer: MultiplayerPeer = null
var _ws_relay: WebSocketPeer = null
var _using_relay_room: bool = false
var _relay_peers: int = 0
var _udp_tx: PacketPeerUDP
var _udp_rx: PacketPeerUDP
var _beacon_timer: float = 0.0
var _sync_timer: float = 0.0
var _is_hosting: bool = false
var _is_client: bool = false
var _using_websocket: bool = false
var _prev_client_jump: bool = false
var _prev_client_dash: bool = false
var discovered_lan_ip: String = ""
var discovered_lan_name: String = ""

var coop_manager: CoopManager = null
var game_manager: Node = null

func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)

func start_lan_discovery_listen() -> void:
	if OS.has_feature("web"):
		return
	if _udp_rx == null:
		_udp_rx = PacketPeerUDP.new()
		_udp_rx.bind(DISCOVERY_PORT)

func host_lan(port: int = GAME_PORT) -> bool:
	if OS.has_feature("web"):
		status_changed.emit("WEB BROWSERS USE WEBSOCKET RELAY — ENTER WS:// URL TO JOIN")
		return false
	stop_network()
	var enet := ENetMultiplayerPeer.new()
	var err := enet.create_server(port, 1)
	if err != OK:
		status_changed.emit("HOST FAILED (PORT %d IN USE)" % port)
		return false
	_peer = enet
	multiplayer.multiplayer_peer = _peer
	_is_hosting = true
	_using_websocket = false
	CoopSessionConfig.mode = CoopSessionConfig.CoopPlayMode.ONLINE_COOP
	CoopSessionConfig.transport = CoopSessionConfig.CoopTransportKind.DIRECT_IP
	CoopSessionConfig.is_host = true
	CoopSessionConfig.target_port = port

	_udp_tx = PacketPeerUDP.new()
	_udp_tx.set_broadcast_enabled(true)
	_udp_tx.set_dest_address("255.255.255.255", DISCOVERY_PORT)
	status_changed.emit("HOSTING LAN ON PORT %d (1/2 READY)" % port)
	peer_connected_changed.emit(1)
	return true

func join_lan(ip: String, port: int = GAME_PORT) -> bool:
	if ip.begins_with("ws://") or ip.begins_with("wss://"):
		return join_websocket(ip)
	if OS.has_feature("web"):
		status_changed.emit("WEB EXPORT REQUIRES WS:// OR WSS:// WEBSOCKET URL")
		return false
	stop_network()
	var enet := ENetMultiplayerPeer.new()
	var err := enet.create_client(ip, port)
	if err != OK:
		status_changed.emit("CONNECT FAILED TO %s:%d" % [ip, port])
		return false
	_peer = enet
	multiplayer.multiplayer_peer = _peer
	_is_client = true
	_using_websocket = false
	CoopSessionConfig.mode = CoopSessionConfig.CoopPlayMode.ONLINE_COOP
	CoopSessionConfig.transport = CoopSessionConfig.CoopTransportKind.DIRECT_IP
	CoopSessionConfig.is_host = false
	CoopSessionConfig.target_ip = ip
	CoopSessionConfig.target_port = port
	status_changed.emit("CONNECTING TO %s:%d..." % [ip, port])
	return true

func host_websocket(port: int = WS_PORT) -> bool:
	if OS.has_feature("web"):
		status_changed.emit("BROWSER CANNOT LISTEN DIRECTLY — JOIN VIA RELAY URL")
		return false
	stop_network()
	var ws := WebSocketMultiplayerPeer.new()
	var err := ws.create_server(port)
	if err != OK:
		status_changed.emit("WS HOST FAILED (PORT %d)" % port)
		return false
	_peer = ws
	multiplayer.multiplayer_peer = _peer
	_is_hosting = true
	_using_websocket = true
	CoopSessionConfig.mode = CoopSessionConfig.CoopPlayMode.ONLINE_COOP
	CoopSessionConfig.transport = CoopSessionConfig.CoopTransportKind.WEBSOCKET_RELAY
	CoopSessionConfig.is_host = true
	CoopSessionConfig.target_port = port
	status_changed.emit("HOSTING WEBSOCKET ON PORT %d (1/2 READY)" % port)
	peer_connected_changed.emit(1)
	return true

func _has_ws_room_path(url: String) -> bool:
	var scheme_end := url.find("://")
	var after := url.substr(scheme_end + 3) if scheme_end >= 0 else url
	var slash := after.find("/")
	if slash < 0:
		return false
	var tail := after.substr(slash + 1).strip_edges()
	return tail != ""

func join_websocket(url: String) -> bool:
	var clean_url := url.strip_edges()
	if clean_url == "":
		status_changed.emit("ENTER WS:// OR WSS:// SERVER URL")
		return false
	if not (clean_url.begins_with("ws://") or clean_url.begins_with("wss://")):
		clean_url = "ws://" + clean_url
	if _has_ws_room_path(clean_url):
		return join_ws_relay(clean_url)
	stop_network()
	var ws := WebSocketMultiplayerPeer.new()
	var err := ws.create_client(clean_url)
	if err != OK:
		status_changed.emit("WS CONNECT FAILED: %s" % clean_url)
		return false
	_peer = ws
	multiplayer.multiplayer_peer = _peer
	_is_client = true
	_using_websocket = true
	_using_relay_room = false
	CoopSessionConfig.mode = CoopSessionConfig.CoopPlayMode.ONLINE_COOP
	CoopSessionConfig.transport = CoopSessionConfig.CoopTransportKind.WEBSOCKET_RELAY
	CoopSessionConfig.is_host = false
	CoopSessionConfig.relay_url = clean_url
	status_changed.emit("CONNECTING VIA WEBSOCKET...")
	return true

func join_ws_relay(url: String) -> bool:
	var clean_url := url.strip_edges()
	if clean_url == "":
		status_changed.emit("ENTER WS://HOST:7778/ROOM-NAME URL")
		return false
	if not (clean_url.begins_with("ws://") or clean_url.begins_with("wss://")):
		clean_url = "ws://" + clean_url
	stop_network()
	var wsp := WebSocketPeer.new()
	var err := wsp.connect_to_url(clean_url)
	if err != OK:
		status_changed.emit("WS RELAY CONNECT FAILED")
		return false
	_ws_relay = wsp
	_using_relay_room = true
	_using_websocket = true
	_relay_peers = 0
	CoopSessionConfig.mode = CoopSessionConfig.CoopPlayMode.ONLINE_COOP
	CoopSessionConfig.transport = CoopSessionConfig.CoopTransportKind.WEBSOCKET_RELAY
	CoopSessionConfig.is_host = false
	CoopSessionConfig.relay_url = clean_url
	status_changed.emit("LINKING TO WS RELAY ROOM...")
	return true

func stop_network() -> void:
	if _ws_relay:
		_ws_relay.close()
		_ws_relay = null
	_using_relay_room = false
	_relay_peers = 0
	if _peer:
		_peer.close()
		_peer = null
	multiplayer.multiplayer_peer = null
	_is_hosting = false
	_is_client = false
	_using_websocket = false
	_prev_client_jump = false
	_prev_client_dash = false
	if _udp_tx:
		_udp_tx.close()
		_udp_tx = null

func is_online_host() -> bool:
	return _is_hosting

func is_online_client() -> bool:
	return _is_client

func _send_relay_packet(kind: String, payload: Variant) -> void:
	if _using_relay_room and _ws_relay and _ws_relay.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws_relay.put_packet(var_to_bytes({ "k": kind, "d": payload }))

func launch_online_match_from_host(endless_coop: bool = false) -> void:
	if not _is_hosting:
		return
	var seed_val := randi_range(1000, 999999)
	CoopSessionConfig.run_seed = seed_val
	CoopSessionConfig.coop_endless = endless_coop
	if _using_relay_room:
		_send_relay_packet("launch", { "seed": seed_val, "endless": endless_coop })
	else:
		_rpc_begin_online_run.rpc(seed_val, endless_coop)
	match_started.emit(seed_val, endless_coop)

func request_fusion_from_client() -> void:
	if _is_client:
		if _using_relay_room:
			_send_relay_packet("fus_req", true)
		else:
			_rpc_request_fusion.rpc_id(1)

func broadcast_fusion_state(fused: bool) -> void:
	if _is_hosting:
		if _using_relay_room:
			_send_relay_packet("fus_ev", fused)
		else:
			_rpc_sync_fusion_event.rpc(fused)

func broadcast_bolt_spawn(slot: int, mpos: Vector3, aim_dir: Vector2, spd: float, dmg: int, pierce: bool, sc: float, homing: bool, tint: Color) -> void:
	if _is_hosting:
		if _using_relay_room:
			_send_relay_packet("bolt", [slot, mpos, aim_dir, spd, dmg, pierce, sc, homing, tint])
		else:
			_rpc_sync_bolt.rpc(slot, mpos, aim_dir, spd, dmg, pierce, sc, homing, tint)

func broadcast_end_state(won: bool) -> void:
	if _is_hosting:
		if _using_relay_room:
			_send_relay_packet("end", won)
		else:
			_rpc_sync_end_state.rpc(won)

func _poll_ws_relay() -> void:
	if not _using_relay_room or _ws_relay == null:
		return
	_ws_relay.poll()
	var st := _ws_relay.get_ready_state()
	if st == WebSocketPeer.STATE_CLOSED:
		if _is_hosting or _is_client or _relay_peers > 0:
			status_changed.emit("WS RELAY DISCONNECTED")
			stop_network()
		return
	if st != WebSocketPeer.STATE_OPEN:
		return
	while _ws_relay.get_available_packet_count() > 0:
		var pkt := _ws_relay.get_packet()
		var was_str := _ws_relay.was_string_packet() or (pkt.size() > 0 and pkt[0] == 123)
		if was_str:
			var parsed: Variant = JSON.parse_string(pkt.get_string_from_utf8())
			if parsed is Dictionary:
				var msg: Dictionary = parsed
				var typ := str(msg.get("type", ""))
				var cnt := int(msg.get("peers", 1))
				if typ == "role":
					var role := str(msg.get("role", "client"))
					_is_hosting = (role == "host")
					_is_client = not _is_hosting
					_relay_peers = cnt
					CoopSessionConfig.is_host = _is_hosting
					if _is_hosting:
						status_changed.emit("WS ROOM HOST (%s) %d/2 READY" % [str(msg.get("room", "")), cnt])
					else:
						status_changed.emit("LINKED TO WS ROOM! WAITING FOR HOST LAUNCH...")
					peer_connected_changed.emit(cnt)
				elif typ == "peer_joined":
					_relay_peers = cnt
					status_changed.emit("2/2 SQUAD LINKED IN WS ROOM! READY TO LAUNCH")
					peer_connected_changed.emit(cnt)
				elif typ == "peer_left":
					_relay_peers = cnt
					status_changed.emit("PARTNER LEFT WS ROOM (1/2)")
					peer_connected_changed.emit(cnt)
				elif typ == "error":
					status_changed.emit("WS RELAY ERROR: " + str(msg.get("msg", "")))
					stop_network()
					return
			continue

		var decoded: Variant = bytes_to_var(pkt)
		if decoded is Dictionary:
			var env: Dictionary = decoded
			var k := str(env.get("k", ""))
			var d: Variant = env.get("d", null)
			match k:
				"launch":
					if _is_client and d is Dictionary:
						var ld: Dictionary = d
						_rpc_begin_online_run(int(ld.get("seed", 11337)), bool(ld.get("endless", false)))
				"inp":
					if _is_hosting and d is Array and (d as Array).size() >= 5:
						var arr: Array = d
						_rpc_submit_input(float(arr[0]), bool(arr[1]), bool(arr[2]), bool(arr[3]), arr[4] as Vector2)
				"snap":
					if _is_client and d is Dictionary:
						_rpc_sync_world_state(d as Dictionary)
				"fus_req":
					if _is_hosting and coop_manager:
						coop_manager.try_trigger_fusion()
				"fus_ev":
					if _is_client:
						_rpc_sync_fusion_event(bool(d))
				"bolt":
					if _is_client and d is Array and (d as Array).size() >= 9:
						var ba: Array = d
						_rpc_sync_bolt(int(ba[0]), ba[1] as Vector3, ba[2] as Vector2, float(ba[3]), int(ba[4]), bool(ba[5]), float(ba[6]), bool(ba[7]), ba[8] as Color)
				"end":
					if _is_client:
						_rpc_sync_end_state(bool(d))

func _process(delta: float) -> void:
	_poll_ws_relay()
	# Host LAN discovery beacon (Native only)
	if _is_hosting and not _using_websocket and _udp_tx:
		_beacon_timer += delta
		if _beacon_timer >= BEACON_INTERVAL:
			_beacon_timer = 0.0
			var msg := "MECHARUNNER_LAN|%s|%d" % [OS.get_unique_id().left(8), CoopSessionConfig.target_port]
			_udp_tx.put_packet(msg.to_utf8_buffer())

	# Client LAN discovery listener (Native only)
	if _udp_rx and not _is_hosting:
		while _udp_rx.get_available_packet_count() > 0:
			var pkt := _udp_rx.get_packet().get_string_from_utf8()
			if pkt.begins_with("MECHARUNNER_LAN|"):
				var parts := pkt.split("|")
				var rip := _udp_rx.get_packet_ip()
				if rip != "":
					discovered_lan_ip = rip
					discovered_lan_name = parts[1] if parts.size() > 1 else "HOST"
					lan_host_discovered.emit(discovered_lan_ip, discovered_lan_name)

	# 30 Hz authoritative state & input sync
	if (_is_hosting or _is_client) and game_manager and game_manager.has_method("is_running") and game_manager.is_running():
		_sync_timer += delta
		if _sync_timer >= 1.0 / 30.0:
			_sync_timer = 0.0
			if _is_client and coop_manager:
				_send_client_input()
			elif _is_hosting and coop_manager:
				_send_host_snapshot()

func _compute_client_aim(p2: PlayerController) -> Vector2:
	var aim := Vector2(p2.facing_dir if is_instance_valid(p2) else 1.0, 0.0)
	var vp := get_viewport()
	if vp and is_instance_valid(p2):
		var cam := vp.get_camera_3d()
		if cam:
			var mpos := vp.get_mouse_position()
			var ro := cam.project_ray_origin(mpos)
			var rd := cam.project_ray_normal(mpos)
			if absf(rd.z) > 0.0001:
				var t := -ro.z / rd.z
				if t > 0.0:
					var mw := ro + rd * t
					var dv := Vector2(mw.x - p2.global_position.x, mw.y - (p2.global_position.y + 0.3))
					if dv.length_squared() > 0.01:
						return dv.normalized()
	return aim

func _send_client_input() -> void:
	var move := (1.0 if InputBindingsConfig.is_key_action_held("p1_right") else 0.0) - (1.0 if InputBindingsConfig.is_key_action_held("p1_left") else 0.0)
	var jh := InputBindingsConfig.is_key_action_held("p1_jump")
	var fire := InputBindingsConfig.is_key_action_held("p1_fire") or InputBindingsConfig.is_mouse_action_held("p1_fire", false)
	var dash_held := InputBindingsConfig.is_key_action_held("p1_dash") or InputBindingsConfig.is_mouse_action_held("p1_dash", false)
	var dash_edge := dash_held and not _prev_client_dash
	_prev_client_dash = dash_held
	var aim := _compute_client_aim(coop_manager.player2 if coop_manager else null)
	if InputBindingsConfig.is_key_action_held("p1_aim_down"):
		aim = Vector2(coop_manager.player2.facing_dir if (coop_manager and is_instance_valid(coop_manager.player2)) else 1.0, -0.45).normalized()
	if _using_relay_room:
		_send_relay_packet("inp", [move, jh, fire, dash_edge, aim])
	else:
		_rpc_submit_input.rpc_id(1, move, jh, fire, dash_edge, aim)

func _pack_player_dict(p: PlayerController) -> Dictionary:
	if not is_instance_valid(p):
		return {}
	return {
		"pos": p.global_position,
		"vel": p.velocity,
		"fac": p.facing_dir,
		"stg": p.evolution_stage,
		"shd": p.has_energy_shield,
		"amo": p.ammo,
		"dwn": p.is_downed,
		"ded": p.is_dead,
	}

func _send_host_snapshot() -> void:
	if not is_instance_valid(coop_manager.player1) or not is_instance_valid(coop_manager.player2):
		return
	var lvl: EndlessLevelGenerator = game_manager.get("_level_gen") if game_manager else null
	var boss: Node = lvl.active_boss if lvl else null
	var boss_snap := {}
	if is_instance_valid(boss) and boss is Node3D:
		boss_snap = {
			"pos": (boss as Node3D).global_position,
			"hp": int(boss.get("hp")),
			"mhp": int(boss.get("max_hp")),
			"vis": bool(boss.get("is_hud_visible")),
			"ttl": str(boss.get("boss_title")),
		}
	var comb_snap := {}
	if coop_manager.is_fused and is_instance_valid(coop_manager.active_combiner):
		var c := coop_manager.active_combiner
		comb_snap = {
			"pos": c.global_position,
			"vel": c.velocity,
			"fac": c._facing,
			"tl": c._time_left,
		}
	var snap := {
		"p1": _pack_player_dict(coop_manager.player1),
		"p2": _pack_player_dict(coop_manager.player2),
		"fus": coop_manager.fusion_charge,
		"fusd": coop_manager.is_fused,
		"ft": coop_manager.fusion_time_left,
		"comb": comb_snap,
		"sc": int(game_manager.get("score")) if game_manager else 0,
		"cn": int(game_manager.get("coins")) if game_manager else 0,
		"dm": int(game_manager.get("distance_meters")) if game_manager else 0,
		"ph": int(game_manager.get("current_phase")) if game_manager else 1,
		"tt": int(game_manager.get("threat_tier")) if game_manager else 1,
		"boss": boss_snap,
	}
	if _using_relay_room:
		_send_relay_packet("snap", snap)
	else:
		_rpc_sync_world_state.rpc(snap)

@rpc("any_peer", "call_remote", "unreliable_ordered")
func _rpc_submit_input(move: float, jh: bool, fire: bool, dash_edge: bool, aim_dir: Vector2) -> void:
	if not _is_hosting or coop_manager == null or not is_instance_valid(coop_manager.player2):
		return
	var p2 := coop_manager.player2
	p2.net_move_x = move
	if jh and not p2.net_jump_held:
		p2.net_jump_queued = true
	p2.net_jump_held = jh
	p2.net_fire_held = fire
	if dash_edge:
		p2.net_dash_queued = true
	if aim_dir.length_squared() > 0.01:
		p2.net_aim_dir = aim_dir.normalized()

@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_sync_world_state(snap: Dictionary) -> void:
	if _is_hosting or coop_manager == null:
		return
	var p1d: Dictionary = snap.get("p1", {})
	if not p1d.is_empty() and is_instance_valid(coop_manager.player1):
		coop_manager.player1.apply_network_snapshot(
			p1d["pos"], p1d["vel"], float(p1d["fac"]), int(p1d["stg"]),
			bool(p1d["shd"]), int(p1d["amo"]), bool(p1d["dwn"]), bool(p1d["ded"])
		)
	var p2d: Dictionary = snap.get("p2", {})
	if not p2d.is_empty() and is_instance_valid(coop_manager.player2):
		coop_manager.player2.apply_network_snapshot(
			p2d["pos"], p2d["vel"], float(p2d["fac"]), int(p2d["stg"]),
			bool(p2d["shd"]), int(p2d["amo"]), bool(p2d["dwn"]), bool(p2d["ded"])
		)
	coop_manager.fusion_charge = float(snap.get("fus", 0.0))
	coop_manager.fusion_time_left = float(snap.get("ft", 0.0))
	var host_fused := bool(snap.get("fusd", false))
	if host_fused and not coop_manager.is_fused:
		coop_manager.fusion_charge = CoopManager.MAX_FUSION_CHARGE
		coop_manager.try_trigger_fusion()
	elif not host_fused and coop_manager.is_fused:
		coop_manager._end_fusion()
	if coop_manager.is_fused and is_instance_valid(coop_manager.active_combiner):
		var comb: Dictionary = snap.get("comb", {})
		if not comb.is_empty():
			coop_manager.active_combiner.apply_network_snapshot(
				comb["pos"], comb["vel"], float(comb["fac"]), float(comb["tl"])
			)
	if game_manager:
		game_manager.set("score", int(snap.get("sc", 0)))
		game_manager.set("coins", int(snap.get("cn", 0)))
		game_manager.set("distance_meters", int(snap.get("dm", 0)))
		var next_ph := int(snap.get("ph", 1))
		if next_ph != int(game_manager.get("current_phase")):
			game_manager.set("current_phase", next_ph)
			var px: Node = game_manager.get("_parallax")
			if px and px.has_method("set_sector_biome"):
				px.call("set_sector_biome", next_ph, false)
		game_manager.set("threat_tier", int(snap.get("tt", 1)))
		var lvl: EndlessLevelGenerator = game_manager.get("_level_gen")
		var boss_snap: Dictionary = snap.get("boss", {})
		if lvl and not boss_snap.is_empty() and is_instance_valid(lvl.active_boss):
			var b := lvl.active_boss
			if b is Node3D:
				(b as Node3D).global_position = (b as Node3D).global_position.lerp(boss_snap["pos"], 0.5)
			b.set("hp", int(boss_snap["hp"]))
			b.set("max_hp", int(boss_snap["mhp"]))
			b.set("is_hud_visible", bool(boss_snap["vis"]))
			b.set("boss_title", str(boss_snap["ttl"]))

@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_fusion() -> void:
	if _is_hosting and coop_manager:
		coop_manager.try_trigger_fusion()

@rpc("authority", "call_remote", "reliable")
func _rpc_sync_fusion_event(fused: bool) -> void:
	if _is_hosting or coop_manager == null:
		return
	if fused and not coop_manager.is_fused:
		coop_manager.fusion_charge = CoopManager.MAX_FUSION_CHARGE
		coop_manager.try_trigger_fusion()
	elif not fused and coop_manager.is_fused:
		coop_manager._end_fusion()

@rpc("authority", "call_remote", "reliable")
func _rpc_sync_bolt(slot: int, mpos: Vector3, aim_dir: Vector2, spd: float, dmg: int, pierce: bool, sc: float, homing: bool, tint: Color) -> void:
	if _is_hosting or game_manager == null:
		return
	if game_manager.has_method("_spawn_player_bolt_local"):
		game_manager.call("_spawn_player_bolt_local", mpos, aim_dir, slot, spd, dmg, pierce, sc, homing, tint)

@rpc("authority", "call_remote", "reliable")
func _rpc_sync_end_state(won: bool) -> void:
	if _is_hosting or game_manager == null:
		return
	if won and game_manager.has_method("win"):
		game_manager.call("win")
	elif not won and game_manager.has_method("lose"):
		game_manager.call("lose")

@rpc("authority", "call_remote", "reliable")
func _rpc_begin_online_run(seed_val: int, endless_coop: bool) -> void:
	CoopSessionConfig.run_seed = seed_val
	CoopSessionConfig.coop_endless = endless_coop
	match_started.emit(seed_val, endless_coop)

func _on_peer_connected(_id: int) -> void:
	if _is_hosting:
		status_changed.emit("2/2 SQUAD LINKED! READY TO LAUNCH")
		peer_connected_changed.emit(2)

func _on_peer_disconnected(_id: int) -> void:
	if _is_hosting:
		status_changed.emit("PARTNER DISCONNECTED (1/2)")
		peer_connected_changed.emit(1)
	elif _is_client:
		status_changed.emit("DISCONNECTED FROM HOST")
		stop_network()

func _on_connected_to_server() -> void:
	status_changed.emit("LINKED TO HOST! WAITING FOR LAUNCH...")
	peer_connected_changed.emit(2)

func _on_connection_failed() -> void:
	status_changed.emit("CONNECTION FAILED")
	stop_network()
