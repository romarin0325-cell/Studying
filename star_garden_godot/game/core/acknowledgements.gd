extends RefCounted
## Pull notices from the binary being run. These work equally in an APK, an
## exported desktop game and the editor. Font notices accompany the fonts.
const FONTS={"Pretendard":"Pretendard","GowunBatang":"고운바탕","Cinzel":"Cinzel","Jua":"주아","GardenStudy":"Garden Study · Noto Sans JP 글자 모음"}

static func font_text(id):
	return FileAccess.get_file_as_string("res://fonts/"+id+"-OFL.txt")

static func credits():
	var entries=[]
	for component in Engine.get_copyright_info():
		var blocks=PackedStringArray()
		for part in component.parts:
			blocks.append("  •  ".join(part.files)+"\n"+"\n".join(part.copyright)+"\n"+part.license)
		entries.append([component.name,"\n\n".join(blocks)])
	return entries

static func terms():
	var entries=[]
	var licenses=Engine.get_license_info()
	var names=licenses.keys()
	names.sort()
	for n in names:entries.append([n,licenses[n]])
	return entries

static func full_text():
	var items=PackedStringArray()
	items.append("Godot Engine "+Engine.get_version_info().string+"\n\n"+Engine.get_license_text())
	for label in ["Godot Engine third-party components","Godot Engine third-party licenses"]:
		items.append(label)
		for row in credits() if label.ends_with("components") else terms():
			items.append(row[0]+"\n\n"+row[1])
	for id in FONTS:items.append(FONTS[id]+"\n\n"+font_text(id))
	return "\n\n─────────────────────────────────────\n\n".join(items)
