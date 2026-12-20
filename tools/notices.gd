extends SceneTree
## Generate notices from the exact engine used for the export.
func _initialize() -> void:
	var dest := OS.get_cmdline_user_args()
	if dest.is_empty():
		quit(1)
		return
	var file := FileAccess.open(dest[0],FileAccess.WRITE)
	file.store_line("Godot Engine "+str(Engine.get_version_info()["string"])+"\n")
	file.store_line(Engine.get_license_text())
	for part in Engine.get_copyright_info():
		file.store_line("\n"+part["name"])
		for section in part["parts"]:
			file.store_line("    Files: "+", ".join(section["files"]))
			for holder in section["copyright"]:
				file.store_line("    Copyright "+holder)
			file.store_line("    License: "+section["license"])
	var all := Engine.get_license_info()
	for license in all:
		file.store_line("\n"+license+"\n"+all[license])
	file.close()
	quit()
