class_name GameCatalog
extends RefCounted

## Exact data catalog ported from Unity FixCodeLayer (Assets/Data/Scriptable):
## - FoodItems (7 raw) & CookItems (3 Cut, 5 Fried) with exact Timer & ToolType
## - ToolType: 1 = Pan (TimeCooking_Work), 2 = CutBoard (RepetitiveAction_Work), 3 = Plate
## - Two-stage cooking: Salmon -> CutBoard (5 clicks) -> SalmonSlide -> Pan (5s) -> FriedSalmon
## - Menus with exact _FoodRequest, _FoodSpanw, _OtherFoodSpawn (decoys), Score=200, TimeLimit=30
## - Levels 1..7 with exact MaxGameTime=100, RequestCount (5,5,5,10,10,15,20) & Endless Loop (+3)

enum ToolType {
	NONE = 0,
	PAN = 1,
	CUT_BOARD = 2,
	PLATE = 3,
}

const ITEMS: Dictionary = {
	# Raw ingredients (7)
	&"bread": {"name": "Bread", "category": &"raw", "plateable": false},
	&"egg": {"name": "Egg", "category": &"raw", "plateable": false},
	&"mushroom": {"name": "Mushroom", "category": &"raw", "plateable": false},
	&"rice": {"name": "Rice", "category": &"raw", "plateable": true},
	&"salmon": {"name": "Salmon", "category": &"raw", "plateable": false},
	&"shrimp": {"name": "Shrimp", "category": &"raw", "plateable": false},
	&"tomato": {"name": "Tomato", "category": &"raw", "plateable": false},

	# Cut items (3)
	&"mushroom_slide": {"name": "MushroomSlide", "category": &"cut", "plateable": true},
	&"salmon_slide": {"name": "SalmonSlide", "category": &"cut", "plateable": true},
	&"tomato_slide": {"name": "TomatoSlide", "category": &"cut", "plateable": true},

	# Fried items (5)
	&"bread_cook": {"name": "BreadCook", "category": &"fried", "plateable": true},
	&"egg_star": {"name": "EggStar", "category": &"fried", "plateable": true},
	&"fried_rice": {"name": "FriedRice", "category": &"fried", "plateable": true},
	&"fried_salmon": {"name": "FriedSalmon", "category": &"fried", "plateable": true},
	&"fried_shrimp": {"name": "FriedShrimp", "category": &"fried", "plateable": true},
}

## Exact foodState from Unity .asset files:
## ToolType.CUT_BOARD -> RepetitiveAction_Work (required clicks = Timer)
## ToolType.PAN       -> TimeCooking_Work (required seconds = Timer)
const FOOD_STATES: Dictionary = {
	&"bread": {"tool": ToolType.PAN, "timer": 10.0, "result": &"bread_cook"},
	&"egg": {"tool": ToolType.PAN, "timer": 5.0, "result": &"egg_star"},
	&"mushroom": {"tool": ToolType.CUT_BOARD, "timer": 5.0, "result": &"mushroom_slide"},
	&"rice": {"tool": ToolType.PAN, "timer": 5.0, "result": &"fried_rice"},
	&"salmon": {"tool": ToolType.CUT_BOARD, "timer": 5.0, "result": &"salmon_slide"},
	&"salmon_slide": {"tool": ToolType.PAN, "timer": 5.0, "result": &"fried_salmon"},
	&"shrimp": {"tool": ToolType.PAN, "timer": 5.0, "result": &"fried_shrimp"},
	&"tomato": {"tool": ToolType.CUT_BOARD, "timer": 5.0, "result": &"tomato_slide"},
}

