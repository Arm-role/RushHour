class_name GameCatalog
extends RefCounted

## Central data catalog ported from Unity Assets/Data/Scriptable:
## - FoodData/FoodItems (7 raw ingredients)
## - FoodData/CookItems/Cut (3) & Fried (5)
## - ToolData (CutBoard, Pan, Plate)
## - Menus (1Item, 2Item, More 2Item)
## - Level (Level1 .. Level7)

const ITEMS: Dictionary = {
	# Raw ingredients (7)
	&"bread": {"name": "Bread", "category": &"raw", "plateable": false, "color": "#d9a066"},
	&"egg": {"name": "Egg", "category": &"raw", "plateable": false, "color": "#f4f1de"},
	&"mushroom": {"name": "Mushroom", "category": &"raw", "plateable": false, "color": "#b08968"},
	&"rice": {"name": "Rice", "category": &"raw", "plateable": true, "color": "#ffffff"},
	&"salmon": {"name": "Salmon", "category": &"raw", "plateable": false, "color": "#f28482"},
	&"shrimp": {"name": "Shrimp", "category": &"raw", "plateable": false, "color": "#f6bd60"},
	&"tomato": {"name": "Tomato", "category": &"raw", "plateable": false, "color": "#e63946"},

	# Cut items (3)
	&"mushroom_slide": {"name": "Sliced Mushroom", "category": &"cut", "plateable": true, "color": "#9c6644"},
	&"salmon_slide": {"name": "Sliced Salmon", "category": &"cut", "plateable": true, "color": "#ff9f9f"},
	&"tomato_slide": {"name": "Sliced Tomato", "category": &"cut", "plateable": true, "color": "#ff4d6d"},

	# Fried / Cooked items (5)
	&"bread_cook": {"name": "Toast", "category": &"fried", "plateable": true, "color": "#c68b59"},
	&"egg_star": {"name": "Fried Egg", "category": &"fried", "plateable": true, "color": "#ffd166"},
	&"fried_rice": {"name": "Fried Rice", "category": &"fried", "plateable": true, "color": "#e9c46a"},
	&"fried_salmon": {"name": "Salmon Steak", "category": &"fried", "plateable": true, "color": "#e07a5f"},
	&"fried_shrimp": {"name": "Grilled Shrimp", "category": &"fried", "plateable": true, "color": "#f4a261"},
}

## Processing rules: tool_type -> { raw_item_id -> { "result": cooked_id, "duration": seconds } }
## Note: Salmon intentionally supports both cut_board (salmon_slide) and pan (fried_salmon).
const PROCESS_RULES: Dictionary = {
	&"cut_board": {
		&"mushroom": {"result": &"mushroom_slide", "duration": 1.6},
		&"salmon": {"result": &"salmon_slide", "duration": 1.8},
		&"tomato": {"result": &"tomato_slide", "duration": 1.4},
	},
	&"pan": {
		&"bread": {"result": &"bread_cook", "duration": 1.8},
		&"egg": {"result": &"egg_star", "duration": 2.0},
		&"rice": {"result": &"fried_rice", "duration": 2.2},
		&"salmon": {"result": &"fried_salmon", "duration": 2.5},
		&"shrimp": {"result": &"fried_shrimp", "duration": 2.2},
	},
}

## Recipes ported from Assets/Data/Scriptable/Menus (1Item, 2Item, More 2Item)
const RECIPES: Dictionary = {
	# 1-Item tier
	&"fried_egg": {
		"name": "Fried Egg",
		"tier": 1,
		"ingredients": [&"egg_star"],
		"score": 80,
		"time_limit": 35.0,
	},
	&"grilled_shrimp": {
		"name": "Grilled Shrimp",
		"tier": 1,
		"ingredients": [&"fried_shrimp"],
		"score": 90,
		"time_limit": 35.0,
	},
	&"salmon_steak": {
		"name": "Salmon Steak",
		"tier": 1,
		"ingredients": [&"fried_salmon"],
		"score": 100,
		"time_limit": 38.0,
	},
	&"mushroom_slide_dish": {
		"name": "Sliced Mushroom",
		"tier": 1,
		"ingredients": [&"mushroom_slide"],
		"score": 70,
		"time_limit": 32.0,
	},
	&"salmon_slide_dish": {
		"name": "Salmon Sashimi",
		"tier": 1,
		"ingredients": [&"salmon_slide"],
		"score": 90,
		"time_limit": 35.0,
	},
	&"tomato_slide_dish": {
		"name": "Sliced Tomato",
		"tier": 1,
		"ingredients": [&"tomato_slide"],
		"score": 70,
		"time_limit": 32.0,
	},

	# 2-Item tier
	&"egg_toast": {
		"name": "Egg Toast",
		"tier": 2,
		"ingredients": [&"bread_cook", &"egg_star"],
		"score": 150,
		"time_limit": 45.0,
	},
	&"mushroom_fried_rice": {
		"name": "Mushroom Fried Rice",
		"tier": 2,
		"ingredients": [&"fried_rice", &"mushroom_slide"],
		"score": 160,
		"time_limit": 48.0,
	},
	&"mushroom_omelette": {
		"name": "Mushroom Omelette",
		"tier": 2,
		"ingredients": [&"egg_star", &"mushroom_slide"],
		"score": 150,
		"time_limit": 45.0,
	},
	&"omelette_rice": {
		"name": "Omelette Rice",
		"tier": 2,
		"ingredients": [&"egg_star", &"rice"],
		"score": 140,
		"time_limit": 42.0,
	},
	&"salmon_rice_bowl": {
		"name": "Salmon Rice Bowl",
		"tier": 2,
		"ingredients": [&"fried_salmon", &"rice"],
		"score": 160,
		"time_limit": 45.0,
	},
	&"salmon_sushi": {
		"name": "Salmon Sushi",
		"tier": 2,
		"ingredients": [&"salmon_slide", &"rice"],
		"score": 150,
		"time_limit": 45.0,
	},
	&"shrimp_rice_bowl": {
		"name": "Shrimp Rice Bowl",
		"tier": 2,
		"ingredients": [&"fried_shrimp", &"rice"],
		"score": 155,
		"time_limit": 45.0,
	},
	&"veggie_salad": {
		"name": "Veggie Salad",
		"tier": 2,
		"ingredients": [&"mushroom_slide", &"tomato_slide"],
		"score": 140,
		"time_limit": 42.0,
	},

	# 3-Item tier (More 2Item)
	&"fish_sandwich": {
		"name": "Fish Sandwich",
		"tier": 3,
		"ingredients": [&"bread_cook", &"fried_salmon", &"tomato_slide"],
		"score": 240,
		"time_limit": 58.0,
	},
	&"shrimp_fried_rice": {
		"name": "Shrimp Fried Rice",
		"tier": 3,
		"ingredients": [&"fried_rice", &"fried_shrimp", &"egg_star"],
		"score": 250,
		"time_limit": 60.0,
	},
}

