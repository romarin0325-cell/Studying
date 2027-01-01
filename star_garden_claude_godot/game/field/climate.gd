extends Node2D
## 장마다 다른 규칙을 전장에 그린다. 글을 읽지 않아도 어느 칸, 어느 길이 유리한지 보이게 한다.
## 수치는 content/journey.json의 RULES에서 읽고, 효과 계산은 combat/ 안에서만 한다.
const D=preload("res://field/palette.gd")
const A=D.A
const B=D.B
const Mist=preload("res://field/mist.gdshader")
const SUN=Color("ffd23a")
const FALL=.78
var field
var rule=""
var info={}
var day=true
var still=false
var clock=0.
var amount=0.
var low_
var high
var cells=[]
var gone=[]
var changed=-9.
var veil={}
var before=0.
var meteors=[]
var crescent:PackedVector2Array
var rim_:PackedVector2Array
var notes
var status={}
var strike={}
var strike_at=-10.
var next_status=-1.
var last_phase=""
var occupied=-1

func bind(world):
	field=world
	rule=field.s.get("rule","")
	info=B.trail_rules.get(rule,{})
	day=field.app.bright
	still=field.app.reduced
	visible=rule!=""
	crescent=moon_shape(17.)
	rim_=crescent.duplicate()
	rim_.append(crescent[0])
	if rule in ["ruins","canyon"] and field.b.has_method("rule_status"):
		status=field.b.rule_status()
		cells=status.cells
		if rule=="canyon":clear_tiles()
		notes=Node2D.new()
		notes.z_as_relative=false
		notes.z_index=21
		add_child(notes)
		notes.draw.connect(strike_marks)
	if rule=="moonlit":
		cells=field.s.moonlit.duplicate()
		clear_tiles()
	if rule=="mist":
		low_=fog(3.,1,.0,.86 if day else .50,29.,7.)
		high=fog(1.,15,5.,.50 if day else .30,24.,-11.)
		notes=Node2D.new()
		notes.z_as_relative=false
		notes.z_index=21
		add_child(notes)
		notes.draw.connect(tags)

# 달이 뜨는 칸은 바닥에 새긴 꽃을 비워 초승달만 보이게 한다.
func clear_tiles():
	var bits=0
	for i in cells:bits|=1<<i
	if field.floor_board:field.floor_board.set_ink("plain",bits)

static func moon_shape(r):
	var pts=PackedVector2Array()
	for i in 23:pts.append(Vector2.from_angle(lerpf(-2.05,2.05,i/22.)+PI*.86)*r)
	var hub=Vector2.from_angle(PI*-.14)*r*.52
	for i in 19:pts.append(hub+Vector2.from_angle(lerpf(1.62,-1.62,i/18.)+PI*.86)*r*.86)
	return pts

func fog(seed_,z,shift,cover,puff,speed):
	var quad=ColorRect.new()
	quad.mouse_filter=Control.MOUSE_FILTER_IGNORE
	quad.position=Vector2(0,78+shift)
	quad.size=Vector2(720,134)
	quad.z_as_relative=false
	quad.z_index=z
	var m=ShaderMaterial.new()
	m.shader=Mist
	var give={"sdr":not field.use_hdr_2d,"frame":Vector4(0,78,720,134),"cover":cover,"seed":seed_,"puff":puff,"speed":speed,
		"body":Vector3(1,1,1) if day else Vector3(.74,.83,1.),"under":Vector3(.76,.88,.98) if day else Vector3(.44,.54,.86)}
	for key in give:m.set_shader_parameter(key,give[key])
	quad.material=m
	add_child(quad)
	return quad

# 웨이브가 시작될 때 규칙이 하는 일을 한 번 짚어 준다.
func open(kind,e):
	match kind:
		"ruleMoonlit":
			gone=cells
			cells=e.cells
			changed=clock
			clear_tiles()
		"ruleThunder","ruleBacklash":
			strike=e
			strike_at=field.clock
			if notes:notes.queue_redraw()
		"ruleWarning","ruleAwaken","ruleSleep":
			next_status=-1.
		"ruleShower","ruleStarlight":
			if still:return
			meteors.clear()
			for i in 6:
				var to=Vector2(96.+i*104.+18.*sin(i*2.7),470.+130.*fposmod(i*.618,1.))
				meteors.append({"to":to,"at":clock+i*.07+.02*(i%3),"n":13.+4.*fposmod(i*.77,1.)})

