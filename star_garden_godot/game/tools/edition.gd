extends RefCounted
## The source project is only read. All edits, logs and derived sheets go to
## a fresh sibling directory. A failed attempt never gets a "ready" marker.
const Numbers=preload("res://core/number_io.gd")
const FOLDERS=["art","audio","audit","combat","content","core","field","fonts","profile","scenes","tools","ui"]
const FILES=["project.godot","default_bus_layout.tres","export_presets.cfg","game.gd","game.gd.uid",".gitignore"]
const TYPES=["import","png","uid","gd","wav","svg","webp","gdshader","json","ttf","txt","tscn","tres","gdshaderinc","ico"]
const BASE_TABLES=["companions","compositions","effects","textures"]
const MAX_BYTES=64*1024*1024
var message=""
var stage_path=""
var project=""
var changed=[]
var references={}
var source_hashes={}
var edit_files={}
var warnings=[]
var steps=[]
var selected={}
var guard=Mutex.new()
var step="담아 둔 항목을 확인하고 있습니다."

func heading(value):
	guard.lock()
	step=value
	guard.unlock()

func status():
	guard.lock()
	var now=step
	guard.unlock()
	return now

static func checksum(bytes):
	var d=HashingContext.new()
	d.start(HashingContext.HASH_SHA256)
	d.update(bytes)
	return d.finish().hex_encode()

static func relative_media(spec):
	var p=str(spec.get("file",""))
	if not p.begins_with("res://art/") or p.simplify_path()!=p or p.contains("\\") or p.contains(".."):return ""
	return p.trim_prefix("res://")

static func read_bytes(path):
	var f=FileAccess.open(path,FileAccess.READ)
	if not f:return PackedByteArray()
	var size=f.get_length()
	if size<1 or size>MAX_BYTES:
		f.close()
		return PackedByteArray()
	var bytes=f.get_buffer(size)
	f.close()
	return bytes if bytes.size()==size else PackedByteArray()

static func inspect(key,spec,file):
	var name_=relative_media(spec)
	var ext=name_.get_extension().to_lower()
	if name_.is_empty() or ext not in ["png","webp"]:return {"issue":"이 항목은 이미지 교체를 지원하지 않습니다."}
	if file.get_extension().to_lower()!=ext:return {"issue":ext.to_upper()+" 형식의 그림을 선택하세요."}
	var source_hash=FileAccess.get_sha256(spec.file)
	if not source_hash:return {"issue":"현재 그림을 읽을 수 없습니다."}
	var bytes=read_bytes(file)
	if not bytes:return {"issue":"선택한 파일을 읽을 수 없습니다. 파일 크기는 64 MiB까지입니다."}
	var digest=checksum(bytes)
	if digest==source_hash:return {"issue":"현재 그림과 같은 파일입니다."}
	var img=Image.new()
	if ext=="png":
		if bytes.size()<33 or bytes.slice(0,8).hex_encode()!="89504e470d0a1a0a":return {"issue":"PNG 파일 헤더를 확인하세요."}
		var w=bytes[16]*16777216+bytes[17]*65536+bytes[18]*256+bytes[19]
		var h=bytes[20]*16777216+bytes[21]*65536+bytes[22]*256+bytes[23]
		if mini(w,h)<1 or maxi(w,h)>8192 or w*h>33554432:return {"issue":"가로·세로 8192px, 전체 3355만 픽셀까지 미리 볼 수 있습니다."}
	var err=img.load_png_from_buffer(bytes) if ext=="png" else img.load_webp_from_buffer(bytes)
	if err!=OK or img.is_empty():return {"issue":"이미지를 해석할 수 없습니다."}
	var size=img.get_size()
	var shape=Vector2i(spec.grid[0],spec.grid[1])
	if shape.x<=0 or shape.y<=0 or size.x%shape.x or size.y%shape.y:return {"issue":"셀 경계가 정수로 나누어지지 않습니다.  %d × %d 격자"%[shape.x,shape.y]}
	var cell=size/shape
	if key.begins_with("unit-"):
		if size.x!=size.y or size.x<1024 or shape!=Vector2i(2,2):return {"issue":"네 방향 정사각 시트가 필요합니다. 최소 1024 × 1024px입니다."}
		if img.detect_alpha()==Image.ALPHA_NONE:return {"issue":"캐릭터 배경이 불투명합니다. 투명 영역이 있는 시트를 사용하세요."}
		for n in 4:
			var tile=img.get_region(Rect2i(Vector2i(n%2,n/2)*cell,cell))
			if tile.get_used_rect().get_area()<cell.x*cell.y*.02:return {"issue":"%d번째 칸의 그림이 비어 있습니다."%(n+1)}
	if key=="creatures" and size.x!=size.y:return {"issue":"적 시트는 가로와 세로의 길이가 같아야 합니다."}
	if spec.has("span") and spec.span>cell.x:return {"issue":"표시할 셀 영역이 그림보다 큽니다."}
	return {"image":img,"input":file,"digest":digest,"previous":source_hash,"key":key,"rel":name_,"width":size.x,"height":size.y,"cell":cell}

