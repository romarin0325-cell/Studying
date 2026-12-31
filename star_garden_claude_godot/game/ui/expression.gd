extends AnimationPlayer
## All instances share timing resources. Pose keys are discrete like
## animation paper. The eye shape never comes from scaling the original.
const A=preload("res://ui/art.gd")
const INK=preload("res://ui/eyelid.gdshader")
static var sheet={}
static var checked={}
# 편집기에서만 원본 해시를 확인한다. 속도를 잴 때는 도구가 끈다.
static var checking=OS.has_feature("editor")
static var samples:AnimationLibrary
var art
var kind=0
var choose=RandomNumberGenerator.new()
var due=3.
var twice=false
var cel=-1:
	set(value):
		cel=value
		if art:
			art.set_shader_parameter("pose",value)
			if value<0:art.set_shader_parameter("side",0)

static func initialize_keys():
	if samples:return
	sheet=A.D.read_table("lids")
	samples=AnimationLibrary.new()
	add_clip("blink",[0,.030,.100,.144],[0,1,0,-1],.148)
	add_clip("soft",[0,.048,.142,.189],[0,1,0,-1],.195)
	add_clip("laugh",[0,.046,.089,.362,.411],[0,1,2,1,-1],.42)
	add_clip("grin",[0,.058,.109,.257,.304],[0,1,2,1,-1],.312)
	add_clip("wink",[0,.041,.386],[0,2,-1],.395)
	add_clip("one_eye",[0,.045,1.05],[0,2,-1],1.06)
	add_clip("beam",[0,.046,.09,1.25,1.31],[0,1,2,1,-1],1.32)

static func add_clip(label,keys,frames,span):
	var anim=Animation.new()
	anim.resource_name=label
	anim.length=span
	var track=anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(track,NodePath(".:cel"))
	anim.track_set_interpolation_type(track,Animation.INTERPOLATION_NEAREST)
	anim.value_track_set_update_mode(track,Animation.UPDATE_DISCRETE)
	for i in keys.size():anim.track_insert_key(track,keys[i],frames[i])
	samples.add_animation(label,anim)

func _init():
	name="Expression"
	root_node=NodePath(".")
	initialize_keys()
	add_animation_library("",samples)

static func matches_source(id,expected):
	if A.region.get("face_source",{}).get(id)!=expected:return false
	# In the editor an artist may run a scene before rebuilding the catalogue.
	# Exports have imported textures only. Their hashes are checked on the source side.
	return matches_file(A.D.textures["unit-"+id].file,expected)

static func matches_file(path,expected):
	if not checking:return true
	var stamp=FileAccess.get_modified_time(path)
	# The filesystem may give two edits the same second. A new check on
	# each different frame still shares the read across bindings in a frame.
	var tick=Engine.get_process_frames()
	if path not in checked or checked[path][0]!=stamp or checked[path][2]!=tick:
		checked[path]=[stamp,FileAccess.get_sha256(path),tick]
	return checked[path][1]==expected

func bind(texture_node,id):
	stop()
	cel=-1
	art=null
	texture_node.material=null
	if id not in sheet:return
	var data=sheet[id]
	if not data is Array or data.size()!=6 or not matches_source(id,data[5]):return
	if A.D.H[id].art.frame.x!=data[0]+88 or A.D.H[id].art.frame.y!=data[1]+16:return
	art=ShaderMaterial.new()
	texture_node.material=art
	art.shader=INK
	art.set_shader_parameter("cels",load("res://art/catalog/lids.png"))
	art.set_shader_parameter("pivots",Vector4(data[0],data[1],data[2],data[3]))
	kind=data[4]
	choose.seed=hash(id)*136145+get_instance_id()%609
	due=choose.randf_range(1.64,4.92)
	twice=false

func greet(id):
	if not art:return
	stop()
	cel=-1
	play("wink" if id=="cure_master" else "soft" if id in ["doom","avalanche_maid"] else "grin" if kind==0 else "laugh")
	due=choose.randf_range(2.7,4.1)
	twice=false

# 대사에 맞춘 표정. 한쪽 눈 윙크는 같은 눈매 그림을 반쪽만 쓴다.
func act(look):
	if not art:return
	stop()
	cel=-1
	if look=="wink":art.set_shader_parameter("side",1)
	play("one_eye" if look=="wink" else "beam")
	due=2.6
	twice=false

func idle_tick(dt):
	if not art:return
	due-=dt
	if due>0. or is_playing():return
	play("soft" if kind in [0,3] else "blink")
	twice=not twice and kind!=0 and choose.randf()<.15
	due=choose.randf_range(.25,.38) if twice else choose.randf_range(3.1,6.3)
