extends SceneTree

## Headless unit & integration test suite for RushHour Godot 4 Reboot (14 tests).
## Run: godot --headless --path godot --script res://tests/kitchen_state_test.gd

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	_test_cut_board_processing()
	_test_pan_processing()
	_test_salmon_multi_tool_branching()
	_test_invalid_tool_rejected()
	_test_plate_and_serve_2_item_egg_toast()
	_test_plate_and_serve_3_item_fish_sandwich()
	_test_wrong_plate_serve_rejected()
	_test_trash_item_and_clear_plate()
	_test_atomic_player_transfer()
	_test_order_expiration_penalty()
	_test_command_protocol_json_roundtrip()
	_test_local_transport_coop_pipeline()
	_test_snapshot_export_and_resync()
	_test_player_disconnect_releases_item()

	print("RUSHHOUR_TESTS passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: ", msg)


func _new_state(level: int = 1) -> KitchenState:
	var s := KitchenState.new()
	s.start_level(level, 42)
	return s


func _test_cut_board_processing() -> void:
	var s := _new_state(1)
	var id := s.spawn_item(&"mushroom", 0, true)
	var res := s.apply_command(CommandProtocol.drop_on(0, id, &"cut_board_1"))
	_assert(bool(res["ok"]), "Mushroom should drop onto cut_board_1")
	s.tick(2.0)
	_assert(s.items[id]["data_id"] == &"mushroom_slide", "Mushroom should become mushroom_slide after cutting")


func _test_pan_processing() -> void:
	var s := _new_state(1)
	var id := s.spawn_item(&"egg", 0, true)
	var res := s.apply_command(CommandProtocol.drop_on(0, id, &"pan_1"))
	_assert(bool(res["ok"]), "Egg should drop onto pan_1")
	s.tick(2.5)
	_assert(s.items[id]["data_id"] == &"egg_star", "Egg should become egg_star after frying")


func _test_salmon_multi_tool_branching() -> void:
	var s := _new_state(2)
	var cut_salmon := s.spawn_item(&"salmon", 0, true)
	s.apply_command(CommandProtocol.drop_on(0, cut_salmon, &"cut_board_1"))
	var pan_salmon := s.spawn_item(&"salmon", 0, true)
	s.apply_command(CommandProtocol.drop_on(0, pan_salmon, &"pan_1"))
	s.tick(3.0)
	_assert(s.items[cut_salmon]["data_id"] == &"salmon_slide", "Salmon on CutBoard -> salmon_slide")
	_assert(s.items[pan_salmon]["data_id"] == &"fried_salmon", "Salmon on Pan -> fried_salmon")


func _test_invalid_tool_rejected() -> void:
	var s := _new_state(1)
	var id := s.spawn_item(&"bread", 0, true)
	var res := s.apply_command(CommandProtocol.drop_on(0, id, &"cut_board_1"))
	_assert(not bool(res["ok"]) and res["reason"] == "incompatible_tool", "Bread on CutBoard must be rejected")


func _test_plate_and_serve_2_item_egg_toast() -> void:
	var s := _new_state(3)
	s.spawn_order(&"egg_toast")

	var bread_id := s.spawn_item(&"bread", 0, true)
	s.apply_command(CommandProtocol.drop_on(0, bread_id, &"pan_1"))
	s.tick(2.0)
	s.apply_command(CommandProtocol.pick_up(0, bread_id))
	s.apply_command(CommandProtocol.drop_on(0, bread_id, &"plate_1"))

	var egg_id := s.spawn_item(&"egg", 0, true)
	s.apply_command(CommandProtocol.drop_on(0, egg_id, &"pan_1"))
	s.tick(2.5)
	s.apply_command(CommandProtocol.pick_up(0, egg_id))
	s.apply_command(CommandProtocol.drop_on(0, egg_id, &"plate_1"))

	var serve_res := s.apply_command(CommandProtocol.serve_order(0, &"plate_1"))
	_assert(bool(serve_res["ok"]) and s.score >= 150, "Egg Toast order should serve and award >= 150 score")
	_assert(s.stations[&"plate_1"]["plate_contents"].is_empty(), "Plate should clear after serving")


func _test_plate_and_serve_3_item_fish_sandwich() -> void:
	var s := _new_state(6)
	s.spawn_order(&"fish_sandwich")

	var bread_id := s.spawn_item(&"bread", 0, true)
	s.apply_command(CommandProtocol.drop_on(0, bread_id, &"pan_1"))
	var tomato_id := s.spawn_item(&"tomato", 0, true)
	s.apply_command(CommandProtocol.drop_on(0, tomato_id, &"cut_board_1"))
	s.tick(2.0)

	s.apply_command(CommandProtocol.pick_up(0, bread_id))
	s.apply_command(CommandProtocol.drop_on(0, bread_id, &"plate_1"))
	s.apply_command(CommandProtocol.pick_up(0, tomato_id))
	s.apply_command(CommandProtocol.drop_on(0, tomato_id, &"plate_1"))

	var salmon_id := s.spawn_item(&"salmon", 0, true)
	s.apply_command(CommandProtocol.drop_on(0, salmon_id, &"pan_1"))
	s.tick(3.0)
	s.apply_command(CommandProtocol.pick_up(0, salmon_id))
	s.apply_command(CommandProtocol.drop_on(0, salmon_id, &"plate_1"))

	var serve_res := s.apply_command(CommandProtocol.serve_order(0, &"plate_1"))
	_assert(bool(serve_res["ok"]) and s.served_count == 1, "Fish Sandwich 3-item order should serve cleanly")


