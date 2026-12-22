@tool
extends SceneTree
## Stock Android export API with an unsigned template. The offline QA signer is a separate build step.
func _initialize():
	call_deferred("_run")
func _run():
	var target=ProjectSettings.globalize_path("res://../work/unsigned.apk").simplify_path()
	var fs=EditorInterface.get_resource_filesystem()
	await process_frame
	while fs.is_scanning():await process_frame
	await process_frame
	var platform=EditorExportPlatformAndroid.new()
	var cfg=ConfigFile.new()
	if cfg.load("res://export_presets.cfg")!=OK:quit(3);return
	var p=platform.create_preset()
	for k in ["include_filter","exclude_filter","script_export_mode"]:
		p.set(k,cfg.get_value("preset.1",k))
	for k in cfg.get_section_keys("preset.1.options"):
		p.set(k,cfg.get_value("preset.1.options",k))
	print("PACK settings ",p.get("include_filter")," ",p.get("exclude_filter")," ",p.get("package/unique_name")," signed ",p.get("package/signed"))
	print("EXPORTER preset match ",platform.get_current_presets().size()," ",p.get_include_filter()," ",p.get_exclude_filter())
	var options=platform.get_current_presets()
	if options.size()>0:
		for candidate in options:
			if candidate.get("package/unique_name")=="local.astralbloom.shooting":p=candidate;break
	print("REF ",p.get_include_filter()," ",p.get_exclude_filter())
	var err=platform.export_project(p,false,target)
	print("ANDROID EXPORT ",err," ",error_string(err))
	for j in 25:await process_frame
	quit(0 if err==OK else 1)