static func base():
	var snap={}
	for name_ in BASE_TABLES:snap[name_]=FileAccess.get_sha256("res://content/"+name_+".json")
	return snap

func problem(note):
	if not message:message=note
	return false

func receive(plan):
	if plan.is_empty():return problem("담아 둔 변경이 없습니다.")
	var actors=Numbers.read(FileAccess.get_file_as_string("res://content/companions.json"))
	var effects=Numbers.read(FileAccess.get_file_as_string("res://content/effects.json"))
	var anchors=Numbers.read(FileAccess.get_file_as_string("res://content/compositions.json"))
	var tex=Numbers.read(FileAccess.get_file_as_string("res://content/textures.json"))
	if not effects is Dictionary or not actors is Array or not anchors is Dictionary or not tex is Dictionary:return problem("기준 데이터 파일을 확인하세요.")
	var ids={}
	for row in actors:ids[row.id]=row
	var tables={}
	for change in plan.values():
		var id=change.id
		var kind=change.kind
		if kind=="image":
			if id not in tex:return problem("목록에서 빠진 그림입니다.  "+id)
			var res=inspect(id,tex[id],change.input)
			if "issue" in res:return problem(id+"   "+res.issue)
			if res.digest!=change.digest or res.previous!=change.previous:return problem("미리 본 뒤 그림이 바뀌었습니다. 다시 비교하세요.  "+id)
			if res.rel in edit_files:return problem("같은 그림이 두 번 지정되었습니다.  "+res.rel)
			edit_files[res.rel]={"input":res.input,"digest":res.digest}
			selected[res.rel]=res.previous
			changed.append({"kind":kind,"id":id,"path":res.rel,"before":res.previous,"after":res.digest,"size":[res.width,res.height]})
			if id.begins_with("unit-"):warnings.append(id+"  ·  교체 후 눈과 장식, 기본 공격 발사점을 확인하세요.")
			if id.begins_with("memory-"):warnings.append(id+"  ·  필살기 컷인과 액자 구도를 확인하세요.")
		elif kind=="stance":
			if id not in ids or id not in effects or not preload("res://core/attack_frame.gd").same_set(effects[id].get("stance"),change.value):return problem("공격 동작 또는 발사점 오류  "+id)
			changed.append({"kind":kind,"id":id,"table":"effects","before":effects[id].get("stance"),"after":change.value})
			effects[id].stance=change.value
			tables["effects"]=true
		elif kind=="skill":
			if id not in ids or id not in effects or not preload("res://core/cutin_frame.gd").valid(change.value):return problem("컷인 구도 오류  "+id)
			changed.append({"kind":kind,"id":id,"table":"effects","before":effects[id].get("portrait"),"after":change.value})
			effects[id].portrait=change.value
			tables["effects"]=true
		elif kind in ["crop","print"]:
			if id not in ids:return problem("동료 ID를 다시 확인하세요.  "+id)
			var dest="companions" if kind=="crop" else "compositions"
			var initial=ids[id].art.get("catalog",null) if kind=="crop" else anchors.get(id)
			var v=change.value
			if kind=="crop":
				if not v is Dictionary or not v.has_all(["zoom","x","y"]) or v.size()!=3 or not v.x is int or not v.y is int or abs(v.x)>512 or abs(v.y)>512 or not (v.zoom>=.5 and v.zoom<=2.4):return problem("도감 좌표 오류  "+id)
				ids[id].art.catalog=v
			else:
				if not v is Array or v.size()!=2 or not v.all(func(x):return (x is float or x is int) and x>=0 and x<=1):return problem("추억 구도 오류  "+id)
				anchors[id]=v
			changed.append({"kind":kind,"id":id,"table":dest,"before":initial,"after":v})
			tables[dest]=true
		else:return problem("알 수 없는 수정입니다.")
	for table in tables:
		var next=actors if table=="companions" else effects if table=="effects" else anchors
		var data=JSON.stringify(next,"  ",false,true)+"\n"
		if Numbers.read(data)!=next:return problem("숫자나 문자가 바뀔 수 있어 중단했습니다.  "+table)
		edit_files["content/"+table+".json"]={"data":data.to_utf8_buffer()}
	return true


