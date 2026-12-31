extends RefCounted
## Independent check before Almanac is loaded, including invalid JSON.
## Only reads files in the Godot source project. No game or user save.
const Edition=preload("res://core/edition.gd")
const Numbers=preload("res://core/number_io.gd")
const Pattern=preload("res://core/pattern.gd")
const LISTS=["companions","relics","requests"]
const INPUTS=["journey","combat","garden","events","glossary","memories","dialogue","effects","compositions","card_frames","portrait_crops","cues","textures"]
const APPROVAL="res://audit/manifest.json"
var problems=[]
var notices=[]
var tables={}
var records={}
var media={}
var assets={}
var ids={}
var extra_stances={}
var atlas={}
var raw_files={}
var sizes={}
var source_paths={}
var issue_count=0

func problem(text):
	issue_count+=1
	if problems.size()<80:problems.append(str(text))
	return false

func notice(text):
	if notices.size()<80:notices.append(str(text))

func require(row,keys,label):
	if not row is Dictionary:return problem(str(label)+" 항목 형식이 올바르지 않습니다.")
	for key in keys:
		if not row.has(key) or row[key]==null:return problem(str(label)+" 필드 누락  "+str(key))
	return true

func text_ok(v):
	return v is String and not v.strip_edges().is_empty()

func numeric(n):
	return (n is int or n is float) and is_finite(float(n))

func whole(n):
	return numeric(n) and n==floor(n)

func simple_id(key):
	if not text_ok(key) or key.length()>127:return false
	for c in key:
		if not c in "abcdefghijklmnopqrstuvwxyz0123456789_-":return false
	return true

func read_json(path):
	if not FileAccess.file_exists(path):
		problem("파일이 없습니다  "+path)
		return null
	var parser=JSON.new()
	var source=FileAccess.get_file_as_string(path)
	var e=parser.parse(source)
	if e!=OK:
		problem("%s · %s줄  %s"%[path,parser.get_error_line(),parser.get_error_message()])
		return null
	var value=Numbers.read(source)
	if value==null:problem("숫자나 중복된 키를 확인하세요  "+path)
	return value

func index_table(key):
	var path="res://content/"+key+".json"
	var t=read_json(path)
	if not t is Array and not t is Dictionary:return problem("표 형식 오류  "+key)
	if t.is_empty() and key not in ["card_frames","compositions","lids","drape"]:return problem("빈 표  "+key)
	if key in LISTS:
		if not t is Array:return problem("목록 형식이 필요합니다  "+key)
		var data={}
		for item in t:
			if not require(item,["id"],key):continue
			var id=item.id
			if not simple_id(id):
				problem("ID 형식  %s · %s"%[key,id])
				continue
			if id in data:problem("중복 ID  %s · %s"%[key,id])
			data[id]=item
		ids[key]=data
	elif not t is Dictionary:return problem("객체 형식이 필요합니다  "+key)
	tables[key]=t
	records[key]={"file":path,"sha256":FileAccess.get_sha256(path),"entries":t.size()}
	return true

func register(path,key,prefix):
	if not text_ok(path) or not path.begins_with(prefix) or path.simplify_path()!=path or path.contains("\\") or path.contains(".."):
		return problem("허용되지 않는 경로  %s · %s"%[key,path])
	if not FileAccess.file_exists(path):return problem("소스가 없습니다  %s · %s"%[key,path])
	var actual=DirAccess.get_files_at(path.get_base_dir())
	if not path.get_file() in actual:return problem("대소문자를 확인하세요  "+path)
	var sha=FileAccess.get_sha256(path)
	if not sha:return problem("파일을 읽지 못했습니다  "+path)
	raw_files[path]=sha
	return true

func open_bitmap(path,key,prefix="res://art/"):
	if not register(path,key,prefix):return null
	var data=Image.load_from_file(ProjectSettings.globalize_path(path))
	if data==null or data.is_empty():
		problem("이미지를 읽을 수 없습니다  "+path)
		return null
	return data

func grid_ok(grid):
	return grid is Array and grid.size()==2 and whole(grid[0]) and whole(grid[1]) and grid[0]>=1 and grid[1]>=1

