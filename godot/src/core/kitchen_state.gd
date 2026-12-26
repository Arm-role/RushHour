class_name KitchenState
extends RefCounted

## Pure simulation state for RushHour (Single Source of Truth).
## No SceneTree / Node / Network dependencies so it can be unit-tested headlessly
## and synchronized cleanly over any multiplayer transport.

signal state_changed(event_name: StringName, details: Dictionary)

var next_item_id: int = 1
var score: int = 0
var time_remaining: float = 180.0

## Active items keyed by int instance_id -> Dictionary
var items: Dictionary = {}
## Active customer orders keyed by int order_id -> Dictionary
var orders: Dictionary = {}
## Station slots keyed by StringName station_id -> int item_id (-1 if empty)
var stations: Dictionary = {}


func reset(level_duration: float = 180.0) -> void:
	next_item_id = 1
	score = 0
	time_remaining = level_duration
	items.clear()
	orders.clear()
	stations.clear()
	state_changed.emit(&"reset", {"time_remaining": time_remaining})


func spawn_item(data_id: StringName, owner_player_id: int = 0) -> int:
	var id := next_item_id
	next_item_id += 1
	items[id] = {
		"id": id,
		"data_id": data_id,
		"owner_player_id": owner_player_id,
		"held_by": -1,
		"station_id": &"",
		"state": &"raw",
		"progress": 0.0,
		"contents": [], # Used when item is a Plate
	}
	state_changed.emit(&"item_spawned", items[id])
	return id


func apply_command(cmd: Dictionary) -> Dictionary:
	var cmd_type: int = cmd.get("type", -1)
	var player_id: int = cmd.get("player_id", 0)
	var payload: Dictionary = cmd.get("payload", {})

	match cmd_type:
		CommandProtocol.CommandType.PICK_UP:
			return _handle_pick_up(player_id, int(payload.get("item_id", -1)))
		CommandProtocol.CommandType.DROP_ON:
			return _handle_drop_on(player_id, int(payload.get("item_id", -1)), StringName(payload.get("station_id", "")))
		CommandProtocol.CommandType.TRANSFER_ITEM:
			return _handle_transfer(player_id, int(payload.get("item_id", -1)), int(payload.get("target_player_id", -1)))
		CommandProtocol.CommandType.TRASH_ITEM:
			return _handle_trash(player_id, int(payload.get("item_id", -1)))
		_:
			return {"ok": false, "reason": "unhandled_command"}


func _handle_pick_up(player_id: int, item_id: int) -> Dictionary:
	if not items.has(item_id):
		return {"ok": false, "reason": "item_not_found"}
	var item: Dictionary = items[item_id]
	if item["held_by"] != -1 and item["held_by"] != player_id:
		return {"ok": false, "reason": "already_held"}
	var old_station: StringName = item["station_id"]
	if old_station != &"" and stations.get(old_station, -1) == item_id:
		stations[old_station] = -1
	item["station_id"] = &""
	item["held_by"] = player_id
	state_changed.emit(&"item_picked_up", {"item_id": item_id, "player_id": player_id})
	return {"ok": true}


func _handle_drop_on(player_id: int, item_id: int, station_id: StringName) -> Dictionary:
	if not items.has(item_id):
		return {"ok": false, "reason": "item_not_found"}
	var item: Dictionary = items[item_id]
	if item["held_by"] != player_id:
		return {"ok": false, "reason": "not_holding_item"}
	if stations.get(station_id, -1) != -1:
		return {"ok": false, "reason": "station_occupied"}
	item["held_by"] = -1
	item["station_id"] = station_id
	stations[station_id] = item_id
	state_changed.emit(&"item_dropped", {"item_id": item_id, "station_id": station_id})
	return {"ok": true}


func _handle_transfer(player_id: int, item_id: int, target_player_id: int) -> Dictionary:
	if not items.has(item_id):
		return {"ok": false, "reason": "item_not_found"}
	var item: Dictionary = items[item_id]
	item["held_by"] = -1
	item["station_id"] = &""
	item["owner_player_id"] = target_player_id
	state_changed.emit(&"item_transferred", {
		"item_id": item_id,
		"from_player_id": player_id,
		"to_player_id": target_player_id,
	})
	return {"ok": true}


func _handle_trash(_player_id: int, item_id: int) -> Dictionary:
	if not items.has(item_id):
		return {"ok": false, "reason": "item_not_found"}
	var item: Dictionary = items[item_id]
	var old_station: StringName = item["station_id"]
	if old_station != &"" and stations.get(old_station, -1) == item_id:
		stations[old_station] = -1
	items.erase(item_id)
	state_changed.emit(&"item_trashed", {"item_id": item_id})
	return {"ok": true}
