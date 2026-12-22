extends "res://sim/engine.gd"
## Isolate ultimate damage using the source lab's measurement rule.
## Only the transformation on kit 8 keeps the basic attack in this test.
var ultimate_only=false
func fire(dt=null):
	if not ultimate_only or kit==8 and bombTime>0:super.fire(dt)
func release():
	for list in [timers,shots,effects,enemies,bullets,hazards,lasers,pickups]:list.clear()
	orbitHits.clear()
	boss=null
	bombState=null
