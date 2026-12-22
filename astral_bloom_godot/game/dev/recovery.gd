extends "res://dev/harness.gd"

func put_text(path,content):
	var f=FileAccess.open(path,FileAccess.WRITE)
	f.store_string(content)
	f.close()

func run(host):
	setup(host)
	ar.directory=folder+"recovery/%d-"%Time.get_ticks_usec()+tag
	DirAccess.make_dir_recursive_absolute(ar.directory)
	var file=ar.directory+"/astral-bloom-v1.json"
	var future='{"campaign":{"version":9,"dreamShards":73}}'
	var backup='{"campaign":{"version":8,"dreamShards":36}}'
	put_text(file,future)
	put_text(file+".bak",backup)
	ar.load_file(ar.directory)
	expect(ar.locked and ar.error!="","write lock on future version")
	await app.warn_locked()
	await flush()
	expect(ui.scroll==ui.maxscroll and ui.page=="settings","opens recovery actions")
	await shot("recovery-1")
	await click("rollback","confirm",true)
	await shot("recovery-2")
	expect(ui.backup.campaign.dreamShards==36,"preview from last generation")
	await click("back","settings")
	await click("new_record","confirm")
	await click("back","settings")
	expect(ar.locked and FileAccess.get_file_as_string(file)==future,"cancel does not replace")
	await click("back","home")
	await shot("recovery-3")
	await click("settings","settings")
	await click("rollback","confirm")
	await click("recover","home",true)
	expect(not ar.locked and not ar.error and ar.p.dreamShards==36,"restored previous local file")
	var stored=DirAccess.get_files_at(ar.directory)
	for prefix in ["before-","reserve-"]:
		var matches=Array(stored).filter(func(x):return x.begins_with(prefix))
		expect(matches.size()==1 and FileAccess.get_file_as_string(ar.directory+"/"+matches[0])==(future if prefix=="before-" else backup),"preservation "+prefix)
	put_text(file,future)
	ar.load_file(ar.directory)
	await app.warn_locked()
	await flush()
	await click("new_record","confirm")
	await click("recover","home")
	expect(not ar.locked and ar.p.dreamShards==0,"explicit new profile")
	expect(Array(DirAccess.get_files_at(ar.directory)).filter(func(x):return x.begins_with("before-") and FileAccess.get_file_as_string(ar.directory+"/"+x)==future).size()==2,"both future versions preserved")
	finish("recovery")
