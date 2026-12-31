extends SceneTree
## 배경음악의 반복 이음새를 엔진에서 실제로 섞어 파일로 남긴다. 결과: user://loops/<곡>.f32
const Conductor=preload("res://audio/conductor.gd")
func _init():
	DirAccess.make_dir_recursive_absolute("user://loops")
	var out=AudioServer.get_mix_rate()
	for key in Conductor.SCORES.renewal:
		var data=Conductor.SCORES.renewal[key]
		if not data.has("loop"):continue
		var s=load("res://audio/"+data.file)
		s.loop=true
		s.loop_offset=data.loop
		var n=s.get_length()
		var pb=s.instantiate_playback()
		pb.start(n-.5)
		# 원음 표본을 그대로 얻도록 배율을 맞춘다.
		var pcm=pb.mix_audio(out/48000.,48000)
		var f=FileAccess.open("user://loops/"+key+".f32",FileAccess.WRITE)
		for v in pcm:
			f.store_float(v.x)
			f.store_float(v.y)
		f.close()
		print("L ",key," length=",n," mixed=",pcm.size()," loops=",pb.get_loop_count())
	print("DIR ",ProjectSettings.globalize_path("user://loops"))
	quit()
