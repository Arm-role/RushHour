class_name LocalTransport
extends TransportBase

## Zero-latency loopback transport for Offline Solo and Local 2P Co-op.

var peer_ids: Array[int] = [0]


func connect_session(_url: String = "", room_code: String = "LOCAL") -> void:
	is_online = false
	local_player_id = 0
	connected.emit(local_player_id, room_code)
	peer_updated.emit(peer_ids)


func send_command(cmd: Dictionary) -> void:
	command_received.emit(cmd)
