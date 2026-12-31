extends Control
## 필살기 컷인. 게임과 스튜디오가 같은 코드를 쓴다. 시계와 구도는 부르는 쪽이 준다.
## 직접 쓴 UR은 칼금이 그어진 뒤 큰 띠가 열리고, 저마다의 상징물이 띠를 뚫고 나온 뒤 위아래가 어긋나며 빠져나간다.
## SR은 얇은 띠가 왼쪽에서 오른쪽으로 펼쳐졌다가 그대로 걷힌다. R과 C, 자동 사용은 이름표만 나온다.
## 빛에 민감한 사람도 볼 수 있도록 넓은 면의 밝기는 1초에 3번보다 많이 뒤집지 않는다(WCAG 2.3.1). tools/run/flash.sh로 잰다.
const Frame=preload("res://core/cutin_frame.gd")
const DEFAULT_FRAME=Frame.STANDARD
const A=preload("res://ui/art.gd")
const D=preload("res://field/palette.gd")
const B=D.B
const Score=preload("res://field/score.gd")
const Ink=preload("res://ui/omen.gdshader")
const Seal=preload("res://ui/seal.gdshader")
# UR마다 하나뿐인 상징물. [그림, 가로 폭, 띠 가운데서 오른쪽·아래로 떨어진 거리, 기울기, 좌우 뒤집기, 움직임]
# 길이 단위는 띠의 가로 폭이다. 움직임: float 떠 있기, spin 거꾸로 돌기, coin 뒤집히기, stab 내리꽂기
const SIGN={
	"zeke":["zeke_sword",.205,.345,.115,.42,false,"stab"],"luna":["luna_moon",.27,.355,.165,0.,false,"float"],
	"jasmine":["jasmine_wings",.42,.270,.190,-.10,false,"float"],"queen":["queen_rose",.29,.345,.165,.08,false,"float"],
	"rumi":["dream_star",.40,.290,.185,-.08,false,"float"],"cherry_prince":["cherry_slash",.44,.285,.105,.02,false,"stab"],
	"venom":["venom_lily",.31,.345,.150,.10,false,"float"],"behemoth":["behemoth_claw",.235,.350,.130,.26,false,"stab"],
	"gold_dragon":["gold_dragon",.42,.300,.175,.08,true,"float"],"time_ruler":["time_clock",.30,.345,.165,0.,false,"spin"],
	"galaxy_whale":["whale",.45,.285,.175,.10,false,"float"],"doom":["doom_coin",.25,.355,.165,0.,false,"coin"],
	"cinderella":["glass_slipper",.31,.335,.175,-.06,false,"float"],"harmonious":["dessert_tower",.195,.365,.120,.10,false,"float"],
	"frost_witch":["ice_palace",.42,.285,.155,-.06,false,"float"]
}
const NAVY=Color("1b2a56")
const SLOPE=.115
var look
var band
var title_layer
var sign_
var label_
var face
var px=1.
var host
var life=0.
var lead=0.
var phase=-1.
var color=Color.WHITE
var reduced=false
var auto=false
var king=false
var captions={}
var who=""
var skill_name=""
var reach=["전체 공격",Color("c8264e"),false,"all"]
var tag_y=6.
var tag_w=0.
var thick=.36
var mid=.42
# 띠의 두께, 글자, 상징물의 기준 폭. 보통은 화면 폭이고, 21:9처럼 넓은 창에서는 높이에 맞춰 묶는다.
var unit=430.

func assemble(surface,still):
	host=surface
	reduced=still
	mouse_filter=MOUSE_FILTER_IGNORE
	clip_contents=true
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	px=clampf(size.x/430.,.82,1.4)
	unit=minf(size.x,size.y*1.02)
	band=host.block(self,Rect2(Vector2.ZERO,size),Color.WHITE)
	look=ShaderMaterial.new()
	look.shader=Ink
	band.material=look
	look.set_shader_parameter("extent",size)
	var day=A.day
	look.set_shader_parameter("paper_",Color.WHITE if day else Color("1d2a60"))
	look.set_shader_parameter("line_",Color.WHITE)
	look.set_shader_parameter("shade_",Color("1b2a56") if day else Color("0a1030"))
	band.hide()
	sign_=TextureRect.new()
	sign_.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	sign_.stretch_mode=TextureRect.STRETCH_SCALE
	sign_.mouse_filter=MOUSE_FILTER_IGNORE
	sign_.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sign_.material=ShaderMaterial.new()
	sign_.material.shader=Seal
	sign_.hide()
	add_child(sign_)
	label_=host.layer(self,Rect2(0,tag_y,size.x,44.*px))
	label_.draw.connect(_paint_tag)
	label_.hide()
	visible=false

