class_name GardenJournal
extends "res://profile/migration.gd"
## One local save with compare-before-commit, a verified staging file, and
## an independently readable previous revision. This object never sends data.

signal changed(action: String, receipt: Dictionary)
signal blocked(reason: String)

const CONFLICT = "다른 창에서 진행이 바뀌었습니다. 최신 기록을 불러와 주세요."
const IO_WARNING = "저장하지 못했습니다. 저장 공간과 쓰기 권한을 확인해 주세요."
# 저장에 실패하면 _commit은 바뀐 내용을 적용하지 않는다. 그때만 쓰는 말이다.
const UNDONE = "저장하지 못해 변경 내용을 적용하지 않았습니다. 저장 공간과 쓰기 권한을 확인해 주세요."
const BUSY = "다른 저장 작업이 끝나지 않았습니다. 잠시 후 다시 시도해 주세요."
const DAMAGED = "저장 기록을 읽을 수 없습니다. 이전 기록이나 백업을 불러와 주세요."

var value: Dictionary
var path: String
var raw = null
var _rejected_digest := ""
var broken := false
var conflict := false
var warning := ""
var restarted := false
var mended := false
var _in_commit := false
var _memory_only := false
var _pending := -1
var _job: Dictionary = {}
var _probe := -1
var _scan: Dictionary = {}
var _lease: FileAccess
var _lease_path := ""
static var _started_private_store := false

func _init(directory="",now=-1):
	if now<0: now=xp_millis()
	var private_start=not directory and OS.has_feature("android") and not _started_private_store
	_memory_only=directory==":memory:"
	if not directory:
		directory="user://"
		if OS.has_feature("windows") and not OS.has_feature("editor"):
			directory=OS.get_executable_path().get_base_dir().path_join("GardenSave")
	if not _memory_only:
		var base=ProjectSettings.globalize_path(directory)
		path=base.path_join(SAVE_KEY+".json")
		if DirAccess.make_dir_recursive_absolute(base)!=OK:
			value=create_profile(now)
			broken=true
			warning=IO_WARNING
			return
		if private_start:
			# One Android process owns this app-private directory. No checkpoint
			# can be running before that process opens its first live journal.
			_started_private_store=true
			if DirAccess.dir_exists_absolute(path+".lock"):
				DirAccess.remove_absolute(path+".lock") # Empty directories only.
	load_current(now)

static func read_text(file):
	if not file.begins_with("content://") and not FileAccess.file_exists(file): return null
	var stream=FileAccess.open(file,FileAccess.READ)
	if not stream or stream.get_length()>MAX_BACKUP_SIZE: return false
	var text=stream.get_as_text()
	stream.close()
	return text

func load_current(now=-1) -> bool:
	close_probe()
	finish_checkpoint(true)
	if now<0: now=xp_millis()
	raw=read_text(path) if not _memory_only else raw
	_rejected_digest=""
	broken=false
	conflict=false
	restarted=false
	mended=false
	warning=""
	var notes={}
	var profile=null
	if raw==null:
		if _memory_only or not (FileAccess.file_exists(path+".prev") or FileAccess.file_exists(path+".tmp") or FileAccess.file_exists(path+".before-import") or FileAccess.file_exists(path+".repair.tmp")):
			profile=create_profile(now)
	elif raw is String:
		profile=parse_profile(raw,notes,now)
	if profile==null:
		if raw!=null and not _memory_only:_rejected_digest=FileAccess.get_sha256(path)
		broken=true
		warning=DAMAGED
		value=create_profile(now)
		return false
	mended=notes.get("runDropped",false) and _mend_run(profile,now)
	value=profile
	restarted=notes.get("runDropped",false) and not mended
	return true

# 계정은 멀쩡하고 전투 기록만 깨졌으면, 바로 앞 저장에 남은 같은 전투에서 이어 온다.
# 다음 저장이 .prev를 덮기 전에, 읽는 자리에서 바로 살려야 한다.
func _mend_run(profile,now) -> bool:
	if _memory_only or not profile.active:return false
	for suffix in [".prev",".tmp"]:
		var text=read_text(path+suffix)
		if not text is String:continue
		var old=parse_profile(text,{},now)
		if old==null or not old.active or not old.active.get("run") is String or old.active.get("token")!=profile.active.get("token"):continue
		var next=profile.duplicate(true)
		next.active.run=old.active.run
		if old.active.has("requestLog"):next.active.requestLog=old.active.requestLog.duplicate(true)
		if not validate_profile(next):continue
		profile.active=next.active
		return true
	return false

