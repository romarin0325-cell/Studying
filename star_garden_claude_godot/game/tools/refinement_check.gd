extends SceneTree
## Geometry/asset/copy contracts only. This does not judge rendered visual quality.
const G=preload("res://field/grammar.gd")
const Rounds=preload("res://ui/rounds.gd")
const Mini=preload("res://ui/miniature.gd")
const A=preload("res://ui/art.gd")
const P=preload("res://profile/journal.gd")
var checks=0
var bad=0

class Paint extends "res://field/grammar.gd":
	var commands=[]
	var streams=[]
	func form(id,p,n,c,op=1.,a=1.,b=0.,theta=0.,flip=false):
		commands.append({"shape":id,"p":p,"n":n,"opacity":op,"head":a,"phase":b,"angle":theta})
	func arc_cut(p,rad,c,theta,span,k,a=1.,thickness=6.,squash=.58,tilt=0.):
		# No CanvasItem draw context in a headless paint recorder.
		commands.append({"shape":ORBIT,"p":p,"n":rad,"opacity":a})
	func prop(key,p,width,a=1.,angle=0.,gone=0.,flip=false,pin=Vector2(.5,.5),squash=Vector2.ONE,c=Color.WHITE):
		commands.append({"prop":key,"p":p,"width":width,"squash":squash,"opacity":a})
	func part(book,index,p,n,a=1.,angle=0.,c=Color.WHITE,gone=0.,flip=false):
		commands.append({"book":book,"index":index,"p":p,"angle":angle,"n":n,"opacity":a})
	func hit_art(key,index,p,n,a=1.,angle=0.,gone=0.,flip=false,c=Color.WHITE):
		commands.append({"art":key,"n":n,"opacity":a})
	func gold_comet(origin,to,progress,power,fall,opacity):
		streams.append({"from":origin,"to":to,"head":progress,"fall":fall})
		super.gold_comet(origin,to,progress,power,fall,opacity)

class Page extends RefCounted:
	const P=preload("res://profile/journal.gd")
	var p=P.create_profile(1798772400000)
	var wide=true
	var bright=true
	func fmt(v):return str(v)

func check(ok,label):
	checks+=1
	if not ok:
		bad+=1
		printerr("FAIL ",label)

