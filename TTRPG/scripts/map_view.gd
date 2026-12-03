extends Control

signal view_changed(zoom_factor: float, center: Vector2)
signal pin_selected(contact: Dictionary)

var map_texture: Texture2D
var pin_font: Font
var pins: Array[Dictionary] = []
var zoom := 1.0
var center_uv := Vector2(0.5, 0.5)

var mouse_down := false
var pointer_start := Vector2.ZERO
var moved := false
var touches := {}

func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_force_pass_scroll_events = false
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	resized.connect(_constrain)

func map_rect() -> Rect2:
	var source := map_texture.get_size()
	var fit := minf(size.x / source.x, size.y / source.y)
	var dimensions := source * fit * zoom
	return Rect2(size * 0.5 - center_uv * dimensions, dimensions)

func change_zoom(factor: float, at: Vector2) -> void:
	var before := map_rect()
	if before.size.x <= 0 or before.size.y <= 0:
		return
	var anchor := (at - before.position) / before.size
	zoom = clampf(zoom * factor, 1.0, 8.0)
	center_uv = anchor + (size * 0.5 - at) / map_rect().size
	_update_view()

func fit_map() -> void:
	zoom = 1.0
	center_uv = Vector2(0.5, 0.5)
	_update_view()

func pan_by(delta: Vector2) -> void:
	var dimensions := map_rect().size
	if dimensions.x > 0 and dimensions.y > 0:
		center_uv -= delta / dimensions
		_update_view()

func _update_view() -> void:
	_constrain()
	view_changed.emit(zoom, center_uv)

func _constrain() -> void:
	if map_texture == null:
		return
	var dimensions := map_rect().size
	if dimensions.x > 0 and dimensions.y > 0:
		var limit := (size / (2.0 * dimensions)).min(Vector2(0.5, 0.5))
		center_uv = center_uv.clamp(limit, Vector2.ONE - limit)
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#140e09"))
	if map_texture == null:
		return
	var rect := map_rect()
	draw_texture_rect(map_texture, rect, false)
	for pin in pins:
		var point: Vector2 = rect.position + rect.size * pin.uv
		draw_circle(point + Vector2(0, 3), 17, Color("#180d08b0"))
		draw_circle(point, 16, Color("#f0cc76"))
		draw_circle(point, 13.5, Color("#643716"))
		draw_string(pin_font, point + Vector2(-3, 6), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("#fff1be"))

func _get_tooltip(at_position: Vector2) -> String:
	var pin := _pin_at(at_position)
	return pin.get("name", "")

func _pin_at(at: Vector2) -> Dictionary:
	var rect := map_rect()
	var nearest := {}
	var distance := 20.0
	for pin in pins:
		var point: Vector2 = rect.position + rect.size * pin.uv
		var next := at.distance_to(point)
		if next < distance:
			distance = next
			nearest = pin.contact
	return nearest

func _activate(at: Vector2) -> void:
	var pin := _pin_at(at)
	if not pin.is_empty():
		pin_selected.emit(pin)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					var tick := pow(1.18, maxf(event.factor, 1.0))
					change_zoom(tick if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / tick, event.position)
				accept_event()
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_MIDDLE:
				if event.pressed:
					mouse_down = true
					moved = false
					pointer_start = event.position
				else:
					if mouse_down and not moved and event.button_index == MOUSE_BUTTON_LEFT:
						_activate(event.position)
					mouse_down = false
				accept_event()
	elif event is InputEventMouseMotion and mouse_down:
		if not moved and event.position.distance_to(pointer_start) >= 5.0:
			moved = true
			pan_by(event.position - pointer_start)
		elif moved:
			pan_by(event.relative)
		accept_event()
	elif event is InputEventScreenTouch:
		if event.pressed:
			if touches.is_empty():
				pointer_start = event.position
				moved = false
			else:
				moved = true
			touches[event.index] = event.position
		elif touches.has(event.index):
			touches.erase(event.index)
			if touches.is_empty() and not moved and not event.canceled:
				_activate(event.position)
		accept_event()
	elif event is InputEventScreenDrag and touches.has(event.index):
		var previous: Vector2 = touches[event.index]
		touches[event.index] = event.position
		if touches.size() >= 2:
			var indexes := touches.keys()
			var other_index: int = indexes[1] if indexes[0] == event.index else indexes[0]
			var other: Vector2 = touches[other_index]
			var before := previous.distance_to(other)
			if before > 4.0:
				pan_by((event.position - previous) * 0.5)
				change_zoom(event.position.distance_to(other) / before, (event.position + other) * 0.5)
		elif not moved and event.position.distance_to(pointer_start) >= 7.0:
			moved = true
			pan_by(event.position - pointer_start)
		elif moved:
			pan_by(event.position - previous)
		accept_event()
	elif event is InputEventMagnifyGesture:
		change_zoom(event.factor, event.position)
		accept_event()
	elif event is InputEventPanGesture:
		pan_by(-event.delta * 30.0)
		accept_event()
