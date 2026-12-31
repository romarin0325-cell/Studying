extends Node2D
## Static scenery drawn once outside the road. It never owns input or board coordinates.
const D=preload("res://field/palette.gd")
const A=D.A
const SITES={
	"empire":[6,"ad9bec","6350ad","7666b2","272053"],
	"temple":[8,"e6bd83","a67252","c48c56","57375c"],
	"ruins":[3,"81bcac","41756e","41857d","143e49"],
	"canyon":[7,"7299dc","354a9b","627ad5","19285f"]
}
var region=""
var day=true
var rim
var body
var shade
var shine
var glass

static func place(site,id):
	if not SITES.has(id):return site
	return {"world":SITES[id][0]}

func bind(id,bright):
	region=id
	day=bright
	var tones=SITES[id]
	body=Color(tones[3 if day else 4])
	shade=body.darkened(.43)
	rim=Color("ffe5a9") if id in ["temple","empire"] else Color("a9f4dc" if id=="ruins" else "aedbff")
	shine=Color("fff8ea") if day else rim
	glass=Color("fff5b2") if id!="ruins" else Color("62f4cb")
	queue_redraw()

func shape(points,color):
	draw_colored_polygon(PackedVector2Array(points),color)

func block(x,y,w,h,c):
	draw_rect(Rect2(x,y,w,h),c)

func _draw():
	# y <= 86 leaves the 2D road, its kerb and travelling enemies unobstructed.
	for side in [-1,1]:
		draw_set_transform(Vector2(360,0),0.,Vector2(side,1))
		match region:
			"empire":
				for p in [Vector2(144,18),Vector2(205,38),Vector2(240,7)]:
					spire(p.x,p.y)
				spire(177,0)
				for i in 3:
					var x=46.+i*34.
					draw_line(Vector2(x,0),Vector2(x,27.+i*8.),rim,1.6,true)
					diamond(x,32.+i*8.,4.,7.,rim)
			"temple":
				for x in [108.,226.]:column(x)
				for i in 4:
					var x=128.+i*20.
					var end=25.+sin(i*PI/3.)*15.
					draw_line(Vector2(x,0),Vector2(x,end),rim,1.6,true)
					diamond(x,end+5.,3.6,7.,shine)
				shape([Vector2(0,0),Vector2(90,0),Vector2(76,22),Vector2(35,34),Vector2(16,25)],Color(body,.76))
			"ruins":
				ruin(118.,21.,false)
				ruin(204.,6.,true)
				for i in 5:
					var x=54.+i*26.
					var end=14.+26.*absf(sin(i*3.71))
					draw_polyline(PackedVector2Array([Vector2(x,0),Vector2(x+3.,end*.53),Vector2(x-3.,end)]),Color("386255"),2.6,true)
					for j in 3:
						var y=end*(.33+.33*j)
						diamond(x-3.+3.*sin(j*3.7),y,4.+j,7.,Color("6dba89") if j!=1 else Color("3b896f"))
			"canyon":
				for i in 2:ridge(i)
				obelisk(182.)
		# matching edge ornaments, outside the two vertical stretches of road
		for j in 3:
			var y=270.+157.*j
			shape([Vector2(360,y-56),Vector2(342,y-25),Vector2(336,y),Vector2(344,y+22),Vector2(360,y+51)],Color(shade,.67))
			diamond(349.,y,10.,29.,body)
			diamond(349.,y,6.,18.,rim)
			diamond(349.,y,3.,10.,shade)
	draw_set_transform(Vector2.ZERO)
	var p=Vector2(360,51)
	match region:
		"empire":
			for tilt in [-.32,.32]:D.ellipse(self,p,74.,.33,rim,2.6,0.,TAU,tilt)
			draw_circle(p,31.,shade,true,-1.,true)
			draw_arc(p,30.,0,TAU,48,rim,3.,true)
			D.star(self,p,22.,shine,.38,8)
		"temple":
			for i in 15:
				var dir=Vector2.from_angle(PI+i*PI/14.)
				draw_line(p+dir*29.,p+dir*(37.+(i%2)*11.),shine,3.,true)
			draw_circle(p,25.,Color("f6b54e"),true,-1.,true)
			draw_arc(p,23.,0,TAU,32,shine,3.,true)
			D.star(self,p,21.,Color.WHITE,.38,4)
		"ruins":
			diamond(360.,46.,55.,36.,shade)
			diamond(360.,46.,47.,30.,rim)
			diamond(360.,46.,40.,25.,body)
			draw_texture_rect(A.icon("rule-ruins"),A.center(Vector2(360,46),43.),false,glass)
		"canyon":
			draw_polyline(PackedVector2Array([Vector2(235,38),Vector2(290,50),Vector2(313,36),Vector2(366,55),Vector2(400,28),Vector2(434,46),Vector2(485,33)]),Color(rim,.78),3.,true)
			draw_texture_rect(A.icon("rule-canyon"),A.center(p,54.),false,Color("fff6b0"))

func diamond(x,y,w,h,c):
	shape([Vector2(x,y-h),Vector2(x+w,y),Vector2(x,y+h),Vector2(x-w,y)],c)

func spire(x,y):
	block(x-13,y+42,26,84-y-42,body)
	block(x-13,y+42,8,84-y-42,shade)
	shape([Vector2(x-19,y+42),Vector2(x,y+2),Vector2(x+19,y+42)],shade)
	shape([Vector2(x,y+2),Vector2(x+3,y+42),Vector2(x+19,y+42)],body)
	block(x-19,y+42,38,3,rim)
	diamond(x,y+2,3.5,7.,shine)
	if y<30.:diamond(x+3,y+56,3.8,8.,glass)

func column(x):
	block(x-13,0,26,73,Color("f6e7c6"))
	for i in 3:block(x-12+8.*i,0,3,69,Color(body,.45))
	block(x-17,66,34,9,body)
	block(x-20,75,40,8,rim)
	diamond(x,34,9,20,body)
	diamond(x,34,5,13,shine)

func ruin(x,y,split):
	var edge=Vector2(x-20.,y+9.)
	shape([edge,Vector2(x+9,y),Vector2(x+21,y+8),Vector2(x+18,81),Vector2(x-23,81)],shade)
	shape([edge,Vector2(x+9,y),Vector2(x+8,79),Vector2(x-23,81)],body)
	draw_polyline(PackedVector2Array([edge,Vector2(x+9,y),Vector2(x+21,y+8)]),rim,3.,true)
	diamond(x-5,y+23,8,12,rim)
	diamond(x-5,y+23,5,8,shade)
	if split:draw_polyline(PackedVector2Array([Vector2(x+9,36),Vector2(x-8,50),Vector2(x,55),Vector2(x-16,76)]),shade,4.,true)
	block(x-27,74,52,8,shade)

func ridge(layer):
	var base=86.-layer*3.
	var c=body if layer==0 else shade
	for j in 6:
		var x=j*58.+layer*13.
		var y=12.+31.*absf(sin(7.45*j+layer)) + layer*18.
		shape([Vector2(x,base),Vector2(x+26.,y),Vector2(x+54.,y+10.),Vector2(x+75.,base)],c)
		shape([Vector2(x,base),Vector2(x+26.,y),Vector2(x+35.,base)],c.lightened(.15))
		draw_line(Vector2(x+26.,y),Vector2(x+50.,y+9.),Color(rim,.65),2.,true)

func obelisk(x):
	diamond(x,43.,15.,42.,rim)
	diamond(x,43.,11.,36.,shade)
	draw_texture_rect(A.icon("rule-canyon"),A.center(Vector2(x,43),24.),false,shine)
