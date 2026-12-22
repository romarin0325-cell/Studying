extends "res://ui/page.gd"
## Two candidates share a single set of battle rules. The selection is committed
## before its motion starts, so suspending between cards cannot reroll the pair.
const Air=preload("res://ui/ambience.gd")
const Astrolabe=preload("res://ui/astrolabe.gd")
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
	cover(self,"event-twin",screen,Vector2(.53,.36))
	gradient(self,screen,[Color("07162a8f"),Color("06193167"),Color("020b1ce0"),Color("06152afa")],false,[0.,.26,.7,1.])
	Air.stars(self,screen,67 if wide else 36,reduced)
	var mid=W*.5
	var sy=minf(1.23,H/897.)
	var top=(H-sy*876.)*.5
	var width=minf(W-2*margin,770. if wide else 552.)
	var step_text="%d / 5"%(step+1)
	var tier=P.C.TIERS[group.tier]
	icbtn(self,Rect2(margin,maxf(16,top),48,48),"later","back",later,"float",24)
	ribbon_text(self,"METEOR   ·   %02d"%(step+1),mid-140,top,280,GOLD,14)
	txt(self,"유성 드래프트",Rect2(mid-145,top+21,290,46),33,CREAM,790,MID,"title",2)
	tag(self,Rect2(W-margin-58,maxf(22,top+7),58,34),step_text,SKY,16)
	var unit=minf((width-30.)/5.,79.*sy)
	var start_y=top+90.*sy
	for i in 5:
		var x=mid+(i-2.)*(unit+7.)
		var r=A.center(Vector2(x,start_y+unit*.5),unit)
		slots.append(r.get_center())
		if i<step:
			var id=group.draft[i]
			portrait(self,id,x,r.get_center().y,unit,"chosen_"+str(i),details.bind(id))
		else:
			var base=plate(self,r,"caption" if i==step else "dark",{"corner":-unit*.15})
			txt(base,str(i+1),Rect2(0,0,unit,unit),24,GOLD if i==step else MUTE,690,MID,"roman")
			if i==step:glint(base,unit*.5,unit,19,GOLD,.94)
	var focus=group.boon
	txt(self,"%s   ·   공격력 +%d%%     시작 별빛 +%d"%[tier.name,focus*5,4*(step-focus)],Rect2(mid-width*.5,start_y+unit+7,width,29),17,CREAM,720,MID,"body",2)
	var y=top+233.*sy
	var h=491.*sy
	var gap=26. if wide else 12.
	var w=minf((width-gap)*.5,h*.69)
	for i in 2:
		var rect=Rect2(mid-w-gap*.5+i*(w+gap),y,w,h)
		cards.append(card(group.offers[i],i,rect,sy))
	var intro=p.results.all(func(r):return r.mode!="weekly") and not app.session.get("draft_tip",false)
	var caption="한 명을 고르면 바로 저장됩니다." if step<4 else "마지막 동료를 고르면 전투가 시작됩니다."
	var bt=y+h+18.*sy
	txt(self,caption,Rect2(16,bt,W-32,25),17,WHITE,670)
	var hint="ⓘ 버튼으로 동료의 특성과 필살기를 볼 수 있어요." if intro or not wide else "숫자 1과 2로 선택   ·   Esc로 나중에 고르기"
	txt(self,hint,Rect2(16,bt+28,W-32,23),15,SKY,570)
	btn(self,Rect2(mid-98,bt+60,196,49),"save_later","나중에 고르기",later,"veil",17,"home")

func card(o,index,rect,sy):
	var id=o.id
	var h=P.H[id]
	var e=p.heroes[id]
	var cp=P.combat_power(id,e if e.owned else {"owned":true,"enhance":0},p.beds,P.collection_bonus(p.relics))
	var shade=A.GRADE[h.rarity]
	var w=rect.size.x
	var height=rect.size.y
	var actor_h=height-195.*sy
	var b=click(self,rect,"draft_"+str(index),choose.bind(index),"panel",{"high":shade.darkened(.63),"low":Color("08152e"),"corner":-17.,"trim":shade,"inlay":6.})
	b.sound="card"
	var zone=layer(b,Rect2(7,7,w-14,height-14),true)
	var center=Vector2(w*.5-7,actor_h*.53+2)
	haze(zone,center.x,center.y,w*2.,w*2.1,Color(shade,.28))
	var n=minf(w*.88,actor_h*.79)
	var globe=place(zone,Astrolabe.new(),A.center(center,n))
	globe.set_ring(shade,1.1*index,reduced,1.,.72)
	haze(zone,center.x,actor_h-12,n*1.21,39,Color(shade,.71),1.1,true)
	var actor=art(zone,A.figure(id),Rect2(4,52,w-22,actor_h-71),Vector2(.5,.81))
	if not reduced:
		bob(actor,1.55+index*.24)
	tag(b,Rect2(13,16,51,29),h.rarity,shade,17,true)
	icbtn(b,Rect2(w-58,9,48,48),"draft_info_"+str(index),"info",details.bind(id),"float",26,CREAM)
	if wide:tag(b,Rect2(w*.5-14,13,28,26),str(index+1),CREAM,14)
	for j in 4:
		var a=j*PI*.5+.65
		var p2=center+Vector2.from_angle(a)*n*.56
		glint(zone,p2.x,p2.y,8.+4.*(j%2),shade,1.+j*.31)
	var y=actor_h-4.*sy
	rule(b,19,y,w-38,Color(shade,.77))
	txt(b,h.name,Rect2(11,y+6*sy,w-22,38*sy),29*sy,CREAM,730,MID,"title",1)
	txt(b,h.role,Rect2(13,y+45*sy,w-26,25*sy),16*sy,shade,640)
	txt(b,"전투력  "+fmt(cp),Rect2(13,y+78*sy,w-26,25*sy),17*sy,WHITE,740)
	var focus=o.boon=="focus"
	var col=GOLD if focus else AQUA
	var tactic=plate(b,Rect2(13,y+113*sy,w-26,69*sy),"dark",{"trim":Color(col,.5)})
	var inner=w-26.
	txt(tactic,"집중 전술" if focus else "별빛 전술",Rect2(4,6*sy,inner-8,24*sy),15*sy,col,620)
	txt(tactic,"공격력 +5%" if focus else "시작 별빛 +4",Rect2(4,30*sy,inner-8,32*sy),19*sy,CREAM,760)
	pulse_in(b,index*.063,Vector2((index-.5)*41,22),.31)
	return [b,actor,shade,id]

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