func advance(t):
	if rule=="":return
	clock=t if not still else 3.
	match rule:
		"ruins","canyon":
			if not notes:return
			# Read the same fixed tick as combat, even after a pause or a restored checkpoint.
			var prev=status.phase
			if next_status!=field.s.waveTime or last_phase!=field.s.phase:
				next_status=field.s.waveTime
				last_phase=field.s.phase
				status=field.b.rule_status()
				cells=status.cells
			if strike and t-strike_at>.60:
				strike={}
				notes.queue_redraw()
			var taken=0
			if rule=="canyon":
				for i in cells:
					if field.s.board[i]:taken|=1<<i
			if strike or status.warning or status.active or prev!=status.phase or occupied!=taken:
				occupied=taken
				queue_redraw()
				notes.queue_redraw()
		"mist":
			amount=1.
			if low_:
				low_.material.set_shader_parameter("phase",clock)
				high.material.set_shader_parameter("phase",clock)
				var at=field.s.waveTime
				notes.modulate.a=smoothstep(.2,.5,at)*(1.-smoothstep(6.,6.6,at))
				notes.visible=notes.modulate.a>.01
			queue_redraw()
		"moonlit":
			light_tiles()
			queue_redraw()
		"shower","empire":
			if meteors:
				meteors=meteors.filter(func(m):return clock-m.at<FALL)
				queue_redraw()

func _draw():
	match rule:
		"moonlit":
			var rows=risen()
			for i in rows:moonlight(i,rows[i])
		"mist":clearing()
		"shower","empire":
			for m in meteors:meteor(m)
		"ruins","canyon":
			if status:danger_floor()
		"temple":
			# A gilt floor seal, kept below units and status pins.
			D.ellipse(self,Vector2(360,424),188.,1.,Color("ffcb69",.38),3.)
			for j in 8:D.star(self,Vector2(360,424)+Vector2.from_angle(j*PI/4.)*188.,10.,Color("fff5bd",.84))


# 칸마다 달빛이 차오른 정도. 웨이브가 바뀌면 옛 자리는 꺼지고 새 자리가 차례로 켜진다.
func risen():
	var rows={}
	var k=9. if still else clock-changed
	if k<.35:
		for i in gone:
			if not i in cells:rows[i]=1.-k/.35
	for j in cells.size():rows[cells[j]]=1.-pow(1.-clampf((k-j*.09)/.42,0.,1.),3.)
	return rows

# 돌에 스민 빛과 자개 초승달은 바닥 셰이더가 돌결과 함께 칠한다. 동료가 선 칸에서는 초승달을 거둔다.
func light_tiles():
	if not field.floor_board:return
	var rows=risen()
	var pack=PackedVector4Array()
	var pace=1. if still else clampf((clock-before)*7.,0.,1.)
	before=clock
	for i in rows:
		var goal=0. if field.s.board[i]!=null else 1.
		veil[i]=move_toward(veil.get(i,goal),goal,pace)
		if pack.size()<6:pack.append(Vector4(i%5,i/5,rows[i],veil[i]))
	field.floor_board.set_ink("moon_n",pack.size())
	pack.resize(6)
	field.floor_board.set_ink("moons",pack)

