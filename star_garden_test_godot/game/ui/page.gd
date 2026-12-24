extends Control
## A page lays out once in points at the chosen aspect ratio, using the native
## canvas transform and display scale to render all text at device resolution.
const P=preload("res://profile/journal.gd")
const A=preload("res://ui/art.gd")
const Day=preload("res://ui/porcelain.gd")
var sunlit=false
const Plate=preload("res://ui/plate.gd")
const CREAM=A.MILK
const WHITE=A.ICE
const GOLD=A.GOLD
const MUTE=A.QUIET
const AQUA=A.MINT
const SKY=A.SKY
const LILAC=A.LILAC
const ROSE=A.ROSE
const INK=A.INK
const WHEAT=A.WHEAT
const DEEP=A.SHADE
const MID=HORIZONTAL_ALIGNMENT_CENTER
const LEFT=HORIZONTAL_ALIGNMENT_LEFT
const RIGHT=HORIZONTAL_ALIGNMENT_RIGHT
var app
var vm:Dictionary
var page_id=""
var W:float
var H:float
var wide:bool
var tall:bool
var bright:bool
var small:bool
var compact:bool
var margin:float
var p:Dictionary:
	get:return app.store.value
var now:int:
	get:return app.now()
var screen:Rect2:
	get:return Rect2(0,0,W,H)
var outer:Rect2:
	get:return Rect2(-app.origin,Vector2(get_window().content_scale_size))
var reduced:bool:
	get:return app.reduced
var _scrollers={}

func mount(host,key,data):
	app=host
	page_id=key
	vm=data
	name="Page_"+key.validate_node_name()
	mouse_filter=MOUSE_FILTER_STOP
	size=app.view
	position=app.origin
	W=size.x
	H=size.y
	wide=app.wide
	tall=H>850 and not wide
	small=H<795 and not wide
	compact=wide and H<806
	margin=clampf(W*.037,32.,86.) if wide else clampf(W*.036,14.,26.)
	bright=app.bright
	sunlit=bright and not key in ["postcard","memory","artwork","splash","reveal","arrival"]
	if sunlit and key in ["battle","collection","adventure"]:Day.mark(self)
	if app.PAGES.has(page_id) or page_id=="splash":paint_margins()
	build()
	return self

func build():pass
func second():pass
func back():return false
func leaving():pass

func place(parent,n,rect,hit=false):
	n.position=rect.position
	n.size=rect.size.max(Vector2.ZERO)
	if not hit:n.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(n)
	return n

func layer(parent,rect,clip=false):
	var n=Control.new()
	n.clip_contents=clip
	return place(parent,n,rect)

func block(parent,rect,c):
	var n=ColorRect.new()
	n.color=c
	return place(parent,n,rect)

func plate(parent,rect,style="plate",params={}):
	return click(parent,rect,"",null,style,params)

func click(parent,rect,key,action,style="none",params={}):
	var btn=Plate.new()
	place(parent,btn,rect)
	btn.sunlit=sunlit
	btn.configure(key,style,action,app,params)
	return btn

func btn(parent,rect,key,title,action,style="button",px=17,glyph="",ink=null,params={}):
	var b=click(parent,rect,key,action,style,params)
	var col=ink if ink!=null else INK if style=="gold" else A.AZURE if style=="light" else GOLD if style in ["active","ring","royal"] else WHITE
	var f=800 if style in ["gold","active","royal"] else 700
	var span=rect.size.x
	var hn=rect.size.y
	var hoff=-1.5 if style in ["gold","teal","royal","button","sky","danger"] else 0.
	if glyph:
		var gn=clampf(px*1.37,16.,hn*.68)
		var tw=minf(span-gn-15.,A.measure(title,px,f))
		var x=(span-gn-6.-tw)*.5
		icon(b,glyph,x+gn*.5,hn*.5+hoff,gn,col if glyph in ["plus","prev","next","play","close","check","lock","arrow","edit","skip","list","upgrade","info","help","image","up","settings","save","open","swap","target","link","gift","time","history","leave","sound","reload","auto"] else Color.WHITE)
		txt(b,title,Rect2(x+gn+5,hoff,tw+3,hn),px,col,f)
	else:
		txt(b,title,Rect2(6,hoff,span-12,hn),px,col,f)
	return b

func icbtn(parent,rect,key,glyph,action,style="float",n=21,col=WHITE):
	var b=click(parent,rect,key,action,style)
	icon(b,glyph,rect.size.x*.5,rect.size.y*.5,n,col)
	return b

