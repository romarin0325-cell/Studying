extends RefCounted
## Also used by the offline validator. Keep this module independent of game
## state so malformed tables can be diagnosed before any game class runs.
const NAMES={0:"garden",3:"grove",4:"tide",5:"court",6:"spire",7:"keep",8:"sanctum"}

static func source(place):
	return "res://art/studio/sky_%s.png"%NAMES[place] if place in NAMES else ""

