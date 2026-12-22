extends SceneTree
func _initialize():
	for k in ClassDB.class_get_method_list("EditorExportPreset",true):
		if "filter" in k.name or "file" in k.name or "option" in k.name:print(k.name)
	for u in ["EditorExportPlatform","EditorExport","EditorInterface"]:
		if ClassDB.class_exists(u):
			for k in ClassDB.class_get_method_list(u,true):
				if "preset" in k.name or "export" in k.name:print(u, " ",k.name)
	quit()
