extends SceneTree
func _initialize():
	var items=JSON.parse_string(FileAccess.get_file_as_string("res://../work/mip/index.json"))
	var db={}
	var failed=0
	for item in items:
		if item.has("existing"):
			if FileAccess.get_sha256(item.src)!=item.existing or not ResourceLoader.exists(item.dst):
				failed+=1
				continue
			db[item.src]=[item.dst,item.existing]
			continue
		var source=load(item.src)
		var im=source.get_image()
		im.convert(Image.FORMAT_RGBA8)
		im.clear_mipmaps()
		var raw=im.get_data()
		raw.append_array(FileAccess.get_file_as_bytes("res://../work/mip/"+item.file))
		var result=Image.create_from_data(im.get_width(),im.get_height(),true,Image.FORMAT_RGBA8,raw)
		if result.is_empty():
			failed+=1
			continue
		var tex=ImageTexture.create_from_image(result)
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(item.dst.get_base_dir()))
		if ResourceSaver.save(tex,item.dst,ResourceSaver.FLAG_COMPRESS)!=OK:
			failed+=1
			continue
		var check=ResourceLoader.load(item.dst,"Texture2D",ResourceLoader.CACHE_MODE_IGNORE)
		if not check or not check.get_image().has_mipmaps() or check.get_image().get_data()!=raw:
			failed+=1
			continue
		db[item.src]=[item.dst,FileAccess.get_sha256(item.src)]
	if failed==0:FileAccess.open("res://data/display.json",FileAccess.WRITE).store_string(JSON.stringify(db,"  "))
	print("COMPILED ",db.size()," / ",items.size()," failed ",failed)
	quit(1 if failed else 0)