func _init():
	var paint=Paint.new()
	var red=Color("ff5a22")
	var from=Vector2(360,400)
	var dest=Vector2(620,520)
	paint.red_stream(from,dest,red,.19,.4,.14)
	check(not paint.commands.any(func(v):return v.get("shape")==G.JET),"intake has no early jet")
	paint.commands.clear()
	paint.red_stream(from,dest,red,.31,.4,.14)
	var jets=paint.commands.filter(func(v):return v.get("shape")==G.JET)
	check(jets.size()==1 and not paint.commands.any(func(v):return v.has("prop")),"red moving front without a bitmap")
	if jets:
		var jet=jets[0]
		check((jet.p-Vector2.from_angle(jet.angle)*jet.n.x*.5).distance_to(from)<.01,"red rooted at mouth")
		check(jet.n.y<51. and jet.head>0. and jet.head<1.,"red narrow travel envelope")
	paint.commands.clear()
	paint.red_bloom(dest,red,.12,180.,51.)
	var big=paint.commands.any(func(c):return c.get("shape",0)==paint.FLASH and c.n.x>250.)
	check(big,"red distinct large impact")
	check(paint.commands.any(func(v):return v.get("art")=="fx-hits_a"),"red restored flame contact")
	check(paint.commands.filter(func(v):return v.get("shape")==G.PUFF).size()==6,"red six staggered blasts")
	check(not paint.commands.any(func(v):return v.get("shape")==G.FIREBALL),"no secondary jet fireballs at impact")
	paint.commands.clear()
	paint.red_bloom(dest,red,.8,180.,51.)
	check(paint.commands.is_empty(),"red impact finishes")
	for side in [-1,1]:
		for flight in [.62,.31]:
			var target=Vector2(360.+side*260.,550.)
			paint.streams.clear()
			paint.gold_sky_breath(from,target,Color("ffb41f"),flight*.2,flight,1.,side)
			check(paint.streams.size()==1,"one gold ascent")
			if paint.streams:
				check(paint.streams[0].from==from and paint.streams[0].to.y<from.y,"gold ascends from charged source")
			paint.streams.clear()
			paint.commands.clear()
			paint.gold_sky_breath(from,target,Color("ffb41f"),flight*.75,flight,1.,side)
			check(paint.streams.size()==1,"one gold descent")
			if paint.streams:
				var v=paint.streams[0]
				check(v.from==G.gold_sky(target) and v.to==target,"gold drops over intended target")
				check(v.fall and v.head<1.,"gold before impact")
				check(is_equal_approx(v.head,pow((.75-.46)/.54,1.65)),"gold front accelerates")
				var falling=paint.commands.filter(func(cmd):return cmd.get("book")=="gold-descent" and cmd.index==1)
				check(falling.size()==1 and (falling[0].p+Vector2.DOWN.rotated(falling[0].angle)*falling[0].n.y*.46).distance_to(v.from.lerp(target,v.head))<.01,"painted star tip")
				check(not paint.commands.any(func(cmd):return cmd.has("prop") or cmd.get("shape")==G.JET),"no dragon head or fluid jet")
			paint.streams.clear()
			paint.gold_sky_breath(from,target,Color("ffb41f"),flight,flight,1.,side)
			check(paint.streams.size()==1 and paint.streams[0].head==1.,"gold arrival matches battle event")
	for offset in [-10.,0.,10.]:
		var side=-1. if offset<0. else 1.
		var mouth=from+Vector2(side*2.,-50.)
		paint.streams.clear()
		paint.gold_sky_breath(mouth,from+Vector2(offset,-220.),Color("ffb41f"),.12,.62,1.,side)
		check(signf(paint.streams[0].to.x-mouth.x)==side,"near-vertical target preserves launch direction "+str(offset))
	paint.commands.clear()
	paint.gold_impact(dest,Color("ffb41f"),.12,180.,51.)
	var crown=paint.commands.filter(func(cmd):return cmd.get("book")=="gold-descent" and cmd.index==2)
	check(crown.size()==1 and (crown[0].p+Vector2(0.,crown[0].n.y*.32)).distance_to(dest)<.01,"gold crown planted at impact")
	paint.commands.clear()
	paint.gold_impact(dest,Color("ffb41f"),.52,180.,51.)
	check(paint.commands.any(func(cmd):return cmd.get("book")=="gold-descent" and cmd.index==3),"rolling smoke outlasts crown")
	check(not paint.commands.any(func(cmd):return cmd.get("book")=="gold-descent" and cmd.index==2),"crown retired")
	paint.commands.clear()
	paint.gold_impact(dest,Color("ffb41f"),.8,180.,51.)
	check(paint.commands.is_empty(),"gold impact finished")
	for target in [Vector2(360,142),Vector2(76,420),Vector2(644,420),Vector2(360,706)]:
		var sky=G.gold_sky(target)
		check(sky.x==target.x and sky.y>=30. and target.y-sky.y>=100.,"visible fall on all four lanes "+str(target))
	var page=Page.new()
	for id in P.H:
		var tile=Mini.new().enlist(page,id,100,1)
		var face=A.thumb(id,"faces")
		check(tile.ink.atlas==face.atlas and tile.ink.region==face.region,"formation face "+id)
		tile.free()
	var iris=Rounds.boss_detail("love_iris")
	check("60" in iris and "사랑의 시험" in iris and "초상화" not in iris,"Iris ability, no generic operation hint")
	for id in P.C.BOSSES:
		check(Rounds.boss_detail(id)!="" and "길게 누르면" not in Rounds.boss_detail(id),"boss ability retained "+id)
	check(Rounds.boss_detail("love_iris","발동까지 2초")=="발동까지 2초","live forecast has priority")
	check(P.F.GOLD_DRAGON.charge==5. and P.F.GOLD_DRAGON.flight==.62,"charge/flight gameplay unchanged")
	paint.free()
	print("refinement checks=%d failures=%d"%[checks,bad])
	quit(1 if bad else 0)
