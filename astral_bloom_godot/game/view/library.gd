extends RefCounted
## Editable keys are shared by preview, menus and the in-flight renderer.
var urls=JSON.parse_string(FileAccess.get_file_as_string("res://data/art.json"))
var lod=JSON.parse_string(FileAccess.get_file_as_string("res://data/display.json")) if FileAccess.file_exists("res://data/display.json") else {}
var marks=JSON.parse_string(FileAccess.get_file_as_string("res://data/presentation.json"))
var paths={}
var cache={}
var pending={}
var archive

func _init(a):
	archive=a
	for group in ["heroes","costumes","shopItems","costumeTickets"]:
		for i in urls[group].size(): get_tex(group,i)
	get_tex("worlds",0)
	get_tex("dark")
	for k in ["holyFlame","sigil","darkFairy"]:prepare(k)

func texture_path(path):
	if paths.has(path):return paths[path]
	var chosen=path
	if lod.has(path):
		var pair=lod[path]
		if ResourceLoader.exists(pair[0]) and (not OS.has_feature("editor") or FileAccess.get_sha256(path)==pair[1]):
			chosen=pair[0]
	paths[path]=chosen
	return chosen

func fetch(path):
	if not cache.has(path):
		cache[path]=load(texture_path(path))
		pending.erase(path)
	return cache[path]

func get_tex(group,index=0):
	var row=urls.get(group)
	if row==null:return null
	return fetch(row if row is String else row[int(index)])

func queue_image(path):
	if not cache.has(path):pending[path]=true

func prepare(group,index=0):
	var row=urls[group]
	queue_image(row if row is String else row[int(index)])

func prepare_stage(idx):
	var d=archive.data.DUNGEONS[idx]
	var image=d.get("specialType",idx)
	for k in ["worlds","bosses"]:prepare(k,idx)
	for k in ["enemies","sentinels"]:prepare(k,image)
	for group in ["combat-fx","spell-fx","spell-backdrops"]:
		for i in 4:queue_image("res://art/lights/%s/%d.png"%[group,i])
	for k in ["combatFx","spellFx","spellBackdrops","bloomFx","lunaFx","heroFx","nightFx","dreamFx"]:
		for j in 4:prepare(k,j)

## Stage unneeded images over several presentation frames, one full image at
## minimum. No deferred GPU work has to join a worker at the first draw or on exit.
func warm_slice(budget_usec=2400):
	if pending.is_empty():return
	var deadline=Time.get_ticks_usec()+budget_usec
	while not pending.is_empty():
		fetch(pending.keys()[0])
		if Time.get_ticks_usec()>=deadline:break

func actor(index):
	var outfit=archive.p.costumesEquipped.get(str(int(index)))
	if outfit and archive.costume_index.has(outfit): return get_tex("costumes",archive.costume_index[outfit])
	return get_tex("heroes",index)

func transformed(g):return g.kit==8 and g.bombTime>0 and g.usesHeroBomb
func flight_suit(g):
	return get_tex("dark") if transformed(g) else actor(g.heroIndex)

func flight_eyes(g):
	if transformed(g):return Vector2(marks.dark[0],marks.dark[1])
	return eyes(g.heroIndex)

func eyes(index,enemy=false):
	var coords
	if enemy:coords=marks.bosses[index].eyes
	else:
		var outfit=archive.p.costumesEquipped.get(str(int(index)))
		coords=marks.costumes[archive.costume_index[outfit]] if outfit and archive.costume_index.has(outfit) else marks.heroes[index]
	return Vector2(coords[0],coords[1])

func relic(id):
	return get_tex("relics",archive.relics.keys().find(id))
