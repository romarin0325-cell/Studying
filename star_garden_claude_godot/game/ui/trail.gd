extends "res://ui/sheet.gd"
## 장마다 하나씩 있는 규칙. 모험 지도, 출격 준비, 일시 정지에서 연다.
const Scene=preload("res://ui/rule_scene.gd")
var cycle=0

func build():
	cycle=int(vm.get("cycle",0))
	var id=P.rule_of(cycle*P.C.CHAPTER_STAGES)
	var r=P.trail_rules[id]
	app.know_rule(id)
	frame("%d장 규칙"%(cycle+1),chapter_title(cycle),548,800,{"icon":"adventure"})
	var h=roundf(clampf(bw*.47,158.,214.))
	var card=plate(body,Rect2(0,y,bw,h),"royal",{"corner":9.,"lean":0.,"drop":Color.TRANSPARENT})
	Day.mark(card,false)
	var board=place(card,Scene.new(),Rect2(bw-h*1.04-6.,9,h*1.04,h-18))
	board.setup(id,bright,reduced)
	var slab=plate(card,Rect2(18,20,54,48),"tag",{"fill":Color(r.color),"corner":5.,"lean":9.,"drop":Color.TRANSPARENT})
	icon(slab,"rule-"+id,27,24,31,INK if id in ["shower","mist","temple","ruins","canyon"] else Color.WHITE)
	var room=bw-h*1.04-36.
	txt(card,r.name,Rect2(17,76,room,38),25 if wide else 23,Color.WHITE,870,LEFT,"title")
	para(card,A.compose(r.short.replace(" · ","\n"),room,15,680),18,117,room,15,WHITE,680,LEFT,4)
	y+=h+15.
	prose(r.text,WHITE,17,LEFT,560,14)
	var team=friends(r.get("stars",[]))
	if team:
		section("잘 어울리는 동료","보유한 동료" if team.any(func(x):return not p.heroes[x].owned) else "")
		var n=mini(6 if wide else 5,team.size())
		var step=bw/float(6 if wide else 5)
		var face=minf(62.,step-10.)
		for i in n:
			var one=team[i]
			var own=p.heroes[one].owned
			portrait(body,one,step*(i+.5),y+face*.5+2.,face,"friend_"+one,show_sheet.bind("hero",{"id":one}),not own)
			txt(body,P.H[one].name,Rect2(step*i-3.,y+face+5.,step+6.,19),12,WHITE if own else MUTE,700)
		y+=face+36.
	section("다른 장의 규칙")
	for i in P.C.MAIN_STAGES/P.C.CHAPTER_STAGES:
		if i==cycle:continue
		other(i)
	primary()
	end()

func chapter_title(n):
	for part in P.C.PARTS:
		if n<part.chapterAt+part.chapters.size():return part.chapters[n-part.chapterAt]
	return ""

func friends(list):
	var mine=list.filter(func(id):return p.heroes[id].owned)
	return mine+list.filter(func(id):return not p.heroes[id].owned and not id in P.hidden)

func other(n):
	var id=P.rule_of(n*P.C.CHAPTER_STAGES)
	var r=P.trail_rules[id]
	var open_=n*P.C.CHAPTER_STAGES<=p.cleared
	var row=click(body,Rect2(0,y,bw,54),"rule_%d"%(n+1),turn.bind(n),"plate",{"lean":0.}) if open_ else plate(body,Rect2(0,y,bw,54),"off",{"lean":0.})
	var tile=plate(row,Rect2(10,10,40,34),"tag",{"fill":Color(r.color) if open_ else Color("b9c6da") if bright else Color("46548c"),"corner":4.,"lean":8.,"drop":Color.TRANSPARENT})
	icon(tile,"rule-"+id,20,17,22,INK if open_ and id in ["shower","mist","temple","ruins","canyon"] else Color.WHITE)
	txt(row,"%d장"%(n+1),Rect2(60,0,34,54),15,SKY if open_ else MUTE,850,LEFT,"slant")
	txt(row,r.name,Rect2(94,6,bw-130,25),16,WHITE if open_ else MUTE,800,LEFT)
	txt(row,r.short if open_ else "스테이지 %d 클리어 시 해금"%(n*P.C.CHAPTER_STAGES),Rect2(94,28,bw-134,20),13,MUTE,600,LEFT)
	icon(row,"next" if open_ else "lock",bw-22,27,15,MUTE)
	y+=61.

func turn(n):
	vm.cycle=n
	vm.erase("scroll_sheet")
	refresh()
