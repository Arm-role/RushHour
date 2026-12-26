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
		"type": type,
		"player_id": player_id,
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

static func serve_order(player_id: int, plate_instance_id: int, order_id: int) -> Dictionary:
	return make_command(CommandType.SERVE_ORDER, player_id, {
		"plate_id": plate_instance_id,
		"order_id": order_id,
	})

static func trash_item(player_id: int, item_instance_id: int) -> Dictionary:
	return make_command(CommandType.TRASH_ITEM, player_id, {
		"item_id": item_instance_id,
	})
