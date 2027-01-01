extends SceneTree
## Generate synthetic #762 checkpoints, then reopen them through the candidate.
## Use the same new, empty absolute QA path in both invocations. Never use a player store.
const P=preload("res://profile/journal.gd")
const AT=1797894000000
const OLD=["shower","moonlit","mist","march"]
const NEW=["empire","temple","ruins","canyon"]
var checks=0
var failed=0

func check(condition,label):
	checks+=1
	if condition:return true
	failed+=1
	printerr("FAIL ",label)
	return false

func exercise(location,chapter,legacy,create):
	var stage=1+chapter*9
	var expected=OLD[chapter] if legacy else NEW[chapter]
	var path=location.path_join(expected)
	var journal=P.new(path,AT)
	if create:
		if not check(journal.raw==null and not journal.broken,"empty "+expected):return
		journal.value.cleared=stage-1
		if not check(journal.transact("begin",{"mode":"main","stage":stage},AT).ok,"start "+expected):return
		journal.value.active.seed=20270101
		var scene=P.create_battle(journal.value)
		if not check(scene.s.rule==expected,"new rule "+expected):return
		for frame in 80:scene.tick(false)
		if not check(journal.queue_checkpoint(scene.serialize()) and journal.finish_checkpoint(true),"worker "+expected):return
		if not check(FileAccess.file_exists(journal.path+".prev"),"previous revision "+expected):return
		journal=P.new(path,AT)
	if not check(journal.raw!=null and not journal.broken and not journal.restarted and not journal.mended,"clean disk reload "+expected):return
	var battle=P.resume_battle(journal.value)
	if not check(battle and battle.s.rule==expected,"preserve "+expected):return
	if not check(P.decode(battle.serialize())==P.decode(journal.value.active.run),"same state "+expected):return
	var restored=P.new(":memory:",AT)
	if not check(restored.import_backup(journal.backup_text(),AT).ok,"import "+expected):return
	var copy=P.resume_battle(restored.value)
	if not check(copy!=null,"resume "+expected):return
	for frame in 140:
		battle.tick(false)
		copy.tick(false)
	check(P.decode(battle.serialize())==P.decode(copy.serialize()),"equal inputs "+expected)
	if not check(journal.save_run(battle.serialize()),"save "+expected):return
	var reopened=P.new(path,AT)
	check(reopened.previous_text()!=null and reopened.value.active.run==battle.serialize(),"second reload "+expected)
	print("STORE stage=",stage," rule=",expected," created=",create," t=",battle.s.time," revision=",reopened.value.revision)

func _initialize():
	var a=OS.get_cmdline_user_args()
	if a.size()!=2 or a[0] not in ["seed","verify"] or not a[1].is_absolute_path() or a[1].get_file()!="synthetic-journals":
		quit(2)
		return
	var seed_old=a[0]=="seed"
	if DirAccess.dir_exists_absolute(a[1])==seed_old:
		quit(2)
		return
	for chapter in 4:
		exercise(a[1],chapter,true,seed_old)
		if not seed_old:exercise(a[1],chapter,false,true)
	print("JOURNAL ",a[0]," checks=",checks," errors=",failed)
	quit(1 if failed else 0)