func inspect_image(key):
	var spec=tables.textures[key]
	if not simple_id(key):return problem("텍스처 ID  "+str(key))
	if not require(spec,["file","grid"],key):return
	if not grid_ok(spec.grid):return problem("열·행 오류  "+key)
	if str(spec.file).begins_with("res://art/catalog/") or str(spec.file).begins_with("res://art/wardrobe/"):return problem("파생 이미지와 소스를 분리하세요  "+key)
	var image=open_bitmap(spec.file,key)
	if not image:return
	var shape=image.get_size()
	var grid=Vector2i(spec.grid[0],spec.grid[1])
	if shape.x%grid.x or shape.y%grid.y:return problem("셀 경계가 정수가 아닙니다  "+key)
	if key=="realms-expansion":
		var edge=shape/grid
		if edge.x!=edge.y or edge.x<512:notice("전장 권장 크기는 한 칸당 512px 이상의 정사각형입니다  "+key)
		if edge.x>2048:notice("전장 한 칸의 메모리 사용량 확인  "+key)
	if key=="creatures" and (grid!=Vector2i(4,4) or shape.x!=shape.y):return problem("몬스터는 4 × 4 정사각형 시트입니다  "+key)
	if spec.has("span"):
		if not numeric(spec.span) or spec.span<1 or spec.span>shape.x/float(grid.x):return problem("패딩을 뺀 셀 너비 확인  "+key)
	if maxi(shape.x,shape.y)>4096:notice("저사양 기기에서 크기 확인  "+key)
	if spec.file in source_paths:notice("소스를 함께 사용함  %s · %s"%[key,source_paths[spec.file]])
	source_paths[spec.file]=key
	sizes[key]=shape
	atlas[key]=grid.x*grid.y
	media[key]={"sha256":raw_files[spec.file],"file":spec.file,"grid":[grid.x,grid.y],"size":[shape.x,shape.y]}
	if key.begins_with("unit-"):
		if grid!=Vector2i(2,2) or shape.x!=shape.y or shape.x<1024:return problem("캐릭터 시트는 2 × 2, 정사각형, 최소 1024px입니다  "+key)
		if image.detect_alpha()==Image.ALPHA_NONE:return problem("캐릭터 시트에 알파 채널이 없습니다  "+key)
		var side=shape.x/2
		var cels=[]
		for frame in 4:
			var box=Rect2i((frame%2)*side,(frame/2)*side,side,side)
			var cel=image.get_region(box)
			var rect=cel.get_used_rect()
			if rect.get_area()<side*side*.02:problem("비어 있는 방향  %s [%d]"%[key,frame])
			if rect.get_area()==side*side:notice("끝까지 채워진 방향  %s [%d]"%[key,frame])
			cels.append([rect.position.x,rect.position.y,rect.size.x,rect.size.y])
		media[key].cels=cels
	elif key.begins_with("memory-"):
		if shape.y<shape.x:notice("가로형 추억 그림의 액자 확인  "+key)

func frame_ok(key,index,where):
	if not key in atlas or not whole(index) or index<0 or index>=atlas[key]:
		return problem("셀 범위 초과  %s · %s [%s]"%[where,key,index])
	return true


