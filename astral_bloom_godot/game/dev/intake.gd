extends RefCounted
## Append-only registration. The three authoritative documents remain byte-identical
## outside their selected array. Preview and commit are checked against the same bytes.
const TABLES=["data/art.json","data/presentation.json","data/catalog.json"]
var base=ProjectSettings.globalize_path("res://../").simplify_path().trim_suffix("/")
var project=base+"/game"
var input_dir=base+"/입고/"
var original={}
var docs={}
var replacements={}
var draft={}
var error=""
var receipt=""
var staged_source=""
var seen=PackedByteArray()
var image
var ready=false

func fail(reason):
	error=reason
	return false

func load_tables():
	ready=false
	original.clear()
	docs.clear()
	abort()
	for key in TABLES:
		var f=project+"/"+key
		if not FileAccess.file_exists(f):return fail("파일을 찾지 못했습니다.  "+key)
		original[key]=FileAccess.get_file_as_bytes(f)
		var j=JSON.new()
		if j.parse(original[key].get_string_from_utf8())!=OK or not j.data is Dictionary:
			return fail(key+"의 JSON을 확인하세요.")
		docs[key]=j.data
	for group in ["heroes","costumes"]:
		var n=docs[TABLES[2]].get(group.to_upper(),[]).size()
		if n==0 or docs[TABLES[0]].get(group,[]).size()!=n or docs[TABLES[1]].get(group,[]).size()!=n:
			return fail(group+"의 목록 길이가 서로 다릅니다. 먼저 에셋 검사를 실행하세요.")
	ready=true
	return true

func abort():
	draft={}
	replacements={}
	error=""

func load_image(src):
	abort()
	image=null
	staged_source=""
	seen=PackedByteArray()
	var file=src.replace("\\","/").simplify_path()
	if not file.begins_with(input_dir) or file.get_extension().to_lower()!="png" or not FileAccess.file_exists(file):
		return fail("입고 폴더에 넣은 PNG 한 장을 놓아 주세요.")
	var handle=FileAccess.open(file,FileAccess.READ)
	if not handle or handle.get_length()<33 or handle.get_length()>67108864:return fail("PNG 파일 크기를 확인하세요. 최대 64MB까지 읽습니다.")
	handle.big_endian=true
	if handle.get_32()!=0x89504e47 or handle.get_32()!=0x0d0a1a0a:return fail("확장자와 이미지 형식이 다릅니다.")
	handle.seek(16)
	var w=handle.get_32()
	var h=handle.get_32()
	if w>4096 or w<1 or w!=h:return fail("원화가 늘어나지 않게 정사각형 투명 캔버스에 배치하세요. 한 변은 4,096픽셀까지 지원합니다.")
	handle.seek(0)
	var bytes=handle.get_buffer(handle.get_length())
	handle.close()
	var im=Image.new()
	if im.load_png_from_buffer(bytes)!=OK or im.is_empty() or not im.get_used_rect().has_area():return fail("그림이 비어 있거나 손상됐습니다.")
	if im.detect_alpha()==Image.ALPHA_NONE:return fail("캐릭터 바깥이 투명한 PNG가 필요합니다.")
	image=im
	staged_source=file
	seen=bytes
	return true

func append_item(key,group,value):
	var raw=original[key].get_string_from_utf8()
	var pos=raw.find('"'+group+'"')
	if pos<0:return false
	var start=raw.find("[",pos)
	if start<0:return false
	var nesting=1
	var quoted=false
	var escaped=false
	var i=start+1
	while i<raw.length() and nesting>0:
		var c=raw[i]
		if escaped:escaped=false
		elif quoted and c=="\\":escaped=true
		elif c=='"':quoted=not quoted
		elif not quoted and c=="[":nesting+=1
		elif not quoted and c=="]":nesting-=1
		i+=1
	if nesting:return false
	var rendered=JSON.stringify(value,"  ",false).replace("\n","\n    ")
	var lhs=raw.substr(0,i-1)
	var text=lhs.rstrip(" \n\r\t")+",\n    "+rendered+"\n  "+raw.substr(i-1)
	var expected=docs[key].duplicate(true)
	expected[group].append(JSON.parse_string(JSON.stringify(value,"",false)))
	var j=JSON.new()
	if j.parse(text)!=OK or j.data!=expected:return false
	replacements[key]=text.to_utf8_buffer()
	return true

func unchanged():
	if not ready:return fail("목록을 다시 열어 주세요.")
	if not image or staged_source.is_empty() or not FileAccess.file_exists(staged_source) or FileAccess.get_file_as_bytes(staged_source)!=seen:
		return fail("입고 이미지가 바뀌었습니다. 다시 놓아 주세요.")
	for key in TABLES:
		var f=project+"/"+key
		if not FileAccess.file_exists(f) or original[key]!=FileAccess.get_file_as_bytes(f):return fail("사용 중 목록이 바뀌었습니다. 등록 창을 다시 열어 주세요.")
	return true

