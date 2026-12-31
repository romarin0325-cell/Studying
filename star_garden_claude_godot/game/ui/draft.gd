extends "res://ui/page.gd"
## Two candidates share a single set of battle rules. The selection is committed
## before its motion starts, so suspending between cards cannot reroll the pair.
var group
var row
var cards=[]
var slots=[]
var busy=false
var selected=-1

func build():
	group=p.active
	if not P.pending_draft(group):
		app.resume.call_deferred()
		return
	var step=group.draft.size()
	var fog=Color("f1f8ff") if bright else Color("161f4c")
	block(self,screen,fog)
	cutout(self,"mode-draft",screen,0.,0.,Vector2(.62,.5),{"dusk":0. if bright else 1.,"wash":Color(fog,.62 if bright else .78),"wash_axis":Vector2(0.,1.),"wash_from":-.1,"wash_to":.75})
	var mid=W*.5
	var sy=minf(1.23,H/897.)
	var top=(H-sy*876.)*.5
	var width=minf(W-2*margin,770. if wide else 552.)
	var tier=P.C.TIERS[group.tier]
	var ty=maxf(14.,top)
	if not wide:
		# 세로 화면에서는 제목(70)과 아래 안내(104)를 뺀 자리에 맞춘다. 짧은 휴대폰에서 고른 동료 칸이 제목을 덮지 않는다.
		sy=minf(1.23,(H-202.)/674.)
		ty=maxf(14.,(H-674.*sy-174.)*.5)
		top=ty+70.-66.*sy
	var back_=click(self,Rect2(0,ty,64,46),"later",later,"none")
	icon(plate(back_,Rect2(-24,0,82,46),"royal",{"corner":3.,"lean":11.}),"back",46,23,21,Color.WHITE)
	titled(self,"유성 드래프트",78,ty+14,W*.6,25,tier.name,LEFT,WHITE)
	var count=plate(self,Rect2(W-margin-84,ty+3,84,40),"light",{"corner":8.,"lean":0.})
	txt(count,str(step+1),Rect2(0,0,40,40),24,SKY,900,RIGHT,"num")
	txt(count,"/ 5",Rect2(44,2,36,38),16,MUTE,800,LEFT,"num")
	var unit=minf((width-52.)/5.,76.*sy)
	var start_y=top+74.*sy
	var tray=plate(self,Rect2(mid-width*.5,start_y-8.*sy,width,unit+45.*sy),"light",{"corner":10.,"lean":0.})
	for i in 5:
		var x=mid+(i-2.)*(unit+7.)
		var r=A.center(Vector2(x,start_y+unit*.5),unit)
		slots.append(r.get_center())
		if i<step:
			var id=group.draft[i]
			portrait(self,id,x,r.get_center().y,unit,"chosen_"+str(i),details.bind(id))
		else:
			var base=plate(self,r,"sky" if i==step else "dark",{"corner":8.,"lean":0.,"drop":Color.TRANSPARENT,"trim":A.AQUA if i==step else Color("cfdcec") if bright else Color("465aa3"),"edge":2.4 if i==step else 1.})
			txt(base,str(i+1),Rect2(0,0,unit,unit),22,SKY if i==step else MUTE,900,MID,"num")
	var focus=group.boon
	txt(tray,"공격력 +%d%%"%(focus*5),Rect2(0,unit+10.*sy,width*.5-12,28*sy),15*sy,WHITE,780,RIGHT)
	txt(tray,"시작 별빛 +%d"%(4*(step-focus)),Rect2(width*.5+12,unit+10.*sy,width*.5-12,28*sy),15*sy,WHITE,780,LEFT)
	block(tray,Rect2(width*.5,unit+17.*sy,1,14*sy),Color("c9d6e8") if bright else Color("4b5b97"))
	var y=top+212.*sy
	var h=512.*sy
	var gap=22. if wide else 10.
	var w=minf((width-gap)*.5,h*.69)
	for i in 2:
		var rect=Rect2(mid-w-gap*.5+i*(w+gap),y,w,h)
		cards.append(card(group.offers[i],i,rect,sy))
	var intro=p.results.all(func(r):return r.mode!="weekly") and not app.session.get("draft_tip",false)
	var caption="선택한 동료는 바로 저장됩니다." if step<4 else "마지막 동료를 선택하면 전투가 시작됩니다."
	var bt=y+h+16.*sy
	txt(self,caption,Rect2(16,bt,W-32,25),16,WHITE,760)
	var hint="카드의 정보 버튼을 누르면 특성과 필살기를 확인할 수 있습니다." if intro or not wide else "숫자 1과 2로 선택   ·   Esc로 나중에 고르기"
	txt(self,hint,Rect2(16,bt+26,W-32,23),14,WHITE,560)
	btn(self,Rect2(mid-90,bt+57,180,47),"save_later","나중에 고르기",later,"button",16,"home")

# The offer pair shares one scale in the original 512-unit drawing space.
# Width is limited by the wider silhouette, height by the tallest hat or ears.
# Centre the body on x=256 unless a wing would clip. Sole line is y=480.
static func offer_rect(id,offers,width,height):
	var room=Rect2(10.,49.,width-20.,height-60.)
	var k=INF
	var below=0.
	var above=0.
	for offer in offers:
		var bounds=A.box(A.region.figures[offer.id])
		var unit=512./A.region.side[offer.id]
		above=maxf(above,480.-bounds.position.y*unit)
		below=maxf(below,bounds.end.y*unit-480.)
		k=minf(k,room.size.x/(bounds.size.x*unit))
	k=minf(k,room.size.y/(above+below))
	var bounds=A.box(A.region.figures[id])
	var unit=512./A.region.side[id]
	var wh=bounds.size*unit*k
	var x=width*.5+(bounds.position.x*unit-256.)*k
	var foot=room.get_center().y+(above-below)*k*.5
	return Rect2(Vector2(clampf(x,room.position.x,room.end.x-wh.x),foot-(480.-bounds.position.y*unit)*k),wh)