func inspect_hero(id,h):
	var label="동료 "+id
	if not require(h,["name","title","color","rarity","art","skill","trait","roles","role","gives","prefers","shape","damage","attack","range","interval","radius","hidden","heightGroup"],label):return
	if not text_ok(h.name) or h.rarity not in tables.journey.RARITIES:problem("이름 또는 등급  "+id)
	if not h.hidden is bool:problem("hidden 값은 true나 false로 작성합니다  "+id)
	for k in ["damage","range","interval"]:
		if not numeric(h[k]) or h[k]<=0:problem(label+" 수치 오류  "+k)
	for k in ["roles","gives","prefers"]:
		if not h[k] is Array:problem(label+" 목록 필수  "+k)
	if not require(h.art,["atlas","frame","directional","foot","scale"],label+" · art"):return
	if h.art.atlas!="unit-"+id or not h.art.atlas in atlas or h.art.directional!=true:problem(label+" 방향 시트 누락")
	if require(h.art.frame,["x","y","size"],label+" · frame"):
		var f=h.art.frame
		if not whole(f.x) or not whole(f.y) or not whole(f.size) or f.size<1 or f.size>512 or f.x<0 or f.y<0 or f.x>512 or f.y>512:problem(label+" 프레임 좌표 오류")
	if not require(h.trait,["type","text"],label+" · trait"):return
	if not require(h.skill,["type","text","name","cost"],label+" · skill"):return
	if not numeric(h.skill.cost) or h.skill.cost<0:problem(label+" 필살기 비용 확인")
	var v=tables.effects.get(id)
	if require(v,["motion","rot","projectile","contact","emblem","skill","strike","life","punch","voice","accent"],label+" · effects"):
		if not v.has("stance"):
			notice(label+" 기본 공격 연기 사용")
		elif not preload("res://core/attack_frame.gd").valid(v.stance):problem(label+" 공격 동작 또는 발사점 오류")
		else:
			for form in v.stance.get("forms",{}):
				if form in extra_stances or form in ids.companions or not ("unit-"+form) in atlas:
					problem(label+" 특수 동작 이름 중복 또는 그림 누락  "+form)
				extra_stances[form]=id
		if v.has("portrait"):
			var window=v.portrait
			if not preload("res://core/cutin_frame.gd").valid(window):problem(label+" 컷인 구도 오류")
		if v.skill!=h.skill.type:problem(label+" 필살기 이름과 연출 불일치")
		if v.voice not in tables.cues:problem(label+" 효과음 누락")
		if not numeric(v.strike) or not numeric(v.life) or v.life<=0 or v.strike<0 or v.strike>v.life:problem(label+" 연출 시점 오류")
		for action in ["projectile","contact","emblem"]:
			var tile=v[action]
			if tile is Array and tile.size()==2:frame_ok(tile[0],tile[1],label+" "+action)
			else:problem(label+" 이펙트 좌표  "+action)
	var dialogue=tables.dialogue
	for k in ["PARTNER_LINES","GIFT_LINES","FAVORITE_LINES","AFTERWORDS"]:
		if id not in dialogue[k]:problem(label+" 대사 누락  "+k)
	var favorite=tables.garden.FAVORITE.get(id)
	if not favorite in tables.garden.GIFT_IDS:problem(label+" 선호하는 선물 누락")
	var words=dialogue.PARTNER_LINES.get(id)
	if require(words,["talk","greet","close"],label+" · PARTNER_LINES"):
		for k in ["talk","greet"]:
			if not words[k] is Array or words[k].is_empty():problem(label+" 대화 목록 오류  "+k)
	var story=tables.memories.get(id)
	if require(story,["title","unlockBond","paragraphs"],label+" · memories"):
		if not story.paragraphs is Array or story.paragraphs.is_empty():problem(label+" 추억 본문 확인")
		if not "memory-"+id in atlas:problem(label+" 추억 그림 누락")
	if not "eyes-"+id in atlas:notice(label+" 전용 컷인 확인")
	if id in tables.compositions:
		var crop=tables.compositions[id]
		if not crop is Array or crop.size()!=2 or not crop.all(func(x):return numeric(x) and x>=0 and x<=1):problem(label+" 추억 시점 오류")
	if id in tables.card_frames:
		var box=tables.card_frames[id]
		if not box is Dictionary or not numeric(box.get("span",1)) or box.get("span",1)<=0 or not numeric(box.get("x",0)) or not numeric(box.get("y",0)):problem(label+" 소환 카드 좌표 오류")

