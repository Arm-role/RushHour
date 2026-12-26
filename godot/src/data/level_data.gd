class_name LevelData
extends Resource

## Replaces Unity Level1..Level7 ScriptableObjects.

@export var level_number: int = 1
@export var level_name: String = "Level 1"
@export var duration_seconds: float = 180.0
@export var target_score: int = 500
@export var available_recipes: Array[RecipeData] = []
@export var order_spawn_interval: float = 12.0
@export var max_concurrent_orders: int = 4