# 달빛 자리로 비스듬히 내려오는 빛기둥. 동료가 서 있으면 초승달 표식을 왼쪽 위에 작게 단다.
func moonlight(i,k):
	if k<=0.:return
	var c=D.cell(i)
	var on=field.s.board[i]!=null
	var breath=.5+.5*sin(clock*2.1+i)
	var glow_=Color("dfe8ff") if day else Color("c9d6ff")
	var ink=Color("5f7dff") if day else Color("a9bcff")
	# 빛기둥
	var top=c+Vector2(34,-150)
	var a=(.58 if day else .34)*k*(.94+.06*breath)
	# 가운데가 밝고 양옆으로 사라진다. 옆선이 보이면 종이를 오려 붙인 것처럼 보인다.
	var clear=Color(glow_,0.)
	for s in [-1.,1.]:
		draw_polygon(PackedVector2Array([top,top+Vector2(15.*s,0),c+Vector2(42.*s,-34),c+Vector2(0,-34)]),PackedColorArray([clear,clear,clear,Color(glow_,a*.8)]))
		draw_polygon(PackedVector2Array([c+Vector2(0,-34),c+Vector2(42.*s,-34),c+Vector2(42.*s,38),c+Vector2(0,38)]),PackedColorArray([Color(glow_,a*.8),clear,clear,Color(glow_,a*.35)]))
	if on:
		var at=c+Vector2(-28,-29)
		draw_circle(at,13.5,Color(ink,k),true,-1.,true)
		draw_set_transform(at,-.25,Vector2.ONE*.62)
		draw_colored_polygon(crescent,Color(1,1,1,k))
		draw_polyline(rim_,Color(1,1,1,k),1.5,true) # 다각형은 계단이 지므로 가장자리를 부드럽게 덧긋는다
		draw_set_transform(Vector2.ZERO)
	if still or field.app.low:return
	for j in 3:
		var f=fposmod(clock*.34+j*.333+i*.17,1.)
		var p=c+Vector2(26.*sin(j*2.1+i)+10.*f,30.-92.*f)
		var mote=sin(f*PI)*k
		D.glow(self,p,8.,Color(glow_,mote*.5))
		draw_circle(p,(1.9-.7*f)*mote+.15,Color(1,1,1,mote*.95),true,-1.,true)

# 안개를 막 벗어난 길. 햇살이 들어 바닥이 노랗게 밝고, 길 화살표도 금색으로 굵어진다.
func clearing():
	var y0=D.road(info.until+14.).y+16.
	var y1=D.road(info.clear).y
	var x=644.
	var half=32.
	var warm=Color("ffdf3d")
	var breath=.5+.5*sin(clock*2.4)
	var a=(.66 if day else .42)+.08*breath
	var steps=[0.,.22,.72,1.]
	var gain=[0.,1.,.78,0.]
	for i in 3:
		var ya=lerpf(y0,y1,steps[i])
		var yb=lerpf(y0,y1,steps[i+1])
		var ca=Color(warm,a*gain[i])
		var cb=Color(warm,a*gain[i+1])
		draw_polygon(PackedVector2Array([Vector2(x-half,ya),Vector2(x+half,ya),Vector2(x+half,yb),Vector2(x-half,yb)]),PackedColorArray([ca,ca,cb,cb]))
		for s in [-1.,1.]:
			var e0=Color("ff9f1c",gain[i])
			var e1=Color("ff9f1c",gain[i+1])
			draw_polyline_colors(PackedVector2Array([Vector2(x+s*half,ya),Vector2(x+s*half,yb)]),PackedColorArray([Color(1,1,1,gain[i]),Color(1,1,1,gain[i+1])]),6.,true)
			draw_polyline_colors(PackedVector2Array([Vector2(x+s*half,ya),Vector2(x+s*half,yb)]),PackedColorArray([e0,e1]),3.,true)
	var n=5
	for i in n:
		var f=fposmod((i+(0. if still else clock*.55))/n,1.)
		var y=lerpf(y0+14.,y1-10.,f)
		var k=sin(f*PI)
		var wing=17.
		var tip=Vector2(x,y+9.)
		var pts=PackedVector2Array([tip+Vector2(-wing,-13),tip,tip+Vector2(wing,-13)])
		draw_polyline(pts,Color("ff9f1c",.95*k),10.,true)
		draw_polyline(pts,Color(1,1,1,k),5.4,true)

# 웨이브 초반에만 숫자를 띄워 어디가 유리한지 알려 준다. 투명도는 노드가 맡아 그림은 한 번만 그린다.
func tags():
	tag(Vector2(226,92),"피해 -%d%%"%roundi(info.guard*100.),Color("26366c"),Color.WHITE)
	tag(Vector2(566,322),"피해 +%d%%"%roundi(info.open*100.),Color("ffdf3d"),Color("1b2a56"))

func tag(at,value,fill,ink):
	var px=24
	var w=A.measure(value,px,880)+30.
	A.slab(notes,Rect2(at-Vector2(w*.5+2.5,19.5),Vector2(w+5.,39.)),Color.WHITE,5.,.2)
	A.slab(notes,Rect2(at-Vector2(w*.5,17.),Vector2(w,34.)),fill,4.,.2)
	A.draw_label(notes,value,at,px,ink,880)

