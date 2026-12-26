extends Control

## Playable Kitchen Scene supporting Solo Offline, Local 2P Co-op (ArrowTransport),
## and Online WebSocket Room Co-op via pluggable TransportBase.
## All game rules live in KitchenState; this view only dispatches CommandProtocol
## commands through the active transport.

const SPRITE_BASE := "res://assets/sprites/"

var state := KitchenState.new()
var audio: AudioManager
var transport: TransportBase
var session_mode: String = "solo"
var active_player_id: int = 0
var connected_peers: Array[int] = [0]
var current_level: int = 1
var status_message: String = "Drag or click an ingredient bin, then drop onto CutBoard, Pan, or Plate."

var _texture_cache: Dictionary = {}
var _lbl_score: Label
var _lbl_timer: Label
var _lbl_hand: Label
var _lbl_status: Label
var _lbl_net: Label
var _hand_icon: TextureRect
var _level_select: OptionButton
var _btn_mute: Button
var _btn_switch_player: Button
var _btn_transfer: Button
var _orders_box: HBoxContainer
var _station_widgets: Dictionary = {}
var _overlay_panel: PanelContainer
var _lbl_overlay: Label
var _btn_next_level: Button


func _ready() -> void:
	audio = AudioManager.new()
	add_child(audio)

	var cfg: Dictionary = get_tree().get_meta("rushhour_session", {
		"mode": "solo",
		"level": 1,
		"ws_url": "ws://localhost:8765",
		"room_code": "RUSH",
	})
	session_mode = String(cfg.get("mode", "solo"))
	current_level = int(cfg.get("level", 1))

	_setup_transport(cfg)
	_build_ui()
	state.state_changed.connect(_on_state_changed)
	audio.play_bgm("game_scene")
	_start_level(current_level)


func _setup_transport(cfg: Dictionary) -> void:
	if session_mode == "online_ws":
		transport = WebSocketTransport.new()
	else:
		var local := LocalTransport.new()
		if session_mode == "local_2p":
			local.peer_ids = [0, 1]
		transport = local
	add_child(transport)
	transport.command_received.connect(_on_transport_command)
	transport.connected.connect(_on_transport_connected)
	transport.disconnected.connect(_on_transport_disconnected)
	transport.peer_updated.connect(_on_peers_updated)
	transport.connect_session(String(cfg.get("ws_url", "")), String(cfg.get("room_code", "RUSH")))


func _process(delta: float) -> void:
	state.tick(delta)
	_refresh_dynamic_ui()


func _dispatch(cmd: Dictionary) -> void:
	transport.send_command(cmd)


func _on_transport_command(cmd: Dictionary) -> void:
	var res := state.apply_command(cmd)
	var cmd_type := int(cmd.get("type", -1))
	if not bool(res.get("ok", false)):
		if int(cmd.get("player_id", -1)) == active_player_id:
			status_message = "Action rejected: %s" % String(res.get("reason", ""))
	else:
		match cmd_type:
			CommandProtocol.CommandType.SPAWN_ITEM:
				audio.play_sfx("pop")
			CommandProtocol.CommandType.TRANSFER_ITEM:
				status_message = "Transferred item to Partner!"
				audio.play_sfx("pop")
			CommandProtocol.CommandType.SERVE_ORDER:
				status_message = "Order served! +%d pts" % int(res.get("points", 0))
	_refresh_all()


func _on_transport_connected(pid: int, room: String) -> void:
	active_player_id = pid
	if _lbl_net != null:
		_lbl_net.text = "Room: %s | You: P%d" % [room, pid + 1]


func _on_transport_disconnected(reason: String) -> void:
	status_message = "Connection lost (%s) — continuing locally." % reason
	if _lbl_net != null:
		_lbl_net.text = "Disconnected (%s)" % reason
	_refresh_all()


func _on_peers_updated(peers: Array[int]) -> void:
	connected_peers = peers
	if _lbl_net != null and transport.is_online:
		_lbl_net.text = "Online P%d (%d players)" % [active_player_id + 1, peers.size()]


