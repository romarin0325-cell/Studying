extends "res://ui/page.gd"
## Opening tableau. All text and figures are local vector art or approved
## front cels. Input goes live on the first frame, before the logo settles.
const Air=preload("res://ui/ambience.gd")
const Doll=preload("res://ui/figure.gd")
const Trail=preload("res://ui/star_stream.gd")
const Emblem=preload("res://ui/gild.gdshader")
var logo
var stars
var corona
var prompt
var party
var backdrop
var group
var members=[]
var time=.0
var out=.0
var leaving_now=false
var glimmer
var shine
var still=false
var look=Vector2.ZERO
var gaze=Vector2.ZERO

func build():
	still=reduced
	time=vm.get("time",0.)
	leaving_now=vm.get("entering",false)
	out=vm.get("out",0.)
	backdrop=layer(self,screen.grow(2),true)
	var sky=layer(backdrop,screen.grow(7))
	block(sky,screen.grow(14),Color("091633"))
	var centre=Vector2(W*(.272 if wide else .5),H*(.378 if wide else .276))
	var location=Vector2(W*(.729 if wide else .50),H*(.837 if wide else .722))
	var radius=minf(H*.352,W*.212) if wide else minf(W*.487,H*.239)
	var logo_width=minf(W*.468,H*.783) if wide else minf(W*.92,H*.51)
	var picture=A.texture("event-twin" if wide else "summon-altar")
	var focus=Vector2(.73 if wide else .50,.29)
	if not wide:
		var image_h=maxf(W+44.,(H+44.)*picture.get_width()/picture.get_height())*picture.get_height()/picture.get_width()
		focus.y=clampf((image_h*.684-location.y-22.)/maxf(1.,image_h-H-44.),.0,1.)
	cover(sky,picture,screen.grow(22),focus)
	if wide:
		gradient(sky,screen.grow(22),[Color("040b20a2"),Color("06172a48"),Color("020f2e00")],true,[.0,.42,.66])
		gradient(sky,screen.grow(28),[Color("06122583"),Color("18284000"),Color("050d1c00"),Color("070e23d1")],false,[0.,.23,.63,1.])
	else:
		gradient(sky,screen.grow(28),[Color("040d22a2"),Color("07183f96"),Color("0711260d"),Color("07123100"),Color("020a1cdd"),Color("050b1a")],false,[0.,.31,.48,.66,.88,1.])
	image(sky,A._light,A.center(centre,Vector2(1.73,1.021)*logo_width),Color("01183bda") if not wide else Color("05114672"))
	haze(sky,centre.x,centre.y,logo_width*1.15,logo_width*.74,Color("178bb544"))
	if not app.low and not still:Air.dust(sky,screen.grow(22),102 if wide else 48,false,33)
	Air.stars(sky,screen.grow(20),129 if wide else 52,still)
	group=sky
	stars=place(self,Trail.new(),screen).arrange(location-Vector2(0,.135*radius),radius,still,wide)
	party=layer(self,screen)
	party.pivot_offset=location
	haze(party,location.x,location.y-radius*.63,radius*2.1,radius*1.92,Color("ffca8290"),1.,true)
	for setup in [["star_boy",-.637 if wide else -.611,1.01,-.122],["great_detective",.628 if wide else .604,1.01,-.132],["rumi",.0,1.21,.0]]:
		var h=radius*setup[2]
		var area=Rect2(location.x+radius*setup[1]-h*.5,location.y+radius*setup[3]-h,h,h)
		var doll=Doll.new().configure(party,setup[0],area,still)
		doll.t=[2.85,4.69,.21][members.size()]
		doll.shadow.modulate.a=.75
		members.append(doll)
	if not app.low and not still:Air.dust(party,Rect2(location-Vector2(radius,radius*.95),Vector2(radius*2,radius*1.16)),33,false,16)
	var tw=logo_width
	var dim=Vector2(tw,tw*828./2100.)
	var bounds=A.center(centre,dim)
	logo=layer(self,bounds)
	logo.pivot_offset=dim*.5
	var emblem=A.icon("title")
	image(logo,emblem,Rect2(Vector2(0,4),dim),Color("000c29af"))
	var t=image(logo,emblem,Rect2(Vector2.ZERO,dim))
	t.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	shine=ShaderMaterial.new()
	shine.shader=Emblem
	t.material=shine
	corona=haze(logo,dim.x*.5,dim.y*.485,dim.x*.31,dim.x*.28,Color("88e4ff35"))
	glimmer=glint(logo,dim.x*.5,dim.y*.49,dim.x*.108,Color("96ffff"))
	for at in [[.073,.157],[.943,.737],[.248,.679]]:
		glint(logo,tw*at[0],dim.y*at[1],tw*.043,Color(1.38,1.17,.83,.88),.65+at[0]*1.25)
	start_prompt(Vector2(centre.x,H*(.672 if wide else .854)))
	var v=str(ProjectSettings.get_setting("application/config/version"))
	var edition="테스터판" if P.TESTER else P.Edition.TITLE
	txt(self,edition+"   ·   v"+v,Rect2(8,H-36,W-29,22),15 if wide else 14,Color("f6d896") if P.TESTER else Color("cbd9ef"),660,RIGHT,"body",1)
	var press=click(self,screen,"start",enter)
	press.sound=""
	if time==0. and not still:time=.01
	animate(.0)

