extends SceneTree

# Use the notices bundled with the exact editor used to build the package.
func _initialize() -> void:
	quit(1)
	var folder := ProjectSettings.globalize_path("res://../output/godot")
	var file := FileAccess.open(folder.path_join("Godot.txt"), FileAccess.WRITE)
	if not file:
		printerr("Export the game before writing the notices.")
		return
	file.store_line(Engine.get_license_text())
	for component: Dictionary in Engine.get_copyright_info():
		file.store_line("\n" + component.name)
		for part: Dictionary in component.parts:
			file.store_line("Files: " + ", ".join(part.files))
			file.store_line("Copyright: " + "\n".join(part.copyright))
			file.store_line("License: " + part.license)
	var licenses := Engine.get_license_info()
	for key: String in licenses:
		file.store_line("\n" + key + "\n" + licenses[key])
	file.close()
	for font in ["cinzel.txt", "jersey10.txt"]:
		var source := ProjectSettings.globalize_path("res://art/fonts/" + font)
		if DirAccess.copy_absolute(source, folder.path_join(font)) != OK:
			printerr("Missing font notice for ", font)
			return
	if not FileAccess.file_exists(folder.path_join("ash_kernels.dll")):
		printerr("Missing ash_kernels.dll")
		return
	var license := ProjectSettings.globalize_path("res://native/LICENSE.md")
	if DirAccess.copy_absolute(license, folder.path_join("godot-cpp.txt")) != OK:
		printerr("Missing godot-cpp notice")
		return
	print("Wrote package notices.")
	quit(0)
