class_name PvPSession
extends Node
## Phiên đấu 2 máy qua LAN / Wi-Fi / Hotspot dùng ENetMultiplayerPeer + UDP auto-discovery.
## Không cần máy chủ ngoài. Hỗ trợ cả tự tìm phòng và nhập IP thủ công.

signal rooms_updated(rooms: Array)
signal peer_ready(remote_info: Dictionary)
signal peer_lost(reason: String)
signal status_changed(text: String)
signal match_started(red_info: Dictionary, blue_info: Dictionary, equal_stats: bool)
signal remote_input_state(move_input: Vector2, running: bool, want_block: bool)
signal remote_action(action: String, arg: Variant)
signal snapshot_received(snap: Dictionary)
signal event_received(kind: String, payload: Dictionary)
signal rematch_requested

enum Role { NONE, HOST, CLIENT }

const GAME_PORT := 24567
const DISCOVERY_PORT := 24568
const BEACON_MAGIC := "FL_PVP_V1"
const BEACON_INTERVAL := 0.6
const ROOM_TIMEOUT := 3.2

const CH_RELIABLE := 0
const CH_STATE := 1

var role := Role.NONE
var connected := false
var local_info := {}
var remote_info := {}
var equal_stats := true
var game_port := GAME_PORT
var discovery_port := DISCOVERY_PORT

var _peer: ENetMultiplayerPeer
var _remote_peer_id := -1
var _beacon_tx: PacketPeerUDP
var _beacon_rx: PacketPeerUDP
var _beacon_timer := 0.0
var _rooms := {}          # ip:port -> {ip, port, name, host_name, equal_stats, last_seen}
var _rooms_prune_timer := 0.0
var _connecting := false

func is_active() -> bool:
	return role != Role.NONE

func is_host() -> bool:
	return role == Role.HOST

func is_client() -> bool:
	return role == Role.CLIENT

## Lấy danh sách địa chỉ IP cục bộ dễ đọc (Wi-Fi / Hotspot) để hiển thị cho đối thủ.
static func local_ips() -> Array[String]:
	var out: Array[String] = []
	for addr in IP.get_local_addresses():
		if addr.begins_with("127.") or ":" in addr or addr.begins_with("169.254."):
			continue
		if "." in addr and not (addr in out):
			out.append(addr)
	return out

static func _broadcast_targets() -> Array[String]:
	var out: Array[String] = ["255.255.255.255"]
	for addr in local_ips():
		var parts := addr.split(".")
		if parts.size() == 4:
			var sub := "%s.%s.%s.255" % [parts[0], parts[1], parts[2]]
			if not (sub in out):
				out.append(sub)
	return out

func host(info: Dictionary, p_equal_stats := true, p_port := GAME_PORT, p_enable_discovery := true) -> Error:
	leave(false)
	local_info = info.duplicate(true)
	equal_stats = p_equal_stats
	game_port = p_port
	_peer = ENetMultiplayerPeer.new()
	var err := _peer.create_server(game_port, 1)
	if err != OK:
		_peer = null
		status_changed.emit("Không tạo được phòng (cổng %d đang bận)." % game_port)
		return err
	role = Role.HOST
	connected = false
	_remote_peer_id = -1
	_peer.peer_connected.connect(_on_peer_connected)
	_peer.peer_disconnected.connect(_on_peer_disconnected)
	if p_enable_discovery:
		_beacon_tx = PacketPeerUDP.new()
		_beacon_tx.set_broadcast_enabled(true)
		_beacon_timer = 0.0
	status_changed.emit("Đang chờ đối thủ kết nối...")
	return OK

func start_discovery() -> Error:
	stop_discovery()
	_rooms.clear()
	_beacon_rx = PacketPeerUDP.new()
	var err := _beacon_rx.bind(discovery_port)
	if err != OK:
		_beacon_rx = null
		status_changed.emit("Không thể tự tìm phòng — hãy nhập IP máy chủ.")
		return err
	rooms_updated.emit([])
	return OK

func stop_discovery() -> void:
	if _beacon_rx:
		_beacon_rx.close()
		_beacon_rx = null
	_rooms.clear()

func join(ip: String, info: Dictionary, p_port := GAME_PORT) -> Error:
	var host_ip := ip.strip_edges()
	if host_ip == "":
		status_changed.emit("Hãy nhập địa chỉ IP máy chủ.")
		return ERR_INVALID_PARAMETER
	leave(false)
	local_info = info.duplicate(true)
	game_port = p_port
	_peer = ENetMultiplayerPeer.new()
	var err := _peer.create_client(host_ip, game_port)
	if err != OK:
		_peer = null
		status_changed.emit("Không kết nối được tới %s:%d." % [host_ip, game_port])
		return err
	role = Role.CLIENT
	connected = false
	_connecting = true
	_remote_peer_id = 1
	_peer.peer_connected.connect(_on_peer_connected)
	_peer.peer_disconnected.connect(_on_peer_disconnected)
	status_changed.emit("Đang kết nối tới %s..." % host_ip)
	return OK

func leave(emit_signal := true) -> void:
	var was_connected := connected
	if _peer:
		_peer.close()
		_peer = null
	if _beacon_tx:
		_beacon_tx.close()
		_beacon_tx = null
	stop_discovery()
	role = Role.NONE
	connected = false
	_connecting = false
	_remote_peer_id = -1
	remote_info = {}
	if emit_signal and was_connected:
		peer_lost.emit("Đã thoát phòng.")

func set_equal_stats(on: bool) -> void:
	equal_stats = on
	if is_host() and connected:
		_send_reliable({"t": "cfg", "eq": equal_stats})

