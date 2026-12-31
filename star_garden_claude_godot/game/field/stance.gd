extends RefCounted
## Performance of ordinary attacks, in the clock of the fixed simulation.
## A hand, blade, staff or off-shoulder socket in the four original drawings.
## Centre of the frame is x=0, authored foot line is y=0, span=100. Sides
## usually mirror each other. Never apply this calibration to the face atlas.
const B=preload("res://combat/battle.gd")
enum { FLICK, HOP, FLOAT, THROW, AIM, CUT, SLAM, BEAM, CHIME, WING }
const Frame=preload("res://core/attack_frame.gd")
const Library=preload("res://field/library.gd")
static var SCORE={}
static var fallback=Frame.pack(Frame.DEFAULT)

static func _static_init():
	for id in Library.specs:
		var row=Library.specs[id].get("stance")
		if not Frame.valid(row):continue
		SCORE[id]=Frame.pack(row)
		for form in row.get("forms",{}):SCORE[form]=Frame.pack(row.forms[form])

static func socket(id:String,view:int,width:float,pivot:Vector2,angle:float,stretch:float) -> Vector2:
	return anchor(SCORE.get(id,fallback),view,width,pivot,angle,stretch)

static func anchor(row:Array,view:int,width:float,pivot:Vector2,angle:float,stretch:float) -> Vector2:
	var offset:Vector2=row[view+2]
	return pivot+(offset*Vector2(width*.01/stretch,width*.01*stretch)).rotated(angle)

# Negative until release. The board consumes the windup in whole updates.
# Hitstop freezes both the event and the drawing at the same anticipation.
static func cursor(u:Dictionary,fraction:float)->float:
	if u.windup>0:
		return -maxf(.0,ceilf(u.windup/B.STEP)-fraction)*B.STEP
	if u.pose>0:
		return minf(.30,.30-u.pose+fraction*B.STEP)
	return .30

static func gate(t:float,a:float,b:float,c:float,d:float)->float:
	return smoothstep(a,b,t)*(1.-smoothstep(c,d,t))

static func charge(t:float)->float:
	return gate(t,-.124,-.026,-.009,.033)


# x,y translate in board units. z is the turn (radians) about the feet.
# w adds to vertical scale. Small, opposing movements keep weight on the floor.
static func act(id:String,t:float,aim:Vector2,side:int=1)->Vector4:
	return sample(SCORE.get(id,fallback),t,aim,side)

static func sample(row:Array,t:float,aim:Vector2,side:int=1)->Vector4:
	if t>=.30:return Vector4.ZERO
	var strength:float=row[1]
	var pull=gate(t,-.15,-.058,-.041,.018)
	var send=gate(t,-.026,.046,.053,.213)
	var settle=gate(t,.108,.186,.19,.289)
	var lean=aim.x*.79+.21*side
	var off=aim*(4.6*send-2.8*pull-.68*settle)
	var turn=lean*(.055*send-.042*pull-.009*settle)
	var scale_y=.024*send-.035*pull-.007*settle
	match row[0]:
		HOP:
			var airborne=clampf((t+.054)/.212,0.,1.)
			var leap=4.*airborne*(1.-airborne)
			var land=gate(t,.127,.165,.177,.269)
			off.y-=9.*leap
			turn=lean*(.06*leap-.03*pull)
			scale_y=.023*leap-.048*pull-.037*land
		FLOAT:
			var hover=gate(t,-.138,-.007,.026,.281)
			off=aim*(2.4*send-1.45*pull)
			off.y-=6.7*hover
			turn=side*(-.038*hover+.055*gate(t,.0,.092,.103,.279))
			scale_y=.012*hover-.009*settle
		THROW:
			var swing=gate(t,-.042,.066,.078,.236)
			off=aim*(6.2*swing-3.6*pull)
			off.y-=3.2*gate(t,-.096,-.026,-.009,.086)
			turn=lean*(.073*swing-.068*pull-.012*settle)
			scale_y=.018*send-.022*pull-.012*settle
		AIM:
			var recoil=gate(t,-.008,.042,.046,.187)
			var hold=gate(t,-.15,-.054,-.02,.219)
			off=aim*(2.*hold-5.*recoil+.8*settle)
			turn=lean*(.049*hold-.082*recoil)
			scale_y=-.022*hold+.014*recoil
		CUT:
			var slice=gate(t,-.044,.031,.062,.203)
			var shift=aim.orthogonal()*(side*(1.9*pull-1.65*slice))
			off=aim*(7.7*slice-4.1*pull-.71*settle)+shift
			off.y-=2.4*slice
			turn=lean*(.073*slice-.076*pull-.021*settle)+side*.036*(slice-pull)
			scale_y=.009*slice-.037*pull-.018*settle
		SLAM:
			var lift=gate(t,-.14,-.052,-.036,.018)
			var land=gate(t,-.018,.024,.055,.187)
			off=Vector2(aim.x*(2.2*land-1.*lift),-7.9*lift+.72*land)
			turn=lean*(-.05*lift+.063*land)
			scale_y=.022*lift-.054*land+.009*settle
		BEAM:
			var sustain=gate(t,-.027,.042,.113,.272)
			off=aim*(3.2*sustain-3.*pull-1.86*gate(t,.018,.056,.067,.116))
			off.y-=2.6*gate(t,-.109,.015,.052,.223)
			turn=lean*(.062*sustain-.04*pull-.026*send)
			scale_y=.017*sustain-.021*pull-.008*settle
		CHIME:
			var chime=gate(t,-.101,-.008,.007,.151)
			var answer=gate(t,.105,.19,.196,.291)
			off=aim*(1.7*send-.88*pull)
			off.y-=4.36*chime+1.6*answer
			turn=side*(-.043*chime+.04*send-.021*answer)
			scale_y=.022*chime-.017*pull-.02*send+.009*answer
		WING:
			var surge=gate(t,-.041,.047,.081,.294)
			off=aim*(4.1*surge-1.7*pull)
			off.y-=6.55*surge
			turn=lean*(.045*surge-.053*pull-.014*settle)
			scale_y=.023*surge-.029*pull
	return Vector4(off.x,off.y,turn,scale_y)*strength

# A shot loses a step of life in the same simulation update that emitted it.
# Express travel over the entire interval from release to the *actual* impact
# tick, including the small remainder of a non-integral flight.
static func flight(total:float)->float:
	var left=total
	for i in 64:
		left-=B.STEP
		if left<=0.:return maxf(B.STEP,i*B.STEP)
	return total