func _get_partner_id() -> int:
	for pid in connected_peers:
		if pid != active_player_id:
			return pid
	return 1 if active_player_id == 0 else 0


func _get_texture(asset_id: StringName) -> Texture2D:
	if _texture_cache.has(asset_id):
		return _texture_cache[asset_id]
	var path := "%s%s.png" % [SPRITE_BASE, String(asset_id)]
	if not ResourceLoader.exists(path):
		return null
	var tex := load(path) as Texture2D
	if tex != null:
		_texture_cache[asset_id] = tex
	return tex


func _start_level(level_num: int) -> void:
	current_level = clampi(level_num, 1, GameCatalog.LEVELS.size())
	if _level_select != null and _level_select.selected != current_level - 1:
		_level_select.select(current_level - 1)
	_overlay_panel.visible = false
	state.start_level(current_level, 100 + current_level)
	state.spawn_order()
	status_message = "Started %s — serve orders before time runs out!" % String(state.level_config["name"])
	_refresh_all()


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var bg := ColorRect.new()
	bg.color = Color("#1b1f2a")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var root_vbox := VBoxContainer.new()
	root_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_vbox.add_theme_constant_override("separation", 14)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	margin.add_child(root_vbox)
	add_child(margin)

	# 1. Top HUD Bar
	var hud := HBoxContainer.new()
	hud.add_theme_constant_override("separation", 16)

	var btn_menu := Button.new()
	btn_menu.text = "< Menu"
	btn_menu.pressed.connect(_on_back_to_menu)

	_level_select = OptionButton.new()
	for lvl in GameCatalog.LEVELS:
		_level_select.add_item(String(lvl["name"]))
	_level_select.item_selected.connect(func(idx: int): _start_level(idx + 1))

	_lbl_score = Label.new()
	_lbl_score.add_theme_font_size_override("font_size", 24)
	_lbl_timer = Label.new()
	_lbl_timer.add_theme_font_size_override("font_size", 24)

	_lbl_net = Label.new()
	_lbl_net.add_theme_font_size_override("font_size", 20)
	_lbl_net.modulate = Color("#ffd166")
	_lbl_net.text = "Mode: %s" % session_mode.to_upper()

	_btn_switch_player = Button.new()
	_btn_switch_player.text = "Control: P1"
	_btn_switch_player.visible = (session_mode == "local_2p")
	_btn_switch_player.pressed.connect(_on_switch_local_player)

	var btn_restart := Button.new()
	btn_restart.text = "Restart"
	btn_restart.pressed.connect(func(): _start_level(current_level))

	_btn_mute = Button.new()
	_btn_mute.text = "Audio: ON"
	_btn_mute.pressed.connect(_on_toggle_mute)

	hud.add_child(btn_menu)
	hud.add_child(_level_select)
	hud.add_child(_lbl_score)
	hud.add_child(_lbl_timer)
	hud.add_child(_lbl_net)
	hud.add_child(_btn_switch_player)
	hud.add_child(btn_restart)
	hud.add_child(_btn_mute)
	root_vbox.add_child(hud)

	# 2. Active Orders Row
	var orders_header := Label.new()
	orders_header.text = "Active Orders"
	orders_header.add_theme_font_size_override("font_size", 20)
	root_vbox.add_child(orders_header)

	_orders_box = HBoxContainer.new()
	_orders_box.custom_minimum_size = Vector2(0, 140)
	_orders_box.add_theme_constant_override("separation", 16)
	root_vbox.add_child(_orders_box)

	# 3. Kitchen Stations Row
	var stations_header := Label.new()
	stations_header.text = "Kitchen Stations (Drag & Drop or Click)"
	stations_header.add_theme_font_size_override("font_size", 20)
	root_vbox.add_child(stations_header)

	var stations_row := HBoxContainer.new()
	stations_row.add_theme_constant_override("separation", 16)
	stations_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(stations_row)

	for st_id in [&"cut_board_1", &"pan_1", &"plate_1", &"plate_2"]:
		stations_row.add_child(_make_station_card(st_id))

	# Utility Column: ArrowTransport (Co-op) + Trash Box
	var util_col := VBoxContainer.new()
	util_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	util_col.add_theme_constant_override("separation", 12)

	_btn_transfer = Button.new()
	_btn_transfer.text = "ARROW TRANSPORT ->\n(Send Held Item to Partner)"
	_btn_transfer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_btn_transfer.visible = (session_mode != "solo")
	_btn_transfer.pressed.connect(_on_transfer_pressed)
	util_col.add_child(_btn_transfer)

	var trash_slot := DragSlot.new()
	trash_slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	trash_slot.can_accept_drop = func(data: Variant) -> bool:
		return data is Dictionary and (data.get("kind", "") == "station_item" or data.get("kind", "") == "bin")
	trash_slot.on_drop_received = func(data: Variant) -> void:
		_on_drop_onto_trash(data)

	var trash_btn := Button.new()
	trash_btn.text = "TRASH BOX\n(Drop or Click to Discard)"
	trash_btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	trash_btn.pressed.connect(_on_trash_pressed)
	trash_slot.add_child(trash_btn)
	util_col.add_child(trash_slot)
	stations_row.add_child(util_col)

	# 4. Ingredient Bins Row
	var bins_header := Label.new()
	bins_header.text = "Ingredient Bins (Drag to Station or Click to Pick Up)"
	bins_header.add_theme_font_size_override("font_size", 20)
	root_vbox.add_child(bins_header)

	var bins_row := HBoxContainer.new()
	bins_row.add_theme_constant_override("separation", 12)
	root_vbox.add_child(bins_row)

	for raw_id in GameCatalog.get_raw_ids():
		bins_row.add_child(_make_bin_card(raw_id))

	# 5. Player Hand & Feedback Bar
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 16)
	_hand_icon = TextureRect.new()
	_hand_icon.custom_minimum_size = Vector2(40, 40)
	_hand_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hand_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_lbl_hand = Label.new()
	_lbl_hand.add_theme_font_size_override("font_size", 22)
	_lbl_status = Label.new()
	_lbl_status.add_theme_font_size_override("font_size", 20)
	_lbl_status.modulate = Color("#a8dadc")
	footer.add_child(_hand_icon)
	footer.add_child(_lbl_hand)
	footer.add_child(_lbl_status)
	root_vbox.add_child(footer)

	# 6. End-of-Level Overlay
	_overlay_panel = PanelContainer.new()
	_overlay_panel.visible = false
	_overlay_panel.set_anchors_preset(Control.PRESET_CENTER)
	_overlay_panel.custom_minimum_size = Vector2(520, 260)
	var ov_box := VBoxContainer.new()
	ov_box.alignment = BoxContainer.ALIGNMENT_CENTER
	ov_box.add_theme_constant_override("separation", 16)
	_lbl_overlay = Label.new()
	_lbl_overlay.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_overlay.add_theme_font_size_override("font_size", 26)
	var ov_btns := HBoxContainer.new()
	ov_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	ov_btns.add_theme_constant_override("separation", 16)
	var btn_retry := Button.new()
	btn_retry.text = "Play Again"
	btn_retry.pressed.connect(func(): _start_level(current_level))
	_btn_next_level = Button.new()
	_btn_next_level.text = "Next Level"
	_btn_next_level.pressed.connect(func(): _start_level(current_level + 1))
	ov_btns.add_child(btn_retry)
	ov_btns.add_child(_btn_next_level)
	ov_box.add_child(_lbl_overlay)
	ov_box.add_child(ov_btns)
	_overlay_panel.add_child(ov_box)
	add_child(_overlay_panel)


