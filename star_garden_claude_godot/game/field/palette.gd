extends RefCounted
const A=preload("res://ui/art.gd")
const B=preload("res://combat/battle.gd")
const MIDDLE=Vector2(360,390)
const GROUND=Vector2(720,780)
const BASE=Vector2(76,142)
const STONE=Color("14253b")
const GOLD=A.GOLD
const BLUE=Color("88cdff")
const CYAN=Color("8cf6ee")
const PINK=Color("ff8e9b")
const LAVENDER=Color("e4b0ff")
const DIRECTIONS={"down":0,"up":1,"left":2,"right":3}
const FOE_MASKS=[{"grunt":0,"armor":3,"runner":2,"wisp":5},{"grunt":4,"armor":3,"runner":0,"wisp":10},{"grunt":5,"armor":7,"runner":6,"wisp":8},{"grunt":6,"armor":7,"runner":1,"wisp":12}]
const OFFSET=Vector2(0,-13)
static var cells:PackedVector2Array
static var masks=[]
static var crest:PackedVector2Array

static func _static_init():
	for i in 25:
		var pos=Vector2(180+(i%5)*90,244+(i/5)*90)
		cells.append(pos)
		masks.append(plate(pos,Vector2(41.5,41.5),11.))
	crest=octagon(Vector2.ZERO,Vector2(14,11),5.)

static func octagon(centre,half,cut):
	var pts=PackedVector2Array()
	var x=half.x
	var y=half.y
	for p in [Vector2(-x+cut,-y),Vector2(x-cut,-y),Vector2(x,-y+cut),Vector2(x,y-cut),Vector2(x-cut,y),Vector2(-x+cut,y),Vector2(-x,y-cut),Vector2(-x,-y+cut)]:
		pts.append(centre+p)
	return pts

## 모서리가 둥근 칸. 바닥 셰이더의 칸과 같은 모양이다.
static func plate(centre,half,r,steps=5):
	var pts=PackedVector2Array()
	for q in 4:
		var turn=-PI+q*PI*.5
		var hub=centre+(half-Vector2(r,r))*[Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)][q]
		for i in steps+1:pts.append(hub+Vector2.from_angle(turn+i*PI*.5/steps)*r)
	return pts

static func outline(poly):
	var points=poly.duplicate()
	points.append(points[0])
	return points

static func cell(index):
	return cells[index]

static func at(pos):
	return B.cell_at(pos.x,pos.y-OFFSET.y)

static func v(a):
	return Vector2(a.x,a.y)

static func unit_point(a):
	return Vector2(a.x,a.y-13.)

# Project the road just below the units' feet. Simulation-space range tests
# and targeting stay on the unmodified logical 720 by 780 board.
static func lane_point(a):
	return Vector2(a.x,a.y+22.*(a.y-142.)/542.)

## 졸개는 길 한가운데 한 줄이 아니라 두세 줄로 흩어져 걷는다. 겹친 몸과 체력 바를 떼어 놓기 위한
## 그림만의 자리이며, 사거리와 조준은 원래 길 한가운데를 그대로 쓴다.
const RANKS=[0.,-13.,11.,-6.,15.,-10.,5.]
const NORMAL_STEP=10.
static var normals=PackedVector2Array()
static func stray(uid,progress):
	if normals.is_empty():
		for i in int(B.PATH_LENGTH/NORMAL_STEP)+2:
			var a=B.path_point(i*NORMAL_STEP-34.)
			var b=B.path_point(i*NORMAL_STEP+34.)
			normals.append(Vector2(a.y-b.y,b.x-a.x).normalized())
	var at=clampf(progress/NORMAL_STEP,0.,normals.size()-1.001)
	var i=int(at)
	var side=normals[i].lerp(normals[i+1],at-i)
	return side*RANKS[uid%RANKS.size()]*smoothstep(14.,130.,progress)*smoothstep(0.,70.,B.PATH_LENGTH-progress)

static func road(progress):
	return lane_point(B.path_point(progress))

static func enemy_frame(s,e):
	if e.boss:
		var b=B.C.BOSSES[e.boss]
		return [b.get("atlas","bosses"),b.frame]
	var stage=s.get("legacyMainStage",s.chapter+1)
	return ["creatures",FOE_MASKS[clampi(stage-1,0,3)].get(e.kind,0)]

static func color(id,fallback=GOLD):
	return Color(B.H[id].color) if B.H.has(id) else fallback

static func attack_kind(id):
	return B.H[id].attack if B.H.has(id) else "star"

static func foe_size(e):
	if e.boss:return float(B.portraits.boss[e.boss].field)
	match e.kind:
		"armor":return 81.
		"runner":return 65.
		"wisp":return 68.
	return 72.

static func ellipse(c,p,r,ratio,col,width=2.,theta=0.,end=TAU,angle=0.,segments=48):
	c.draw_set_transform(p,angle,Vector2(1,ratio))
	c.draw_arc(Vector2.ZERO,r,theta,end,segments,col,width,true)
	c.draw_set_transform(Vector2.ZERO)

static func star(c,p,r,col,ratio=.34,arms=4,rotation=0.):
	if r<.46:return
	if r<1.9:
		c.draw_circle(p,r*.66,col,true,-1.,true)
		return
	var pts=PackedVector2Array()
	for i in arms*2:
		pts.append(p+Vector2.from_angle(i*PI/arms+rotation)*(r if i%2==0 else r*ratio))
	c.draw_colored_polygon(pts,col)

static func glow(c,pos,n,cl,soft=false):
	c.draw_texture_rect(A._light if soft else A._dot,A.center(pos,n),false,cl)

static func draw_frame(c,img,p,sz,alpha=1.,angle=0.,mod=Color.WHITE):
	if alpha<.008:return
	c.draw_set_transform(p,angle)
	c.draw_texture_rect(img,A.center(Vector2.ZERO,sz),false,Color(mod,alpha*mod.a))
	c.draw_set_transform(Vector2.ZERO)