func txt(parent,value,rect,px=16,c=WHITE,weight=600,align=MID,family="body",shadow=0,track=0,fit_text=true):
	var n=Label.new()
	n.text=str(value)
	n.clip_text=true
	n.horizontal_alignment=align
	n.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	n.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	n.language="ko"
	n.auto_translate_mode=Node.AUTO_TRANSLATE_MODE_DISABLED
	if sunlit and Day.on(parent):
		c=Day.text(c)
		shadow=0
		if family=="body":weight=mini(900,weight+58)
	var f=A.font(weight,family,track)
	var font_size=roundi(px)
	if fit_text and n.text.length()>=2:
		var bound=rect.size.x-1
		while font_size>maxi(10,roundi(px*.71)) and f.get_string_size(n.text,LEFT,-1,font_size).x>bound:
			font_size-=1
	n.add_theme_font_override("font",f)
	n.add_theme_font_size_override("font_size",font_size)
	n.add_theme_color_override("font_color",c)
	if shadow:
		n.add_theme_constant_override("shadow_offset_x",0)
		n.add_theme_constant_override("shadow_offset_y",1 if shadow==1 else 2)
		n.add_theme_constant_override("shadow_outline_size",shadow)
		n.add_theme_color_override("font_shadow_color",Color("030e1bcc"))
	# Height includes ascenders and descenders even for a short caption.
	var h=maxf(ceilf(f.get_height(font_size)),rect.size.y)
	place(parent,n,Rect2(rect.position+Vector2(0,(rect.size.y-h)*.5),Vector2(rect.size.x,h)))
	return n

func para(parent,value,x,y,w,px=16,c=WHITE,weight=500,align=LEFT,spacing=4,family="body"):
	var n=txt(parent,value,Rect2(x,y,w,px*2),px,c,weight,align,family,0,0,false)
	n.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	n.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	n.add_theme_constant_override("line_spacing",spacing)
	n.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	n.size.y=ceilf(n.get_line_count()*(n.get_line_height()+spacing)-spacing+2)
	return n

func ribbon_text(parent,value,x,y,w,c=GOLD,px=12):
	return txt(parent,value,Rect2(x,y,w,22),px,c,700,MID,"roman",1,2)

func image(parent,tex,rect,mod=Color.WHITE):
	var n=TextureRect.new()
	n.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	n.stretch_mode=TextureRect.STRETCH_SCALE
	n.texture=tex
	n.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	n.modulate=mod
	place(parent,n,rect)
	n.pivot_offset=n.size*.5
	return n

func cover(parent,key,rect,focus=Vector2(.5,.5),mod=Color.WHITE):
	var tex=A.texture(key) if key is String else key
	return image(parent,A.cover(tex,rect.size,focus),rect,mod)

func art(parent,tex,rect,anchor=Vector2(.5,.5),mod=Color.WHITE):
	var t=A.texture(tex) if tex is String else tex
	return image(parent,t,A.fit(rect,t,anchor),mod)

func icon(parent,id,x,y,n,mod=Color.WHITE):
	if sunlit and id in Day.MONO and Day.on(parent):mod=Day.text(mod)
	return image(parent,A.icon(id),A.center(Vector2(x,y),n),mod)

func gradient(parent,rect,colors,horizontal=false,stops=[]):
	return image(parent,A.gradient(colors,horizontal,stops),rect)

func haze(parent,x,y,w,h,c,gain=1.,soft=false):
	var n=image(parent,A._light if soft else A._dot,A.center(Vector2(x,y),Vector2(w,h)),A.tint(c,c.a,gain))
	n.material=A._add
	return n

func glint(parent,x,y,n,c=GOLD,duration=0.):
	var node=icon(parent,"spark",x,y,n,c)
	node.material=A._add
	if duration>0 and not reduced:
		var tween=node.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		tween.tween_property(node,"scale",Vector2(.42,.62),duration)
		tween.tween_property(node,"scale",Vector2(1.,1.),duration)
	return node

func line(parent,x,y,w,c=Color("c9b28670"),h=1.):
	return block(parent,Rect2(x,y,w,h),c)

func rule(parent,x,y,w,c=WHEAT):
	gradient(parent,Rect2(x,y,w,1),[Color(c,0),Color(c,.7),Color(c,0)],true)
	icon(parent,"spark",x+w*.5,y,10,c)

