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
static var specs:Dictionary
var books={}
var symbols={}
var glyphs={}
var color={}
var sheet_cache={}

static func _static_init():specs=B.read_table("effects")

func _init(deck):
	for k in ["ur-kit","ur-kit2","ur-kit3"]:_index(k)
	for i in KIT.size():symbols[KIT[i]]=books["ur-kit"][i]
	for i in KIT2.size():symbols[KIT2[i]]=books["ur-kit2"][i]
	for i in KIT3.size():symbols[KIT3[i]]=books["ur-kit3"][i]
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
		frames.append(A.cut(t,rect.grow(-2)))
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
	sheet_cache[id]=A.frame("unit-"+id)
	color[id]=Color(item.accent)
	glyphs[id]=tiles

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
	var keys=["ur-kit3","creatures","bosses","ur-kit2","bosses-expansion","fx-emblems","ur-kit"]
	for id in deck:
		if not id in specs:continue
		keys.append("unit-"+id)
		keys.append_array(BONUS.get(id,[]))
		for k in ["projectile","contact","emblem"]:keys.append(specs[id][k][0])
		if id=="miracle_larva":keys.append_array(["unit-miracle_cocoon","unit-miracle_wing","unit-abyss_wing"])
		if id=="time_magician":keys.append("unit-trauma")
	for id in deck:
		if id in specs:keys.append("eyes-"+id)
	return keys

