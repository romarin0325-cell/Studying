extends SceneTree
## Authoring audit. It runs against actual imported Godot textures before a build.
const Archive=preload("res://state/archive.gd")
const Inventory=preload("res://dev/inventory.gd")
const Flight=preload("res://sim/engine.gd")
var failed=[]
var warnings=[]
var checks=0
var inventory=[]
var tables={}
var summary={}
func expect(condition,message):
	checks+=1
	if not condition:
		failed.append(message)
		print("FAIL ",message)
	return condition

func report():
	var file=FileAccess.open("res://../proof/catalog-check.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":checks,"failures":failed,"warnings":warnings,"summary":summary,"textures":inventory},"  "))
	file.close()
	print("AUDIT ",checks," checks / ",failed.size()," errors / ",warnings.size()," warnings / ",summary)
	quit(0 if not failed else 1)

func unique(rows,table):
	var seen={}
	for v in rows:
		var id=v.get("id")
		if expect(id!=null and not seen.has(id),table+" duplicate or missing ID "+str(id)):seen[id]=true

func _initialize():
	for key in ["catalog","art","display","presentation","moods","voices","library","passage","lessons"]:
		var j=JSON.new()
		var err=j.parse(FileAccess.get_file_as_string("res://data/"+key+".json"))
		if expect(err==OK and j.data is Dictionary,"%s JSON line %d %s"%[key,j.get_error_line(),j.get_error_message()]):tables[key]=j.data
	if failed:return report()
	var d=tables.catalog
	var a=tables.art
	var m=tables.presentation
	for k in ["HEROES","COSTUMES","COSTUME_TIERS","DUNGEONS","ARTIFACTS","DIFFICULTIES","ACHIEVEMENTS"]:
		if expect(d.get(k) is Array,"catalog."+k):unique(d[k],k)
	if failed:return report()
	for pair in [["heroes","HEROES"],["costumes","COSTUMES"],["bosses","DUNGEONS"],["worlds","DUNGEONS"],["costumeTickets","COSTUME_TIERS"]]:
		expect(a.get(pair[0],[]).size()==d[pair[1]].size(),"index length "+pair[0])
	for key in ["heroes","costumes","bosses"]:
		expect(m.get(key,[]).size()==a[key].size(),"presentation."+key)
		for row in m[key]:
			var eyes=row.get("eyes",[]) if key=="bosses" else row
			expect(eyes.size()==2 and eyes.min()>=0 and eyes.max()<=1,key+" bad portrait center "+str(eyes))
			if key=="bosses":expect(row.get("size",0)>32 and row.has("offsetY"),"boss scale / offset")
	expect(m.has("dark") and m.dark.size()==2 and m.dark.min()>=0 and m.dark.max()<=1,"transformed portrait center")
	expect(a.dark==a.secrets[2],"transformed portrait alias")
	var types=d.COSTUME_TIERS.map(func(t):return t.id)
	for outfit in d.COSTUMES:
		expect(int(outfit.hero)==outfit.hero and outfit.hero>=0 and outfit.hero<d.HEROES.size(),"unknown actor "+outfit.id)
		expect(outfit.tier in types and outfit.tier!="miracle","unknown costume tier "+outfit.id)
	for h in d.HEROES.size():
		var hero=d.HEROES[h]
		var kit=hero.get("kit",h)
		expect(kit>=0 and kit==int(kit) and kit<d.BOMB_SPECS.heroes.size(),"ability kit "+str(h))
		expect(hero.weapons.size()==2 and hero.has("trait") and hero.has("bomb"),"loadout "+hero.id)
		expect(Color.html_is_valid(hero.color),"color "+hero.id)
	expect(d.WEEKDAY_PAIRS.size()==3,"weekday pairs")
	for pair in d.WEEKDAY_PAIRS:
		expect(pair.size()>0,"empty rotation")
		for h in pair:expect(h>=0 and h<d.HEROES.size() and not d.HEROES[int(h)].get("hidden",false),"invalid regular "+str(h))
	for stage in d.DUNGEONS.size():
		var v=d.DUNGEONS[stage]
		var p=tables.passage.get(str(stage),{})
		if expect(p.has("art") and p.has("sun") and p.has("pace") and p.has("lean"),"passage "+v.name):
			expect(p.art.begins_with("res://view/passage/") and ResourceLoader.exists(p.art),"landmark "+v.name)
			expect(p.pace>0 and p.sun.is_valid_html_color() and abs(p.lean)<1.,"flight layer "+v.name)
		var foe=v.get("specialType",stage)
		expect(v.id==stage and v.rooms.size()==3,"stage "+str(stage))
		expect(foe>=0 and foe<min(a.enemies.size(),a.sentinels.size()),"foe art "+v.name)
		for suffix in ["stage","boss"]:
			expect(ResourceLoader.exists("res://audio/%d-%s.ogg"%[stage,suffix]),"music "+str(stage))
		expect(stage<d.SPELLS.size() and d.SPELLS[stage].size()==3,"three cards "+str(stage))
		expect(stage<d.SENTINEL_SPELLS.size(),"guardian "+str(stage))
		for spell in d.SPELLS[stage]:expect(spell.time>0 and tables.moods.has(spell.backdrop),"timing or backdrop "+spell.name)
	if failed:return report()
	var ar=Archive.new()
	var game=Flight.new()
	for h in d.HEROES:
		for w in h.weapons:
			expect(game.WEAPONS.has(w.id) and tables.voices.has(w.id),"weapon or sound "+w.id)
	for k in tables.voices:expect(ResourceLoader.exists("res://audio/"+tables.voices[k][0]+".wav"),"audio file "+k)
	for layer in ["combat-fx","spell-fx","spell-backdrops"]:
		for i in 4:expect(ResourceLoader.exists("res://art/lights/%s/%d.png"%[layer,i]),"light "+layer+str(i))
	for idx in d.DUNGEONS.size():
		for card in 3:expect(game.SPELLS[idx][card].tick is Callable and game.SPELLS[idx][card].name==d.SPELLS[idx][card].name,"card binding %d-%d"%[idx,card])
		expect(game.SENTINEL_SPELLS[idx].tick is Callable,"guardian script "+str(idx))
	expect(ar.relics.size()==a.relics.size(),"relic image count")
	for t in ar.data.COSTUME_TIERS:expect(t.lineup.size()>0 and t.cost>0,"shop pool "+t.id)
	var n_quiz=0
	for l in ar.books.grammar:
		if not tables.lessons.clues.get(str(int(l.id))):warnings.append("No local hint for "+l.title)
	for bad in tables.lessons.corrections:expect(tables.lessons.corrections[bad]!=bad,"grammar correction "+bad)
	for q in ar.quizzes:
		expect(q.answer in q.options and q.prompt.length()>0,"quiz "+q.id)
		n_quiz+=1
	for coll in ar.books.collocation:
		for q in coll.get("quizzes",[coll]):
			expect(q.answer in q.options and q.question.length()>0,"phrase "+str(coll.id))
			n_quiz+=1
	for idx in ar.books.vocab.size():
		var q=ar.question("vocab",idx)
		expect(q.answer in q.options and q.prompt.length()>0,"word "+str(idx))
		n_quiz+=1
	var entries=Inventory.new(ar,a,m)
	var built=0
	for item in entries.rows:
		var path=item.path
		if not expect(path.begins_with("res://art/") and path.simplify_path()==path and path.ends_with(".png"),"image path "+path):continue
		if not expect(FileAccess.file_exists(path) and ResourceLoader.exists(path),"missing or unimported "+path):continue
		var tex=load(path)
		if not expect(tex is Texture2D and tex.get_width()>1 and tex.get_height()>1,"invalid texture "+path):continue
		var hash=FileAccess.get_sha256(path)
		var meta=item.duplicate(true)
		meta.pixels=[tex.get_width(),tex.get_height()]
		meta.sha256=hash
		var raw=Image.load_from_file(ProjectSettings.globalize_path(path))
		if expect(raw!=null and raw.get_size()==Vector2i(tex.get_size()),"import scale "+path):
			var bounds=raw.get_used_rect()
			expect(bounds.has_area(),"fully transparent "+path)
			meta.bounds=[bounds.position.x,bounds.position.y,bounds.size.x,bounds.size.y]
			if item.point:
				var uv=Vector2(item.point[0],item.point[1])
				if not bounds.has_point(Vector2i(uv*tex.get_size())):warnings.append("center outside opacity "+path)
		if item.mips:
			var pair=tables.display.get(path,[])
			if expect(pair.size()==2 and pair[1]==hash and ResourceLoader.exists(pair[0]),"rebuild display chain "+path):
				var proxy=load(pair[0])
				if expect(proxy.get_size()==tex.get_size() and proxy.get_image().has_mipmaps(),"invalid mip levels "+path):
					meta.levels=proxy.get_image().get_mipmap_count()+1
					built+=1
		inventory.append(meta)
	for path in tables.display:
		if not entries.by_path.has(path):warnings.append("unused display "+path)
	summary={"distinct_art":inventory.size(),"custom_mips":built,"derived_lights":12,"heroes":ar.data.HEROES.size(),"costumes":ar.outfits.size(),"relics":ar.relics.size(),"stages":d.DUNGEONS.size(),"quiz_variants":n_quiz}
	report()