## 띠가 머무는 시간. 이 동안 전투가 멈추므로 아무것도 가리지 않는다.
static func hold_time(id,manual,quiet,speed=1.):
	if not manual or quiet:return 0.
	var hero=B.H[id]
	var top=hero.rarity=="UR" or hero.hidden
	if not top and hero.rarity!="SR":return 0.
	return (.68 if top else .44)/(1.32 if speed>1. else 1.)

func project(id,art,skill,ink,portrait,automatic,quiet,_salt,hit,pause=-1.):
	color=ink
	auto=automatic
	reduced=quiet
	who=id
	skill_name=skill
	var hero=B.H[id]
	king=hero.rarity=="UR" or hero.hidden
	lead=pause if pause>=0. else hold_time(id,not automatic,quiet)
	life=lead+clampf(hit+.55,.95,1.5)
	reach=Score.reach_of("dream" if skill==B.F.RUMI_DREAM.name else hero.skill.type)
	thick=.36 if king else .25
	if lead>0.:
		look.set_shader_parameter("painting",art)
		look.set_shader_parameter("ink",ink)
		look.set_shader_parameter("seed",float(hero.name.length()+id.length()*3))
		look.set_shader_parameter("mid",mid)
		look.set_shader_parameter("thick",thick*unit/size.x)
		look.set_shader_parameter("split",fold())
		if title_layer:title_layer.hide()
		title_layer=_caption(id,skill)
		title_layer.show()
		_signature(id)
		set_frame(portrait if Frame.valid(portrait) else DEFAULT_FRAME)
	_tag(id)
	visible=true
	phase=0.

func _signature(id):
	var row=SIGN.get(id) if king else null
	sign_.texture=A.texture("fx-"+row[0]) if row else null
	if not row:return
	var dim=sign_.texture.get_size()
	var w=unit*row[1]*1.10
	sign_.size=Vector2(w,w*dim.y/dim.x)
	sign_.pivot_offset=sign_.size*.5
	sign_.flip_h=row[5]

# 그림과 흰 글자판이 만나는 자리. 글자판의 폭은 기준 폭을 따르고, 남는 폭은 그림이 갖는다.
func fold():return 1.-(.40 if king else .44)*unit/size.x

# 얼굴이 띠 안에서 잘리지 않도록 크기와 위치를 띠 두께에 맞춘다.
func set_frame(portrait):
	var art=look.get_shader_parameter("painting")
	if not art:return
	var ratio=art.get_height()/float(art.get_width())
	var fit=unit/size.x
	var split=fold()
	var need=.5*thick*fit+.5*split*SLOPE+.012
	var z=maxf(portrait[2]*(1.56 if king else 1.18)*fit,need*2./ratio)
	if fit<1.:z=maxf(z,split+.16)
	var tall=need/(z*ratio)
	var fy=clampf(portrait[1],tall,1.-tall) if tall<.5 else .5
	var side=(split*.5+.08)/z
	var fx=clampf(portrait[0],side,1.-side) if side<.5 else .5
	look.set_shader_parameter("focus",Vector3(fx,fy,z))

