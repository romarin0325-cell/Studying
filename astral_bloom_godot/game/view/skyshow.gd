extends Node2D
## Motifs belong to the spell, not the character skin. They sit behind every live hazard.
var plates=JSON.parse_string(FileAccess.get_file_as_string("res://data/moods.json"))
var v
var style=""
var spec=[]
var accent
var cool
var at=Vector2.ZERO
var t=0.
var H=0.
var alpha=0.

func _ready():
	v=get_parent()

func tint(c,a):return Color(c,clampf(a,0,1))
func sprite(tex,pos,dim,shade=Color.WHITE,rot=0.):
	if shade.a<.007:return
	var size=dim if dim is Vector2 else Vector2.ONE*dim
	draw_set_transform(pos,rot,Vector2.ONE)
	draw_texture_rect(tex,Rect2(-size*.5,size),false,shade)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

func shard(pos,size,angle,c):
	var u=Vector2.from_angle(angle)*size
	var w=u.orthogonal()*.27
	draw_colored_polygon([pos+u,pos+w,pos-u*.7,pos-w],c)

func _draw():
	var g=v.g
	if not g or not v.quality:return
	H=v.H
	t=g.totalTime
	if g.boss:
		at=v.xy(g.boss)
		var id=g.spell.get("backdrop","prism") if g.spell else "prism"
		if id!=style:
			style=id
			spec=plates.get(style,plates.prism)
			accent=Color(spec[1])
			cool=Color(spec[2])
		alpha=v.phase_light
		if v.feel.on.boss:
			alpha*=v.feel.card*.5
			draw_rect(Rect2(-22,-22,494,H+44),Color(Color(v.feel.GROUND.get(style,"081026")),.66*v.feel.card))
		var sheet=v.lights["spell-fx"][2] if spec[0]==4 else v.lights["spell-backdrops"][int(spec[0])]
		var remap=spec[5]
		var rot=t*float(spec[3])
		var center=at.lerp(Vector2(225,H*.21),.53)
		sprite(sheet,center,spec[4],tint(accent,alpha*(.29 if spec[0]==4 else .45)),rot)
		sprite(v.app.flare,center,Vector2(533,426),tint(cool,.19*alpha))
		if remap=="time":
			for k in 12:
				var u=Vector2.from_angle(TAU*k/12.-PI*.5)
				var b=at+u*142
				shard(b,8.,u.angle(),tint(cool,.63))
			for rate in [.87,.16]:
				var angle=floor(t*rate*6.)*PI/30.-PI*.5
				var end=at+Vector2.from_angle(angle)*(135 if rate>.7 else 95)
				draw_line(at,end,tint(cool,.62),2.6,true)
		if remap in ["horizon","embers","earth"]:
			for i in 8:
				var x=12.+i*65+11*sin(t*.29+i*2.37)
				var origin=Vector2(x,-20)
				draw_colored_polygon([origin-Vector2(11,0),origin+Vector2(17,0),Vector2(x-77,H*.81),Vector2(x-163,H*.87)],tint(accent,(.023+.012*sin(t+i))*alpha))
		if remap=="sea":
			for i in 23:
				var a=Vector2(fposmod(121*i+t*7,450.),H-fposmod(531*i+t*(33+i),H))
				draw_arc(a,3.+(i%8),0,TAU,20,tint(cool,.21),1.,true)
				draw_circle(a-Vector2(1,1)*2,1.35,tint(cool,.28),true,-1,true)
		else:
			for i in 24:
				var phase=i*2.67+t*(.42+(i%7)*.047)
				var speed=29.+i*1.9
				var point=Vector2(fposmod(i*73.9+sin(phase)*22,488.)-19.,fposmod(127.1*i+(t*speed if remap in ["petals","glass","prism"] else -t*speed),H+60.)-30.)
				var hue=accent if i%2 else cool
				if remap=="petals":
					shard(point,(4+i%6)*(.82+.21*cos(phase*.8)),phase,tint(hue,.26*alpha))
				elif remap in ["glass","prism"]:
					shard(point,(8+i%4*5),phase*.47,tint(hue,.10*alpha))
				elif remap=="embers":draw_line(point,point+Vector2(-4,13),tint(hue,.24*alpha),1.35,true)
				else:
					var sz=2.+sin(phase)*1.9
					draw_line(point-Vector2(0,sz),point+Vector2(0,sz),tint(hue,.34*alpha),1.25,true)
					draw_line(point-Vector2(sz,0),point+Vector2(sz,0),tint(hue,.32*alpha),1.25,true)
	for fx in g.effects:
		var progress=clampf(fx.age/fx.life,0,1)
		if fx.type=="blanket":
			var p=clampf(fx.age/.72,0,1)
			var cover=1.-pow(1.-p,3)
			var opacity=clampf((fx.life-fx.age)/.39,0,1)
			var hem=H*.76*cover-58*maxf(0.,progress-.85)/.15
			var moon=Vector2(224+sin(t*1.74)*15,H*.462+cos(t*2.)*8)
			sprite(v.lib.get_tex("nightFx",2),Vector2(225,hem-H*.327),Vector2(556,H*.87),tint(Color.WHITE,.78*opacity))
			sprite(v.lib.get_tex("nightFx",1),moon,333,tint(Color.WHITE,.79*cover*opacity),.12*sin(t))
			for i in 18:
				var u=Vector2(34+fposmod(i*173.,396.),hem-fposmod(t*49+i*73,H*.8))
				shard(u,4.+i%4,1.26,tint(Color("ffe4be"),opacity*.53))
		if fx.type=="midnightclock":
			var p=Vector2(fx.x,fx.y)
			var num=clampi(floori((fx.age-.55)/.24)+1,0,12)
			var weight=clampf((fx.life-fx.age)*2.9,0,1)
			sprite(v.lights["spell-backdrops"][3],p,408,tint(Color("ffd3ea"),.73*weight),t*.08)
			var u=Vector2.from_angle(TAU*num/12.-PI*.5)
			draw_line(p,p+u*166,tint(Color("fff1ca"),weight),3.,true)
			for i in 12:
				var dir=Vector2.from_angle(TAU*i/12.-PI*.5)
				shard(p+dir*180,10.,dir.angle(),tint(Color("fff3ce") if i<num else Color("dcb7ff"),weight*(1. if i<num else .31)))
		if fx.type=="phoenix":
			var center=Vector2(225,g.bombState.get("bandY",H+80.) if g.bombState else H+80.-(H+182.)*progress)
			var alpha2=clampf(3.4*(1.-progress),0,1)
			sprite(v.app.flare,center,Vector2(734,340),tint(Color("ff8849"),.69*alpha2))
			for i in 25:
				var p=center+Vector2(199*sin(i*77.),fposmod(i*128.3+t*248,310.)-25.)
				shard(p,14+i%9,sin(t*4.+i)*.38+1.55,tint(Color("ffbb72"),.79*alpha2))