func _make_bin_card(raw_id: StringName) -> DragSlot:
	var slot := DragSlot.new()
	slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot.custom_minimum_size = Vector2(150, 90)
	slot.drag_payload_provider = func() -> Variant:
		return {
			"kind": "bin",
			"data_id": raw_id,
			"label": GameCatalog.get_item_name(raw_id),
			"texture": _get_texture(raw_id),
		}

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	var tex := _get_texture(raw_id)
	if tex != null:
		var icon := TextureRect.new()
		icon.texture = tex
		icon.custom_minimum_size = Vector2(44, 44)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(icon)

	var btn := Button.new()
	btn.text = GameCatalog.get_item_name(raw_id)
	btn.mouse_filter = Control.MOUSE_FILTER_PASS
	btn.pressed.connect(func(): _on_spawn_bin(raw_id))
	vb.add_child(btn)
	slot.add_child(vb)
	return slot


func _make_station_card(station_id: StringName) -> DragSlot:
	var slot := DragSlot.new()
	slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	slot.drag_payload_provider = func() -> Variant:
		var st: Dictionary = state.stations[station_id]
		var item_id: int = int(st["item_id"])
		if item_id == -1 or not state.items.has(item_id):
			return null
		var item: Dictionary = state.items[item_id]
		if bool(item["processing"]):
			return null
		return {
			"kind": "station_item",
			"item_id": item_id,
			"from_station": station_id,
			"label": GameCatalog.get_item_name(item["data_id"]),
			"texture": _get_texture(item["data_id"]),
		}

	slot.can_accept_drop = func(data: Variant) -> bool:
		return data is Dictionary and (data.get("kind", "") == "bin" or data.get("kind", "") == "station_item")

	slot.on_drop_received = func(data: Variant) -> void:
		_on_drop_onto_station(data, station_id)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)

	var title := Label.new()
	title.text = String(station_id).to_upper().replace("_", " ")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 20)

	var st_icon := TextureRect.new()
	st_icon.custom_minimum_size = Vector2(68, 68)
	st_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	st_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	st_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var base_tex_id := &"plate" if String(station_id).begins_with("plate") else (&"cut_board" if String(station_id).begins_with("cut_board") else &"pan")
	st_icon.texture = _get_texture(base_tex_id)

	var item_icon := TextureRect.new()
	item_icon.custom_minimum_size = Vector2(54, 54)
	item_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	item_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	item_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var content_lbl := Label.new()
	content_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var bar := ProgressBar.new()
	bar.max_value = 1.0
	bar.value = 0.0
	bar.visible = not String(station_id).begins_with("plate")

	var main_btn := Button.new()
	main_btn.text = "Interact"
	main_btn.custom_minimum_size = Vector2(0, 42)
	main_btn.pressed.connect(func(): _on_station_interact(station_id))

	vb.add_child(title)
	vb.add_child(st_icon)
	vb.add_child(item_icon)
	vb.add_child(content_lbl)
	vb.add_child(bar)
	vb.add_child(main_btn)

	if String(station_id).begins_with("plate"):
		var plate_actions := HBoxContainer.new()
		var btn_serve := Button.new()
		btn_serve.text = "Serve"
		btn_serve.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn_serve.pressed.connect(func(): _on_serve_plate(station_id))
		var btn_clear := Button.new()
		btn_clear.text = "Clear"
		btn_clear.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn_clear.pressed.connect(func(): _on_clear_plate(station_id))
		plate_actions.add_child(btn_serve)
		plate_actions.add_child(btn_clear)
		vb.add_child(plate_actions)

	slot.add_child(vb)
	_station_widgets[station_id] = {
		"label": content_lbl,
		"item_icon": item_icon,
		"progress": bar,
		"button": main_btn,
	}
	return slot


