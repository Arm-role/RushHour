class_name WebSocketTransport
extends TransportBase

## Godot 4 WebSocketPeer client transport (works on HTML5 Web Export & Desktop).
## Connects to server/relay_server.mjs using a Room Code.

var _ws := WebSocketPeer.new()
var _connected_emitted: bool = false
var _room_code: String = ""
var _active: bool = false


func connect_session(url: String = "ws://localhost:8765", room_code: String = "RUSH") -> void:
	is_online = true
	_room_code = room_code.strip_edges().to_upper()
	if _room_code.is_empty():
		_room_code = "RUSH"
	var clean_url := url.strip_edges()
	var sep := "&" if clean_url.contains("?") else "?"
	var full_url := "%s%sroom=%s" % [clean_url, sep, _room_code]
	var err := _ws.connect_to_url(full_url)
	if err != OK:
		disconnected.emit("connect_failed_%d" % err)
		return
	_connected_emitted = false
	_active = true


func disconnect_session() -> void:
	_active = false
	if _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.close(1000, "client_leave")


func send_command(cmd: Dictionary) -> void:
	if _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	_ws.send_text(CommandProtocol.serialize(cmd))


func _process(_delta: float) -> void:
	if not _active:
		return
	_ws.poll()
	var st := _ws.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN:
		while _ws.get_available_packet_count() > 0:
			var text := _ws.get_packet().get_string_from_utf8()
			_handle_packet(text)
	elif st == WebSocketPeer.STATE_CLOSED:
		_active = false
		disconnected.emit("connection_closed")


func _handle_packet(text: String) -> void:
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		return
	var msg: Dictionary = parsed
	var kind := String(msg.get("kind", ""))
	match kind:
		"welcome":
			local_player_id = int(msg.get("player_id", 0))
			_connected_emitted = true
			connected.emit(local_player_id, String(msg.get("room", _room_code)))
			_emit_peers(msg.get("peers", [local_player_id]))
		"peers":
			_emit_peers(msg.get("peers", []))
		"cmd":
			var cmd := CommandProtocol.deserialize(text)
			if not cmd.is_empty():
				command_received.emit(cmd)


func _emit_peers(raw_peers: Variant) -> void:
	var ids: Array[int] = []
	if raw_peers is Array:
		for p in raw_peers:
			ids.append(int(p))
	peer_updated.emit(ids)
