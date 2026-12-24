extends MultiMeshInstance2D
const SHAPE={"rice":1,"needle":2,"star":3,"heart":4,"knife":5,"sword":5,"crystal":2,"petal":6,"flame":6,"bubble":7,"coin":7}
var colors={}
func _ready():
	multimesh=MultiMesh.new()
	multimesh.transform_format=MultiMesh.TRANSFORM_2D
	multimesh.use_colors=true
	multimesh.use_custom_data=true
	multimesh.mesh=QuadMesh.new()
	multimesh.instance_count=500
	multimesh.visible_instance_count=0
	material=ShaderMaterial.new()
	material.shader=preload("res://view/bullets.gdshader")

var near_core=0.
func paint(g):
	var n=0
	var nearest=104.
	var px:float=g.player.x
	var py:float=g.player.y
	var pop=get_parent().feel.lit("blast")
	for b in g.bullets:
		if b.get("dead") or b.y< -60 or b.y>g.height+54:continue
		var def=g.BULLET_KINDS.get(b.kind,g.BULLET_KINDS.orb)
		var live=b.age>=b.get("delay",0) and b.age>=b.get("armAt",0)
		if live and nearest>24.:nearest=minf(nearest,absf(b.x-px)+absf(b.y-py))
		var radius=maxf(b.r+1.,def.size*.399)
		var dim=Vector2.ONE*radius
		var a=b.age*def.get("spin",0)
		if def.get("long"):
			a=atan2(b.vy,b.vx)
			dim=Vector2(def.size*.56,maxf(4.45,b.r+1.))
		if pop:
			if b.get("delay",0)>0 and b.age<b.delay:dim*=.45+.55*b.age/b.delay
			elif b.age<.1 and live:dim*=1.7-b.age*7.
		var tr=Transform2D(a,dim*3.8,0,Vector2(b.x,b.y))
		var color=b.color
		if not colors.has(color):colors[color]=Color(color)
		multimesh.set_instance_transform_2d(n,tr)
		multimesh.set_instance_color(n,colors[color])
		multimesh.set_instance_custom_data(n,Color(SHAPE.get(b.kind,0),1. if live else 0.,0,1))
		n+=1
		if n>=multimesh.instance_count:break
	near_core=clampf((104.-nearest)/80.,0.,1.)
	multimesh.visible_instance_count=n