func _on_back_to_menu() -> void:
	transport.disconnect_session()
	get_tree().change_scene_to_file("res://src/scenes/title/title_scene.tscn")


func _on_switch_local_player() -> void:
	active_player_id = 1 if active_player_id == 0 else 0
	_btn_switch_player.text = "Control: P%d" % (active_player_id + 1)
	status_message = "Switched active control to Player %d" % (active_player_id + 1)
	_refresh_all()


func _on_transfer_pressed() -> void:
	var held_id := state.get_held_item_id(active_player_id)
	if held_id == -1:
		status_message = "Pick up an item first to send via Arrow Transport."
		_refresh_all()
		return
	var target_id := _get_partner_id()
	_dispatch(CommandProtocol.transfer_item(active_player_id, held_id, target_id))


func _on_toggle_mute() -> void:
	audio.set_muted(not audio.muted)
	_btn_mute.text = "Audio: OFF" if audio.muted else "Audio: ON"


func _on_drop_onto_station(data: Dictionary, target_station: StringName) -> void:
	var kind := String(data.get("kind", ""))
	if kind == "bin":
		if state.get_held_item_id(active_player_id) != -1:
			status_message = "Clear your hand first before dragging a new ingredient."
			_refresh_all()
			return
		var expected_id := state.next_item_id
		_dispatch(CommandProtocol.make_command(
			CommandProtocol.CommandType.SPAWN_ITEM,
			active_player_id,
			{"data_id": data["data_id"]}
		))
		if not transport.is_online:
			var held_now := state.get_held_item_id(active_player_id)
			if held_now != -1:
				var drop_res := state.apply_command(CommandProtocol.drop_on(active_player_id, held_now, target_station))
				if not bool(drop_res["ok"]):
					state.apply_command(CommandProtocol.trash_item(active_player_id, held_now))
					status_message = "Cannot drop here: %s" % String(drop_res.get("reason", ""))
				else:
					status_message = "Dropped %s on %s" % [GameCatalog.get_item_name(data["data_id"]), String(target_station)]
				_refresh_all()
		else:
			_dispatch(CommandProtocol.drop_on(active_player_id, expected_id, target_station))
	elif kind == "station_item":
		var item_id := int(data.get("item_id", -1))
		_dispatch(CommandProtocol.pick_up(active_player_id, item_id))
		_dispatch(CommandProtocol.drop_on(active_player_id, item_id, target_station))