func meter(parent,rect,ratio,c=AQUA,base=Color("010918ad")):
	var back=block(parent,rect,base)
	var fill=gradient(back,Rect2(0,0,rect.size.x*clampf(ratio,0.,1.),rect.size.y),[c.lerp(Color.WHITE,.25),c,c.darkened(.16)])
	return fill

func tag(parent,rect,value,c=GOLD,px=13,solid=false):
	var f=plate(parent,rect,"tag",{"high":c if solid else c.darkened(.69),"low":c.darkened(.09 if solid else .8),"trim":Color(c,.45),"corner":-4.})
	txt(f,value,Rect2(Vector2.ZERO,rect.size),px,INK if solid else c,800)
	return f

func badge(parent,grade,x,y,n=34):
	return tag(parent,Rect2(x,y,n,n*.58),grade,A.GRADE[grade],roundi(n*.37),true)

func dot(parent,x,y,n=12):
	var a=plate(parent,A.center(Vector2(x,y),n),"dot")
	haze(a,n*.5,n*.5,n*2.25,n*2.25,Color("ff486633"))
	return a

func portrait(parent,id,x,y,n,key="",action=null,locked=false,style="plate",book="faces",ring=null):
	var color=A.GRADE[P.H[id].rarity] if ring==null else ring
	var rect=A.center(Vector2(x,y),n)
	var frame=click(parent,rect,key,action,style,{"corner":-n*.12,"high":color.darkened(.56),"low":color.darkened(.81),"trim":color,"edge":1.3})
	var pn=n*.91
	var face=image(frame,A.thumb(id,book),A.center(Vector2(n,n)*.5,pn))
	if locked:
		face.modulate=Color(.55,.57,.7,.65)
		icon(frame,"lock",n*.5,n*.52,minf(n*.4,20),CREAM)
	return frame

func scroll(parent,rect,id="main",initial=null):
	var wrap=preload("res://ui/scroll_list.gd").new()
	wrap.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	wrap.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_SHOW_NEVER
	wrap.scroll_deadzone=8
	# Keyboard traversal calls ensure_control_visible explicitly. Moving a
	# clipped card at touch-down changes the origin of an intended swipe.
	wrap.follow_focus=false
	wrap.name="Scroll_"+id
	place(parent,wrap,rect,true)
	var content=layer(wrap,Rect2(0,0,rect.size.x,1))
	content.custom_minimum_size=Vector2(rect.size.x,1)
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var rail=preload("res://ui/scroll_rail.gd").new()
	parent.add_child(rail)
	rail.attach(wrap,bright and id!="sheet" and id!="read")
	_scrollers[id]=wrap
	var at=vm.get("scroll_"+id,0) if initial==null else initial
	if at>0:wrap.set_deferred("scroll_vertical",at)
	return content

func extent(content,y):
	content.custom_minimum_size.y=ceilf(y)
	content.size.y=ceilf(y)

func remember():
	for k in _scrollers:
		if is_instance_valid(_scrollers[k]):vm["scroll_"+k]=_scrollers[k].scroll_vertical

func pulse_in(n,delay=0.,offset=Vector2(0,10),speed=.24):
	if reduced:return
	var start=n.position
	n.position+=offset
	n.modulate.a=0.
	var tw=n.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(n,"position",start,speed).set_delay(delay)
	tw.tween_property(n,"modulate:a",1.,speed*.74).set_delay(delay)

func press_once(n):
	if n is BaseButton:
		n.disabled=true
		n.modulate=Color(.89,.92,.97,1.) if sunlit and Day.on(n) else Color(.65,.69,.77,.8)

func fmt(n):
	if n==null:return "—"
	if n>=999995000000:return _compact(n/1000000000000.)+"조"
	if n>=99999500:return _compact(n/100000000.)+"억"
	if n>=100000:return _compact(n/10000.)+"만"
	return P.fmt(n)

func _compact(n):
	return ("%.1f"%n).trim_suffix(".0")

func clock(ms):
	var m=ceili(maxf(0.,ms)/60000.)
	return "%d:%02d"%[m/60,m%60]

func duration(ms):
	var t=ceili(maxf(0.,ms)/1000.)
	if t>=86400:return "%d일 %02d:%02d"%[t/86400,t/3600%24,t/60%60]
	return "%02d:%02d:%02d"%[t/3600,t/60%60,t%60]

