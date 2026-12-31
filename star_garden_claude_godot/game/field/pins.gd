extends RefCounted
## 전장 위 작은 표식의 그림. SVG를 한 번 구워 두고 사각형으로만 찍는다.
const NAVY=Color("1b2a56")
const LEMON=Color("ffe04a")
const AQUA=Color("27c3de")
const CORAL=Color("ff5f83")
const VIOLET=Color("8d63f2")
const TILT=.3
static var kept={}

static func bake(key,w,h,body):
	if not kept.has(key):
		var svg='<svg xmlns="http://www.w3.org/2000/svg" width="%s" height="%s" viewBox="0 0 %s %s">%s</svg>'%[w,h,w,h,body]
		var img=Image.new()
		img.load_svg_from_string(svg,4.)
		img.generate_mipmaps()
		kept[key]={"tex":ImageTexture.create_from_image(img),"size":Vector2(w,h)}
	return kept[key]

# 가운데를 기준으로 기운 둥근 사각형
static func slab(cx,cy,w,h,r,fill,line="#ffffff",n=1.6,alpha=1.):
	return '<g transform="translate(%s %s) skewX(-13)"><rect x="%s" y="%s" width="%s" height="%s" rx="%s" fill="%s" fill-opacity="%s" stroke="%s" stroke-width="%s"/></g>'%[cx,cy,-w*.5,-h*.5,w,h,r,fill,alpha,line,n]

static func star(cx,cy,r,fill):
	var pts=""
	for i in 10:
		var v=Vector2.from_angle(-PI*.5+i*PI/5.)*(r if i%2==0 else r*.52)
		pts+="%.2f,%.2f "%[cx+v.x,cy+v.y]
	return '<polygon points="%s" fill="%s" stroke="%s" stroke-width="%s" stroke-linejoin="round"/>'%[pts,fill,fill,r*.26]

## 성급 표: 남색 띠에 레몬 별. 6성은 반대로 레몬 띠에 남색 별이다.
static func rank(n):
	if kept.has("rank%d"%n):return kept["rank%d"%n]
	var top=n==6
	var gap=11.6
	var w=gap*n+9.
	var body=slab(w*.5+4.,10.5,w,16.,3.2,"#ffe04a" if top else "#1b2a56","#ffffff" if top or n<4 else "#ffe04a",1.7,1. if top else .95)
	for i in n:body+=star(w*.5+4.+(i-(n-1)*.5)*gap,10.7,5.1,"#1b2a56" if top else "#ffe04a")
	return bake("rank%d"%n,w+8.,21.,body)

static func merge():
	if kept.has("merge"):return kept.merge
	return bake("merge",28.,26.,slab(14,13,20,19,4.6,"#ffe04a","#ffffff",2.4)+'<path d="M14 8v10M9 13h10" stroke="#1b2a56" stroke-width="3.4" stroke-linecap="round"/>')

static func bonus():
	if kept.has("bonus"):return kept.bonus
	return bake("bonus",24.,24.,slab(12,12,16.5,16.5,4.,"#27c3de","#ffffff",2.)+'<path d="M8 12.2l4-4 4 4M8 16.4l4-4 4 4" fill="none" stroke="#ffffff" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>')

static func danger():
	if kept.has("danger"):return kept.danger
	return bake("danger",30.,30.,slab(15,15,21,21,4.5,"#ff3f6b","#ffffff",2.4)+'<path d="M15.4 9v7.4" stroke="#ffffff" stroke-width="3.6" stroke-linecap="round"/><circle cx="14.6" cy="20.8" r="2" fill="#ffffff"/>')

static func safe():
	if kept.has("safe"):return kept.safe
	return bake("safe",30.,30.,slab(15,15,21,21,4.5,"#16b389","#ffffff",2.4)+'<path d="M10 15.2l3.7 3.8 6.6-7.4" fill="none" stroke="#ffffff" stroke-width="3.2" stroke-linecap="round" stroke-linejoin="round"/>')

static func crown():
	if kept.has("crown"):return kept.crown
	return bake("crown",26.,20.,slab(13,10,19,14,3.,"#ff3f6b","#ffffff",1.8)+'<path d="M7.6 13.6L7 7.6l3.2 2.5L13 6.2l2.8 3.9L19 7.6l-.6 6z" fill="#ffffff"/>')

static func aim():
	if kept.has("aim"):return kept.aim
	return bake("aim",24.,24.,'<g fill="none" stroke="#ffffff" stroke-width="2.6"><circle cx="12" cy="12" r="6.6"/><path d="M12 1.5v5M12 17.5v5M1.5 12h5M17.5 12h5" stroke-linecap="round"/></g><circle cx="12" cy="12" r="2" fill="#ffffff"/>')

static func stick(c,pin,p,k=1.,tint=Color.WHITE):
	var n=pin.size*k
	c.draw_texture_rect(pin.tex,Rect2(p-n*.5,n),false,tint)

# 기운 막대. 사각형으로 그려 한 묶음으로 처리된다.
static func bar(c,p,w,h,ratio,trail,fill,shield=0.):
	c.draw_set_transform_matrix(Transform2D(Vector2(1,0),Vector2(-TILT,1),p))
	c.draw_rect(Rect2(-w*.5-2.,-h*.5-2.,w+4.,h+4.),Color(1,1,1,.92))
	c.draw_rect(Rect2(-w*.5-1.,-h*.5-1.,w+2.,h+2.),NAVY)
	if trail>ratio:c.draw_rect(Rect2(-w*.5,-h*.5,w*trail,h),Color("ffe9a8"))
	c.draw_rect(Rect2(-w*.5,-h*.5,w*ratio,h),fill)
	c.draw_rect(Rect2(-w*.5,-h*.5,w*ratio,h*.36),Color(1,1,1,.34))
	if shield>0.:
		c.draw_rect(Rect2(-w*.5,-h*.5-1.,w*shield,h*.62),Color("d9f6ff"))
	c.draw_set_transform_matrix(Transform2D.IDENTITY)

static func chip(c,p,w,h,fill,line=Color.WHITE):
	c.draw_set_transform_matrix(Transform2D(Vector2(1,0),Vector2(-.22,1),p))
	c.draw_rect(Rect2(-w*.5-1.6,-h*.5-1.6,w+3.2,h+3.2),line)
	c.draw_rect(Rect2(-w*.5,-h*.5,w,h),fill)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
