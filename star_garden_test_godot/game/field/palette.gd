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
		masks.append(octagon(pos,Vector2(42,42),8))
	crest=octagon(Vector2.ZERO,Vector2(14,11),5.)

static func octagon(centre,half,cut):
	var pts=PackedVector2Array()
	var x=half.x
	var y=half.y
	for p in [Vector2(-x+cut,-y),Vector2(x-cut,-y),Vector2(x,-y+cut),Vector2(x,y-cut),Vector2(x-cut,y),Vector2(-x+cut,y),Vector2(-x,y-cut),Vector2(-x,-y+cut)]:
		pts.append(centre+p)
	return pts

static func outline(poly):
	var points=poly.duplicate()
	points.append(points[0])
	return points

static func cell(index):
	return cells[index]

static func carving_path(app):
	# Page and residency planner agree on one map. Avoid changing variants
	# during deck selection so a pending texture is ready at scene entry.
	var span=app.get_window().size
	var small=app.low or minf(span.x,span.y*.9)<764.
	return "res://art/studio/terrace_small.png" if small else "res://art/studio/terrace.png"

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