func mode_name(mode,side=""):
	match mode:
		"weekly":return "유성 드래프트"
		"monthly":return "만월 토벌전"
		"oath":return "별빛 서약"
		"twin":return "쌍성 원정"+(" · "+P.E.TWIN_SIDE[side].short if P.E.TWIN_SIDE.has(side) else "")
	return "메인"

func boss_of(stage):
	return P.C.BOSSES[P.chapters[stage-1].bosses[0]]

func act(cmd,args={},failure=true):
	return app.act(cmd,args,failure)

func show_sheet(id,args={}):
	app.open(id,args)

func refresh():
	return app.refresh(self)

func close_sheet():
	app.close()

func note(text):
	app.toast(text)

func feature(key):
	return P.feature_open(p,key)

func tabs(parent,rect,entries:Dictionary,selected,choose:Callable,px=16,prefix="tab_",locked=[]):
	var result={}
	var w=(rect.size.x-(entries.size()-1)*6.)/entries.size()
	var x=rect.position.x
	for k in entries:
		var chosen=k==selected
		var b=btn(parent,Rect2(x,rect.position.y,w,rect.size.y),prefix+k,entries[k],choose.bind(k),"active" if chosen else "tab",px,"lock" if k in locked else "",GOLD if chosen else MUTE if k in locked else WHITE)
		if chosen:
			gradient(b,Rect2(w*.16,rect.size.y-3.,w*.68,2.),[Color(GOLD,0.),GOLD,Color(GOLD,0.)],true)
		result[k]=b
		x+=w+6.
	return result

func five(parent,area,deck,select=null,prefix="member_",hide_text=false):
	var gap=area.size.x*.013
	var w=(area.size.x-gap*4)/5.
	var n=minf(w,area.size.y-(0. if hide_text else 25.))
	var box=layer(parent,area)
	box.set_meta("action",prefix+"line")
	for i in 5:
		var x=i*(w+gap)
		var id=deck[i] if deck.size()>i else ""
		var item=P.H.get(id,{})
		var cb=select.bind(id) if select else (show_sheet.bind("hero",{"id":id}) if id else show_sheet.bind("formation"))
		var b=click(box,Rect2(x,0,w,area.size.y),prefix+str(i),cb)
		var col=A.GRADE[item.rarity] if item else MUTE
		if item:
			var frame=portrait(b,id,w*.5,n*.5,n)
			if not hide_text:badge(frame,item.rarity,2,n-21,35)
		else:
			plate(b,Rect2((w-n)*.5,0,n,n),"dark")
			icon(b,"plus",w*.5,n*.5,23,MUTE)
		if not hide_text:txt(b,item.get("name","비어 있음"),Rect2(0,n+1,w,24),14,col if item else MUTE,650)
	return box

func relic_slots(parent,area,ids,select=null,prefix="equipped_",details=false):
	var w=(area.size.x-12.)/3.
	var h=area.size.y
	var box=layer(parent,area)
	box.set_meta("action",prefix+"line")
	for i in 3:
		var id=ids[i] if ids.size()>i else ""
		var cb=select.bind(id) if select else show_sheet.bind("relic",{"id":id}) if id else show_sheet.bind("formation",{"tab":"relic"})
		var b=click(box,Rect2(i*(w+6.),0,w,h),prefix+str(i),cb,"plate" if id else "dark")
		if id:
			var n=minf(h-4,w*.35)
			var color=A.GRADE[P.R[id].rarity]
			art(b,A.thumb(id,"relics"),Rect2(3,(h-n)*.5,n,n))
			var height=h-18. if details else h
			txt(b,P.R[id].name,Rect2(n+5,0,w-n-10,height),15,color,700)
			if details:txt(b,"Lv. %d"%P.relic_level(p.relics[id]),Rect2(n+5,h-28,w-n-8,22),13,MUTE)
		else:
			icon(b,"plus",w*.34,h*.5,17,MUTE)
			txt(b,"유물",Rect2(w*.44,0,w*.54,h),15,MUTE,600,LEFT)
	return box

func suited_requests(deck):
	var items=[]
	for e in P.request_state(p,now).active:
		if e.done:continue
		var g=P.Q[e.id].goal
		if g.has("rarities"):
			if deck.all(func(id):return P.H[id].rarity in g.rarities):items.append(e)
		else:
			var hero=g.get("with",g.get("hero","night_rabbit" if g.get("flag")=="moonlit" else "ash" if g.get("flag")=="spared" else null))
			var needed=hero if hero is Array else [hero]
			if needed.all(func(id):return id in deck):items.append(e)
	return items