const LEVELS: Array[Dictionary] = [
	{
		"level": 1,
		"name": "Level 1 — Prep Basics",
		"duration": 120.0,
		"target_score": 250,
		"spawn_interval": 11.0,
		"max_orders": 3,
		"recipes": [&"fried_egg", &"tomato_slide_dish", &"mushroom_slide_dish"],
	},
	{
		"level": 2,
		"name": "Level 2 — Grill & Slice",
		"duration": 135.0,
		"target_score": 350,
		"spawn_interval": 10.5,
		"max_orders": 3,
		"recipes": [&"grilled_shrimp", &"salmon_steak", &"salmon_slide_dish", &"fried_egg"],
	},
	{
		"level": 3,
		"name": "Level 3 — Breakfast Rush",
		"duration": 150.0,
		"target_score": 450,
		"spawn_interval": 10.0,
		"max_orders": 4,
		"recipes": [&"egg_toast", &"mushroom_omelette", &"veggie_salad"],
	},
	{
		"level": 4,
		"name": "Level 4 — Rice Bowls",
		"duration": 150.0,
		"target_score": 520,
		"spawn_interval": 9.5,
		"max_orders": 4,
		"recipes": [&"omelette_rice", &"salmon_rice_bowl", &"shrimp_rice_bowl", &"salmon_sushi"],
	},
	{
		"level": 5,
		"name": "Level 5 — Wok & Salad",
		"duration": 165.0,
		"target_score": 600,
		"spawn_interval": 9.0,
		"max_orders": 4,
		"recipes": [&"mushroom_fried_rice", &"veggie_salad", &"salmon_sushi", &"egg_toast"],
	},
	{
		"level": 6,
		"name": "Level 6 — Chef Specials",
		"duration": 180.0,
		"target_score": 720,
		"spawn_interval": 8.5,
		"max_orders": 4,
		"recipes": [&"fish_sandwich", &"shrimp_fried_rice", &"salmon_rice_bowl", &"egg_toast"],
	},
	{
		"level": 7,
		"name": "Level 7 — Peak RushHour",
		"duration": 180.0,
		"target_score": 850,
		"spawn_interval": 8.0,
		"max_orders": 5,
		"recipes": [
			&"fish_sandwich",
			&"shrimp_fried_rice",
			&"mushroom_fried_rice",
			&"salmon_sushi",
			&"veggie_salad",
			&"egg_toast",
		],
	},
]


static func get_raw_ids() -> Array[StringName]:
	return [&"bread", &"egg", &"mushroom", &"rice", &"salmon", &"shrimp", &"tomato"]


static func get_item_name(item_id: StringName) -> String:
	if ITEMS.has(item_id):
		return String(ITEMS[item_id]["name"])
	return String(item_id)


static func is_plateable(item_id: StringName) -> bool:
	return ITEMS.has(item_id) and bool(ITEMS[item_id]["plateable"])


static func get_process_rule(tool_type: StringName, raw_item_id: StringName) -> Dictionary:
	if not PROCESS_RULES.has(tool_type):
		return {}
	var rules: Dictionary = PROCESS_RULES[tool_type]
	return rules.get(raw_item_id, {})


static func get_level(level_number: int) -> Dictionary:
	var idx := clampi(level_number - 1, 0, LEVELS.size() - 1)
	return LEVELS[idx]


static func match_recipe_ids(plate_contents: Array, recipe_id: StringName) -> bool:
	if not RECIPES.has(recipe_id):
		return false
	var required: Array = RECIPES[recipe_id]["ingredients"]
	if plate_contents.size() != required.size():
		return false
	var a: Array[String] = []
	var b: Array[String] = []
	for x in plate_contents:
		a.append(String(x))
	for y in required:
		b.append(String(y))
	a.sort()
	b.sort()
	return a == b
