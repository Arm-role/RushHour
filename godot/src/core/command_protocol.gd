class_name CommandProtocol
extends RefCounted

## Transport-agnostic gameplay commands.
## Both Offline single-player and Online Multiplayer (WebSocket / ENet / Steam)
## dispatch these exact command dictionaries into KitchenState.apply_command().

enum CommandType {
	SPAWN_ITEM,
	PICK_UP,
	DROP_ON,
	START_PROCESS,
	TRANSFER_ITEM,
	SERVE_ORDER,
	TRASH_ITEM,
}


static func make_command(type: CommandType, player_id: int, payload: Dictionary = {}) -> Dictionary:
	return {
		"type": int(type),
		"player_id": int(player_id),
		"payload": payload,
	}


static func pick_up(player_id: int, item_instance_id: int) -> Dictionary:
	return make_command(CommandType.PICK_UP, player_id, {
		"item_id": item_instance_id,
	})


static func drop_on(player_id: int, item_instance_id: int, target_station_id: StringName) -> Dictionary:
	return make_command(CommandType.DROP_ON, player_id, {
		"item_id": item_instance_id,
		"station_id": target_station_id,
	})


static func transfer_item(player_id: int, item_instance_id: int, target_player_id: int) -> Dictionary:
	return make_command(CommandType.TRANSFER_ITEM, player_id, {
		"item_id": item_instance_id,
		"target_player_id": target_player_id,
	})


static func serve_order(player_id: int, plate_station_id: StringName) -> Dictionary:
	return make_command(CommandType.SERVE_ORDER, player_id, {
		"station_id": plate_station_id,
	})


static func trash_item(player_id: int, item_instance_id: int) -> Dictionary:
	return make_command(CommandType.TRASH_ITEM, player_id, {
		"item_id": item_instance_id,
	})


static func serialize(cmd: Dictionary) -> String:
	var payload: Dictionary = cmd.get("payload", {})
	var wire_payload: Dictionary = {}
	for k in payload:
		var v: Variant = payload[k]
		if v is StringName:
			wire_payload[k] = String(v)
		else:
			wire_payload[k] = v
	return JSON.stringify({
		"kind": "cmd",
		"type": int(cmd.get("type", -1)),
		"player_id": int(cmd.get("player_id", 0)),
		"payload": wire_payload,
	})


static func deserialize(raw_json: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(raw_json)
	if not (parsed is Dictionary):
		return {}
	var d: Dictionary = parsed
	if String(d.get("kind", "")) != "cmd":
		return {}
	var raw_payload: Dictionary = d.get("payload", {})
	var payload: Dictionary = {}
	for k in raw_payload:
		if k == "station_id" or k == "data_id":
			payload[k] = StringName(String(raw_payload[k]))
		elif k == "item_id" or k == "target_player_id":
			payload[k] = int(raw_payload[k])
		else:
			payload[k] = raw_payload[k]
	return {
		"type": int(d.get("type", -1)),
		"player_id": int(d.get("player_id", 0)),
		"payload": payload,
	}
