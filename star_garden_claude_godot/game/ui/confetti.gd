extends Control
## 터져 오르는 꽃잎. 뒤집히며 떨어지다가 작아져 사라진다.
const A=preload("res://ui/art.gd")
var bits=[]
var age=0.
var span=1.1
func burst(at:Vector2,colors:Array,count:int,power:float,life=1.1):
	mouse_filter=MOUSE_FILTER_IGNORE
	span=life
	var rng=RandomNumberGenerator.new()
	rng.seed=count*7919+int(at.x)
	for i in count:
		var a=rng.randf_range(-PI*.96,-PI*.04) if i%4 else rng.randf()*TAU
		var v=power*rng.randf_range(.35,1.)
		bits.append({"p":at,"v":Vector2.from_angle(a)*v,"c":colors[i%colors.size()],"n":rng.randf_range(5.,13.),"r":rng.randf()*TAU,"w":rng.randf_range(-7.,7.),"d":rng.randf_range(.72,1.)})
	return self

func _process(dt):
	age+=dt
	if age>=span:
		queue_free()
		return
	queue_redraw()

func _draw():
	for b in bits:
		var t=age/(span*b.d)
		if t>=1.:continue
		var drag=1.-exp(-3.2*age)
		var at=b.p+b.v*drag*.42+Vector2(0,210.*age*age)
		var turn=b.r+b.w*age
		var n=b.n*(1.-smoothstep(.72,1.,t))
		A.petal(self,at,n,turn,cos(turn*1.7+b.r),Color(b.c,1.))
	draw_set_transform(Vector2.ZERO)