## Exact Menus with request items, food_spawn (required raws), other_spawn (decoys), score=200, time_limit=30
const RECIPES: Dictionary = {
	&"fried_egg": {
		"id": 2001, "name": "Fried Egg",
		"request": [&"egg_star"],
		"food_spawn": [&"egg"],
		"other_spawn": [&"bread", &"tomato"],
		"score": 200, "time_limit": 30.0,
	},
	&"grilled_shrimp": {
		"id": 2002, "name": "Grilled Shrimp",
		"request": [&"fried_shrimp"],
		"food_spawn": [&"shrimp"],
		"other_spawn": [&"mushroom"],
		"score": 200, "time_limit": 30.0,
	},
	&"salmon_steak": {
		"id": 2003, "name": "Salmon Steak",
		"request": [&"fried_salmon"],
		"food_spawn": [&"salmon"],
		"other_spawn": [&"tomato"],
		"score": 200, "time_limit": 30.0,
	},
	&"mushroom_slide_dish": {
		"id": 2004, "name": "Mushroom Slide",
		"request": [&"mushroom_slide"],
		"food_spawn": [&"mushroom"],
		"other_spawn": [&"egg"],
		"score": 200, "time_limit": 30.0,
	},
	&"salmon_slide_dish": {
		"id": 2005, "name": "Salmon Slide",
		"request": [&"salmon_slide"],
		"food_spawn": [&"salmon"],
		"other_spawn": [&"bread"],
		"score": 200, "time_limit": 30.0,
	},
	&"tomato_slide_dish": {
		"id": 2006, "name": "Tomato Slide",
		"request": [&"tomato_slide"],
		"food_spawn": [&"tomato"],
		"other_spawn": [&"shrimp"],
		"score": 200, "time_limit": 30.0,
	},
	&"egg_toast": {
		"id": 2011, "name": "Egg Toast",
		"request": [&"egg_star", &"bread_cook"],
		"food_spawn": [&"egg", &"bread"],
		"other_spawn": [&"mushroom"],
		"score": 200, "time_limit": 30.0,
	},
	&"mushroom_fried_rice": {
		"id": 2012, "name": "Mushroom Fried Rice",
		"request": [&"fried_rice", &"mushroom_slide"],
		"food_spawn": [&"rice", &"mushroom"],
		"other_spawn": [&"tomato"],
		"score": 200, "time_limit": 30.0,
	},
	&"mushroom_omelette": {
		"id": 2013, "name": "Mushroom Omelette",
		"request": [&"egg_star", &"mushroom_slide"],
		"food_spawn": [&"egg", &"mushroom"],
		"other_spawn": [&"bread"],
		"score": 200, "time_limit": 30.0,
	},
	&"omelette_rice": {
		"id": 2014, "name": "Omelette Rice",
		"request": [&"egg_star", &"rice"],
		"food_spawn": [&"egg", &"rice"],
		"other_spawn": [&"shrimp"],
		"score": 200, "time_limit": 30.0,
	},
	&"salmon_rice_bowl": {
		"id": 2015, "name": "Salmon Rice Bowl",
		"request": [&"fried_salmon", &"rice"],
		"food_spawn": [&"salmon", &"rice"],
		"other_spawn": [&"mushroom"],
		"score": 200, "time_limit": 30.0,
	},
	&"salmon_sushi": {
		"id": 2016, "name": "Salmon Sushi",
		"request": [&"salmon_slide", &"rice"],
		"food_spawn": [&"salmon", &"rice"],
		"other_spawn": [&"egg"],
		"score": 200, "time_limit": 30.0,
	},
	&"shrimp_rice_bowl": {
		"id": 2017, "name": "Shrimp Rice Bowl",
		"request": [&"fried_shrimp", &"rice"],
		"food_spawn": [&"shrimp", &"rice"],
		"other_spawn": [&"tomato"],
		"score": 200, "time_limit": 30.0,
	},
	&"veggie_salad": {
		"id": 2018, "name": "Veggie Salad",
		"request": [&"mushroom_slide", &"tomato_slide"],
		"food_spawn": [&"mushroom", &"tomato"],
		"other_spawn": [&"bread"],
		"score": 200, "time_limit": 30.0,
	},
	&"fish_sandwich": {
		"id": 2027, "name": "Fish Sandwich",
		"request": [&"bread_cook", &"fried_salmon", &"tomato_slide", &"bread_cook"],
		"food_spawn": [&"bread", &"bread", &"salmon", &"tomato"],
		"other_spawn": [&"mushroom"],
		"score": 200, "time_limit": 30.0,
	},
	&"shrimp_fried_rice": {
		"id": 2028, "name": "Shrimp Fried Rice",
		"request": [&"fried_rice", &"fried_shrimp", &"egg_star"],
		"food_spawn": [&"rice", &"shrimp", &"egg"],
		"other_spawn": [&"tomato"],
		"score": 200, "time_limit": 30.0,
	},
}

## Exact CoopModeData / Level1..Level7 progression:
## MaxGameTime = 100s; RequestCount = 5, 5, 5, 10, 10, 15, 20; RandomStartLevel = 4 (+3 per loop)
const RANDOM_START_LEVEL: int = 4
const LEVELS: Array[Dictionary] = [
	{"level": 1, "name": "Level 1", "max_game_time": 100.0, "request_count": 5, "recipes": [&"fried_egg", &"mushroom_slide_dish", &"tomato_slide_dish", &"salmon_slide_dish"]},
	{"level": 2, "name": "Level 2", "max_game_time": 100.0, "request_count": 5, "recipes": [&"grilled_shrimp", &"salmon_steak", &"fried_egg", &"salmon_slide_dish"]},
	{"level": 3, "name": "Level 3", "max_game_time": 100.0, "request_count": 5, "recipes": [&"egg_toast", &"mushroom_omelette", &"veggie_salad", &"omelette_rice"]},
	{"level": 4, "name": "Level 4", "max_game_time": 100.0, "request_count": 10, "recipes": [&"egg_toast", &"omelette_rice", &"salmon_rice_bowl", &"salmon_sushi", &"shrimp_rice_bowl", &"veggie_salad"]},
	{"level": 5, "name": "Level 5", "max_game_time": 100.0, "request_count": 10, "recipes": [&"mushroom_fried_rice", &"salmon_sushi", &"veggie_salad", &"egg_toast", &"salmon_rice_bowl"]},
	{"level": 6, "name": "Level 6", "max_game_time": 100.0, "request_count": 15, "recipes": [&"fish_sandwich", &"shrimp_fried_rice", &"salmon_rice_bowl", &"egg_toast", &"mushroom_fried_rice"]},
	{"level": 7, "name": "Level 7", "max_game_time": 100.0, "request_count": 20, "recipes": [&"fish_sandwich", &"shrimp_fried_rice", &"mushroom_fried_rice", &"salmon_sushi", &"veggie_salad", &"egg_toast"]},
]


static func get_item_name(item_id: StringName) -> String:
	return String(ITEMS[item_id]["name"]) if ITEMS.has(item_id) else String(item_id)


static func get_food_state(item_id: StringName) -> Dictionary:
	return FOOD_STATES.get(item_id, {})


static func get_level(level_number: int) -> Dictionary:
	if level_number <= LEVELS.size():
		return LEVELS[maxi(0, level_number - 1)].duplicate(true)
	# Endless loop from CoopModeData: RandomLevelMin=4..7, RequestCount += 3 per loop
	var loop_extra := (level_number - LEVELS.size()) * 3
	var base := LEVELS[LEVELS.size() - 1].duplicate(true)
	base["level"] = level_number
	base["name"] = "Level %d (Endless)" % level_number
	base["request_count"] = 20 + loop_extra
	return base