func card(o,index,rect,sy):
	var id=o.id
	var h=P.H[id]
	var e=p.heroes[id]
	var cp=P.combat_power(id,e if e.owned else {"owned":true,"enhance":0},p.beds,P.collection_bonus(p.relics))
	var tone=A.GRADE[h.rarity]
	var w=rect.size.x
	var height=rect.size.y
	var foot=188.*sy
	var actor_h=height-foot
	var b=click(self,rect,"draft_"+str(index),choose.bind(index),"panel",{"corner":14.,"lean":0.,"trim":tone,"edge":2.4,"depth":5.,"soft":14.})
	b.sound="card"
	var stage_=plate(b,Rect2(6,6,w-12,actor_h-4.),"plate",{"fill":A.tints(h.rarity),"tone":bright,"corner":10.,"edge":0.,"facet":.10,"drop":Color.TRANSPARENT})
	var gp=minf(w*.50,actor_h*.42)
	var ghost=txt(stage_,h.rarity,Rect2(-w,0.,w*3.-12.,gp*1.35),roundi(gp),Color.WHITE,900,MID,"slant",0,0,false)
	ghost.add_theme_color_override("font_color",Color(1,1,1,.72) if bright else Color(1,1,1,.10))
	ghost.set_meta("ornament",true)
	var box=offer_rect(id,group.offers,w,actor_h)
	image(b,A._light,A.center(Vector2(w*.5,box.end.y-2.),Vector2(w*.76,box.size.y*.13)),Color(.08,.11,.25,.44))
	var actor=image(b,A.figure(id),box)
	if not reduced:bob(actor,1.7)
	badge(b,h.rarity,14,15,50)
	icbtn(b,Rect2(w-52,10,42,42),"draft_info_"+str(index),"info",details.bind(id),"float",22)
	if wide:pin(b,72,15,str(index+1),WHITE,14,true,27)
	var y=actor_h+8.*sy
	var px=roundi(24*sy)
	while px>15 and A.measure(h.name,px,900,"title")>w-34.:px-=1
	var tw=A.measure(h.name,px,900,"title")
	marker(b,w*.5-tw*.5-6.,y+px*.94,tw+12.,px*.34)
	txt(b,h.name,Rect2(8,y,w-16,px*1.4),px,WHITE,900,MID,"title")
	txt(b,h.role,Rect2(10,y+38*sy,w-20,22*sy),14*sy,MUTE,720)
	txt(b,"전투력",Rect2(0,y+63*sy,w*.46,26*sy),13*sy,MUTE,720,RIGHT)
	txt(b,fmt(cp),Rect2(w*.49,y+61*sy,w*.5,28*sy),20*sy,SKY,900,LEFT,"num")
	var focus=o.boon=="focus"
	var tactic=plate(b,Rect2(11,height-81*sy,w-22,70*sy),"gold" if focus else "teal",{"lean":0.,"corner":9.,"drop":Color.TRANSPARENT})
	var inner=w-22.
	txt(tactic,"집중 전술" if focus else "별빛 전술",Rect2(4,8*sy,inner-8,22*sy),13*sy,WHITE,720)
	txt(tactic,"공격력 +5%" if focus else "시작 별빛 +4",Rect2(4,30*sy,inner-8,30*sy),18*sy,WHITE,880)
	pulse_in(b,index*.063,Vector2((index-.5)*41,22),.31)
	return [b,actor,tone,id]

func bob(n,time):
	var t=n.create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(n,"position:y",n.position.y-4.,time)
	t.tween_property(n,"position:y",n.position.y,time)

func details(id):
	if not busy:
		app.session.draft_tip=true
		show_sheet("hero",{"id":id,"draft":true})

func choose(index):
	if busy or not P.pending_draft(p.active):return
	var step=group.draft.size()
	if not act("draft",{"index":index}).ok:return
	app.session.draft_tip=true
	busy=true
	selected=index
	app.cue("choose")
	if not reduced:
		var actor=cards[index][1]
		var root_pos=actor.global_position-global_position
		var f=image(self,actor.texture,Rect2(root_pos,actor.size))
		actor.hide()
		var aim=slots[step]
		var start=root_pos+f.size*.5
		var t=f.create_tween().set_parallel()
		t.tween_method(fly.bind(f,start,aim),0.,1.,.39)
		t.tween_property(cards[1-index][0],"modulate:a",.15,.18)
		t.tween_property(cards[index][0],"light",1.,.15)
		t.tween_property(cards[index][0],"modulate:a",.34,.28)
		await t.finished
	if is_inside_tree() and is_visible_in_tree() and app.base==self:app.resume()

func fly(t,f,a,b):
	var k=t*t*(3.-2.*t)
	f.position=a.lerp(b,k)+Vector2(sin(PI*t)*34.,-sin(PI*t)*44.)-f.pivot_offset
	f.scale=Vector2.ONE*(1.-.71*k+.15*sin(PI*t))

func hotkey(e):
	if e.keycode in [KEY_1,KEY_2]:
		choose(e.keycode-KEY_1)
		return true
	return false

func later():
	if not busy:app.go("home")

func back():return busy