static func _store(file,buf):
	var target=FileAccess.open(file,FileAccess.WRITE)
	if not target:return false
	target.store_buffer(buf)
	var ok=target.get_error()==OK
	target.close()
	return ok and FileAccess.get_sha256(file)==checksum(buf)

func _transfer(rel):
	var src="res://"+rel
	var dst=project.path_join(rel)
	if not FileAccess.file_exists(src):return problem("필수 파일을 찾을 수 없습니다.  "+rel)
	var digest=FileAccess.get_sha256(src)
	if digest.is_empty() or selected.get(rel,digest)!=digest:return problem("원본 파일의 변경을 감지했습니다. 검수실을 다시 여세요.  "+rel)
	source_hashes[rel]=digest
	if rel in edit_files:
		var patch=edit_files[rel]
		var bytes=patch.data if "data" in patch else read_bytes(patch.input)
		if not bytes or ("digest" in patch and checksum(bytes)!=patch.digest):return problem("선택한 그림을 다시 확인하세요.  "+rel)
		if not _store(dst,bytes):return problem("수정본 저장 실패  "+rel)
		return true
	if DirAccess.copy_absolute(ProjectSettings.globalize_path(src),dst)!=OK or FileAccess.get_sha256(dst)!=digest:return problem("사본 검증 실패  "+rel)
	return true

func _tree(rel):
	var dir=DirAccess.open("res://"+rel)
	if not dir or DirAccess.make_dir_recursive_absolute(project.path_join(rel))!=OK:return problem("폴더 접근 실패  "+rel)
	for leaf in dir.get_files():
		if leaf.begins_with(".") or leaf.get_extension() not in TYPES:continue
		if dir.is_link(leaf):return problem("연결 파일은 직접 확인하세요.  "+rel+"/"+leaf)
		if not _transfer(rel+"/"+leaf):return false
	for group in dir.get_directories():
		if group.begins_with("."):continue
		if dir.is_link(group):return problem("연결 폴더는 직접 확인하세요.  "+rel+"/"+group)
		if not _tree(rel+"/"+group):return false
	return true

func _build(label,script,args,marker):
	var lines=[]
	var output=stage_path.path_join(label+".log")
	var cmd=PackedStringArray(["--headless","--path",project,"--log-file",output,"--script","res://tools/"+script+".gd","--"]+args)
	var code=OS.execute(OS.get_executable_path(),cmd,lines,true,false)
	var log="\n".join(lines)
	if FileAccess.file_exists(output):log+="\n"+FileAccess.get_file_as_string(output)
	steps.append({"name":label,"code":code,"log":output.get_file()})
	if code!=0 or not marker in log or "SCRIPT ERROR" in log or "ERROR:" in log:
		_store(stage_path.path_join(label+"-details.txt"),log.to_utf8_buffer())
		return problem("사본의 검사가 끝나지 않았습니다.  "+label+"-details.txt")
	return true

func _identity(label):
	# A second copy opened with F5 must not write to the editor save of its
	# parent. A manually exported Android draft also gets a package of its own.
	var suffix=label.replace("-","").replace("_","")
	var path="res://project.godot"
	var prefs=FileAccess.get_file_as_string(path)
	if not "[application]" in prefs:return problem("프로젝트 설정을 찾을 수 없습니다.")
	var lines=PackedStringArray()
	var context=false
	for line in prefs.replace("\r\n","\n").split("\n"):
		if line.begins_with("["):
			context=line=="[application]"
			if context:
				lines.append(line)
				lines.append("config/use_custom_user_dir=true")
				lines.append('config/custom_user_dir_name="StarGarden-Draft-'+suffix+'"')
				continue
		if context and line.get_slice("=",0).strip_edges() in ["config/use_custom_user_dir","config/custom_user_dir_name"]:continue
		lines.append(line)
	selected["project.godot"]=FileAccess.get_sha256(path)
	edit_files["project.godot"]={"data":"\n".join(lines).to_utf8_buffer()}
	var recipe="res://export_presets.cfg"
	var preset=FileAccess.get_file_as_string(recipe)
	var build=PackedStringArray()
	for line in preset.replace("\r\n","\n").split("\n"):
		if line.begins_with("package/unique_name="):line='package/unique_name="local.stargarden.check.d'+suffix+'"'
		if line.begins_with("package/name="):line='package/name="별빛 정원 검수본"'
		build.append(line)
	selected["export_presets.cfg"]=FileAccess.get_sha256(recipe)
	edit_files["export_presets.cfg"]={"data":"\n".join(build).to_utf8_buffer()}
	return true