func _caption(id,skill):
	var key=id+"/"+skill
	if key in captions:return captions[key]
	var hero=B.H[id]
	var day=A.day
	var layer=host.layer(self,Rect2(size.x*.5,size.y*mid,0,0))
	layer.hide()
	layer.rotation=-atan(SLOPE)
	var w=unit
	var h=w*thick
	var u=w/430.
	var ink=NAVY if day else Color.WHITE
	var rim=Color.WHITE if day else Color("0f1740")
	var right=size.x*.5-14.*u
	var font=roundi((40. if king else 29.)*u)
	var room=w*(.50 if king else .47)
	var lines=[skill]
	# 얼굴을 가릴 만큼 긴 이름은 두 줄로 나눈다.
	if A.measure(skill,font,880,"title")>room*1.06 and " " in skill:
		lines=split(skill)
		font=roundi(font*.80)
	while font>17.*u and lines.any(func(l):return A.measure(l,font,880,"title")>room):font-=1
	var step=font*1.06
	var y=(-h*.02 if king else h*.02)-step*.5*(lines.size()-1)+(8.*u if lines.size()>1 else 0.)
	var last=y+step*(lines.size()-1)
	var tw=A.measure(lines.back(),font,880,"title")
	# 노란 밑줄은 글자 뒤, 띠 위에 놓인다.
	var mark=host.plate(layer,Rect2(right-tw-8.*u,last+font*.36,tw+16.*u,font*.40),"tag",{"fill":Color("ffe04a") if day else Color("2b8dbd"),"lean":22.,"corner":2.})
	mark.modulate.a=.95
	for i in lines.size():
		var lw=A.measure(lines[i],font,880,"title")
		host.over(layer,lines[i],Rect2(right-lw-12.*u,y+step*i-font*.62,lw+16.*u,font*1.24),font,ink,rim,880,HORIZONTAL_ALIGNMENT_CENTER,"title",roundi(9.*u))
	var top=y-font*.62-(25. if king else 21.)*u
	var small=roundi((17. if king else 14.)*u)
	var nw=A.measure(hero.name,small,820)
	host.over(layer,hero.name,Rect2(right-nw-4.*u,top,nw+6.*u,24.*u),small,ink,rim,820,HORIZONTAL_ALIGNMENT_CENTER,"body",roundi(6.*u))
	host.badge(layer,hero.rarity if not hero.hidden else "UR",right-nw-48.*u,top+2.*u,36.*u)
	captions[key]=layer
	return layer

# 글자 폭이 가장 비슷해지는 띄어쓰기에서 나눈다.
func split(text):
	var words=text.split(" ")
	var best=[text]
	var gap=INF
	for i in range(1,words.size()):
		var a=" ".join(words.slice(0,i))
		var b=" ".join(words.slice(i))
		var off=absf(A.measure(a,30,880,"title")-A.measure(b,30,880,"title"))
		if off<gap:
			gap=off
			best=[a,b]
	return best

func _tag(id):
	if is_instance_valid(face):
		face.hide()
		face.queue_free()
	var h=44.*px
	var hero=B.H[id]
	face=host.cutout(label_,A.thumb(id),Rect2(-6.*px,1.5,58.*px,h-3.),10.,3.,Vector2(.5,.34))
	var tw=maxf(A.measure(skill_name,roundi(18.*px),860,"title"),A.measure(hero.name,roundi(12.*px),760))
	tag_w=52.*px+tw+24.*px+A.measure(reach[0],roundi(13.*px),840)+22.*px
	label_.queue_redraw()

func _paint_tag():
	var h=44.*px
	var hero=B.H.get(who)
	if not hero:return
	var c=label_
	var tw=maxf(A.measure(skill_name,roundi(18.*px),860,"title"),A.measure(hero.name,roundi(12.*px),760))+24.*px
	var rw=A.measure(reach[0],roundi(13.*px),840)+22.*px
	var x=47.*px
	A.slab(c,Rect2(-30.,3.,x+tw+rw+30.,h),Color(.05,.09,.24,.26),4.,.2)
	A.slab(c,Rect2(-30.,0,x+tw+rw+30.,h),reach[1],4.,.2)
	A.slab(c,Rect2(-30.,0,x+tw+30.,h),NAVY if A.day else Color("22306c"),0.,.2)
	A.slab(c,Rect2(-30.,1.5,x+30.,h-3.),Color(hero.color).lerp(Color.WHITE,.35),0.,.2)
	A.slab(c,Rect2(x-1.5,0,3.,h),Color.WHITE,0.,.2)
	A.draw_label(c,hero.name,Vector2(x+13.*px,h*.25),roundi(12.*px),A.SKY,760,"body",0)
	A.draw_label(c,skill_name,Vector2(x+10.*px,h*.64),roundi(18.*px),Color.WHITE,860,"title",0)
	A.draw_label(c,reach[0],Vector2(x+tw+rw*.5,h*.5),roundi(13.*px),NAVY if reach[2] else Color.WHITE,840)

func pose(t):
	phase=clampf(t/life,0.,1.)
	var framed=lead>0. and t<lead
	band.visible=framed
	sign_.visible=framed and sign_.texture!=null
	if title_layer:title_layer.visible=framed
	label_.visible=not framed
	if framed:
		var k=t/lead
		if king:_split(k)
		else:_glide(k)
		look.set_shader_parameter("time",t)
		return
	var s=t-lead
	var rest=life-lead
	var come=1. if reduced else 1.-pow(1.-clampf(s/.13,0.,1.),3.)
	var go=clampf((s-rest+.16)/.16,0.,1.)
	label_.position=Vector2(-(tag_w+30.)*(1.-come),tag_y)
	label_.modulate.a=1.-go

