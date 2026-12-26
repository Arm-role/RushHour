class_name TransportBase
extends Node

## Pluggable multiplayer transport interface.
## KitchenScene only talks to TransportBase, keeping Offline, Local 2P,
## and Online WebSocket/Steam completely interchangeable.

signal connected(local_player_id: int, room_code: String)
signal disconnected(reason: String)
signal peer_updated(peer_ids: Array[int])
signal command_received(cmd: Dictionary)

var local_player_id: int = 0
var is_online: bool = false


func connect_session(_url: String = "", _room_code: String = "") -> void:
	pass


func disconnect_session() -> void:
	pass


func send_command(_cmd: Dictionary) -> void:
	pass