func relic_tokens(id,level):
	var tokens=[]
	for token in P.R[id].get("scale",[]):
		var old=token if token is String else token.t
		var integral=token is Dictionary and token.get("int",false)
		var pos=0
		while pos<old.length() and (old[pos].is_valid_int() or old[pos]=="."):pos+=1
		if not pos:continue
		var v=float(old.substr(0,pos))*P.relic_scale(level)
		tokens.append([old,(str(roundi(v)) if integral else _compact(v))+old.substr(pos)])
	return tokens

func replace_tokens(value,tokens,bb=false):
	var pos=0
	var out=""
	for a in tokens:
		var at=value.find(a[0],pos)
		if at<0:continue
		out+=value.substr(pos,at-pos)
		out+=("[color=#78f8e0]"+str(a[1])+"[/color]") if bb else str(a[1])
		pos=at+a[0].length()
	return out+value.substr(pos)

func relic_text(id,level,bb=false):
	return replace_tokens(P.R[id].text,relic_tokens(id,level),bb)

var choice_power={}
func hero_order(a,b):
	var pa=choice_power[a]
	var pb=choice_power[b]
	return pa>pb if pa!=pb else P.rarity(a,P.H)>P.rarity(b,P.H)

func relic_order(a,b):
	var ra=P.rarity(a,P.R)
	var rb=P.rarity(b,P.R)
	return ra>rb if ra!=rb else p.relics[a].enhance>p.relics[b].enhance

func owned_heroes():
	var ids=P.available(p)
	var bonus=P.collection_bonus(p.relics)
	choice_power.clear()
	for id in ids:choice_power[id]=P.combat_power(id,p.heroes[id],p.beds,bonus)
	ids.sort_custom(hero_order)
	return ids

func owned_relics():
	var ids=P.R.keys().filter(func(id):return p.relics[id].owned)
	ids.sort_custom(relic_order)
	return ids

func hero_choice(parent,rect,id,cb,on=false,key="",xtra="",disabled=false):
	var h=P.H[id]
	var b=click(parent,rect,key if key else "pick_"+id,cb,"active" if on else "plate")
	var w=rect.size.x
	var row_h=rect.size.y
	portrait(b,id,38,row_h*.5,53)
	var title=txt(b,h.name,Rect2(76,10,w-170,24),18,CREAM,750,LEFT)
	badge(b,h.rarity,minf(w-78,85+A.measure(h.name,18,750)),12,31)
	var sub="%s · 전투력 %s"%[h.role,fmt(P.power_of(p,id))]
	if P.away(p,id):sub+=" · 파견 중"
	txt(b,xtra if xtra else sub,Rect2(76,35,w-115,24),14,SKY if on else MUTE,570,LEFT)
	icon(b,"lock" if disabled else "check" if on else "plus",w-23,row_h*.5,21,AQUA if on else MUTE)
	if disabled:b.modulate.a=.5
	return b

func relic_choice(parent,rect,id,cb,on=false,key="",disabled=false):
	var r=P.R[id]
	var lv=P.relic_level(p.relics[id])
	var b=click(parent,rect,key if key else "pick_"+id,cb,"active" if on else "plate")
	var w=rect.size.x
	art(b,A.thumb(id,"relics"),Rect2(9,10,58,58))
	txt(b,r.name+"   Lv. "+str(lv),Rect2(76,9,w-158,24),17,A.GRADE[r.rarity],750,LEFT)
	badge(b,r.rarity,w-78,12,30)
	var description=para(b,relic_text(id,lv),76,36,w-115,14,WHITE if on else MUTE,520,LEFT,2)
	b.size.y=maxf(rect.size.y,description.position.y+description.size.y+11)
	icon(b,"lock" if disabled else "check" if on else "plus",w-23,b.size.y*.5,21,AQUA if on else MUTE)
	if disabled:b.modulate.a=.5
	return b


