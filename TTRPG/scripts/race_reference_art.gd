extends TextureRect

signal page_swiped(offset: int)

const SWIPE_DISTANCE := 40.0
const MOUSE_POINTER := -1
const NO_POINTER := -2

var pointer := NO_POINTER
var start := Vector2.ZERO
var vertical_gesture := false

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if pointer == NO_POINTER:
				begin_swipe(event.index, event.position)
			else:
				vertical_gesture = true
		elif pointer == event.index:
			finish_swipe(event.position, event.canceled)
	elif event is InputEventScreenDrag and pointer == event.index:
		track_direction(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			begin_swipe(MOUSE_POINTER, event.position)
		elif pointer == MOUSE_POINTER:
			finish_swipe(event.position, false)
	elif event is InputEventMouseMotion and pointer == MOUSE_POINTER:
		track_direction(event.position)

func begin_swipe(index: int, position: Vector2) -> void:
	pointer = index
	start = position
	vertical_gesture = false

func track_direction(position: Vector2) -> void:
	var delta := (position - start).abs()
	if delta.y > 14.0 and delta.y > delta.x:
		vertical_gesture = true
	elif not vertical_gesture and delta.x > 14.0 and delta.x > delta.y * 1.25:
		accept_event()

func finish_swipe(position: Vector2, canceled: bool) -> void:
	var delta := position - start
	pointer = NO_POINTER
	if canceled or vertical_gesture or absf(delta.x) < SWIPE_DISTANCE or absf(delta.x) <= absf(delta.y) * 1.25:
		return
	accept_event()
	page_swiped.emit(1 if delta.x < 0 else -1)
