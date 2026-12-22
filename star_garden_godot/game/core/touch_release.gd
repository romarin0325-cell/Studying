extends RefCounted
## Godot 4.8 AndroidInputHandler retains the last move position at ACTION_UP.
## Supply the final Android sample through the original SurfaceView before up.
## Never consumes the OS event, guesses a destination, or touches the scene tree.
const DOWN=0
const UP=1
const MOVE=2
const FINGER=1
var motion
var listener
var last=Vector2.ZERO
var single=false

# The standard Godot SurfaceView has no listener. If a plugin takes over
# routing gestures, disable this adapter before binding that plugin.
func install():
	if not OS.has_feature("android") or not Engine.has_singleton("AndroidRuntime"):return
	var bridge=Engine.get_singleton("AndroidRuntime")
	var activity=bridge.getActivity()
	if not activity or not activity.has_java_method("getGodot"):return
	var host=activity.getGodot()
	if not host or not host.has_java_method("getRenderView"):return
	var render=host.getRenderView()
	if not render or not render.has_java_method("getView"):return
	var surface=render.getView()
	if not surface or not surface.has_java_method("setOnTouchListener"):return
	motion=JavaClassWrapper.wrap("android.view.MotionEvent")
	if not motion:return
	listener=JavaClassWrapper.create_sam_callback("android.view.View$OnTouchListener",on_touch)
	if listener:activity.runOnUiThread(bridge.createRunnableFromGodotCallable(bind_surface.bind(surface)))

func bind_surface(surface):
	surface.setOnTouchListener(listener)

func on_touch(surface,event) -> bool:
	var action=event.getActionMasked()
	if action==DOWN:
		single=event.getToolType(0)==FINGER
	elif action not in [UP,MOVE]:
		single=false
	if not single:return false
	var point=Vector2(event.getX(),event.getY())
	if action==UP:
		single=false
		if point!=last:
			var end=motion.obtain(event)
			if end:
				end.setAction(MOVE)
				surface.onTouchEvent(end)
				end.recycle()
	last=point
	return false
