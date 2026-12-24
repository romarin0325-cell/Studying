extends SceneTree
## --sources skips generated sheets. --strict returns 2 on review drift.
## --record updates the local review manifest once its content has been inspected.
const Scan=preload("res://tools/catalog_scan.gd")
func _init():
	quit(run())

func run():
	var args=OS.get_cmdline_user_args()
	var full=not "--sources" in args
	var scan=Scan.new()
	var valid=scan.scan(full)
	scan.print_summary()
	if not valid:return 1
	if not full:return 0
	var changes=scan.changes()
	for key in changes.slice(0,30):print("CHANGE  ",key)
	if changes.size()>30:print("... ",changes.size()-30," more")
	if "--record" in args:
		var dir=ProjectSettings.globalize_path("res://audit/")
		if DirAccess.make_dir_recursive_absolute(dir)!=OK:return 1
		var source=JSON.stringify(scan.payload(),"  ",true,true)+"\n"
		var draft=Scan.APPROVAL+".new"
		var file=FileAccess.open(draft,FileAccess.WRITE)
		if not file:return 1
		file.store_string(source)
		file.close()
		if FileAccess.get_file_as_string(draft)!=source:return 1
		if DirAccess.rename_absolute(draft,Scan.APPROVAL)!=OK:return 1
		print("RECORDED  ",Scan.APPROVAL)
		changes=scan.changes()
	print("RESULT  ",scan.issue_count," errors, ",scan.notices.size()," notes, ",changes.size()," differences")
	return 1 if scan.issue_count else 2 if "--strict" in args and changes else 0