func _run(plan,baseline):
	if not OS.has_feature("editor"):return problem("Godot 편집기에서 검수실을 여세요.")
	if base()!=baseline:return problem("검수 중 기준 데이터가 바뀌었습니다. 검수실을 다시 여세요.")
	for key in BASE_TABLES:selected["content/"+key+".json"]=baseline[key]
	if not receive(plan):return false
	var root=ProjectSettings.globalize_path("res://").replace("\\","/").trim_suffix("/")
	var holder=DirAccess.open(root.get_base_dir())
	var parent=DirAccess.open(root)
	if not holder or not parent or holder.is_link("GardenDrafts"):return problem("검수본 폴더를 열 수 없습니다.")
	for part in FOLDERS+FILES:
		if parent.is_link(part):return problem("연결 항목은 직접 확인하세요.  "+part)
	var dest=root.get_base_dir().path_join("GardenDrafts")
	if dest.simplify_path().to_lower()==root.simplify_path().to_lower() or DirAccess.make_dir_recursive_absolute(dest)!=OK:return problem("프로젝트 옆에 GardenDrafts 폴더를 만들 수 없습니다.")
	var label=Time.get_datetime_string_from_system().replace(":","").replace("T","_")+"-"+str(Time.get_ticks_usec()%1000000)
	if not _identity(label):return false
	var reserved=dest.path_join(label)
	if DirAccess.make_dir_absolute(reserved)!=OK:return problem("새 폴더를 만들 수 없습니다. 잠시 후 다시 시도해 주세요.")
	stage_path=reserved
	project=stage_path.path_join("StarGarden")
	if DirAccess.make_dir_absolute(project)!=OK:return problem("작업본 폴더 생성 실패")
	var marker=stage_path.path_join("incomplete.txt")
	if not _store(marker,"검사가 끝나지 않았습니다. 이 작업본은 사용하지 마세요.".to_utf8_buffer()):return problem("상태 기록 실패")
	for item in FILES:
		if item==".gitignore" and not FileAccess.file_exists("res://.gitignore"):continue
		if not _transfer(item):return false
	for group in FOLDERS:
		heading("파일을 복사하고 대조하고 있습니다.   "+group+"/")
		if not _tree(group):return false
	for rel in edit_files:
		if not source_hashes.has(rel):return problem("사본에서 대상으로 지정한 파일을 찾지 못했습니다.  "+rel)
	for rel in source_hashes:
		if FileAccess.get_sha256("res://"+rel)!=source_hashes[rel]:return problem("복사 도중 기준 프로젝트가 바뀌었습니다.  "+rel)
	heading("새 작업본에서 도감과 전투용 시트를 다시 만들고 있습니다.")
	if not _build("derive","rebuild_art",[],"CHECKED  "):return false
	heading("다시 만들었을 때 같은 결과가 나오는지 확인하고 있습니다.")
	if not _build("verify","rebuild_art",["--check"],"0 to update"):return false
	heading("동료와 그림, 효과음의 연결 상태를 확인하고 있습니다.")
	if not _build("catalog","catalog_check",[],"RESULT  0 errors"):return false
	var note={"changes":changed,"checks":steps,"source_files":source_hashes.size(),"notes":warnings,"recorded":false,"private_user_directory":true,"draft_android_package":true}
	if not _store(stage_path.path_join("changes.json"),(JSON.stringify(note,"  ",false,true)+"\n").to_utf8_buffer()):return problem("변경 목록을 기록하지 못했습니다.")
	if DirAccess.remove_absolute(marker)!=OK:return problem("완료 표식을 갱신하지 못했습니다.")
	return true

func create(plan,baseline):
	var ok=_run(plan,baseline)
	return {"ok":ok,"message":message,"path":stage_path,"project":project if ok else "","notes":warnings,"files":source_hashes.size(),"steps":steps}