func inspect_tables():
	var j=tables.journey
	var g=tables.garden
	if not require(j,["MAIN_STAGES","PART_STAGES","CHAPTER_STAGES","RARITIES","BOSSES","BOSS_ORDER","worlds","STAGE_THEMES","DEFAULT_DECK","BLESSINGS"],"journey"):return
	if not require(g,["FAVORITE","GIFT_IDS","CONSTELLATIONS"],"garden"):return
	if not require(tables.dialogue,["PARTNER_LINES","GIFT_LINES","FAVORITE_LINES","AFTERWORDS"],"dialogue"):return
	for key in ["PARTNER_LINES","GIFT_LINES","FAVORITE_LINES","AFTERWORDS"]:
		if not tables.dialogue[key] is Dictionary:return problem("대사표 형식  "+key)
	if not j.RARITIES is Array or not j.DEFAULT_DECK is Array or not j.BOSSES is Dictionary or not g.FAVORITE is Dictionary or not g.GIFT_IDS is Array:return problem("장별 기본 데이터 형식 확인")
	if j.MAIN_STAGES!=(36 if preload("res://core/edition.gd").PUBLIC else 108) or j.STAGES.size()!=j.MAIN_STAGES:problem("판본과 스테이지 수가 다릅니다.")
	if not j.BOSS_ORDER is Array or not j.worlds is Array or not j.STAGE_THEMES is Array or j.CHAPTER_STAGES!=j.BOSS_ORDER.size() or j.worlds.size()!=j.BOSS_ORDER.size():return problem("스테이지 주기와 보스·지형 배정 수 불일치")
	for k in j.BOSS_ORDER:
		var boss=j.BOSSES.get(k)
		if require(boss,["name","pattern","frame"],"보스 "+str(k)):frame_ok(boss.get("atlas","bosses"),boss.frame,k)
	for i in j.worlds:
		if not whole(i) or i<0 or i>=j.STAGE_THEMES.size():problem("지형 인덱스  "+str(i))
	if not "realms-expansion" in atlas:problem("추가 전장 시트가 없습니다.")
	for loc in j.STAGE_THEMES:
		if not require(loc,["world","color","name"],"지형"):continue
		if loc.has("background"):frame_ok("realms-expansion",loc.background,"지형 "+str(loc.name))
	var starting=[]
	for id in j.DEFAULT_DECK:
		if not id in ids.companions or id in starting:problem("첫 편성 ID 확인  "+str(id))
		starting.append(id)
	if starting.size()!=5:problem("첫 편성은 5명입니다.")
	for id in ids.companions:inspect_hero(id,ids.companions[id])
	for id in tables.combat.get("TRANSFORM_ART",{}):
		if not "unit-"+id in atlas:problem("변신 시트 확인  "+id)
	for id in ids.relics:
		var relic=ids.relics[id]
		if require(relic,["name","text","atlas","icon","rarity","scale","color"],id):
			frame_ok(relic.atlas,relic.icon,id)
			if relic.rarity not in j.RARITIES:problem(id+" 유물 등급 오류")
	var steps={}
	for id in ids.requests:
		var r=ids.requests[id]
		if not require(r,["hero","order","title","goal","hint","arrive","thanks"],id):continue
		if not r.hero in ids.companions or not whole(r.order) or r.order<1:
			problem(id+" 의뢰인 또는 순서 오류")
			continue
		if not steps.has(r.hero):steps[r.hero]=[]
		if r.order in steps[r.hero]:problem(id+" 의뢰 순서 중복")
		steps[r.hero].append(r.order)
	for id in ids.companions:
		if not steps.get(id,[]).size()==3:notice("의뢰 세 편의 연결 확인  "+id)
	for star in g.CONSTELLATIONS:
		if require(star,["id","stars","lines","ratio"],"별자리"):
			if not "library-"+star.id in atlas:problem("별자리 원화 누락  "+star.id)
	for id in tables.cues:
		if not simple_id(id):problem("효과음 이름 오류  "+str(id))
		elif require(tables.cues[id],["group","detune","gain","priority","gap"],id):
			sound("res://audio/cues/"+id+".wav",id)
			var clip=tables.cues[id]
			if clip.group not in ["interface","hero","strikes","shots","danger"]:problem("음원 분류 확인  "+id)
			if clip.has("alternates"):
				var group=clip.alternates
				if not (group is Array) or group.is_empty() or group.size()>32:
					problem("효과음 변주 목록 확인  "+id)
				else:
					var unique={id:true}
					for alternate in group:
						if not (alternate is String) or unique.has(alternate) or not tables.cues.get(alternate) is Dictionary:
							problem("효과음 변주 연결 확인  "+id)
							continue
						unique[alternate]=true
						var other=tables.cues[alternate]
						if other.get("group")!=clip.group or other.get("priority")!=clip.priority or other.get("gap")!=clip.gap or other.has("alternates"):
							problem("변주의 분류·우선순위·간격 확인  "+id+"  "+alternate)
			for prop in ["detune","gain","priority","gap"]:
				if not numeric(clip[prop]):problem("음원 속성 확인  "+id+"  "+prop)