func _on_drop_onto_trash(data: Dictionary) -> void:
	if String(data.get("kind", "")) == "station_item":
		_dispatch(CommandProtocol.trash_item(active_player_id, int(data.get("item_id", -1))))
		status_message = "Discarded item into Trash Box."
		audio.play_sfx("pop")


func _on_spawn_bin(raw_id: StringName) -> void:
	_dispatch(CommandProtocol.make_command(
		CommandProtocol.CommandType.SPAWN_ITEM,
		active_player_id,
		{"data_id": raw_id}
	))


func _on_station_interact(station_id: StringName) -> void:
	var held_id := state.get_held_item_id(active_player_id)
	var st: Dictionary = state.stations[station_id]

	if held_id != -1:
		_dispatch(CommandProtocol.drop_on(active_player_id, held_id, station_id))
	elif int(st["item_id"]) != -1:
		_dispatch(CommandProtocol.pick_up(active_player_id, int(st["item_id"])))


func _on_serve_plate(station_id: StringName) -> void:
	_dispatch(CommandProtocol.serve_order(active_player_id, station_id))


func _on_clear_plate(station_id: StringName) -> void:
	_dispatch(CommandProtocol.make_command(
		CommandProtocol.CommandType.TRASH_ITEM,
		active_player_id,
		{"station_id": station_id}
	))
	status_message = "Cleared %s" % String(station_id)
	audio.play_sfx("pop")


func _on_trash_pressed() -> void:
	var held_id := state.get_held_item_id(active_player_id)
	if held_id == -1:
		status_message = "Hands are already empty."
		_refresh_all()
		return
	_dispatch(CommandProtocol.trash_item(active_player_id, held_id))
	status_message = "Discarded held item."
	audio.play_sfx("pop")


func _on_state_changed(event_name: StringName, details: Dictionary) -> void:
	match event_name:
		&"item_processing_started":
			var st_id := String(details.get("station_id", ""))
			if st_id.begins_with("cut_board"):
				audio.play_sfx("cutting")
			elif st_id.begins_with("pan"):
				audio.play_sfx("frying")
		&"item_processed":
			audio.play_sfx("cooked_finish")
		&"item_plated", &"order_served":
			audio.play_sfx("pop")
		&"level_ended":
			audio.play_sfx("end_game")
			var won := bool(details.get("victory", false))
			_lbl_overlay.text = "%s\nScore: %d / %d\nServed: %d | Missed: %d" % [
				"LEVEL CLEAR!" if won else "TIME UP!",
				int(details.get("score", 0)),
				int(state.level_config.get("target_score", 0)),
				int(details.get("served", 0)),
				int(details.get("missed", 0)),
			]
			_btn_next_level.visible = won and current_level < GameCatalog.LEVELS.size()
			_overlay_panel.visible = true
	_refresh_all()


