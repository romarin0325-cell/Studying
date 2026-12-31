extends RefCounted
## The atlas layout is data, and can be replaced without editing a draw call.
## Keep the full textures tied to one run, not a process-wide reference cache.
const A=preload("res://ui/art.gd")
const D=preload("res://field/palette.gd")
const B=D.B
const KIT=["blade","crescent","ring","mist","shard","flare","petal","spikes","spike","moon","rime","shatter"]
const KIT2=["circle","wing","feather","clock","hand","pillar","slipper","rose","petal2","vine","coin","crown","whale","galaxy","gear","glass"]
const KIT3=["butterfly","flame","breath","meteor","mirror","cracks","sun","crescent2","star","bell","lily","envelope","dagger","root"]
const SWEETS=["shortcake","macarons","pudding","parfait","donut","cupcake","stand","strawberry","bow","cotton","macaron","stardust"]
# 회색 음영으로 그린 물건. 나머지는 밝기가 곧 모양인 빛 조각이다.
const OBJECTS=["slipper","rose","petal2","vine","coin","crown","lily","envelope","dagger","root"]
const JOKER={"red":Color("ff635d"),"blue":Color("6ce1ff"),"green":Color("7fffaf"),"black":Color("dc8bff"),"white":Color("eeffff"),"chaos":Color("f98cff")}
const ADD_SHEETS=["effects","effects-trio","effects-expansion","fx-emblems","finishers"]
const BONUS={
	"gold_dragon":["gold-breath","ancient-cross"],
	"ancient_dragon":["ancient-cross"],
	"zeke":["zeke-spin","zeke-cone","zeke-ragnarok"],
	"luna":["luna-blade"],
	"toffee_apple":["effects-applebomb"],
	"underdog":["effects-bigshow"],
	"demon_king":["effects-deathhand","effects-demon-miracle"],
	"miracle_larva":["effects-eclose","effects-demon-miracle"],
	"joker":["effects-joker-sun","effects-chaos-sun"],
	"sunflower":["effects-joker-sun","effects-chaos-sun"],
	"ash":["ash-armageddon"],
	"galaxy_whale":["orbit-sea"],
	"harmonious":["ur-sweets"],
	"cherry_prince":["finishers"],
	"star_boy":["finishers"],
	"aurora":["finishers"]
}
# 필살기와 기본 공격에 쓰는 한 장짜리 그림. 전투를 여는 동안 미리 읽어 첫 시전에서 끊기지 않게 한다.
const PROPS={
	"storm_sage":["tornado"],"flame_sage":["phoenix"],"lightning_sage":["cloud","thunderbolt","arcs"],
	"time_magician":["cuts","glass_shards","time_clock"],"ancient_dragon":["ancient"],"phantom":["cuts","nightmare"],
	"cure_master":["lemon_shield"],"ash":["explosion"],"great_detective":["lens"],"avalanche_maid":["snowball"],
	"santa":["gift","gift_small","sleigh"],"rumi":["dream_star"],"antropy":["requiem"],"silver_rabbit":["moonrabbit"],"night_rabbit":["cuts"],"siren":["music"],
	"mushroom_king":["shroom"],"sunflower":["sun"],"red_dragon":["fire_breath"],"toffee_apple":["explosion"],
	"zeke":["zeke_sword"],"luna":["cuts","luna_moon"],"jasmine":["jasmine_wings"],"queen":["queen_rose","thorns"],
	"cherry_prince":["cherry_slash"],"venom":["thorns","venom_lily"],"behemoth":["behemoth_claw"],"gold_dragon":["gold_dragon","gold_breath","gold_pool"],
	"time_ruler":["rewind_gear","time_clock"],"galaxy_whale":["galaxy","whale"],"doom":["cuts","doom_coin","doom_dagger"],
	"cinderella":["glass_shards","glass_slipper","time_clock"],"harmonious":["dessert_tower"],"frost_witch":["ice_palace"]
}
static var specs:Dictionary
var books={}
var symbols={}
var glyphs={}
var color={}
var sheet_cache={}
var modes={}

static func _static_init():specs=B.read_table("effects")

