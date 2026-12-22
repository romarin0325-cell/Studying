extends SceneTree
const PanelView=preload("res://dev/intake_view.gd")
var desk
var checks=[]
var failed=0
var path=""
var editor

func _initialize():
	root.title="Astral Bloom   /   에셋 등록"
	root.min_size=Vector2i(928,580)
	desk=PanelView.new()
	root.add_child(desk)
	desk.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.files_dropped.connect(desk.drop)
	if OS.get_cmdline_user_args().has("inspect"):call_deferred("exercise")

func wait_for(n=2):
	for i in n:await RenderingServer.frame_post_draw

func expect(success,reason):
	checks.append([reason,success])
	if not success:
		failed+=1
		print("FAIL ",reason,"  ",desk.note)
	return success

func click(pt):
	for down in [true,false]:
		var e=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=down
		e.position=desk.safe.position+pt*desk.zoom
		e.global_position=e.position
		Input.parse_input_event(e)
		Input.flush_buffered_events()
	await wait_for()

func press(code):
	await wait_for()
	for a in desk.areas:
		if a[0]!=code:continue
		await click(a[1].get_center())
		return true
	expect(false,"no "+code)
	return false

func snap(code):
	desk.queue_redraw()
	await wait_for()
	root.get_texture().get_image().save_png(path+"/proof/register-"+code+".png")

func exercise():
	await wait_for(3)
	editor=desk.draft_tool
	path=editor.base
	if not path.ends_with("/work/registration") or not FileAccess.file_exists(path+"/TEST_ONLY") or FileAccess.get_file_as_string(path+"/TEST_ONLY")!="isolated-registration":
		print("Inspection requires isolated fixture")
		quit(1)
		return
	var hero_file=editor.input_dir+"actor.png"
	var suit_file=editor.input_dir+"suit.png"
	var stamp=FileAccess.get_sha256("res://data/catalog.json")
	expect(desk.enabled and desk.roster.size()==9 and desk.wearers.size()==6,"base catalog")
	expect(not editor.load_image(editor.project+"/art/heroes/0.png"),"outside import folder")
	expect(not editor.load_image(editor.input_dir+"not-image.png"),"corrupt png")
	await press("check")
	expect(desk.danger and not desk.ask,"cannot commit a blank form")
	desk.drop([hero_file])
	expect(desk.tex!=null,"portrait preview")
	for i in 5:desk.inputs[i].text=["qa-extra","시험용","FIXTURE","분리된 사본","새 이미지 연결 확인"][i]
	await click(desk.VIEW.position+desk.VIEW.size*Vector2(.55,.394))
	expect(desk.anchor.distance_to(Vector2(.55,.394))<.003,"click to set face")
	await press("next")
	expect(desk.owner_index()==1,"next preset")
	await press("prev")
	await press("hidden")
	expect(desk.concealed,"secret preset")
	await press("regular")
	expect(not desk.concealed and desk.owner_index()==0,"regular preset")
	for id in ["bad/name","../b","rumi"]:
		desk.inputs[0].text=id
		await press("check")
		expect(desk.danger and not desk.ask,"rejected "+id)
	desk.inputs[0].text="qa-extra"
	desk.say("등록 연습용 예시입니다. 기존 루미 원화를 사용하며 실제 게임에는 추가하지 않습니다.")
	await snap("hero")
	await press("check")
	if not expect(desk.ask,"hero preview"):
		complete()
		return
	await snap("confirm")
	await press("cancel")
	expect(not desk.ask and stamp==FileAccess.get_sha256("res://data/catalog.json") and not FileAccess.file_exists("res://art/heroes/add-qa-extra.png"),"cancel leaves disk alone")
	await press("check")
	var file=editor.project+"/data/art.json"
	var b=FileAccess.get_file_as_bytes(file)
	var altered=b+" ".to_utf8_buffer()
	expect(editor.exact_write(file,altered),"fixture change while preview is open")
	await press("apply")
	expect(not desk.saved and desk.danger and FileAccess.get_file_as_bytes(file)==altered,"stale document blocked")
	expect(editor.exact_write(file,b),"restore test bytes")
	await press("check")
	var old_png=FileAccess.get_file_as_bytes(hero_file)
	expect(editor.exact_write(hero_file,FileAccess.get_file_as_bytes(suit_file)),"fixture PNG changed")
	await press("apply")
	expect(not desk.saved and desk.danger and stamp==FileAccess.get_sha256("res://data/catalog.json"),"stale input PNG blocked")
	expect(editor.exact_write(hero_file,old_png),"restore test PNG")
	await press("check")
	var dest=editor.project+"/art/heroes/add-qa-extra.png"
	expect(editor.exact_write(dest,"collision".to_utf8_buffer()),"temporary file collision")
	await press("apply")
	expect(not desk.saved and desk.danger and FileAccess.get_file_as_string(dest)=="collision","never overwrite an existing picture")
	if FileAccess.get_file_as_string(dest)=="collision":DirAccess.rename_absolute(dest,path+"/work/collision-test.txt")
	await press("check")
	await press("apply")
	if not expect(desk.saved,"hero added"):
		complete()
		return
	var history=path+"/work/asset-history/"+editor.receipt
	for table in editor.TABLES:expect(FileAccess.get_file_as_bytes(history+"/"+table)==editor.original[table],"preserved "+table)
	expect(FileAccess.get_file_as_bytes(dest)==old_png,"PNG bytes identical")
	await press("again")
	expect(desk.roster.size()==10 and desk.wearers.size()==7 and desk.roster[-1].id=="qa-extra" and desk.roster[-1].kit==0,"new row independent with reused kit")
	await press("outfit")
	await press("prev")
	expect(desk.owner_index()==9,"new hero in outfit list")
	await press("tier/2")
	expect(desk.category==2,"tier selection")
	await press("tier/0")
	desk.inputs[0].text="qa-variant"
	desk.inputs[1].text="시험 의상"
	desk.drop([suit_file])
	await click(desk.VIEW.position+desk.VIEW.size*Vector2(.53,.411))
	desk.say("등록 연습용 예시입니다. 기존 의상을 사용하며 실제 게임에는 추가하지 않습니다.")
	await snap("outfit")
	await press("check")
	await press("apply")
	expect(desk.saved,"costume added")
	await press("again")
	var archive=preload("res://state/archive.gd").new()
	expect(archive.outfits.size()==13 and archive.outfits["qa-variant"].hero==9,"runtime linked")
	expect(archive.data.COSTUME_TIERS[0].lineup.size()==5 and archive.data.COSTUME_TIERS[3].lineup.size()==13,"both pools derived")
	expect(FileAccess.get_file_as_bytes("res://art/costumes/add-qa-variant.png")==FileAccess.get_file_as_bytes(suit_file),"costume bytes identical")
	complete()

func complete():
	var result={"checks":checks.size(),"failed":failed,"cases":checks}
	FileAccess.open(path+"/proof/registration.json",FileAccess.WRITE).store_string(JSON.stringify(result,"  "))
	print("REGISTER ",checks.size()," FAIL ",failed)
	quit(0 if not failed else 1)
