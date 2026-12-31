extends RefCounted
## Response to a greeting. Timing follows the individual voice lines. The
## stance has a pivot at the feet, while loose pieces have their own inertia.
enum { SKIP, CURTSY, LISTEN, RISE, ROCK, NOD }
# Motion, seconds, lift in fractions of height, turn in radians, breathing rate.
const DEFAULT=[LISTEN,.58,.011,.038,1.]
const MANNERS={
	"star_boy":[SKIP,.54,.078,.055,1.16],
	"snow_rabbit":[SKIP,.55,.088,.034,1.09],
	"silver_rabbit":[CURTSY,.73,.005,.034,.92],
	"night_rabbit":[NOD,.51,.0,.025,.96],
	"siren":[ROCK,.74,.031,.055,1.12],
	"mushroom_king":[NOD,.67,.0,.018,.84],
	"underdog":[NOD,.46,.006,.033,1.06],
	"joker":[ROCK,.66,.059,.072,1.09],
	"sunflower":[ROCK,.80,.025,.064,.94],
	"great_detective":[LISTEN,.57,.014,.063,1.07],
	"guardian":[LISTEN,.75,.004,.039,.86],
	"avalanche_maid":[SKIP,.57,.054,.063,1.15],
	"santa":[SKIP,.70,.051,.042,1.03],
	"red_dragon":[SKIP,.58,.070,.051,1.11],
	"aurora":[LISTEN,.71,.013,.047,.92],
	"toffee_apple":[ROCK,.61,.027,.059,1.17],
	"antropy":[NOD,.73,.0,.016,.81],
	"demon_king":[RISE,.71,.024,.037,.94],
	"storm_sage":[ROCK,.78,.021,.032,.95],
	"flame_sage":[NOD,.48,.014,.027,1.04],
	"lightning_sage":[NOD,.48,.0,.021,1.],
	"time_magician":[LISTEN,.60,.006,.041,.87],
	"ancient_dragon":[CURTSY,.70,.009,.035,.82],
	"phantom":[LISTEN,.74,.005,.061,.83],
	"cure_master":[ROCK,.62,.038,.054,1.08],
	"ash":[LISTEN,.64,.019,.055,.98],
	"miracle_larva":[LISTEN,.72,.017,.049,1.08],
	"zeke":[SKIP,.58,.063,.032,1.05],
	"luna":[NOD,.50,.009,.023,.96],
	"jasmine":[CURTSY,.80,.005,.026,.91],
	"queen":[CURTSY,.77,.002,.016,.82],
	"rumi":[SKIP,.60,.075,.042,1.],
	"cherry_prince":[CURTSY,.69,.005,.024,.95],
	"venom":[CURTSY,.84,.0,.031,.86],
	"behemoth":[SKIP,.62,.052,.028,.92],
	"gold_dragon":[RISE,.83,.035,.019,.80],
	"time_ruler":[RISE,.77,.018,.017,.81],
	"galaxy_whale":[RISE,.89,.030,.032,.77],
	"doom":[NOD,.61,.0,.014,.82],
	"cinderella":[RISE,.72,.039,.048,1.02],
	"harmonious":[SKIP,.62,.068,.063,1.13],
	"frost_witch":[NOD,.65,.002,.019,.89],
}

static func arch(x:float,lo:float,hi:float) -> float:
	var a=clampf((x-lo)/(hi-lo),.0,1.)
	return 4.*a*(1.-a)

# x is rise, y is lean, z is compression, w is the impulse for ornaments.
static func beat(manner:Array,q:float) -> Vector4:
	var kind=manner[0]
	var lift:float=manner[2]
	var lean:float=manner[3]
	if q>=1.:return Vector4.ZERO
	match kind:
		SKIP:
			var leap=arch(q,.12,.77)
			var impact=arch(q,.0,.163)*.85+arch(q,.735,.932)*.54-arch(q,.895,1.)*.10
			return Vector4(lift*leap,lean*leap,.034*impact-.014*leap,leap)
		CURTSY:
			var bow=smoothstep(.0,.32,q)*(1.-smoothstep(.47,.9,q))
			var ease=arch(q,.65,1.)
			return Vector4(lift*ease,lean*(bow-.16*ease),.043*bow-.005*ease,.68*bow-.29*ease)
		LISTEN:
			var tilt=smoothstep(.0,.34,q)*(1.-smoothstep(.54,.96,q))
			var up=arch(q,.18,.77)
			return Vector4(lift*up,lean*(tilt-.10*arch(q,.82,1.)),.014*arch(q,.0,.32)-.005*up,tilt*.74)
		RISE:
			var float_up=smoothstep(.05,.46,q)*(1.-smoothstep(.46,.96,q))
			return Vector4(lift*float_up,lean*arch(q,.09,.84),.012*arch(q,.0,.29)-.009*float_up,float_up)
		ROCK:
			var dance=arch(q,.03,.62)-.53*arch(q,.54,.97)
			var up=arch(q,.09,.56)+.32*arch(q,.68,.95)
			return Vector4(lift*up,lean*dance,.016*arch(q,.0,.15)+.013*arch(q,.51,.72),dance)
		_:
			var nod=arch(q,.0,.59)
			var back=arch(q,.41,.96)
			return Vector4(lift*back,lean*(nod-.36*back),.024*nod-.008*back,.43*nod-.29*back)

