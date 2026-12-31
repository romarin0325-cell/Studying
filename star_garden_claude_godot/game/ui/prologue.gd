extends "res://ui/page.gd"
## 첫 화면. 그림 한 장, 로고, 동료 셋, 시작 안내만 둔다.
## 입력은 첫 프레임부터 받는다.
const Doll=preload("res://ui/figure.gd")
const Curtain=preload("res://ui/curtain.gd")
const CREW=["star_boy","great_detective","rumi"]
var scene
var party
var logo
var prompt
var wings=[]
var wipe
var members=[]
var time=.0
var out=.0
var leaving_now=false
var still=false
var look=Vector2.ZERO
var gaze=Vector2.ZERO

func build():
	Day.mark(self,bright)
	still=reduced
	time=vm.get("time",0.)
	leaving_now=vm.get("entering",false)
	out=vm.get("out",0.)
	scene=layer(self,screen)
	scene.pivot_offset=size*Vector2(.5,.4)
	var area=screen.grow(26)
	cutout(scene,"title-wide" if wide else "title-tall",area,0.,0.,Vector2(.5,.34) if wide else Vector2(.5,.5),{"dusk":0. if bright else 1.})
	# 배경 그림의 바닥 무늬(가로 50%, 세로 76%) 앞쪽에 세운다.
	var feet=Vector2(W*.482,H*.885) if wide else Vector2(W*.5,H*.835)
	var unit=H*.375 if wide else minf(W*.47,H*.225)
	party=layer(self,screen)
	party.pivot_offset=feet
	for i in CREW.size():
		var n=unit*[.92,.92,1.12][i]
		var at=feet+unit*[Vector2(-.66,-.10),Vector2(.66,-.10),Vector2(0.,.03)][i]
		var doll=Doll.new().configure(party,CREW[i],Rect2(at-Vector2(n*.5,n),Vector2.ONE*n),still)
		doll.t=[2.85,4.69,.21][i]
		doll.shadow.modulate=Color(.10,.17,.36,.55)
		if not bright:doll.moonlit()
		members.append(doll)
	var lw=minf(W*.42,560.) if wide else minf(W*.86,H*.44)
	var at=Vector2(W*.045+lw*.5,H*.235) if wide else Vector2(W*.5,H*.165)
	logo=layer(self,A.center(at,Vector2(lw,lw*.5)))
	logo.pivot_offset=logo.size*.5
	brand(logo,lw)
	start_prompt()
	var v=str(ProjectSettings.get_setting("application/config/version"))
	var edition="테스터판" if P.TESTER else P.Edition.TITLE
	var build=edition+"  v"+v
	var bw=A.measure(build,14,780)+24.
	var stamp=plate(self,Rect2(W-bw-14.,13,bw,25),"tag",{"fill":Color(1,1,1,.88) if bright else Color(.07,.10,.28,.82),"lean":10.,"corner":3.,"drop":Color.TRANSPARENT,"tone":bright})
	txt(stamp,build,Rect2(0,0,bw,25),14,Color("24407f") if bright else Color.WHITE,780)
	var press=click(self,screen,"start",enter)
	press.sound=""
	press.no_zoom=true
	wipe=layer(self,screen)
	wipe.draw.connect(paint_wipe)
	if time==0. and not still:time=.01
	animate(.0)

func brand(host,lw):
	if P.textures.has("logo"):
		var tex=A.texture("logo")
		art(host,tex,Rect2(Vector2.ZERO,host.size))
		return
	var px=lw*.205
	over(host,"별빛 정원",Rect2(0,host.size.y*.5-px*.75,lw,px*1.5),px,Color("24407f"),Color.WHITE,900,MID,"slant",roundi(px*.34),-2)

func start_prompt():
	# 화면 아래 한가운데. 판이나 밑줄 없이 양옆으로 사라지는 가는 선만 두고, 글자가 천천히 숨을 쉰다.
	var words="화면을 눌러 시작"
	var px=27 if wide else 25
	var tw=A.measure(words,px,820,"title",3)
	var arm=minf(150.,(W-tw)*.5-30.)
	var box=Vector2(tw+arm*2.+44.,px*2.)
	prompt=layer(self,A.center(Vector2(W*.5,H*(.950 if wide else .928)),box))
	var ink=Color("24407f") if bright else Color.WHITE
	for s in 2:
		var line=Rect2(0. if s==0 else box.x-arm,box.y*.5-.5,arm,2.)
		wings.append(gradient(prompt,line,[Color(ink,0.),Color(ink,.75)] if s==0 else [Color(ink,.75),Color(ink,0.)],true))
	over(prompt,words,Rect2(Vector2.ZERO,box),px,ink,Color.WHITE if bright else Color("16245c"),820,MID,"title",9,3)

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
		out=minf(1.,out+dt/(.111 if still else .46))
		if out>=1.:
			var host=app.fx_layer
			var day=bright
			var box=outer
			var calm=still
			app.finish_intro()
			if not calm:app.curtain=Curtain.sweep(host,Rect2(Vector2.ZERO,app.view),Curtain.palette(day))
			return
	vm.time=time
	vm.out=out
	if still:
		modulate.a=1.-smoothstep(.0,1.,out)
		return
	look=look.lerp(gaze,1.-exp(-dt*4.))
	var enter_=1.-pow(maxf(.0,1.-time/.7),3)
	scene.scale=Vector2.ONE*(1.05-.03*enter_+.006*sin(time*.24))
	scene.position=-look*9.
	party.position=look*7.+Vector2(0,26.*(1.-enter_))
	party.modulate.a=smoothstep(.0,.34,time)
	var l=clampf((time-.12)/.42,0.,1.)-1.
	var back_=1.+2.2*l*l*l+1.2*l*l
	logo.modulate.a=smoothstep(.12,.32,time)
	logo.scale=Vector2.ONE*(.82+.18*back_)
	# 가장 옅을 때도 바탕과의 대비가 3 : 1을 넘는다. 이보다 더 흐려지면 밝은 바닥에서 안내가 사라진다.
	prompt.modulate.a=smoothstep(.45,.9,time)*(.90+.10*cos(maxf(0.,time-.9)*2.3))
	# 선이 글자에서 바깥으로 자란다.
	var grown=1.-pow(1.-clampf((time-.55)/.7,0.,1.),3.)
	for s in 2:
		wings[s].pivot_offset.x=wings[s].size.x if s==0 else 0.
		wings[s].scale.x=maxf(.001,grown)
	if leaving_now:wipe.queue_redraw()

func paint_wipe():
	if out<=0. or still:return
	var tones=Curtain.palette(bright)
	var lean=H*.22
	for i in tones.size():
		var q=clampf((out-.18-i*.10)/.50,0.,1.)
		if q<=0.:continue
		q=1.-pow(1.-q,2.4)
		var x=lerpf(W+lean,-lean,q)
		wipe.draw_colored_polygon(PackedVector2Array([Vector2(x+lean*.5,0),Vector2(W+lean*2.,0),Vector2(W+lean*2.,H),Vector2(x-lean*.5,H)]),tones[i])

func hotkey(e):
	if e.keycode not in [KEY_SPACE,KEY_ENTER,KEY_KP_ENTER]:return false
	enter()
	return true

func back():
	if not leaving_now:app.open("exit")
	return true
