extends "res://platform/saves.gd"

signal exit_requested


func valley_seed() -> Variant:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			var value := arg.trim_prefix("--seed=")
			if value.length() <= 9 and value.is_valid_int() and value.to_int() >= 0:
				return value.to_int()
	return null


func quit() -> void:
	exit_requested.emit()