func backup_text() -> String:
	return encode(value)

func previous_text():
	if _memory_only: return null
	for suffix in [".prev",".tmp",".repair.tmp"]:
		var text=read_text(path+suffix)
		if text is String and parse_profile(text)!=null: return text
	return null

static func _stage(file,text: String) -> bool:
	var stream=FileAccess.open(file,FileAccess.WRITE)
	if not stream: return false
	stream.store_string(text)
	stream.flush()
	var success=stream.get_error()==OK
	stream.close()
	return success and read_text(file)==text

# The directory is the atomic claim. Windows keeps a small open handle
# beneath it, so a second window can only remove a *closed* claim. Never use
# a PID alone as proof that a different instance has stopped writing.
func _reserve(lock_path:String) -> bool:
	if DirAccess.make_dir_absolute(lock_path)==OK:return true
	var dir=DirAccess.open(lock_path)
	if not dir:return false
	if OS.has_feature("windows"):
		var files=dir.get_files()
		if files.size():
			if files.size()!=1:return false
			var leaf=files[0]
			if not leaf.begins_with("writer-") or not leaf.ends_with(".hold"):return false
			var parts=leaf.trim_prefix("writer-").trim_suffix(".hold").split("_")
			if parts.size()!=3 or dir.is_link(leaf):return false
			for part in parts:
				if not part.is_valid_int():return false
			if dir.remove(leaf)!=OK:return false
			return _claim_again(lock_path)
	# An empty folder may predate the handle, or a writer may still be
	# opening it. Never clear a directory recursively.
	var modified=FileAccess.get_modified_time(lock_path)
	if modified>0 and Time.get_unix_time_from_system()-modified>60:
		return _claim_again(lock_path)
	return false

static func _claim_again(lock_path:String) -> bool:
	return DirAccess.remove_absolute(lock_path)==OK and DirAccess.make_dir_absolute(lock_path)==OK

func _lock() -> bool:
	var lock_path=path+".lock"
	if not _reserve(lock_path):return false
	if OS.has_feature("windows"):
		var name="writer-%d_%d_%d.hold"%[OS.get_process_id(),get_instance_id(),Time.get_ticks_usec()]
		_lease_path=lock_path.path_join(name)
		_lease=FileAccess.open(_lease_path,FileAccess.WRITE)
		if not _lease:
			_lease_path=""
			DirAccess.remove_absolute(lock_path)
			return false
		# A writer suspended between mkdir and open could return after a
		# timed reclaim. Only a single claim may pass into the file swap.
		if DirAccess.get_files_at(lock_path).size()!=1:
			_unlock()
			return false
	return true

func _unlock():
	if _lease:
		_lease.close()
		_lease=null
		var removed=DirAccess.remove_absolute(_lease_path)
		_lease_path=""
		if removed!=OK:return
	DirAccess.remove_absolute(path+".lock")

func _recover(text: String,disk) -> bool:
	# Keep even an oversized or non-UTF8 file byte-for-byte. A repair
	# must never truncate an orphan checkpoint before it has a successor.
	if disk!=null:
		if not _rejected_digest:return false
		if FileAccess.get_sha256(path)!=_rejected_digest:
			conflict=true
			warning=CONFLICT
			return false
	var stage=path+".repair.tmp"
	if not FileAccess.file_exists(path+".prev"):
		var orphan=previous_text()
		if orphan is String and not _stage(path+".prev",orphan):return false
	if not _stage(stage,text):return false
	var original=""
	if disk!=null:
		original=path+".rejected"
		var n=1
		while FileAccess.file_exists(original):
			n+=1
			original=path+".rejected-"+str(n)
		if DirAccess.rename_absolute(path,original)!=OK:return false
	if DirAccess.rename_absolute(stage,path)==OK:return true
	if original and not FileAccess.file_exists(path):
		DirAccess.rename_absolute(original,path)
	return false

static func _different(disk,expected) -> bool:
	return typeof(disk)!=typeof(expected) or disk!=expected

