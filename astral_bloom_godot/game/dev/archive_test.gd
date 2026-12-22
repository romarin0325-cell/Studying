extends SceneTree
const Archive=preload("res://state/archive.gd")
func _initialize():
	var a=Archive.new()
	print(a.today(), " ",a.monday(), " ",a.event()," ",a.quizzes.size())
	for key in ["vocab","collocation","grammar"]:
		for i in a.books[key].size():
			var q=a.question(key,i)
			if not a.valid_mistake(q):print("bad question ",q.id)
			var ans=a.answer(q,"!")
			if ans.correct:print("wrong")
			if not a.answer(q,q.answer,true).correct:print("review failed")
	print("archive ",a.p.learning.total," ",a.p.learning.correct," ",a.p.dreamShards," ",a.p.learning.mistakes.size())
	quit()
