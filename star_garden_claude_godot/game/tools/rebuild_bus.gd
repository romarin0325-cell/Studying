extends SceneTree
## Recreate the editor's native mixer from its named routing graph.
## Run with --headless --script res://tools/rebuild_bus.gd.
func _initialize():
	AudioServer.set_bus_layout(AudioBusLayout.new())
	var guard=AudioEffectHardLimiter.new()
	guard.ceiling_db=-1.25
	guard.release=.08
	AudioServer.add_bus_effect(0,guard)
	var music=bus("Music")
	var effects=bus("Effects")
	var arena=bus("Arena","Effects")
	for side in [-1,1]:
		var edge=bus("West" if side<0 else "East","Arena")
		var pan=AudioEffectPanner.new()
		pan.pan=side*.29
		AudioServer.add_bus_effect(edge,pan)
	var lead=bus("Lead","Effects")
	bus("Interface","Effects")
	compress(music,-17.,2.1,.52,"Lead",312.)
	compress(effects,-10.,2.1,.76)
	compress(arena,-19.,2.48,.63)
	compress(arena,-18.,3.45,.79,"Lead",174.)
	compress(lead,-9.,2.0,.77)
	var result=ResourceSaver.save(AudioServer.generate_bus_layout(),"res://default_bus_layout.tres")
	print("Audio routing ",AudioServer.bus_count," result ",error_string(result))
	quit(result)

func bus(label,target="Master"):
	var idx=AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(idx,label)
	AudioServer.set_bus_send(idx,target)
	return idx

func compress(idx,threshold,ratio,mix,key="",release=120.):
	var effect=AudioEffectCompressor.new()
	effect.threshold=threshold
	effect.ratio=ratio
	effect.gain=0.
	effect.mix=mix
	effect.release_ms=release
	effect.attack_us=1250.
	if key:effect.sidechain=key
	AudioServer.add_bus_effect(idx,effect)