# The file may be changed by a second window even when this window is
# waiting in a menu. Compare the actual revision, including same-second,
# same-length replacements. No timestamp assumptions or worker UI calls.
func probe_disk():
	if _memory_only or broken or conflict or _in_commit or _pending!=-1 or _probe!=-1:return
	_scan={"file":path,"expected":raw,"changed":false}
	var job=_scan
	_probe=WorkerThreadPool.add_task(func():
		if not DirAccess.dir_exists_absolute(job.file+".lock"):
			var disk=read_text(job.file)
			job.changed=_different(disk,job.expected) and not DirAccess.dir_exists_absolute(job.file+".lock")
	,false,"Check garden revision")

func close_probe(discard=true) -> bool:
	if _probe==-1:return false
	if not discard and not WorkerThreadPool.is_task_completed(_probe):return false
	var success=WorkerThreadPool.wait_for_task_completion(_probe)==OK
	var result=_scan
	_probe=-1
	_scan={}
	if discard or not success or not result.changed:return false
	if conflict or broken or _pending!=-1 or _in_commit or _different(raw,result.expected):return false
	conflict=true
	warning=CONFLICT
	blocked.emit(warning)
	return true

func _write(text: String,replacing=false) -> bool:
	var disk=read_text(path)
	if _different(disk,raw):
		conflict=true
		warning=CONFLICT
		return false
	if broken:
		return replacing and _recover(text,disk)
	if disk is bool: return false
	if not _stage(path+".tmp",text): return false
	if disk is String:
		var other=path+".prev"
		if not _stage(other+".tmp",disk) or DirAccess.rename_absolute(other+".tmp",other)!=OK: return false
		if replacing and not broken:
			if not _stage(path+".before-import.tmp",disk) or DirAccess.rename_absolute(path+".before-import.tmp",path+".before-import")!=OK: return false
	return DirAccess.rename_absolute(path+".tmp",path)==OK

func _commit(next: Dictionary,replacing=false) -> bool:
	if _in_commit: return false
	# Joins a possibly open reader before rotating the file on Windows.
	# The write below always repeats the comparison inside the lock.
	close_probe()
	var text=encode(next)
	if text.to_utf8_buffer().size()>MAX_BACKUP_SIZE: return false
	_in_commit=true
	var success=_memory_only
	if not success and _lock():
		success=_write(text,replacing)
		_unlock()
	_in_commit=false
	if not success:
		if not conflict: warning=BUSY if DirAccess.dir_exists_absolute(path+".lock") else UNDONE
		blocked.emit(warning)
		return false
	raw=text
	_rejected_digest=""
	value=next
	broken=false
	conflict=false
	warning=""
	return true

func transact(action: String,args: Dictionary={},now=-1) -> Dictionary:
	if not finish_checkpoint(true): return no(warning)
	if broken or conflict: return no(warning)
	if now<0: now=xp_millis()
	var next=value.duplicate(true)
	var receipt=command(next,action,args,now)
	if not receipt.get("ok",false): return receipt
	# 켤 때마다 부르는 확인은 바뀐 것이 없으면 쓰지 않는다. 쓸 때마다 직전 저장이 밀려난다.
	if action=="tick" and next==value:return receipt
	next.revision+=1
	next.clockAt=safe_now(next,now)
	if not validate_profile(next): return no("진행 기록을 확인하지 못해 변경을 취소했습니다.")
	if not _commit(next): return no(warning)
	changed.emit(action,receipt)
	return receipt

func save_run(text: String,feats=null) -> bool:
	if not finish_checkpoint(true): return false
	if broken or conflict: return false
	if not value.active: return true
	if value.active.run==text and (feats==null or value.active.get("requestLog")==feats): return true
	var next=value.duplicate(true)
	next.active.run=text
	if feats!=null: next.active.requestLog=feats.duplicate(true)
	next.revision+=1
	if not validate_profile(next):
		warning="전투 기록을 확인할 수 없습니다. 직전 저장 내용을 보관했습니다."
		blocked.emit(warning)
		return false
	return _commit(next)

func import_backup(text: String,now=-1) -> Dictionary:
	if not finish_checkpoint(true): return no(warning)
	var notes={}
	var p=parse_profile(text,notes,now)
	if not p: return no("올바른 백업 파일이 아닙니다.")
	if not _commit(p,true): return no(warning)
	restarted=notes.get("runDropped",false)
	changed.emit("import",{"ok":true})
	return {"ok":true,"restarted":restarted}

