extends RefCounted
## Text belongs to its supporting surface. A night illustration, award seal
## or dark selected tab can sit on a daylight page without inheriting blue
## lettering. All values refer to UI; character and effect inks are untouched.
const PIGMENT=Color("102f55")
const SLATE=Color("344c67")
const BRONZE=Color("7e4912")
const BLUE=Color("065182")
const GREEN=Color("066552")
const ROSE=Color("a72a45")
const PURPLE=Color("6c418a")
const PAPER=&"garden_paper"
const SKINS={
	"panel":["fffef7","f2f7ff","b48345",-15,1.7,.0,5,0,0],
	"veil":["fffef6f8","e6effbf9","7da5c889",10,1,0,0,0,0],
	"plate":["fffefa","f0f6fe","92acc6",9,1.15,0,0,0,0],
	"tab":["fffefb","e4f0fd","7ea2c3",7,1.,0,0,0,0],
	"dark":["f5f7fb","dce9f8","8cabc8",8,1,0,0,0,0],
	"off":["dfe8ee","cdddea","9bafc3",-8,1,0,0,0,0],
	"float":["fffefaf7","e6f3fffa","92b0cd",100,1.15,.0,0,0,0],
	"button":["ffffff","c6e4fc","4a7cab",-8,1.25,.008,0,0,2],
	"light":["fffefa","e6f3ff","829fbb",9,1,.0,0,0,0],
	"velvet":["392964","19183b","c79cdb",-8,1.25,.025,4,0,1],
	"active":["164778","0b2c54","ffd17a",-7,1.65,.018,3,0,0],
	"royal":["415890","1a2f66","ca9347",-10,1.33,.02,4,.25,2],
	"teal":["0c746d","064e60","9cddce",-8,1.23,.05,4,.1,3]
}
const DEEP=["velvet","active","royal","teal"]
const MONO=["plus","prev","next","play","close","check","lock","arrow","edit","skip","list","upgrade","info","help","image","up","settings","save","open","swap","target","link","minus","gift","time","history","leave","sound","reload","auto","pause","full","shrink","eye","fast","bookmark","down","map","back","copy","mute","people","filter","more","open","reset","sort"]

static func on(where):
	var n=where
	while n is Control:
		if n.has_meta(PAPER):return n.get_meta(PAPER)
		n=n.get_parent()
	return false

static func mark(n,state=true):
	n.set_meta(PAPER,state)
	return n

static func text(col:Color):
	if col.v<.58:return col
	var ink=PIGMENT
	if col.s<.165:
		ink=PIGMENT if col.v>.93 else SLATE
	elif col.s<.26 and col.h>.49 and col.h<.70:
		ink=SLATE
	elif col.h<.038 or col.h>.89:ink=ROSE
	elif col.h<.18:ink=BRONZE
	elif col.h<.502:ink=GREEN
	elif col.h<.67:ink=BLUE
	else:ink=PURPLE
	return Color(ink,col.a)