func _test_wrong_plate_serve_rejected() -> void:
	var s := _new_state(1)
	s.spawn_order(&"fried_egg")
	var rice_id := s.spawn_item(&"rice", 0, true)
	s.apply_command(CommandProtocol.drop_on(0, rice_id, &"plate_1"))
	var serve_res := s.apply_command(CommandProtocol.serve_order(0, &"plate_1"))
	_assert(not bool(serve_res["ok"]) and serve_res["reason"] == "no_matching_order", "Mismatched plate must not serve")


func _test_trash_item_and_clear_plate() -> void:
	var s := _new_state(1)
	var rice_id := s.spawn_item(&"rice", 0, true)
	s.apply_command(CommandProtocol.drop_on(0, rice_id, &"plate_1"))
	s.apply_command(CommandProtocol.make_command(
		CommandProtocol.CommandType.TRASH_ITEM, 0, {"station_id": &"plate_1"}
	))
	_assert(s.stations[&"plate_1"]["plate_contents"].is_empty(), "Plate should be empty after clear")

	var egg_id := s.spawn_item(&"egg", 0, true)
	s.apply_command(CommandProtocol.trash_item(0, egg_id))
	_assert(s.get_held_item_id(0) == -1 and not s.items.has(egg_id), "Trashed held item should be removed")


func _test_atomic_player_transfer() -> void:
	var s := _new_state(1)
	var id := s.spawn_item(&"tomato", 0, true)
	var res := s.apply_command(CommandProtocol.transfer_item(0, id, 1))
	_assert(bool(res["ok"]), "Transfer to player 1 should succeed")
	_assert(s.get_held_item_id(0) == -1 and s.get_held_item_id(1) == id, "Ownership should move atomically from P0 to P1")


func _test_order_expiration_penalty() -> void:
	var s := _new_state(1)
	s.score = 100
	s.spawn_order(&"fried_egg")
	s.tick(40.0)
	_assert(s.missed_count == 1 and s.score == 70, "Expired order should increment missed_count and deduct 30 score")


func _test_command_protocol_json_roundtrip() -> void:
	var original := CommandProtocol.drop_on(1, 7, &"cut_board_1")
	var raw := CommandProtocol.serialize(original)
	var decoded := CommandProtocol.deserialize(raw)
	_assert(decoded["type"] == int(CommandProtocol.CommandType.DROP_ON), "Decoded type must remain DROP_ON")
	_assert(decoded["player_id"] == 1, "Decoded player_id must be int 1")
	_assert(decoded["payload"]["item_id"] == 7, "Decoded item_id must be int 7")
	_assert(decoded["payload"]["station_id"] == &"cut_board_1", "Decoded station_id must be StringName")


func _test_local_transport_coop_pipeline() -> void:
	var s := _new_state(1)
	var t := LocalTransport.new()
	t.command_received.connect(func(cmd: Dictionary): s.apply_command(cmd))
	t.connect_session("", "TEST")
	t.send_command(CommandProtocol.make_command(CommandProtocol.CommandType.SPAWN_ITEM, 0, {"data_id": &"salmon"}))
	var item_id := s.get_held_item_id(0)
	t.send_command(CommandProtocol.transfer_item(0, item_id, 1))
	_assert(s.get_held_item_id(0) == -1 and s.get_held_item_id(1) == item_id, "LocalTransport should relay transfer cleanly")
	t.free()


func _test_snapshot_export_and_resync() -> void:
	var host := _new_state(3)
	host.score = 320
	host.spawn_order(&"egg_toast")
	var rice_id := host.spawn_item(&"rice", 0, true)
	host.apply_command(CommandProtocol.drop_on(0, rice_id, &"plate_1"))
	var snap_json := JSON.stringify(host.export_snapshot())

	var client := KitchenState.new()
	client.apply_snapshot(JSON.parse_string(snap_json))
	_assert(client.score == 320 and client.level_number == 3, "Snapshot should restore score and level")
	_assert(client.stations[&"plate_1"]["plate_contents"].size() == 1, "Snapshot should restore plate contents")


func _test_player_disconnect_releases_item() -> void:
	var s := _new_state(1)
	var id := s.spawn_item(&"egg", 1, true)
	s.handle_player_disconnect(1)
	_assert(s.get_held_item_id(1) == -1 and s.items[id]["held_by"] == -1, "Disconnected player item should be released")
