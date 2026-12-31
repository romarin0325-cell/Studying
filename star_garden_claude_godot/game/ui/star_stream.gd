extends Control
## A hand-plotted arc traces each side of the marble portal. The stroke
## decays toward its tail and remains behind the three figures.
const A=preload("res://ui/art.gd")
var center:Vector2
var radius:float
var age=0.
var flying=false
var exit=.0
var charts=[]

func arrange(origin,width,paused=false,_pc=false):
	center=origin
	radius=width
	flying=not paused
	for side in [-1.,1.]:
		var track=[]
		for i in 105:
			var u=float(i)/104.
			var theta=(.25+.69*u)*PI
			var x=cos(theta)*(.69+.27*u)
			var y=sin(theta)*.81
			var v=Vector2(side*x,y-.72)
			v.y-=u*u*.28
			track.append(v)
		charts.append(track)
	set_process(false)
	queue_redraw()
	return self

func advance(t,out_t):
	age=t
	exit=out_t
	queue_redraw()

func _draw():
	var opacity=1.-exit
	for side in 2:
		var hue=Color("8aceff") if not side else Color("ffd477")
		var inc=1. if side==0 else -1.
		var phase=.46 if not flying else fposmod(age*.141+.06+side*.018,1.)
		var track=charts[side]
		var head=phase*1.62-.065
		var pos=PackedVector2Array()
		var tint=PackedColorArray()
		for j in track.size():
			var u=j/104.
			var w=head-u
			var g=(.0 if w<0. else maxf(.0,1.-w*2.6))
			var h=smoothstep(.0,.113,u)*(1.-smoothstep(.82,1.,u))
			var p=center+track[j]*radius
			pos.append(p)
			tint.append(Color(hue,opacity*h*(.18+.58*g*g)))
			if j%14==0 and h>.26:
				var tw=sin(j*19.+age*1.55)*.31+.55 if flying else .5
				draw_texture_rect(A._dot,A.center(p,36*tw),false,Color(hue,.41*tw*opacity))
				A.ico(self,"spark",p,(.018+.035*tw)*radius,Color(hue,opacity*h))
		draw_polyline_colors(pos,tint,1.33,true)
		if head>.0 and head<1.:
			var j=clampi(int(104*head),0,103)
			var xy=pos[j].lerp(pos[j+1],104*head-j)
			var lead=smoothstep(.0,.075,head)*(1.-smoothstep(.89,1.,head))*opacity
			draw_texture_rect(A._dot,A.center(xy,radius*.37),false,Color(hue,.93*lead))
			A.ico(self,"spark",xy,radius*.092,Color(1.6,1.5,1.3,lead))
			for index in 19:
				var jj=j-index-3
				if jj<0:break
				var x=pos[jj]+Vector2(inc*(1.+index*.77)*sin(jj*1.43+age*1.42),index*.61*cos(jj*.852+age*.5))
				draw_circle(x,.68+sin(jj*1.901)*.37,Color(hue,lead*.9),true,-1,true)
