extends RefCounted
## The art desk never writes to the Git archive. Only a confirmed, previewed item
## can be committed. Reject changes when another application edited it meanwhile.
var project=ProjectSettings.globalize_path("res://").simplify_path().trim_suffix("/")
var base=ProjectSettings.globalize_path("res://../").simplify_path().trim_suffix("/")
var receipt=""
var error=""

func inside_drop(path):
	return path.replace("\\","/").simplify_path().begins_with(base+"/입고/") and path.get_extension().to_lower()=="png"

func save(relative,bytes,original_hash):
	error=""
	receipt=""
	var path=(project+"/"+relative).simplify_path()
	if not (path==project+"/data/presentation.json" or path.begins_with(project+"/art/") and path.get_extension()=="png"):
		error="수정할 수 없는 경로입니다."
		return false
	if not FileAccess.file_exists(path) or FileAccess.get_sha256(path)!=original_hash:
		error="다른 곳에서 파일이 바뀌었습니다. 다시 불러온 뒤 확인하세요."
		return false
	var stamp=Time.get_datetime_string_from_system().replace(":","-")+"-"+str(Time.get_ticks_usec())
	var copy=base+"/work/asset-history/"+stamp+"/"+relative
	if DirAccess.make_dir_recursive_absolute(copy.get_base_dir())!=OK:
		error="이전 파일 보관 폴더를 만들 수 없습니다."
		return false
	if DirAccess.copy_absolute(path,copy)!=OK or FileAccess.get_sha256(copy)!=original_hash:
		error="기존 파일 백업을 확인할 수 없습니다."
		return false
	var next=copy+".incoming"
	var f=FileAccess.open(next,FileAccess.WRITE)
	if not f:
		error="파일을 저장할 수 없습니다."
		return false
	f.store_buffer(bytes)
	f.flush()
	f.close()
	if FileAccess.get_file_as_bytes(next)!=bytes:
		error="교체본의 내용을 검증하지 못했습니다."
		return false
	if FileAccess.get_sha256(path)!=original_hash:
		error="파일이 저장 중에 바뀌었습니다. 교체를 멈췄습니다."
		return false
	if DirAccess.rename_absolute(next,path)!=OK:
		error="새 파일을 적용하지 못했습니다. 기존 파일은 별도 보관했습니다."
		return false
	if FileAccess.get_file_as_bytes(path)!=bytes:
		DirAccess.copy_absolute(copy,path)
		error="저장 검증에 실패해 백업을 복사했습니다. 원본을 확인하세요."
		return false
	receipt=stamp
	return true
