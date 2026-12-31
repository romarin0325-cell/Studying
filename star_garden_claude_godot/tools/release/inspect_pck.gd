extends SceneTree
## Run in a blank scratch project. No files from the game can satisfy a missing
## pack entry. Do not instantiate game scripts or use a cached import.
func _initialize():
	var inputs=OS.get_cmdline_user_args()
	if inputs.size()!=2 or not ProjectSettings.load_resource_pack(inputs[0],true):
		printerr("Cannot mount game pack")
		quit(1)
		return
	var names=JSON.parse_string(FileAccess.get_file_as_string(inputs[1]))
	var failed=false
	for n in names:
		var path="res://"+str(n)
		if not FileAccess.file_exists(path):
			printerr("Missing pack entry ",path)
			failed=true
			continue
		var digest=FileAccess.get_sha256(path)
		if digest.is_empty():
			printerr("Could not read pack entry ",path)
			failed=true
			continue
		print("PACKAGE ",n," ",digest)
	if not failed:print("COMPLETE ",names.size())
	quit(1 if failed else 0)
