@tool
extends EditorPlugin
## In an isolated build copy only. No third-party editor plugin needed.
class BuildOnly extends EditorExportPlugin:
	func _get_name():return "BuildScripts"
	func _export_begin(_features,_debug,_path,_flags):
		for name_ in DirAccess.get_files_at("res://fonts"):
			if name_.ends_with("-OFL.txt"):
				var key="res://fonts/"+name_
				add_file(key,FileAccess.get_file_as_bytes(key),false)
				print("Added credits ",key)
	func _export_file(path,_type,_features):
		if path.begins_with("res://addons/pack_local/"):skip()

func _enter_tree():
	if OS.get_environment("GARDEN_ANDROID_JOB")=="":return
	call_deferred("begin_export")

func begin_export():
	var tree=get_tree()
	for i in 20:await tree.process_frame
	var files=EditorInterface.get_resource_filesystem()
	while files.is_scanning():await tree.process_frame
	for i in 5:await tree.process_frame
	var filters=BuildOnly.new()
	add_export_plugin(filters)
	var status=export_game()
	remove_export_plugin(filters)
	for i in 10:await tree.process_frame
	tree.quit(0 if status==OK else 1)

func export_game():
	var platform=EditorExportPlatformAndroid.new()
	var config=ConfigFile.new()
	if config.load("res://export_presets.cfg")!=OK:return FAILED
	for i in 50:
		var section="preset."+str(i)
		if config.get_value(section,"name","")!="Android":continue
		var p=platform.create_preset()
		var options=section+".options"
		for key in config.get_section_keys(options):
			p.set(key,config.get_value(options,key))
		if p.get("package/signed") or p.get("gradle_build/use_gradle_build"):return FAILED
		var path=OS.get_environment("GARDEN_ANDROID_JOB").replace("\\","/")
		print("preset ",p.get("package/unique_name")," signed=",p.get("package/signed")," ",p.get_exclude_filter())
		var result=platform.export_project(p,false,path)
		print("android export ",error_string(result))
		for j in platform.get_message_count():print(platform.get_message_text(j))
		return result
	return FAILED
