extends Node

## Regional world smoke test (bootstrapper): starts a new run and hands off to a
## persistent runner before loading the regional map.

const RUNNER := preload("res://tests/regional_world_runner.gd")

func _ready() -> void:
	SaveManager.start_new_game("knight", "Tester")
	var runner := Node.new()
	runner.set_script(RUNNER)
	get_tree().root.add_child.call_deferred(runner)
	get_tree().change_scene_to_file.call_deferred("res://scenes/world/regional_map.tscn")
