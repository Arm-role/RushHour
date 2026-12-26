extends Control

## Playable Offline Kitchen Scene with Drag-and-Drop, Sprite Loading, and AudioManager.
## All game rules live in KitchenState; this view only dispatches commands
## and reflects state updates onto Godot UI controls.

const LOCAL_PLAYER_ID: int = 0
const SPRITE_BASE := "res://assets/sprites/"

var state := KitchenState.new()
var audio: AudioManager
var current_level: int = 1
var status_message: String = "Drag or click an ingredient bin, then drop onto CutBoard, Pan, or Plate."

var _texture_cache: Dictionary = {}
var _lbl_score: Label
var _lbl_timer: Label
var _lbl_hand: Label
var _lbl_status: Label
var _hand_icon: TextureRect
var _level_select: OptionButton
var _btn_mute: Button
var _orders_box: HBoxContainer
var _station_widgets: Dictionary = {}
var _overlay_panel: PanelContainer
var _lbl_overlay: Label
var _btn_next_level: Button


func _ready() -> void:
	audio = AudioManager.new()
	add_child(audio)
	_build_ui()
	state.state_changed.connect(_on_state_changed)
	audio.play_bgm("game_scene")
	_start_level(1)


func _process(delta: float) -> void:
	state.tick(delta)
	_refresh_dynamic_ui()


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
	state.start_level(current_level)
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
	root_vbox.add_theme_constant_override("separation", 16)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	margin.add_child(root_vbox)
	add_child(margin)

	# 1. Top HUD Bar
	var hud := HBoxContainer.new()
	hud.add_theme_constant_override("separation", 20)

	_level_select = OptionButton.new()
	for lvl in GameCatalog.LEVELS:
		_level_select.add_item(String(lvl["name"]))
	_level_select.item_selected.connect(func(idx: int): _start_level(idx + 1))

	_lbl_score = Label.new()
	_lbl_score.add_theme_font_size_override("font_size", 26)
	_lbl_timer = Label.new()
	_lbl_timer.add_theme_font_size_override("font_size", 26)

	var btn_restart := Button.new()
	btn_restart.text = "Restart"
	btn_restart.pressed.connect(func(): _start_level(current_level))

	_btn_mute = Button.new()
	_btn_mute.text = "Audio: ON"
	_btn_mute.pressed.connect(_on_toggle_mute)

	hud.add_child(_level_select)
	hud.add_child(_lbl_score)
	hud.add_child(_lbl_timer)
	hud.add_child(btn_restart)
	hud.add_child(_btn_mute)
	root_vbox.add_child(hud)

	# 2. Active Orders Row
	var orders_header := Label.new()
	orders_header.text = "Active Orders"
	orders_header.add_theme_font_size_override("font_size", 22)
	root_vbox.add_child(orders_header)

	_orders_box = HBoxContainer.new()
	_orders_box.custom_minimum_size = Vector2(0, 145)
	_orders_box.add_theme_constant_override("separation", 16)
	root_vbox.add_child(_orders_box)

	# 3. Kitchen Stations Row (Drag-and-Drop + Click enabled)
	var stations_header := Label.new()
	stations_header.text = "Kitchen Stations (Drag & Drop or Click)"
	stations_header.add_theme_font_size_override("font_size", 22)
	root_vbox.add_child(stations_header)

	var stations_row := HBoxContainer.new()
	stations_row.add_theme_constant_override("separation", 18)
	stations_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(stations_row)

	for st_id in [&"cut_board_1", &"pan_1", &"plate_1", &"plate_2"]:
		stations_row.add_child(_make_station_card(st_id))

	# Trash station (supports dropping dragged items OR clicking)
	var trash_slot := DragSlot.new()
	trash_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	trash_slot.can_accept_drop = func(data: Variant) -> bool:
		return data is Dictionary and (data.get("kind", "") == "station_item" or data.get("kind", "") == "bin")
	trash_slot.on_drop_received = func(data: Variant) -> void:
		_on_drop_onto_trash(data)

	var trash_btn := Button.new()
	trash_btn.text = "TRASH BOX\n(Drop or Click to Discard)"
	trash_btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	trash_btn.pressed.connect(_on_trash_pressed)
	trash_slot.add_child(trash_btn)
	stations_row.add_child(trash_slot)

	# 4. Ingredient Bins Row (Draggable + Clickable)
	var bins_header := Label.new()
	bins_header.text = "Ingredient Bins (Drag to Station or Click to Pick Up)"
	bins_header.add_theme_font_size_override("font_size", 22)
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
	_lbl_hand.add_theme_font_size_override("font_size", 24)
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
	slot.custom_minimum_size = Vector2(160, 92)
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
		icon.custom_minimum_size = Vector2(48, 48)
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
	st_icon.custom_minimum_size = Vector2(72, 72)
	st_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	st_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	st_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var base_tex_id := &"plate" if String(station_id).begins_with("plate") else (&"cut_board" if String(station_id).begins_with("cut_board") else &"pan")
	st_icon.texture = _get_texture(base_tex_id)

	var item_icon := TextureRect.new()
	item_icon.custom_minimum_size = Vector2(56, 56)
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
	main_btn.custom_minimum_size = Vector2(0, 44)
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


func _on_toggle_mute() -> void:
	audio.set_muted(not audio.muted)
	_btn_mute.text = "Audio: OFF" if audio.muted else "Audio: ON"