func inspect_lids():
	if not "lids" in tables:return
	var cover=open_bitmap("res://art/catalog/lids.png","lids")
	if not cover:return
	var frame=Rect2i(Vector2i.ZERO,cover.get_size())
	var missing=[]
	for id in ids.companions:
		if id not in tables.lids:missing.append(id)
	for id in tables.lids:
		var coord=tables.lids[id]
		if id not in ids.companions or not coord is Array or coord.size()!=6 or not coord.slice(0,5).all(func(x):return whole(x)):
			problem("표정 정보 확인  "+id)
			continue
		if not frame.encloses(Rect2i(coord[2],coord[3],176,292)):problem("표정 프레임이 시트를 벗어났습니다  "+id)
		if not Rect2i(0,0,512,512).encloses(Rect2i(coord[0],coord[1],176,92)):problem("눈 위치가 몸체를 벗어났습니다  "+id)
		if not "unit-"+id in media:continue
		var f=ids.companions[id].art.frame
		if media["unit-"+id].sha256!=coord[5] or f.x!=coord[0]+88 or f.y!=coord[1]+16:missing.append(id)
	if missing:notice("눈 위치 확인 전 원화 유지  "+", ".join(missing))

func source_token():
	# Only inputs used to generate the catalog and split sheets.
	var units=[]
	var books=[]
	var sprites=[]
	for id in ids.companions:
		var art=ids.companions[id].art
		books.append([id,art.frame,art.get("catalog",{}),media["memory-"+id].sha256])
	for key in media:
		if key.begins_with("unit-"):units.append([key,media[key].sha256])
	for id in ids.relics:
		var relic=ids.relics[id]
		var m=media[relic.atlas]
		sprites.append([id,relic.atlas,relic.icon,m.grid,m.sha256])
	var landscape=media["realms-expansion"]
	return JSON.stringify([units,books,sprites,landscape.grid,landscape.sha256,tables.portrait_crops,tables.journey.BOSSES,media.bosses.sha256,media["bosses-expansion"].sha256], "",true,true).sha256_text()

func inspect_catalog():
	var b=tables.get("regions")
	if not require(b,["face_source","figures","side","sheets","single"],"regions"):return
	for sub in ["face_source","figures","side","sheets","single"]:
		if not b[sub] is Dictionary:return problem("도감 표 형식 확인  "+sub)
	if b.get("inputs")!=source_token():problem("도감 제작 이후에 원화 또는 배치가 바뀌었습니다. rebuild_art.gd를 실행하세요.")
	for k in media:
		if not k.begins_with("unit-"):continue
		var id=k.trim_prefix("unit-")
		var used=b.figures.get(id)
		var actual=media[k].cels[0]
		if b.face_source.get(id)!=media[k].sha256:problem("도감과 캐릭터 원화 불일치  "+id+" · rebuild_art.gd 실행")
		if b.side.get(id)!=media[k].size[0]/2:problem("도감과 캐릭터 너비 불일치  "+id)
		# GDScript Array equality is type-sensitive (JSON float vs Image int).
		if not used is Array or used.size()!=4 or not [0,1,2,3].all(func(j):return numeric(used[j]) and used[j]==actual[j]):
			problem("도감과 캐릭터 영역 불일치  %s · %s / %s"%[id,str(used),str(actual)])
	for book in ["faces","figures","album","royal","relics"]:
		var sheet=b.sheets.get(book)
		if not require(sheet,["file","frames"],book):continue
		if not sheet.frames is Dictionary or sheet.file!="res://art/catalog/"+str(book)+".png":
			problem("아틀라스 확인  "+book)
			continue
		var image=open_bitmap(sheet.file,book,"res://art/catalog/")
		if not image:continue
		var area=Rect2i(Vector2i.ZERO,image.get_size())
		for id in ids.relics if book=="relics" else tables.journey.BOSSES if book=="royal" else ids.companions:
			var f=sheet.frames.get(id)
			if not f is Array or f.size()!=4 or not f.all(func(x):return whole(x)) or f[2]<=0 or f[3]<=0 or not area.encloses(Rect2i(f[0],f[1],f[2],f[3])):
				problem("도감 셀 확인  %s · %s"%[book,id])
	for id in ids.relics:
		var item=ids.relics[id]
		if not item.atlas in sizes:continue
		var assets_by_key=b.single.get(item.atlas,{})
		if not assets_by_key is Dictionary:
			problem("유물 파일 경로 오류  "+id)
			continue
		var path=assets_by_key.get(str(int(item.icon)))
		if not path:problem("유물 단독 파일 누락  "+id)
		else:register(path,id,"res://art/catalog/objects/")

	var sky="realms-expansion"
	var land=b.single.get(sky)
	if not land is Dictionary or land.size()!=atlas[sky]:
		problem("지역별 전장 분리 누락  ·  rebuild_art.gd 실행")
	else:
		for idx in atlas[sky]:
			var img=land.get(str(idx))
			if img!="res://art/catalog/objects/realms-expansion-"+str(idx)+".png":
				problem("전장 그림 경로 확인  "+str(idx))
				continue
			var page=open_bitmap(img,sky,"res://art/catalog/objects/")
			var layout=tables.textures[sky].grid
			if page and page.get_size()*Vector2i(layout[0],layout[1])!=sizes[sky]:problem("전장 분할 크기 확인  "+str(idx))

	if not b.get("outputs") is Dictionary:return problem("도감 생성 표가 없습니다. rebuild_art.gd를 실행하세요.")
	for file in raw_files:
		if file.begins_with("res://art/catalog/") and file!="res://art/catalog/lids.png" and b.outputs.get(file)!=raw_files[file]:
			problem("도감 출력 변경  "+file+" · rebuild_art.gd 실행")

