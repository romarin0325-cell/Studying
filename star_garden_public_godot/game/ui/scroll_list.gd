extends ScrollContainer
## Godot handles touchscreen momentum, touch cancellation and wheels.
## Map a real left-button drag to the same cancel notification. Emulated
## presses are already being handled by the touch path.
var down=false
var panning=false
var anchor=Vector2.ZERO
var start=0.

func _gui_input(e):
	if e.device==InputEvent.DEVICE_ID_EMULATION:return
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
		if e.pressed:
			var bar=get_v_scroll_bar()
			anchor=e.position
			start=bar.value
			down=true
		else:stop_drag()
	elif e is InputEventMouseMotion and down:
		if not (e.button_mask & MOUSE_BUTTON_MASK_LEFT):
			stop_drag()
			return
		var travel=anchor.y-e.position.y
		if not panning:
			if absf(travel)<=scroll_deadzone:return
			panning=true
			propagate_notification(NOTIFICATION_SCROLL_BEGIN)
			scroll_started.emit()
		get_v_scroll_bar().value=start+travel
		accept_event()

func stop_drag():
	down=false
	if panning:
		panning=false
		propagate_notification(NOTIFICATION_SCROLL_END)
		scroll_ended.emit()

func _notification(what):
	if down and (what==NOTIFICATION_PAUSED or what==NOTIFICATION_APPLICATION_FOCUS_OUT or (what==NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree())):
		stop_drag()