func _on_drop_onto_station(data: Dictionary, target_station: StringName) -> void:
	var kind := String(data.get("kind", ""))
	if kind == "bin":
		if state.get_held_item_id(LOCAL_PLAYER_ID) != -1:
			status_message = "Clear your hand first before dragging a new ingredient."
			_refresh_all()
			return
		var spawn_res := state.apply_command(CommandProtocol.make_command(
			CommandProtocol.CommandType.SPAWN_ITEM,
			LOCAL_PLAYER_ID,
			{"data_id": data["data_id"]}
		))
		if not bool(spawn_res["ok"]):
			return
		var item_id := int(spawn_res["item_id"])
		var drop_res := state.apply_command(CommandProtocol.drop_on(LOCAL_PLAYER_ID, item_id, target_station))
		if not bool(drop_res["ok"]):
			state.apply_command(CommandProtocol.trash_item(LOCAL_PLAYER_ID, item_id))
			status_message = "Cannot drop here: %s" % String(drop_res.get("reason", ""))
		else:
			status_message = "Dropped %s on %s" % [GameCatalog.get_item_name(data["data_id"]), String(target_station)]
	elif kind == "station_item":
		var item_id := int(data.get("item_id", -1))
		var pick_res := state.apply_command(CommandProtocol.pick_up(LOCAL_PLAYER_ID, item_id))
		if not bool(pick_res["ok"]):
			status_message = "Cannot move item: %s" % String(pick_res.get("reason", ""))
			_refresh_all()
			return
		var drop_res := state.apply_command(CommandProtocol.drop_on(LOCAL_PLAYER_ID, item_id, target_station))
		if bool(drop_res["ok"]):
			status_message = "Moved item to %s" % String(target_station)
		else:
			status_message = "Cannot drop here: %s (item is now in hand)" % String(drop_res.get("reason", ""))
	_refresh_all()


func _on_drop_onto_trash(data: Dictionary) -> void:
	if String(data.get("kind", "")) == "station_item":
		state.apply_command(CommandProtocol.trash_item(LOCAL_PLAYER_ID, int(data.get("item_id", -1))))
		status_message = "Discarded item into Trash Box."
		audio.play_sfx("pop")
	_refresh_all()


func _on_spawn_bin(raw_id: StringName) -> void:
	var res := state.apply_command(CommandProtocol.make_command(
		CommandProtocol.CommandType.SPAWN_ITEM,
		LOCAL_PLAYER_ID,
		{"data_id": raw_id}
	))
	if not bool(res["ok"]):
		status_message = "Cannot pick up: %s" % String(res.get("reason", ""))
	else:
		status_message = "Picked up %s" % GameCatalog.get_item_name(raw_id)
		audio.play_sfx("pop")
	_refresh_all()


func _on_station_interact(station_id: StringName) -> void:
	var held_id := state.get_held_item_id(LOCAL_PLAYER_ID)
	var st: Dictionary = state.stations[station_id]

	if held_id != -1:
		var res := state.apply_command(CommandProtocol.drop_on(LOCAL_PLAYER_ID, held_id, station_id))
		if bool(res["ok"]):
			status_message = "Placed item on %s" % String(station_id)
		else:
			status_message = "Cannot place here: %s" % String(res.get("reason", ""))
	elif int(st["item_id"]) != -1:
		var res := state.apply_command(CommandProtocol.pick_up(LOCAL_PLAYER_ID, int(st["item_id"])))
		if bool(res["ok"]):
			status_message = "Picked up cooked item from %s" % String(station_id)
			audio.play_sfx("pop")
		else:
			status_message = "Wait: %s" % String(res.get("reason", ""))
	_refresh_all()


func _on_serve_plate(station_id: StringName) -> void:
	var res := state.apply_command(CommandProtocol.make_command(
		CommandProtocol.CommandType.SERVE_ORDER,
		LOCAL_PLAYER_ID,
		{"station_id": station_id}
	))
	if bool(res["ok"]):
		status_message = "Order served! +%d pts" % int(res.get("points", 0))
	else:
		status_message = "Serve failed: %s" % String(res.get("reason", ""))
	_refresh_all()


func _on_clear_plate(station_id: StringName) -> void:
	state.apply_command(CommandProtocol.make_command(
		CommandProtocol.CommandType.TRASH_ITEM,
		LOCAL_PLAYER_ID,
		{"station_id": station_id}
	))
	status_message = "Cleared %s" % String(station_id)
	audio.play_sfx("pop")
	_refresh_all()


func _on_trash_pressed() -> void:
	var held_id := state.get_held_item_id(LOCAL_PLAYER_ID)
	if held_id == -1:
		status_message = "Hands are already empty."
		_refresh_all()
		return
	state.apply_command(CommandProtocol.trash_item(LOCAL_PLAYER_ID, held_id))
	status_message = "Discarded held item."
	audio.play_sfx("pop")
	_refresh_all()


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
	var held_id := state.get_held_item_id(LOCAL_PLAYER_ID)
	if held_id != -1 and state.items.has(held_id):
		var data_id: StringName = state.items[held_id]["data_id"]
		_lbl_hand.text = "Holding: [ %s ]" % GameCatalog.get_item_name(data_id)
		_hand_icon.texture = _get_texture(data_id)
	else:
		_lbl_hand.text = "Holding: (Empty)"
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