func sound(path,key):
	if not register(path,key,"res://audio/"):return
	var wav=FileAccess.open(path,FileAccess.READ)
	if not wav or wav.get_length()<45:
		problem("음원 누락  "+path)
		return
	var bytes=wav.get_buffer(12)
	if bytes.slice(0,4).get_string_from_ascii()!="RIFF" or bytes.slice(8,12).get_string_from_ascii()!="WAVE" or bytes.decode_u32(4)+8>wav.get_length():problem("WAV 파일 확인  "+path)
	wav.close()

func inspect_other():
	for book in preload("res://audio/conductor.gd").SCORES.values():
		for track in book.values():
			var file="res://audio/"+track.file
			if file.ends_with(".wav"):sound(file,track.file.get_basename())
			elif register(file,track.file.get_basename(),"res://audio/") and FileAccess.get_file_as_bytes(file).slice(0,4).get_string_from_ascii()!="OggS":problem("OGG 파일 확인  "+file)
	for k in ["Cinzel.ttf","GowunBatang-Bold.ttf","Jua-Regular.ttf","PretendardVariable.ttf"]:
		register("res://fonts/"+k,k,"res://fonts/")
	for k in ["background.png","foreground.png","garden.ico","garden.png","loading.png","phone.png","silhouette.png","terrace.png","terrace_small.png","folio.png","atlas.png"]:
		register("res://art/studio/"+k,k,"res://art/studio/")
	for place in preload("res://core/scenery.gd").NAMES:
		var asset=preload("res://core/scenery.gd").source(place)
		register(asset,asset.get_file(),"res://art/studio/")
	register("res://default_bus_layout.tres","AudioBusLayout","res://")
	for f in DirAccess.get_files_at("res://art/ui/"):
		if f.get_extension()=="svg":register("res://art/ui/"+f,f,"res://art/ui/")

