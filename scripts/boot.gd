extends Node

func _ready() -> void:
	var has_args := GameState.apply_args(OS.get_cmdline_user_args())
	get_tree().change_scene_to_file.call_deferred(target_scene(has_args))

static func target_scene(has_args: bool) -> String:
	return "res://scenes/stage_intro.tscn" if has_args else "res://scenes/title.tscn"