func start_fresh(now=-1) -> Dictionary:
	if not finish_checkpoint(true): return no(warning)
	if not _commit(create_profile(now),true): return no(warning)
	restarted=false
	changed.emit("reset",{"ok":true})
	return {"ok":true}

# The slow part is full schema validation plus writing both revisions. Run it
# against an isolated immutable snapshot. Mutating commands first join the job.
func queue_checkpoint(text: String,feats=null) -> bool:
	if not finish_checkpoint() or _pending!=-1 or broken or conflict: return false
	if not value.active: return true
	if _memory_only: return save_run(text,feats)
	close_probe()
	var worker=get_script().new(":memory:",value.clockAt)
	worker.path=path
	worker._memory_only=false
	worker.value=value.duplicate(true)
	worker.raw=raw
	_job={"writer":worker,"success":false,"text":text,"feats":feats.duplicate(true) if feats else null}
	var task=_job
	_pending=WorkerThreadPool.add_task(func():
		task.success=task.writer.save_run(task.text,task.feats)
	,false,"Garden checkpoint")
	return true

func finish_checkpoint(wait_for_job=false) -> bool:
	if _pending==-1: return true
	if not wait_for_job and not WorkerThreadPool.is_task_completed(_pending): return true
	var err=WorkerThreadPool.wait_for_task_completion(_pending)
	_pending=-1
	var worker=_job.writer
	var ok=_job.success and err==OK
	_job={}
	if ok:
		raw=worker.raw
		value=worker.value
		warning=""
	else:
		conflict=worker.conflict
		warning=worker.warning if worker.warning else IO_WARNING
		blocked.emit(warning)
	return ok


# User-requested snapshots are kept separately from the rolling journal.
func backup_folder() -> String:
	return path.get_base_dir().path_join("Backups") if not _memory_only else ""

static func new_filename(at) -> String:
	var dt=Time.get_datetime_dict_from_unix_time(int(at/1000.)+9*3600)
	return "StarGarden-%04d-%02d-%02d-%02d%02d%02d.json"%[dt.year,dt.month,dt.day,dt.hour,dt.minute,dt.second]

func copies() -> Array:
	var files=[]
	var folder=backup_folder()
	if not folder or not DirAccess.dir_exists_absolute(folder):return files
	for leaf in DirAccess.get_files_at(folder):
		if leaf.begins_with("StarGarden-") and leaf.ends_with(".json"):files.append(leaf)
	files.sort_custom(func(a,b):return a.get_basename().naturalnocasecmp_to(b.get_basename())>0)
	return files

func write_copy(at:int,content="",file="") -> Dictionary:
	if broken:return no("읽을 수 없는 기록입니다. 원본 파일을 보존합니다.")
	if not content:content=backup_text()
	if not parse_profile(content,{},at):return no("백업 검증에 실패했습니다.")
	var folder=backup_folder()
	if not file:
		if not folder or DirAccess.make_dir_recursive_absolute(folder)!=OK:return no("백업 폴더를 만들 수 없습니다.")
		var leaf=new_filename(at)
		file=folder.path_join(leaf)
		var suffix=1
		while FileAccess.file_exists(file):
			suffix+=1
			file=folder.path_join(leaf.get_basename()+"-%03d.json"%suffix)
	elif not file.begins_with("content://"):
		if file.get_extension().to_lower()!="json":return no("확장자를 .json으로 지정해 주세요.")
		if path and file.get_base_dir().simplify_path().nocasecmp_to(path.get_base_dir().simplify_path())==0:return no("진행 기록이 있는 폴더입니다. 다른 위치를 선택해 주세요.")
	# 이미 있는 백업에 덮어쓸 때는 옆에 다 쓰고 확인한 뒤 바꾼다. 쓰다가 실패해도 원래 백업이 남는다.
	var target=file
	if not file.begins_with("content://") and FileAccess.file_exists(file):target=file+".tmp"
	var kept=_stage(target,content) and (target==file or DirAccess.rename_absolute(target,file)==OK)
	if not kept:
		if target!=file and FileAccess.file_exists(target):DirAccess.remove_absolute(target)
		return no("백업 파일을 저장하지 못했습니다. 폴더 권한과 저장 공간을 확인해 주세요.")
	return {"ok":true,"path":file,"file":file.get_file()}

