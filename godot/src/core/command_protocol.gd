class_name CommandProtocol
extends RefCounted

## Transport-agnostic gameplay commands matching original RushHour FixCodeLayer interactions:
## - ACTIVATE_ORDER  (HoldOrder -> OrderState_AwaitingActivation -> OrderState_SpawnPlate)
## - DROP_FOOD_TOOL  (FoodOverTool -> RepetitiveAction_Work / TimeCooking_Work)
## - TOOL_ACTION     (RepetitiveAction_Work.OnRecieveExternalInput -> click CutBoard 5x)
## - TOOL_CANCEL     (IWorkStation.OnCancel -> eject raw item back onto table)
## - DROP_FOOD_PLATE (FoodOverWare -> add matching ingredient to Order's LinkedPlate)
## - SERVE_PLATE_ORDER (WareOverOrder -> drag LinkedPlate onto its matching Order)
## - TRASH_ITEM      (FoodOverTrash / WareOverTrash)
## - ARROW_TRANSFER  (FoodOverArrowL / FoodOverArrowR -> launch food to left/right player)

enum CommandType {
	ACTIVATE_ORDER,
	DROP_FOOD_TOOL,
	TOOL_ACTION,
	TOOL_CANCEL,
	DROP_FOOD_PLATE,
	SERVE_PLATE_ORDER,
	TRASH_ITEM,
	ARROW_TRANSFER,
}


static func make_command(type: CommandType, player_id: int, payload: Dictionary = {}) -> Dictionary:
	return {
		"type": int(type),
		"player_id": int(player_id),
		"payload": payload,
	}


static func activate_order(player_id: int, order_id: int) -> Dictionary:
	return make_command(CommandType.ACTIVATE_ORDER, player_id, {"order_id": order_id})


static func drop_food_on_tool(player_id: int, item_id: int, station_id: StringName) -> Dictionary:
	return make_command(CommandType.DROP_FOOD_TOOL, player_id, {"item_id": item_id, "station_id": station_id})


static func tool_action(player_id: int, station_id: StringName) -> Dictionary:
	return make_command(CommandType.TOOL_ACTION, player_id, {"station_id": station_id})


static func tool_cancel(player_id: int, station_id: StringName) -> Dictionary:
	return make_command(CommandType.TOOL_CANCEL, player_id, {"station_id": station_id})


static func drop_food_on_plate(player_id: int, item_id: int, plate_id: int) -> Dictionary:
	return make_command(CommandType.DROP_FOOD_PLATE, player_id, {"item_id": item_id, "plate_id": plate_id})


static func serve_plate_on_order(player_id: int, plate_id: int, order_id: int) -> Dictionary:
	return make_command(CommandType.SERVE_PLATE_ORDER, player_id, {"plate_id": plate_id, "order_id": order_id})


static func trash_item(player_id: int, item_id: int = -1, plate_id: int = -1) -> Dictionary:
	return make_command(CommandType.TRASH_ITEM, player_id, {"item_id": item_id, "plate_id": plate_id})


static func arrow_transfer(player_id: int, item_id: int, direction: int, target_player_id: int) -> Dictionary:
	return make_command(CommandType.ARROW_TRANSFER, player_id, {
		"item_id": item_id,
		"direction": direction, # 0 = Left (FoodOverArrowL), 1 = Right (FoodOverArrowR)
		"target_player_id": target_player_id,
	})


static func serialize(cmd: Dictionary) -> String:
	var payload: Dictionary = cmd.get("payload", {})
	var wire: Dictionary = {}
	for k in payload:
		wire[k] = String(payload[k]) if payload[k] is StringName else payload[k]
	return JSON.stringify({
		"kind": "cmd",
		"type": int(cmd.get("type", -1)),
		"player_id": int(cmd.get("player_id", 0)),
		"payload": wire,
	})


static func deserialize(raw_json: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(raw_json)
	if not (parsed is Dictionary) or String(parsed.get("kind", "")) != "cmd":
		return {}
	var raw_p: Dictionary = parsed.get("payload", {})
	var payload: Dictionary = {}
	for k in raw_p:
		if k == "station_id":
			payload[k] = StringName(String(raw_p[k]))
		elif k in ["item_id", "order_id", "plate_id", "direction", "target_player_id"]:
			payload[k] = int(raw_p[k])
		else:
			payload[k] = raw_p[k]
	return {
		"type": int(parsed.get("type", -1)),
		"player_id": int(parsed.get("player_id", 0)),
		"payload": payload,
	}