func _init(deck):
	for k in ["ur-kit","ur-kit2","ur-kit3"]:_index(k)
	for i in KIT.size():symbols[KIT[i]]=books["ur-kit"][i]
	for i in KIT2.size():symbols[KIT2[i]]=books["ur-kit2"][i]
	for i in KIT3.size():symbols[KIT3[i]]=books["ur-kit3"][i]
	# 모든 동료가 함께 쓰는 타격 그림. 여기서 읽지 않으면 첫 필살기가 명중하는 순간에 읽느라 끊긴다.
	_index("fx-hits_a")
	for id in deck:learn(id)
	if "harmonious" in deck:
		for i in SWEETS.size():symbols[SWEETS[i]]=books["ur-sweets"][i]

func _index(key):
	if key in books:return
	var t=A.texture(key)
	var grid=B.textures[key].grid
	var frames=[]
	var dim=t.get_size()/Vector2(grid[0],grid[1])
	for i in grid[0]*grid[1]:
		var rect=Rect2(Vector2(i%grid[0],i/grid[0])*dim,dim)
		var piece=A.cut(t,rect.grow(-2))
		frames.append(piece)
		if key in ADD_SHEETS:modes[piece]=1
		elif key in ["ur-kit","ur-kit2","ur-kit3"]:
			var words=[KIT,KIT2,KIT3][["ur-kit","ur-kit2","ur-kit3"].find(key)]
			modes[piece]=3 if i<words.size() and words[i] in OBJECTS else 2
	books[key]=frames

func learn(id):
	if glyphs.has(id):return
	var item=specs[id]
	var tiles={}
	for key in ["projectile","contact","emblem"]:
		var spec=item[key]
		_index(spec[0])
		tiles[key]=books[spec[0]][spec[1]]
	for name in BONUS.get(id,[]):_index(name)
	for name in PROPS.get(id,[]):
		# 여러 칸으로 나뉜 그림은 칸별로, 한 장짜리는 통째로 읽는다.
		var grid=B.textures["fx-"+name].grid
		if grid[0]*grid[1]>1:_index("fx-"+name)
		else:prop(name)
	sheet_cache[id]=A.frame("unit-"+id)
	color[id]=Color(item.accent)
	glyphs[id]=tiles

# 새 소품은 textures.json의 "fx-..." 한 장짜리 그림이다.
func prop(key):
	var name="fx-"+key
	if not books.has(name):
		if not B.textures.has(name):return null
		books[name]=[A.texture(name)]
	return books[name][0]

# 잔상에 쓰는 동료 그림. 0 앞, 1 뒤, 2 왼쪽, 3 오른쪽
func pose_frame(id,index):
	var key="pose/%s/%d"%[id,index]
	if not books.has(key):books[key]=A.frame("unit-"+id,index)
	return books[key]

func part(key,index=0):
	if not books.has(key):_index(key)
	return books[key][index]

func contact(id,form):
	if form in ["miracle_larva","miracle_cocoon","miracle_wing","abyss_wing"]:
		return part("effects-demon-miracle",{"miracle_larva":5,"miracle_cocoon":5,"miracle_wing":6,"abyss_wing":7}[form])
	if form=="trauma":return part("effects-expansion",6)
	if not id in glyphs:learn(id)
	return glyphs[id].contact

func shot(id,form):
	if form in ["miracle_larva","miracle_cocoon","miracle_wing","abyss_wing"]:
		return part("effects-demon-miracle",{"miracle_larva":1,"miracle_cocoon":1,"miracle_wing":2,"abyss_wing":3}[form])
	if form=="trauma":return part("effects-expansion",0)
	if not id in glyphs:learn(id)
	return glyphs[id].projectile

static func itinerary(deck):
	var keys=["ur-kit3","creatures","bosses","ur-kit2","bosses-expansion","fx-hits_a","fx-flames","fx-emblems","ur-kit"]
	for id in deck:
		if not id in specs:continue
		keys.append("unit-"+id)
		keys.append_array(BONUS.get(id,[]))
		for name in PROPS.get(id,[]):
			if B.textures.has("fx-"+name):keys.append("fx-"+name)
		for k in ["projectile","contact","emblem"]:keys.append(specs[id][k][0])
		if id=="miracle_larva":keys.append_array(["unit-miracle_cocoon","unit-miracle_wing","unit-abyss_wing"])
		if id=="time_magician":keys.append("unit-trauma")
	for id in deck:
		if id in specs:keys.append("eyes-"+id)
	return keys

