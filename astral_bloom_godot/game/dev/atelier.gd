extends SceneTree
const Desk=preload("res://dev/desk.gd")
var desk

func _initialize():
	root.title="Astral Bloom   /   원화실"
	root.min_size=Vector2i(914,576)
	desk=Desk.new()
	root.add_child(desk)
	desk.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.files_dropped.connect(desk.drop)
	if OS.get_cmdline_user_args().has("inspect"):call_deferred("examine")

func wait_for(n=2):
	for i in n:await RenderingServer.frame_post_draw

func snap(id):
	await wait_for()
	var out=desk.writer.base+"/proof/desk-"+id+".png"
	root.get_texture().get_image().save_png(out)

func press(code):
	await wait_for()
	for a in desk.areas:
		if a[0]!=code:continue
		for down in [true,false]:
			var e=InputEventMouseButton.new()
			e.button_index=MOUSE_BUTTON_LEFT
			e.pressed=down
			e.position=desk.safe.position+a[1].get_center()*desk.zoom
			e.global_position=e.position
			Input.parse_input_event(e)
			Input.flush_buffered_events()
		await wait_for()
		return true
	return false

func examine():
	await wait_for(5)
	var checks=[]
	checks.append(desk.rows.size()==149)
	await snap("roster")
	checks.append(await press("group/2") and desk.row.group=="costumes")
	checks.append(await press("item/3") and desk.row.index==3)
	checks.append(await press("mode/3") and desk.mode==3)
	checks.append(await press("bg") and desk.bg==1)
	await snap("compare")
	checks.append(await press("group/3") and desk.row.group=="bosses")
	checks.append(await press("mode/0") and desk.mode==0)
	checks.append(await press("edit") and desk.adjust)
	await snap("portrait")
	checks.append(await press("edit") and not desk.adjust)
	checks.append(await press("group/5") and desk.rows.size()==48)
	checks.append(await press("next") and desk.sheet==1)
	checks.append(await press("item/17") and desk.row.index==17)
	await snap("relic")
	checks.append(await press("group/4") and desk.row.group=="worlds")
	checks.append(await press("mode/1") and desk.mode==1)
	await snap("background")
	var issues=[]
	for i in checks.size():
		if not checks[i]:issues.append(i)
	print("DESK CHECKS ",checks.size()," FAIL ",issues)
	FileAccess.open(desk.writer.base+"/proof/desk.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks.size(),"failed":issues,"size":str(root.size)},"  "))
	quit(0 if not issues else 1)