func prepare(group,id,label,en,title,quote,owner,tier,anchor,hidden):
	abort()
	if group not in ["heroes","costumes"]:return fail("추가할 종류를 선택하세요.")
	if not image:return fail("입고 폴더에 넣은 PNG를 이 창에 놓아 주세요.")
	if not unchanged():return false
	if not RegEx.create_from_string("^[a-z][a-z0-9-]{1,47}$").search(id):return fail("ID는 영문 소문자로 시작하고 소문자, 숫자, 하이픈으로 2~48자를 적어 주세요.")
	if label.is_empty():return fail("한글 이름을 입력하세요.")
	var c=docs[TABLES[2]]
	if not (owner>=0 and owner<c.HEROES.size()):return fail("수호자를 선택하세요.")
	if not (anchor.x>=0 and anchor.x<=1 and anchor.y>=0 and anchor.y<=1):return fail("그림 안에서 얼굴의 중심을 선택하세요.")
	var eyes=[round(anchor.x*10000.)/10000.,round(anchor.y*10000.)/10000.]
	var every=c[group.to_upper()]
	for row in every:
		if row.id==id:return fail("이미 사용 중인 ID입니다. 다른 ID로 바꿔 주세요.")
	var hero=c.HEROES[owner]
	var item
	if group=="heroes":
		if en.is_empty() or quote.is_empty() or title.is_empty():return fail("영문 표기와 칭호, 한마디를 채워 주세요.")
		item=hero.duplicate(true)
		item.id=id
		item.name=label
		item.en=en
		item.title=title
		item.quote=quote
		item.description=title+" · "+quote
		item.kit=int(hero.get("kit",owner))
		item.hidden=hidden
	else:
		if hero.get("hidden",false):return fail("의상실에 표시되는 일반 수호자를 선택하세요.")
		if tier=="miracle" or not c.COSTUME_TIERS.any(func(t):return t.id==tier):return fail("판매할 의상 등급을 선택하세요.")
		item={"id":id,"hero":owner,"name":label,"tier":tier}
	var file="art/"+group+"/add-"+id+".png"
	if FileAccess.file_exists(project+"/"+file) or docs[TABLES[0]][group].has("res://"+file):return fail("목적지 이미지가 이미 있습니다. ID를 바꿔 주세요.")
	replacements[file]=seen
	for i in TABLES.size():
		if not append_item(TABLES[i],group.to_upper() if i==2 else group,["res://"+file,eyes,item][i]):
			return fail(TABLES[i]+" 보존 검사를 통과하지 못했습니다.")
	draft={"item":item,"group":group,"row":every.size(),"eyes":eyes,"file":file,"parent":hero.name}
	return true

func exact_write(file,bytes):
	if DirAccess.make_dir_recursive_absolute(file.get_base_dir())!=OK:return false
	var out=FileAccess.open(file,FileAccess.WRITE)
	if not out:return false
	out.store_buffer(bytes)
	out.flush()
	out.close()
	return FileAccess.get_file_as_bytes(file)==bytes

func commit():
	if not draft or not unchanged():return false
	var stamp=Time.get_datetime_string_from_system().replace(":","-")+"-"+str(Time.get_ticks_usec())
	var history=base+"/work/asset-history/"+stamp
	if DirAccess.dir_exists_absolute(history):return fail("이력 폴더 충돌입니다. 다시 시도하세요.")
	for key in TABLES:
		if not exact_write(history+"/"+key,original[key]):return fail("기존 데이터 보관에 실패했습니다.")
	if not exact_write(history+"/addition.json",JSON.stringify(draft,"  ").to_utf8_buffer()):return fail("등록 내역을 보관할 수 없습니다.")
	var ordered=[draft.file]+TABLES
	for key in ordered:
		if not exact_write(history+"/pending/"+key,replacements[key]):return fail("새 파일 사전 검사에 실패했습니다.")
	if not unchanged():return false
	var moved=[]
	for key in ordered:
		var dst=project+"/"+key
		var okay=(not FileAccess.file_exists(dst)) if key==draft.file else FileAccess.file_exists(dst) and FileAccess.get_file_as_bytes(dst)==original[key]
		if okay and DirAccess.rename_absolute(history+"/pending/"+key,dst)==OK:
			moved.push_front(key)
			if FileAccess.get_file_as_bytes(dst)==replacements[key]:continue
		var failed=[]
		for done in moved:
			var current=project+"/"+done
			if FileAccess.get_file_as_bytes(current)!=replacements[done]:failed.append(done)
			elif done==draft.file:
				if DirAccess.rename_absolute(current,history+"/pending/"+done)!=OK:failed.append(done)
			elif not exact_write(current,original[done]):failed.append(done)
		if failed:return fail("복구 확인 필요   "+stamp+"   "+str(failed))
		return fail("등록을 중단하고 변경분을 되돌렸습니다. 원래 파일은 이력에 보관했습니다.")
	receipt=stamp
	ready=false
	return true
