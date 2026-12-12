extends SceneTree

const Route = preload("res://tests/route.gd")


func _initialize() -> void:
	root.add_child(Route.new())
