extends SceneTree
## A reproducible smoke test. It only uses an in-memory journal.
const P=preload("res://profile/journal.gd")
const AT=1797894000000
var checks=0
var problems=0

func check(value,label):
	checks+=1
	if value:return true
	problems+=1
	printerr("FAIL ",label)
	return false

func _initialize():
	var j=P.new(":memory:",AT)
	check(P.validate_profile(j.value),"initial profile")
	check(P.H.size()==42 and P.R.size()==30,"roster")
	check(P.chapters.size()==P.C.MAIN_STAGES and P.C.MAIN_STAGES==(36 if P.PUBLIC else 108),"campaign")
	check(P.TESTER==FileAccess.file_exists("res://ui/test_tools.gd"),"edition boundary")
	check(P.HAS_STUDY==FileAccess.file_exists("res://content/course.json"),"course boundary")
	if P.HAS_STUDY:
		var lessons=P.curriculum()
		check(P.bank.size()==290 and lessons.lectures.size()==30 and lessons.terms.size()==100,"curriculum")
		var q=lessons.lectures[0].quizzes[0]
		var answer=j.transact("answer",{"kind":q.kind,"id":q.id,"choice":q.answer},AT)
		check(answer.ok and answer.correct and q.kind+":"+q.id in j.value.study.solved,"quiz")
	else:
		check(P.question("concept","pm-l01-c1")==null,"public without study")
	var before=j.backup_text()
	check(not j.import_backup("{",AT).ok and j.backup_text()==before,"reject damaged backup")
	var other=j.value.duplicate(true)
	other.godotEdition="another-edition"
	check(not j.import_backup(P.encode(other),AT).ok and j.backup_text()==before,"reject other edition")
	check(not j.transact("begin",{"mode":"main","stage":P.C.MAIN_STAGES+1},AT).ok,"stage boundary")
	if check(j.transact("begin",{"mode":"main","stage":1},AT).ok,"start"):
		var battle=P.create_battle(j.value)
		for tick in 400:battle.tick(true)
		check(j.save_run(battle.serialize()),"checkpoint")
		var copy=P.new(":memory:",AT)
		check(copy.import_backup(j.backup_text(),AT).ok,"import")
		var restored=P.resume_battle(copy.value)
		if check(restored!=null,"resume"):
			check(P.decode(battle.serialize())==P.decode(restored.serialize()),"instant checkpoint identity")
			# Position and combat state are saved. As in the web client, Auto's
			# thinking interval resets on entry. Compare equal manual inputs.
			for tick in 240:
				battle.tick(false)
				restored.tick(false)
			check(P.decode(battle.serialize())==P.decode(restored.serialize()),"equal inputs after resume")
	print("EDITION ",P.Edition.ID," tests ",checks," errors ",problems)
	quit(1 if problems else 0)