func start_prompt(at):
	var w=355 if wide else 288
	prompt=layer(self,A.center(at,Vector2(w,58)))
	var mid=w*.5
	var y=29.
	var area=Rect2(0,0,w,58)
	gradient(prompt,area,[Color("09132500"),Color("09233d9d"),Color("091633bf"),Color("09233d9d"),Color("06152800")],true)
	var c=Color("ffd784")
	for dy in [1.,56.]:
		gradient(prompt,Rect2(0,dy,w,1.3),[Color(c,.0),Color(c,.69),Color(c,.91),Color(c,.68),Color(c,.0)],true)
	for x in [24.,w-24.]:
		icon(prompt,"spark",x,y,14,GOLD)
	txt(prompt,"화면을 눌러 시작",Rect2(36,0,w-72,58),22 if wide else 19,CREAM,625,MID,"body",2,2)

func _input(evt):
	if app.top()==self and not still and evt is InputEventMouseMotion:gaze=((evt.position-position)/size-Vector2(.5,.5)).limit_length(.5)

func enter():
	if leaving_now:return
	leaving_now=true
	vm.entering=true
	app.cue("star")
	if not still:
		members[2].hop()
		app.vibrate(13)

func _process(dt):
	if app.top()!=self:return
	animate(minf(dt,.068))

func animate(dt):
	time+=dt
	if leaving_now:
		out=minf(1.,out+dt/(.111 if still else .52))
		if out>=1.:
			app.finish_intro()
			return
	vm.time=time
	vm.out=out
	var ease=smoothstep(.0,1.,out)
	if still:
		shine.set_shader_parameter("t",-1.)
		modulate.a=1.-ease
		return
	look=look.lerp(gaze,1.-exp(-dt*4.))
	var h=1.-pow(maxf(.0,1.-time/.85),3)
	var late=smoothstep(.063,.81,time)
	stars.advance(time,ease)
	var l=smoothstep(.0,.39,time)
	var pulse=pow(maxf(.0,sin(time*1.74-.48)),7.)
	logo.modulate.a=l
	logo.scale=Vector2.ONE*(1.067-.067*h+.04*ease)
	glimmer.rotation=time*.093
	glimmer.modulate.a=.35+.39*pulse
	glimmer.scale=Vector2.ONE*(.54+.49*pulse+.97*ease)
	shine.set_shader_parameter("t",fposmod(time*.62+.29,3.58)-.77)
	shine.set_shader_parameter("flare",ease*1.27)
	party.modulate.a=late
	party.position=look*3.
	party.scale=Vector2.ONE*(.91+.09*h+.046*ease)
	prompt.modulate.a=smoothstep(.37,.98,time)*(.82+.18*sin(time*2.51))*(1.-smoothstep(.0,.44,out))
	group.position=Vector2(-7,-7)-look*8.
	group.pivot_offset=size*.5
	group.scale=Vector2.ONE*(.998+.008*cos(time*.356)+.08*ease)
	modulate.a=1.-smoothstep(.24,1.,out)

func hotkey(e):
	if e.keycode not in [KEY_SPACE,KEY_ENTER,KEY_KP_ENTER]:return false
	enter()
	return true

func back():
	if not leaving_now:app.open("exit")
	return true
