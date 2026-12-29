extends SceneTree

# The working project is a disposable copy. Only release files go in the ZIP.
func _initialize() -> void:
	var root := ProjectSettings.globalize_path("res://").path_join("..")
	var notices := FileAccess.open(root.path_join("NOTICES.txt"),FileAccess.WRITE)
	if not notices:
		quit(1)
		return
	notices.store_line(Engine.get_license_text())
	for component in Engine.get_copyright_info():
		notices.store_line(component.name)
		for part in component.parts:
			notices.store_line("\n".join(part.copyright)+"\n"+part.license)
	var licenses := Engine.get_license_info()
	for key in licenses:
		notices.store_line(key+"\n"+licenses[key])
	notices.close()
	for platform in ["Windows","Linux"]:
		if DirAccess.copy_absolute(root.path_join("NOTICES.txt"),root.path_join(platform+"/NOTICES.txt"))!=OK:
			quit(1)
			return
	var zip := ZIPPacker.new()
	if zip.open(root.path_join("Rake-Windows-x64.zip"))!=OK:
		quit(1)
		return
	for name in DirAccess.get_files_at(root.path_join("Windows")):
		var path := "Windows/"+name
		var bytes := FileAccess.get_file_as_bytes(root.path_join(path))
		if bytes.is_empty() or zip.start_file(path)!=OK or zip.write_file(bytes)!=OK or zip.close_file()!=OK:
			push_error("Cannot package "+path)
			quit(1)
			return
	quit(0 if zip.close()==OK else 1)
