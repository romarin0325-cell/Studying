extends SceneTree
func _initialize():
	var data={"engine":{"name":"Godot Engine "+Engine.get_version_info().string,"license":Engine.get_license_text()},"components":Engine.get_copyright_info(),"notices":Engine.get_license_info(),"fonts":{}}
	for font in ["NotoSansKR","Cinzel"]:
		data.fonts[font]=FileAccess.get_file_as_string("res://type/"+font+"-OFL.txt")
	print("components ",data.components.size()," licenses ",data.notices.size()," keys ",data.notices.keys().slice(0,6))
	print(JSON.stringify(data.components[0]).left(310))
	FileAccess.open("res://data/legal.json",FileAccess.WRITE).store_string(JSON.stringify(data,"  ",false))
	quit()