func start_match() -> void:
	if not is_host() or not connected:
		return
	var msg := {"t": "start", "r": local_info, "b": remote_info, "eq": equal_stats}
	_send_reliable(msg)
	match_started.emit(local_info, remote_info, equal_stats)

func request_rematch() -> void:
	if is_host() and connected:
		start_match()
	elif is_client() and connected:
		_send_reliable({"t": "rematch"})

func send_input_state(move_input: Vector2, running: bool, want_block: bool) -> void:
	if not is_client() or not connected:
		return
	_send_unreliable({"t": "in", "m": [move_input.x, move_input.y], "r": running, "b": want_block})

func send_action(action: String, arg: Variant = null) -> void:
	if not is_client() or not connected:
		return
	_send_reliable({"t": "act", "a": action, "v": arg})

func send_snapshot(snap: Dictionary) -> void:
	if not is_host() or not connected:
		return
	_send_unreliable({"t": "sn", "d": snap})

func send_event(kind: String, payload: Dictionary) -> void:
	if not is_host() or not connected:
		return
	_send_reliable({"t": "ev", "k": kind, "p": payload})

func _send_reliable(msg: Dictionary) -> void:
	_put(msg, MultiplayerPeer.TRANSFER_MODE_RELIABLE, CH_RELIABLE)

func _send_unreliable(msg: Dictionary) -> void:
	_put(msg, MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED, CH_STATE)

func _put(msg: Dictionary, mode: MultiplayerPeer.TransferMode, channel: int) -> void:
	if not _peer or _remote_peer_id < 0:
		return
	_peer.transfer_mode = mode
	_peer.transfer_channel = channel
	_peer.set_target_peer(_remote_peer_id)
	_peer.put_packet(JSON.stringify(msg).to_utf8_buffer())

func _on_peer_connected(id: int) -> void:
	_remote_peer_id = id
	_connecting = false
	connected = true
	if is_host() and _beacon_tx:
		_beacon_tx.close()
		_beacon_tx = null
	status_changed.emit("Đã kết nối!")
	_send_reliable({"t": "hello", "i": local_info, "eq": equal_stats})

func _on_peer_disconnected(_id: int) -> void:
	var reason := "Đối thủ đã ngắt kết nối."
	leave(false)
	status_changed.emit(reason)
	peer_lost.emit(reason)

func _physics_process(delta: float) -> void:
	poll(delta)

## Gọi thủ công trong test headless nếu không chờ frame vật lý.
func poll(delta: float) -> void:
	if _beacon_tx and is_host() and not connected:
		_beacon_timer -= delta
		if _beacon_timer <= 0.0:
			_beacon_timer = BEACON_INTERVAL
			var beacon := JSON.stringify({
				"m": BEACON_MAGIC,
				"p": game_port,
				"h": str(local_info.get("name", "Chủ phòng")),
				"eq": equal_stats,
			}).to_utf8_buffer()
			for target in _broadcast_targets():
				_beacon_tx.set_dest_address(target, discovery_port)
				_beacon_tx.put_packet(beacon)

	if _beacon_rx:
		var changed := false
		while _beacon_rx.get_available_packet_count() > 0:
			var raw := _beacon_rx.get_packet().get_string_from_utf8()
			var src_ip := _beacon_rx.get_packet_ip()
			var parsed = JSON.parse_string(raw)
			if parsed is Dictionary and str(parsed.get("m", "")) == BEACON_MAGIC:
				var port := int(parsed.get("p", GAME_PORT))
				var key := "%s:%d" % [src_ip, port]
				_rooms[key] = {
					"ip": src_ip,
					"port": port,
					"host_name": str(parsed.get("h", "Chủ phòng")),
					"equal_stats": bool(parsed.get("eq", true)),
					"last_seen": Time.get_ticks_msec() / 1000.0,
				}
				changed = true
		_rooms_prune_timer += delta
		if _rooms_prune_timer >= 1.0:
			_rooms_prune_timer = 0.0
			var now := Time.get_ticks_msec() / 1000.0
			for k in _rooms.keys():
				if now - float(_rooms[k].last_seen) > ROOM_TIMEOUT:
					_rooms.erase(k)
					changed = true
		if changed:
			rooms_updated.emit(_rooms.values())

	if not _peer:
		return
	_peer.poll()
	if _connecting and _peer.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
		var msg := "Không kết nối được tới phòng."
		leave(false)
		status_changed.emit(msg)
		peer_lost.emit(msg)
		return
	while _peer and _peer.get_available_packet_count() > 0:
		var raw := _peer.get_packet().get_string_from_utf8()
		var parsed = JSON.parse_string(raw)
		if parsed is Dictionary:
			_handle_packet(parsed)

func _handle_packet(msg: Dictionary) -> void:
	match str(msg.get("t", "")):
		"hello":
			remote_info = msg.get("i", {})
			if is_client() and msg.has("eq"):
				equal_stats = bool(msg.eq)
			peer_ready.emit(remote_info)
		"cfg":
			equal_stats = bool(msg.get("eq", true))
			peer_ready.emit(remote_info)
		"start":
			match_started.emit(msg.get("r", {}), msg.get("b", {}), bool(msg.get("eq", true)))
		"in":
			var m: Array = msg.get("m", [0.0, 0.0])
			remote_input_state.emit(Vector2(float(m[0]), float(m[1])), bool(msg.get("r", false)), bool(msg.get("b", false)))
		"act":
			remote_action.emit(str(msg.get("a", "")), msg.get("v"))
		"sn":
			snapshot_received.emit(msg.get("d", {}))
		"ev":
			event_received.emit(str(msg.get("k", "")), msg.get("p", {}))
		"rematch":
			rematch_requested.emit()

func _exit_tree() -> void:
	leave(false)