static func ramp(k,a,b):return clampf((k-a)/(b-a),0.,1.)
static func out(x,p=3.):return 1.-pow(1.-x,p)

# UR. 칼금 → 띠가 열리며 얼굴이 당겨짐 → 상징물이 뚫고 나옴 → 위아래가 어긋나며 빠짐
func _split(k):
	var opening=out(ramp(k,.07,.22))
	var gone=ramp(k,.80,1.)
	var closing=pow(gone,1.7)
	look.set_shader_parameter("reach",out(ramp(k,0.,.09),2.))
	look.set_shader_parameter("gone",0.)
	look.set_shader_parameter("open",maxf(.030,opening))
	look.set_shader_parameter("part",Vector2(1.36*closing,1.36*pow(gone,3.2)))
	look.set_shader_parameter("slide",-.040*k)
	look.set_shader_parameter("wipe",1.)
	look.set_shader_parameter("near",1.+.026*(1.-k))
	look.set_shader_parameter("tint",0.)
	# 띠가 열리는 동안 함께 어두워진다. 먼저 어두워졌다가 그림이 뜨면 한자리가 두 번 깜박인다.
	look.set_shader_parameter("dim",.60*ramp(k,.07,.26)*(1.-ramp(k,.80,1.)))
	var enter=out(ramp(k,.14,.36),4.)
	var push=size.x*(.16*(1.-enter)-.018*k+1.1*closing)
	title_layer.position=Vector2(size.x*.5+push,size.y*mid-push*SLOPE)
	title_layer.modulate.a=ramp(k,.12,.20)*(1.-ramp(k,.90,1.))
	if not sign_.texture:return
	var row=SIGN[who]
	var x=ramp(k,.20,.44)-1.
	var pop=1.+2.4*x*x*x+1.4*x*x
	var calm=ramp(k,.40,.80)
	# 상징물은 오른쪽 끝에서 잰 자리에 놓고, 띠의 기울기를 따라 올린다.
	var far=size.x*.5-unit*(.5-row[2])
	var seat=Vector2(size.x*.5+far,size.y*mid+row[3]*unit-SLOPE*(far-row[2]*unit))
	var turn=row[4]
	var span=Vector2.ONE*(.55+.45*pop)
	match row[6]:
		"stab":seat+=Vector2(.26,-.30)*unit*(1.-pop)
		"spin":
			seat+=Vector2(.22,.10)*unit*(1.-pop)
			turn=1.6*(1.-pop)-.55*k
		"coin":
			seat+=Vector2(.10,.24)*unit*(1.-pop)
			span.x*=maxf(.08,absf(cos((1.-out(ramp(k,.20,.62)))*PI*2.5)))
		_:
			seat+=Vector2(.12,.05)*unit*(1.-pop)
			turn+=.05*sin(calm*PI)
	seat+=Vector2(-.012*k,-.010*sin(calm*PI))*unit
	seat+=Vector2(1.,-SLOPE)*size.x*1.1*closing
	sign_.position=seat-sign_.size*.5
	sign_.rotation=turn
	sign_.scale=span
	sign_.modulate.a=ramp(k,.20,.27)

# SR. 얇은 띠가 왼쪽에서 오른쪽으로 펼쳐졌다가 그대로 걷힌다. 이름은 오른쪽에서 마주 들어온다.
func _glide(k):
	var enter=out(ramp(k,0.,.30),3.)
	var leave=pow(ramp(k,.74,1.),1.6)
	look.set_shader_parameter("reach",enter)
	look.set_shader_parameter("gone",leave)
	look.set_shader_parameter("open",1.)
	look.set_shader_parameter("part",Vector2.ZERO)
	look.set_shader_parameter("slide",-.14*(1.-out(ramp(k,0.,.42)))+.03*k+.22*leave)
	look.set_shader_parameter("wipe",1.)
	look.set_shader_parameter("near",1.)
	look.set_shader_parameter("tint",0.)
	look.set_shader_parameter("dim",.34*ramp(k,0.,.16)*(1.-ramp(k,.74,1.)))
	var shift=.34*(1.-out(ramp(k,.10,.40),4.))-.02*k+.80*leave
	title_layer.position=Vector2(size.x*(.5+shift),size.y*mid-shift*size.x*SLOPE)
	title_layer.modulate.a=ramp(k,.10,.20)*(1.-ramp(k,.88,.98))