func rich(parent,value,x,y,w,px=16,c=WHITE,weight=540,spacing=4,keywords=true,align=LEFT):
	var n=RichTextLabel.new()
	n.bbcode_enabled=true
	n.fit_content=true
	n.scroll_active=false
	n.selection_enabled=false
	n.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	n.language="ko"
	n.auto_translate_mode=Node.AUTO_TRANSLATE_MODE_DISABLED
	n.add_theme_font_override("normal_font",A.font(weight))
	n.add_theme_font_override("bold_font",A.font(800))
	n.add_theme_font_size_override("normal_font_size",px)
	n.add_theme_font_size_override("bold_font_size",px)
	n.add_theme_constant_override("line_separation",spacing)
	var paper=sunlit and Day.on(parent)
	n.add_theme_color_override("default_color",Day.text(c) if paper else c)
	n.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	n.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	n.meta_underlined=true
	var text=str(value)
	var has_link=false
	if keywords:
		for entry in P.glossary.STATUS:
			if not text.contains(entry.name):continue
			has_link=true
			text=text.replace(entry.name,"[url="+entry.id+"][color=#93dcff]"+entry.name+"[/color][/url]")
	if paper:
		for match_ in ["93dcff","ffdc91","73f2d4","ff97b0","91daff","c7b4ff","ffcb79","78f8e0"]:
			text=text.replace("[color=#"+match_+"]","[color=#"+Day.text(Color(match_)).to_html(false)+"]")
	if align==MID:text="[center]"+text+"[/center]"
	elif align==RIGHT:text="[right]"+text+"[/right]"
	n.text=text
	n.mouse_filter=MOUSE_FILTER_PASS if has_link else MOUSE_FILTER_IGNORE
	if has_link:n.meta_clicked.connect(func(id):app.open("status",{"id":str(id)}))
	place(parent,n,Rect2(x,y,w,20),has_link)
	n.size.y=ceilf(n.get_content_height())+2
	return n


func sparkle(parent,center,color=GOLD,intensity=1.):
	if not reduced:return preload("res://ui/blossom.gd").new().ignite(parent,center,color,intensity)
	return null

func kst_time(at,with_date=false):
	var day=P.calendar(at).day
	var m=posmod(int(at/60000.)+9*60,1440)
	var short="%02d:%02d"%[m/60,m%60]
	return ("%s "%day.substr(5).replace("-","/") if with_date else "")+short

func guardian_times(id):
	var current=P.calendar(now)
	var slots=P.guardian_slots(id,now,3 if current.guardian==id else 2)
	var result=[]
	for item in slots:
		if item.start<=now:continue
		result.append(kst_time(item.start,P.calendar(item.start).day!=current.day))
	return "   ·   ".join(result)

func has_memory(id):
	return id in P.stories and p.heroes[id].owned and p.heroes[id].bond>=P.stories[id].unlockBond

func bond_strip(parent,box,level,count=10):
	var n=minf(box.size.x/count,box.size.y)
	var start=box.position.x+n*.5
	for i in count:
		var x=start+i*((box.size.x-n)/maxf(1.,count-1.))
		var on=i<level
		var piece=icon(parent,"heart" if on else "love",x,box.get_center().y,n-1,Color.WHITE if on else Color(.47,.71,.89,.34))
		if not on:piece.self_modulate=Color(.69,.89,1.)


func paint_margins():
	# Leave pointer geometry in the safe rectangle. Continue the sky behind
	# system bars and asymmetric camera cutouts without stretching a portrait.
	var paper=outer
	if screen==paper:return
	var day=bright and page_id not in ["library","splash","draft","battle"]
	var top=Color("041027") if not day else Color("f9feff")
	var tint=Color("091932") if not day else Color("ebf6ff")
	var foot=Color("050f23") if not day else Color("fafdff")
	for side_ in [Rect2(paper.position,Vector2(-paper.position.x,H-paper.position.y)),
			Rect2(W,0,paper.end.x-W,H)]:
		if side_.size.x>0:gradient(self,side_,[top,tint,foot])
	if paper.position.y<0.:
		var cap=Rect2(paper.position,Vector2(paper.size.x,-paper.position.y+.5))
		gradient(self,cap,[Color("12254c") if not day else Color("d8eafc"),top])
		if cap.size.y>=16:
			for at in [Vector2(.19,.5),Vector2(.75,.35)]:
				haze(self,cap.size.x*at.x+cap.position.x,cap.position.y+cap.size.y*at.y,cap.size.x*.28,cap.size.y*1.1,Color("97caf31a"))
	if paper.end.y>H:
		gradient(self,Rect2(paper.position.x,H-.5,paper.size.x,paper.end.y-H+.5),[foot,tint.darkened(.24) if not day else tint])