func inspect_course():
	var course=tables.course
	if not require(course,["lectures","terms"],"커리큘럼"):return
	var lessons={}
	var questions={}
	for section in ["lectures","terms"]:
		if not course[section] is Array or course[section].is_empty():
			problem("강의 또는 용어 누락  "+section)
			continue
		var fields=["no","title","titleJa","core","subtitle","analogy","body","principles","confusion","point","oneLine"] if section=="lectures" else ["termJa","termKo","explain","hint"]
		for entry in course[section]:
			if not require(entry,["id","category","quizzes"]+fields,section):continue
			if not text_ok(entry.id) or lessons.has(entry.id):
				problem("중복되거나 잘못된 학습 ID  "+str(entry.id))
				continue
			lessons[entry.id]=true
			if section=="lectures" and (not entry.body is Array or not entry.principles is Array or not whole(entry.no)):problem("강의 형식  "+entry.id)
			if not entry.quizzes is Array or entry.quizzes.is_empty():
				problem("문제 누락  "+entry.id)
				continue
			for q in entry.quizzes:
				if not require(q,["id","prompt","choices","answer","explain","source"],entry.id):continue
				if not text_ok(q.id) or questions.has(q.id):
					problem("중복되거나 잘못된 문항 ID  "+str(q.id))
					continue
				questions[q.id]=true
				if not text_ok(q.prompt) or not text_ok(q.explain):problem("문제 또는 해설 누락  "+q.id)
				if not q.choices is Array or q.choices.size()<2 or q.choices.size()>10 or q.choices.any(func(v):return not text_ok(v)):
					problem("선택지 확인  "+q.id)
				elif not whole(q.answer) or q.answer<0 or q.answer>=q.choices.size():problem("정답 범위 확인  "+q.id)

func scan(derived=true):
	if not Edition.PUBLIC:
		index_table("course")
		if not problems:inspect_course()
	elif FileAccess.file_exists("res://content/course.json"):
		problem("체험판에는 학습 데이터를 포함하지 않습니다.")
	for k in INPUTS+LISTS+["lids","drape"]+(["regions"] if derived else []):index_table(k)
	if problems:return false
	for k in tables.textures:inspect_image(k)
	inspect_tables()
	if problems:return false
	inspect_other()
	inspect_lids()
	inspect_drape()
	if derived:inspect_catalog()
	return problems.is_empty()

func payload():
	return {"version":1,"tables":records,"sources":media,"files":raw_files}

func changes():
	var dirty=[]
	if not FileAccess.file_exists(APPROVAL):return ["기준표 없음"]
	var approved=read_json(APPROVAL)
	if not require(approved,["files","tables"],APPROVAL):return ["기준표 확인"]
	var live=payload()
	for k in ["tables","files"]:
		for key in live[k]:
			if key not in approved[k]:dirty.append("+ "+key)
			elif k=="files" and live[k][key]!=approved[k][key] or k=="tables" and live[k][key].sha256!=approved[k][key].sha256:dirty.append("~ "+key)
		for key in approved[k]:
			if key not in live[k]:dirty.append("- "+key)
	return dirty

func print_summary():
	for n in notices:print("REVIEW  ",n)
	if problems:
		for p in problems:printerr("INVALID  ",p)
		printerr(issue_count," issue(s)")
		return
	print("CHECKED  ",ids.companions.size()," companions / ",ids.relics.size()," relics / ",ids.requests.size()," requests / ",media.size()," textures / ",tables.cues.size()," sounds / ",records.size()," tables")


func inspect_drape():
	var waiting=[]
	for id in ids.companions:
		if id not in tables.drape:waiting.append(id)
	for id in tables.drape:
		if id not in ids.companions:
			problem("동료 정보가 없는 장식  "+id)
			continue
		var item=tables.drape[id]
		var why=Pattern.inspect(item)
		if why:
			problem("장식 · %s · %s"%[id,why])
			continue
		var path="res://art/wardrobe/"+id+".png"
		var sheet=open_bitmap(path,id,"res://art/wardrobe/")
		if not sheet:continue
		if sheet.get_size()!=Vector2i(1024,1024) or sheet.detect_alpha()==Image.ALPHA_NONE:
			problem("장식 시트는 1024 × 1024 알파 이미지입니다  "+id)
			continue
		if raw_files[path]!=item.sha256:problem("장식 시트가 제작 기록과 다릅니다  "+id)
		for part in item.parts:
			var r=part.region
			if not sheet.get_region(Rect2i(r[0],r[1],r[2],r[3])).get_used_rect().has_area():problem("빈 장식  %s · %s"%[id,part.name])
		var src=media["unit-"+id]
		if item.match!=src.sha256 or not Pattern.aligned(item,ids.companions[id].art.frame,src.size[0]/2):waiting.append(id)
	if waiting:notice("장식 위치 확인 전 원화 유지  "+", ".join(waiting))
	for file in DirAccess.get_files_at("res://art/wardrobe/"):
		if file.get_extension()=="png" and file.get_basename() not in tables.drape:notice("기록에 없는 장식 시트  "+file)
