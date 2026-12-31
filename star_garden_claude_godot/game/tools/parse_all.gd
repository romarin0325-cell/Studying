extends SceneTree
## 모든 스크립트를 읽어 문법 오류를 한 번에 찾는다.
func _init():
	var bad=0
	var n=0
	for dir in ["res://core","res://profile","res://combat","res://audio","res://field","res://ui","res://tools","res://"]:
		for f in DirAccess.get_files_at(dir):
			if not f.ends_with(".gd"):continue
			n+=1
			var s=load(dir.path_join(f))
			if s==null or not s.can_instantiate():
				bad+=1
				print("BAD ",dir.path_join(f))
	print("scripts=%d bad=%d"%[n,bad])
	quit(bad)