func meteor(m):
	var f=(clock-m.at)/FALL
	if f<=0. or f>=1.:return
	var dir=Vector2(-.60,.80)
	var far=620.
	var go=1.-pow(1.-minf(1.,f/.72),2.)
	var head=m.to-dir*far*(1.-go)
	var tail=150.*(1.-smoothstep(.55,1.,f))
	var side=dir.orthogonal()*m.n*.46
	var a=1.-smoothstep(.72,1.,f)
	var gold=Color("ffce2e") if day else Color("ffe58a")
	if tail>3.:
		draw_polygon(PackedVector2Array([head+side,head-side,head-dir*tail]),PackedColorArray([Color(gold,a),Color(gold,a),Color(gold,0.)]))
		draw_polygon(PackedVector2Array([head+side*.45,head-side*.45,head-dir*tail*.7]),PackedColorArray([Color(1,1,1,a),Color(1,1,1,a),Color(1,1,1,0.)]))
	var spin=f*5.
	D.star(self,head,m.n*1.35*(1.+.5*smoothstep(.7,.8,f)*(1.-smoothstep(.8,1.,f))),Color(gold,a),.46,5,spin-PI*.5)
	D.star(self,head,m.n*.78,Color(1,1,1,a),.46,5,spin-PI*.5)
	if f>.72:
		var r=(f-.72)/.28
		draw_arc(m.to,14.+46.*r,0,TAU,36,Color(gold,(1.-r)*.9),5.*(1.-r)+.6,true)

# Boss forecasts keep their own layer and timer. Board hazards use only the returned cells.
func danger_floor():
	var pulse=.65 if still else .5+.5*sin(clock*6.)
	if rule=="canyon":
		for i in cells:
			var at=D.cell(i)
			var warning=status.warning
			var tint=Color("ffb638") if warning else Color("578bea" if day else "9caaff")
			draw_colored_polygon(D.masks[i],Color(tint,.25+.14*pulse if warning else .16))
			draw_polyline(D.outline(D.masks[i]),Color(tint,.98 if warning else .73),5. if warning else 2.4,true)
			if not field.s.board[i]:
				draw_texture_rect(A.icon("rule-canyon"),A.center(at,37. if warning else 26.),false,Color("603270" if day else "ecf7ff",.93 if warning else .63))
			if warning:
				var f=1.-clampf(status.remaining/maxf(status.total,.01),0.,1.)
				draw_arc(at,33.,-PI*.5,-PI*.5+TAU*f,32,Color("7c2f37" if day else "fffbd1"),3.8,true)
	elif status.active or status.warning:
		var tint=Color("de355e") if status.active else Color("ffb745")
		for i in cells:
			draw_colored_polygon(D.masks[i],Color(tint,(.13 if status.active else .055)+.043*pulse))
		var rim=D.outline(D.plate(Vector2(360,424),Vector2(227,227),18.))
		draw_polyline(rim,Color(tint,.74+.24*pulse),5.,true)
		for i in [0,4,20,24]:
			if not field.s.board[i]:
				draw_texture_rect(A.icon("rule-ruins"),A.center(D.cell(i),36.),false,Color(tint,.90))

func strike_marks():
	if not status:return
	if rule=="canyon" and status.warning:
		for i in cells:
			var at=D.cell(i)+Vector2(29,-30)
			notes.draw_circle(at,13.,Color("651e45"),true,-1.,true)
			notes.draw_texture_rect(A.icon("rule-canyon"),A.center(at,20.),false,Color("fff494"))
	if not strike:return
	var age=field.clock-strike_at
	var a=1.-smoothstep(.18,.60,age)
	for i in strike.cells:
		var p=D.cell(i)
		var safe=i in strike.get("guarded",[])
		var hit=i in strike.get("victims",[])
		if rule=="ruins" and not safe and not hit:continue
		var tint=Color("6affdb") if safe else Color("ff6d81") if rule=="ruins" else Color("ffde64")
		if rule=="canyon" and not still and age<.32:
			var bolt=PackedVector2Array([p+Vector2(12,-98),p+Vector2(-9,-49),p+Vector2(9,-54),p])
			notes.draw_polyline(bolt,Color("5441be",a*.72),12.,true)
			notes.draw_polyline(bolt,Color("fffbd0",a),4.,true)
		notes.draw_arc(p,34. if still else 16.+28.*smoothstep(0.,.50,age),0,TAU,30,Color(tint,a),4.,true)
		if safe:notes.draw_texture_rect(A.icon("check"),A.center(p-Vector2(0,37),28.),false,Color(tint,a))
