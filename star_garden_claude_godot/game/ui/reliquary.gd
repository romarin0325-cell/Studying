extends Control
## The exchange and one-pull results present the full silhouette on
## the same pedestal used during the reveal. The whole image opens details.
const A=preload("res://ui/art.gd")
const Votive=preload("res://ui/votive.gd")
const Arch=preload("res://ui/reliquary.gdshader")
var light
var clock=.0
var actor
var relic=false
var base

func arrange(page,h,item,col):
	var w=size.x
	var height=size.y
	var mid=w*.5
	var still=page.reduced or page.app.low
	var warm=h.rarity=="UR"
	relic=page.relic
	var tone=Color(h.color)
	var tint=col.lerp(tone,.45)
	var cloth=Color("41254c") if warm else Color("122457")
	var pane=page.block(self,Rect2(Vector2.ZERO,size),Color.WHITE)
	light=ShaderMaterial.new()
	light.shader=Arch
	pane.material=light
	light.set_shader_parameter("rim",col)
	light.set_shader_parameter("tint",cloth.lerp(tint,.24))
	light.set_shader_parameter("blue",Color("061430"))
	light.set_shader_parameter("ratio",height/w)
	page.haze(self,mid,height*.397,w*.89,w*.93,Color(tone,.26))
	var n=w*.787
	var at=height*.765
	var stage=page.place(self,Votive.new(),Rect2(mid-n*.5,at-n*.81,n,n))
	stage.adorn(tone,col,false,false,still)
	var image=A.frame(h.atlas,h.icon) if relic else A.figure(h.id)
	var art=Rect2(w*.052,height*.106,w*.896,height*.659)
	if relic:art=art.grow(-w*.099)
	actor=page.art(self,image,art,Vector2(.5,.52 if relic else .97))
	base=actor.position
	var center_y=height*.048
	var s=clampf(w*.053,16.,21.)
	var accent=Color("ffaca5") if item.fresh else Color("b2f0ff")
	var b=page.layer(self,Rect2(mid-s*2.48,center_y-s*.92,s*4.96,s*1.84))
	var center=b.size*.5
	page.haze(b,center.x,center.y,b.size.x*1.7,s*2.,Color(tint,.4))
	page.plate(b,A.center(center,Vector2(s*4.377,s*1.575)),"tag",{"corner":-s*.68,"trim":col,"high":Color("26334c"),"low":Color("0a1527"),"edge":1.45})
	page.txt(b,"NEW" if item.fresh else "+1",Rect2(Vector2.ZERO,b.size),s,accent,870,1,"body",2,1)
	for i in [-1,1]:
		page.glint(b,center.x+i*s*2.09,center.y,s*.63,accent)
	if not still:
		page.glint(self,mid-w*.449,height*.423,w*.045,col,1.92)
		page.glint(self,mid+w*.449,height*.423,w*.045,col,1.36)
	var name_y=height*.912
	var px=clampf(w*.094,26.,38.)
	page.gradient(self,Rect2(.0,name_y-px*.89,w,px*1.79),[Color("07132800"),Color("071124ed"),Color("081127f2"),Color("071124ed"),Color("06132800")],true,[0.,.18,.5,.82,1.])
	for i in [-1,1]:
		var offset=px*.91*i
		page.gradient(self,Rect2(.0,name_y+offset,w,1.2),[Color(col,.0),col,Color(col,.0)],true)
		page.glint(self,mid,name_y+offset,px*.43,col)
	page.txt(self,h.name,Rect2(w*.094,name_y-px*.8,w*.812,px*1.6),px,A.MILK,790,1,"title",2)
	page.icon(self,"info",w*.94,name_y,px*.61,col)
	if still:set_process(false)
	return self

func _process(delta):
	if not is_visible_in_tree() or not is_instance_valid(actor):return
	clock=fmod(clock+minf(delta,.085),1800.)
	light.set_shader_parameter("time",clock)
	if relic:actor.position.y=base.y+size.y*.009*sin(clock*2.69)
