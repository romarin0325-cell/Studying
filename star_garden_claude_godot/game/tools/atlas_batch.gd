extends RefCounted
## Work on a private staging directory. Nothing below art is created until
## every candidate has passed decoded readback and all inputs still match.
const CATALOG="res://art/catalog/"
const INDEX="res://content/regions.json"
var path=""
var pending={}
var original={}
var result={}
var temporary=[]
var changed=[]
var issues=[]
var keep_recovery=false

func fail(message):
	issues.append(message)
	return false

func begin():
	path=ProjectSettings.globalize_path("res://.godot/garden-atlas-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()])
	var error=DirAccess.make_dir_recursive_absolute(path)
	if error!=OK:return fail("임시 폴더를 만들지 못했습니다  "+error_string(error))
	return true

func draft(target):
	if target==INDEX:pass
	elif not target.begins_with(CATALOG) or target.simplify_path()!=target or target.contains("..") or target.contains("\\") or not target.ends_with(".png"):
		return fail("출력 경로 오류  "+target)
	if target in pending:return fail("겹치는 출력  "+target)
	var scratch=path.path_join(str(pending.size())+"-"+target.get_file())
	temporary.append(scratch)
	pending[target]=scratch
	original[target]=FileAccess.get_sha256(target) if FileAccess.file_exists(target) else ""
	return scratch

func inspect(target):
	var hash=FileAccess.get_sha256(pending[target])
	if not hash:return fail("비어 있는 출력  "+target)
	result[target]=hash
	if original[target]!=hash:changed.append(target)
	return true

func image(target,value):
	if not value or value.is_empty():return fail("빈 그림  "+target)
	var scratch=draft(target)
	if not scratch:return false
	if value.save_png(scratch)!=OK:return fail("쓰기 실패  "+target)
	var test=Image.load_from_file(scratch)
	if not test or test.get_size()!=value.get_size() or test.get_data()!=value.get_data():
		return fail("PNG 픽셀 검증 실패  "+target)
	return inspect(target)

func index(info):
	var scratch=draft(INDEX)
	if not scratch:return false
	var text=JSON.stringify(info,"  ",false,true)+"\n"
	var file=FileAccess.open(scratch,FileAccess.WRITE)
	if not file:return fail("영역 표를 기록하지 못했습니다.")
	file.store_string(text)
	file.close()
	if FileAccess.get_file_as_string(scratch)!=text or not JSON.parse_string(text) is Dictionary:
		return fail("영역 표 검증 실패")
	return inspect(INDEX)

func inputs_stable(scan):
	for file in scan.raw_files:
		if FileAccess.get_sha256(file)!=scan.raw_files[file]:return fail("작업 중에 바뀐 자료  "+file)
	for row in scan.records.values():
		if FileAccess.get_sha256(row.file)!=row.sha256:return fail("작업 중에 바뀐 자료  "+row.file)
	return true

func install(scan,trial=false):
	if issues or pending.size()!=result.size() or not INDEX in result:return fail("모든 결과물을 만들지 못했습니다.")
	if not inputs_stable(scan):return false
	for key in changed:print("WOULD UPDATE  " if trial else "UPDATE  ",key)
	if trial or changed.is_empty():return true
	var backups={}
	for key in changed:
		var target=ProjectSettings.globalize_path(key)
		if DirAccess.make_dir_recursive_absolute(target.get_base_dir())!=OK:return fail("쓰기 폴더 확인  "+key)
		if DirAccess.dir_exists_absolute(target):return fail("출력 경로에 폴더가 있습니다  "+key)
		var actual=FileAccess.get_sha256(target) if FileAccess.file_exists(target) else ""
		if actual!=original[key]:return fail("작업 중에 바뀐 출력  "+key)
		if original[key]:
			var snapshot=path.path_join("old-"+pending[key].get_file())
			temporary.append(snapshot)
			if DirAccess.copy_absolute(target,snapshot)!=OK or FileAccess.get_sha256(snapshot)!=original[key]:
				return fail("교체 전 사본 검증 실패  "+key)
			backups[key]=snapshot
	# Put the index last. Only replace files which have changed on disk.
	var written=[]
	for key in changed:
		var target=ProjectSettings.globalize_path(key)
		var ec=DirAccess.rename_absolute(pending[key],target)
		if ec==OK:written.append(key)
		if ec!=OK or FileAccess.get_sha256(target)!=result[key]:
			fail("교체 실패  "+key+"  "+error_string(ec))
			written.reverse()
			for prev in written:
				var destination=ProjectSettings.globalize_path(prev)
				if prev in backups:
					if DirAccess.copy_absolute(backups[prev],destination)!=OK or FileAccess.get_sha256(destination)!=original[prev]:keep_recovery=true
				elif FileAccess.get_sha256(destination)==result[prev]:
					if DirAccess.remove_absolute(destination)!=OK:keep_recovery=true
				else:keep_recovery=true
			if keep_recovery:fail("복구 파일을 보존했습니다  "+path)
			return false
	return true

func finish():
	# Only files explicitly created by this instance, never recursive.
	if keep_recovery or path.is_empty():return
	for item in temporary:
		if FileAccess.file_exists(item):DirAccess.remove_absolute(item)
	if DirAccess.dir_exists_absolute(path):DirAccess.remove_absolute(path)

