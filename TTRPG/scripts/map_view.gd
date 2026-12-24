extends Control

signal view_changed(zoom_factor: float, center: Vector2)
signal group_selected(contacts: Array)
signal pin_selected(contact: Dictionary)
signal destination_selected(id: String)

var map_texture: Texture2D
var pin_font: Font
var survey := false
var pins: Array[Dictionary] = []
var destinations: Array[Dictionary] = []
var zoom := 1.0
var center_uv := Vector2(0.5, 0.5)

var mouse_down := false
var pointer_start := Vector2.ZERO
var moved := false
var touches := {}
var focused_destination := -1

func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_force_pass_scroll_events = false
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	if not destinations.is_empty():
		focus_mode = Control.FOCUS_ALL
		accessibility_name = "Map destinations"
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)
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
	zoom = clampf(zoom * factor, 1.0, 8.0 if not destinations.is_empty() and not destinations[0].has('starter') else 40.0)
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
	if survey:
		draw_rect(rect,Color("#735332"))
		for i in range(11):
			var uv := float(i)/10
			var x := rect.position.x+rect.size.x*uv
			var y := rect.position.y+rect.size.y*uv
			draw_line(Vector2(x,rect.position.y),Vector2(x,rect.end.y),Color("#debb794d"))
			draw_line(Vector2(rect.position.x,y),Vector2(rect.end.x,y),Color("#debb794d"))
			if i>0 and i<10:
				draw_string(pin_font,Vector2(x+2,maxf(16,rect.position.y+16)),str(i*10),HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color.WHEAT)
				draw_string(pin_font,Vector2(maxf(2,rect.position.x+2),y-2),str(i*10),HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color.WHEAT)
		draw_string(pin_font,Vector2(8,size.y-10),"Local survey  ·  N ↑",HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color.WHEAT)
	else:
		draw_texture_rect(map_texture, rect, false)
	for index in range(destinations.size()):
		var target: Dictionary = destinations[index]
		var point: Vector2 = rect.position + rect.size * target.uv
		if target.has("starter"): continue
		var emphasized: bool = target.get("marked", false) or (has_focus() and index == focused_destination)
		draw_circle(point, 8 if emphasized else 6, Color("#291a16"))
		draw_circle(point, 5 if emphasized else 3.5, Color("#fff0a5" if emphasized else "#d4ad72"))
		if not target.has("area") and (zoom >= 1.8 or (has_focus() and index == focused_destination)):
			draw_string_outline(pin_font, point + Vector2(9, 4), target.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color("#27180e"))
			draw_string(pin_font, point + Vector2(9, 4), target.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#fff1c7"))
	draw_pins()
	for target in destinations:
		if not target.has("starter"): continue
		var point: Vector2 = rect.position + rect.size * target.uv
		draw_circle(point,20,Color("#26130e"),true,-1,true)
		draw_arc(point,18,0,TAU,36,Color("#ffc967"),3,true)
		badge_text(point,"+",29,Color("#ffdf80"))
		badge_text(point+Vector2(0,-32),target.name,20,Color("#fff1c7"))

func marker_radius() -> float:
	return minf(34.0, 14.0 * pow(zoom,0.38))

func groups_at_view() -> Array:
	var groups := []
	var rect := map_rect()
	var spacing := marker_radius() * 2.1
	var cells := {}
	for pin in pins:
		var point: Vector2 = rect.position + rect.size * pin.uv
		if not Rect2(Vector2.ZERO,size).has_point(point): continue
		# The starter link owns the center of the settlement at low zoom.
		if not destinations.is_empty() and destinations[0].has("starter"):
			var center: Vector2 = rect.position + rect.size * destinations[0].uv
			if point.distance_to(center)<20+marker_radius(): continue
		var cell := Vector2i((point/spacing).floor())
		var match_index := -1
		for dx in range(-1,2):
			for dy in range(-1,2):
				for index in cells.get(cell+Vector2i(dx,dy),[]):
					if point.distance_to(groups[index].point) < spacing:
						match_index = index
						break
				if match_index >= 0: break
			if match_index >= 0: break
		if match_index < 0:
			if not cells.has(cell): cells[cell] = []
			cells[cell].append(groups.size())
			groups.append({"point":point,"pin":pin,"people":[pin.contact]})
		else:
			var group: Dictionary = groups[match_index]
			if not pin.contact in group.people: group.people.append(pin.contact)
	return groups

func draw_pins() -> void:
	var r := marker_radius()
	for group in groups_at_view():
		var point: Vector2 = group.point
		var pin: Dictionary = group.pin
		var marker: String = pin.marker
		var dot: bool = pin.group=="Other NPCs" and group.people.size()==1
		var radius := r*.48 if dot else r
		draw_circle(point+Vector2(0,1),radius+1.8,Color("#1c110ceb"),true,-1,true)
		draw_circle(point,radius,Color("#f7cd7a"),true,-1,true)
		if dot: continue
		draw_circle(point,r-1.3,Color("#211715"),true,-1,true)
		if pin.group != "Quests" and pin.icon:
			var width := r*1.85 if pin.group=="Class trainers" else r*1.32
			var dim: Vector2 = pin.icon.get_size()
			dim *= width / maxf(dim.x,dim.y)
			draw_texture_rect(pin.icon,Rect2(point-dim/2,dim),false)
		if marker!="":
			var main: bool = pin.group=="Quests"
			var pos := point if main else point+Vector2(-.72,-.55)*r
			var font_size := int(r*(1.72 if main else 1.24))
			var glyph := "?" if marker in ["?","silver"] else "!"
			var color := Color("#c3c8d3") if marker in ["silver","locked"] else Color("#ffdf29")
			badge_text(pos,glyph,font_size,color)
		if group.people.size()>1:
			var pos := point + Vector2(.74,.61)*r
			var number := str(group.people.size())
			draw_circle(pos,maxf(6,r*.57) + (2 if number.length()>1 else 0),Color("#31170b"),true,-1,true)
			badge_text(pos,number,maxi(15,int(r*.88)),Color.WHITE)

func badge_text(point: Vector2, glyph: String, height: int, color: Color) -> void:
	var pos := point + Vector2(-.5*pin_font.get_string_size(glyph,HORIZONTAL_ALIGNMENT_LEFT,-1,height).x,.32*height)
	draw_string_outline(pin_font,pos,glyph,HORIZONTAL_ALIGNMENT_LEFT,-1,height,3,Color("#160900"))
	draw_string(pin_font,pos,glyph,HORIZONTAL_ALIGNMENT_LEFT,-1,height,color)

func group_at(at: Vector2) -> Array:
	var people := []
	var distance := maxf(15,marker_radius()*1.35)
	for group in groups_at_view():
		var next := at.distance_to(group.point)
		if next < distance:
			distance = next
			people = group.people
	return people

func _get_tooltip(at_position: Vector2) -> String:
	var target := _destination_at(at_position)
	if not target.is_empty(): return target.name
	var people := group_at(at_position)
	var lines := PackedStringArray()
	for npc in people.slice(0,5):
		lines.append(npc.name+" · "+npc.get("vendor_type",npc.role))
	if people.size()>5: lines.append("+%d more" % (people.size()-5))
	return "\n".join(lines)

func _activate(at: Vector2) -> void:
	var target := _destination_at(at)
	if not target.is_empty():
		destination_selected.emit(target.id)
		return
	var people := group_at(at)
	if people.size()==1: pin_selected.emit(people[0])
	elif people.size()>1: group_selected.emit(people)

func _destination_at(at: Vector2) -> Dictionary:
	var rect := map_rect()
	var best := maxf(24.0, (rect.size.x + rect.size.y) * 0.029)
	var nearest := {}
	var uv := (at - rect.position) / rect.size
	for target: Dictionary in destinations:
		if target.has("area"):
			if target.area.has_point(uv):
				return target
			continue
		var distance := at.distance_to(rect.position + rect.size * target.uv)
		if target.has("starter"):
			var label_center: Vector2 = rect.position + rect.size * target.uv + Vector2(0,-32)
			var label_size := pin_font.get_string_size(target.name,HORIZONTAL_ALIGNMENT_LEFT,-1,20)
			if distance<=24 or Rect2(label_center-label_size/2,label_size).has_point(at): return target
			continue
		if distance < best:
			nearest = target
			best = distance
	return nearest

func _gui_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not destinations.is_empty():
		if event.is_action_pressed("ui_right") or event.is_action_pressed("ui_left"):
			focused_destination = posmod(focused_destination + (1 if event.is_action_pressed("ui_right") else -1), destinations.size())
			accessibility_name = destinations[focused_destination].name
			queue_redraw()
			accept_event()
		elif event.is_action_pressed("ui_accept") and focused_destination >= 0:
			destination_selected.emit(destinations[focused_destination].id)
			accept_event()
		return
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
