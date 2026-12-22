extends SceneTree
const Flight=preload("res://sim/engine.gd")
func _initialize():
	var g=Flight.new()
	for i in 900: g.update(1.0/60)
	print("SMOKE ", g.phase, " ", g.time," ",g.score," ",g.stats)
	quit()
