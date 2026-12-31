extends SceneTree
# 게임 안의 "오픈소스 라이선스"와 같은 내용을 실행 파일 옆에 둘 글 파일로 적는다: -- <저장할 경로>
func _init():
	var A=load("res://core/acknowledgements.gd")
	var text=A.full_text()
	for row in A.music(load("res://audio/conductor.gd").SCORES):text+="\n\n─────────────────────────────────────\n\n"+row[0]+"\n\n"+row[1]
	var f=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	f.store_string("\ufeff"+text.replace("\r\n","\n").replace("\n","\r\n")+"\r\n")
	f.close()
	print("notices ",text.length())
	quit()