func _refresh_all() -> void:
	_lbl_score.text = "Score: %d / %d" % [state.score, int(state.level_config.get("target_score", 0))]
	var held_id := state.get_held_item_id(active_player_id)
	if held_id != -1 and state.items.has(held_id):
		var data_id: StringName = state.items[held_id]["data_id"]
		_lbl_hand.text = "P%d Holding: [ %s ]" % [active_player_id + 1, GameCatalog.get_item_name(data_id)]
		_hand_icon.texture = _get_texture(data_id)
	else:
		_lbl_hand.text = "P%d Holding: (Empty)" % (active_player_id + 1)
		_hand_icon.texture = null
	_lbl_status.text = status_message
	_rebuild_orders_ui()
	_refresh_dynamic_ui()


func _rebuild_orders_ui() -> void:
	for child in _orders_box.get_children():
		child.queue_free()
	for oid in state.orders:
		var ord: Dictionary = state.orders[oid]
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(260, 128)
		var vb := VBoxContainer.new()
		var name_lbl := Label.new()
		name_lbl.text = "#%d %s (+%d)" % [int(ord["id"]), String(ord["name"]), int(ord["score"])]

		var icons_row := HBoxContainer.new()
		icons_row.add_theme_constant_override("separation", 6)
		var ing_names: Array[String] = []
		for ing in ord["ingredients"]:
			ing_names.append(GameCatalog.get_item_name(ing))
			var tex := _get_texture(ing)
			if tex != null:
				var tr := TextureRect.new()
				tr.texture = tex
				tr.custom_minimum_size = Vector2(32, 32)
				tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				icons_row.add_child(tr)

		var ing_lbl := Label.new()
		ing_lbl.text = " + ".join(ing_names)
		ing_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var time_bar := ProgressBar.new()
		time_bar.max_value = float(ord["time_limit"])
		time_bar.value = float(ord["time_left"])
		vb.add_child(name_lbl)
		vb.add_child(icons_row)
		vb.add_child(ing_lbl)
		vb.add_child(time_bar)
		card.add_child(vb)
		_orders_box.add_child(card)


func _refresh_dynamic_ui() -> void:
	_lbl_timer.text = "Time: %02d:%02d" % [int(state.time_remaining) / 60, int(state.time_remaining) % 60]
	for st_id in _station_widgets:
		var w: Dictionary = _station_widgets[st_id]
		var st: Dictionary = state.stations[st_id]
		var lbl: Label = w["label"]
		var item_icon: TextureRect = w["item_icon"]
		var bar: ProgressBar = w["progress"]
		if st["type"] == &"plate":
			var contents: Array = st["plate_contents"]
			if contents.is_empty():
				lbl.text = "(Empty Plate)"
				item_icon.texture = null
			else:
				var names: Array[String] = []
				for c in contents:
					names.append(GameCatalog.get_item_name(c))
				lbl.text = "\n".join(names)
				item_icon.texture = _get_texture(contents[contents.size() - 1])
		else:
			var item_id: int = int(st["item_id"])
			if item_id == -1 or not state.items.has(item_id):
				lbl.text = "(Empty)"
				item_icon.texture = null
				bar.value = 0.0
			else:
				var item: Dictionary = state.items[item_id]
				item_icon.texture = _get_texture(item["data_id"])
				if bool(item["processing"]):
					lbl.text = "Cooking %s..." % GameCatalog.get_item_name(item["data_id"])
					bar.value = clampf(float(item["progress"]) / maxf(0.01, float(item["duration"])), 0.0, 1.0)
				else:
					lbl.text = "READY: %s\n(Drag or Click)" % GameCatalog.get_item_name(item["data_id"])
					bar.value = 1.0
