extends Control

const Models := preload("res://scripts/dice_models.gd")
const PAGE_SIZE := 6
const DURATION := 0.95

var models := Models.new()
var visual_random := RandomNumberGenerator.new()
var ui: Control
var incoming: Array[Dictionary] = []
var queue: Array[Array] = []
var rolls: Array
var dice: Array[Vector2i] = []
var page := 0
var shell := Color("#284eae")
var ink := Color("#ffd76d")
var finish := 1
var motion := true
var preview := false
var animation: Tween
var stage: Node3D
var camera: Camera3D
var viewport_ui: SubViewportContainer
var caption: Label
var readouts: ScrollContainer
var navigation: Label
var previous: Button
var next: Button
var close_button: Button
var card: Control
var movers: Array[Dictionary] = []

func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	mouse_force_pass_scroll_events = false
	z_index = 40
	resized.connect(fit)

func record(sides: int, faces: Array, result: Dictionary) -> void:
	incoming.append({"die": sides, "faces": faces.duplicate(), "result": result.duplicate()})
	if incoming.size() == 1:
		flush.call_deferred()

func flush() -> void:
	if incoming.is_empty():
		return
	queue.append(incoming.duplicate())
	incoming.clear()
	if not visible or preview:
		open(queue.pop_front())

func show_preview() -> void:
	var sample: Array[Dictionary] = []
	for sides: int in Models.SIDES:
		var value := visual_random.randi_range(1, sides)
		sample.append({"die": sides, "faces": [value], "result": {"total": value}})
	open(sample, true)

func open(batch: Array, is_preview: bool = false) -> void:
	rolls = batch
	preview = is_preview
	dice.clear()
	for throw: Dictionary in rolls:
		for value: int in throw.faces:
			dice.append(Vector2i(throw.die, value))
	page = 0
	if not is_instance_valid(card):
		build()
	show()
	fit()
	render_page(motion)
	close_button.grab_focus()

func fit() -> void:
	if is_instance_valid(card):
		card.custom_minimum_size.x = clampf(size.x - 22.0, 220.0, 624.0)
		viewport_ui.custom_minimum_size.y = clampf(size.y - 185.0, 110.0, 246.0)

func build() -> void:
	var veil := ColorRect.new()
	veil.color = Color("#080604b8")
	veil.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = MOUSE_FILTER_IGNORE
	var panel: VBoxContainer = ui.wood(center, 12)
	card = panel.get_parent()
	ui.corner_trim(card)
	ui.text(panel, "Dice tray", 29, ui.GOLD, true)
	viewport_ui = SubViewportContainer.new()
	viewport_ui.custom_minimum_size = Vector2(0, 220)
	viewport_ui.stretch = true
	viewport_ui.mouse_filter = MOUSE_FILTER_IGNORE
	panel.add_child(viewport_ui)
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	viewport_ui.add_child(viewport)
	stage = Node3D.new()
	viewport.add_child(stage)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color("#142722")
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("#ddd7ce")
	world.environment.ambient_light_energy = 0.67
	viewport.add_child(world)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.position = Vector3(0, 8, 3.7)
	camera.rotation_degrees.x = -65.2
	viewport.add_child(camera)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-56, -34, 0)
	light.light_color = Color("#fff0d0")
	light.light_energy = 1.05
	viewport.add_child(light)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-35, 145, 0)
	rim.light_color = Color("#a6cbff")
	rim.light_energy = 0.43
	viewport.add_child(rim)
	readouts = ScrollContainer.new()
	readouts.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	readouts.custom_minimum_size.y = 60
	panel.add_child(readouts)
	caption = ui.text(readouts, "", 16, ui.CREAM)
	caption.name = "DiceResults"
	caption.size_flags_horizontal = SIZE_EXPAND_FILL
	var controls: HBoxContainer = ui.row(panel, 6)
	previous = ui.action(controls, "‹", change_page.bind(-1))
	previous.accessibility_name = "Previous dice"
	navigation = ui.text(controls, "", 15, ui.SOFT)
	navigation.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	next = ui.action(controls, "›", change_page.bind(1))
	next.accessibility_name = "Next dice"
	var spacer := Control.new()
	spacer.size_flags_horizontal = SIZE_EXPAND_FILL
	controls.add_child(spacer)
	close_button = ui.action(controls, "Done", dismiss, true)
	close_button.name = "CloseDiceTray"

func render_page(animated: bool) -> void:
	if animation and animation.is_valid():
		animation.kill()
	for child in stage.get_children():
		stage.remove_child(child)
		child.queue_free()
	movers.clear()
	models.load_shapes()
	var body := models.material(shell, finish)
	var numbers := models.ink_material(ink)
	var shadow_material := StandardMaterial3D.new()
	shadow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow_material.albedo_color = Color("#0d1b17")
	var shadow_mesh := CylinderMesh.new()
	shadow_mesh.top_radius = 0.60
	shadow_mesh.bottom_radius = 0.60
	shadow_mesh.height = 0.01
	shadow_mesh.radial_segments = 32
	var shown := dice.slice(page * PAGE_SIZE, (page + 1) * PAGE_SIZE)
	var rows := ceili(float(shown.size()) / 3.0)
	camera.size = 4.3 if rows == 2 else 3.05
	for index in range(shown.size()):
		var record: Vector2i = shown[index]
		var row_index := floori(index / 3.0)
		var columns := mini(3, shown.size() - row_index * 3)
		var spot := Vector3((index % 3 - (columns - 1) * 0.5) * 1.66, 0.0,
			(row_index - (rows - 1) * 0.5) * 1.83)
		if not models.shapes.has(record.x):
			var readout := Label3D.new()
			readout.text = "%d\nd%d" % [record.y, record.x]
			readout.font_size = 56
			readout.pixel_size = 0.011
			readout.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			readout.modulate = ink
			readout.position = spot + Vector3.UP * 0.65
			stage.add_child(readout)
			continue
		var shadow := MeshInstance3D.new()
		shadow.mesh = shadow_mesh
		shadow.material_override = shadow_material
		shadow.position = spot
		stage.add_child(shadow)
		var die := models.die(record.x, body, numbers)
		stage.add_child(die)
		var shape: Dictionary = models.shapes[record.x]
		var pose: Quaternion = shape.poses[record.y - 1]
		var landing_spot := spot + Vector3.UP * models.rest_height(shape, pose)
		var axis := Vector3(visual_random.randf_range(0.5, 1.0), visual_random.randf_range(-0.8, 0.8), visual_random.randf_range(0.35, 1.0))
		movers.append({"die": die, "spot": landing_spot, "pose": pose, "axis": axis.normalized(),
			"spin": visual_random.randf_range(2.0, 3.5) * TAU, "delay": 0.024 * index})
	var pages := ceili(float(dice.size()) / PAGE_SIZE)
	navigation.text = "%d / %d" % [page + 1, pages]
	previous.visible = pages > 1
	next.visible = pages > 1
	navigation.visible = pages > 1
	previous.disabled = page == 0
	next.disabled = page + 1 >= pages
	if animated and not movers.is_empty():
		caption.text = "Rolling…"
		advance(0.0)
		animation = create_tween()
		animation.tween_method(advance, 0.0, 1.0, DURATION)
		animation.tween_callback(reveal)
	else:
		advance(1.0)
		reveal()

func advance(time: float) -> void:
	for move: Dictionary in movers:
		var t := clampf(remap(time, move.delay, 1.0, 0.0, 1.0), 0.0, 1.0)
		var remaining := 1.0 - t
		var drift := remaining * remaining
		var bounce := absf(sin(TAU * t * 1.75)) * remaining * 1.15
		var die: Node3D = move.die
		die.position = move.spot + Vector3(-1.05 * drift, bounce + drift * 0.45, -0.72 * drift)
		die.quaternion = move.pose * Quaternion(move.axis, move.spin * drift)

func reveal() -> void:
	var summary := PackedStringArray()
	for throw: Dictionary in rolls:
		var numbers := PackedStringArray()
		for value: int in throw.faces:
			numbers.append(str(value))
		var result: Dictionary = throw.result
		var detail := "d%d  [%s]" % [throw.die, ", ".join(numbers)]
		if result.has("raw") and throw.faces.size() > 1:
			detail += "  kept %d" % result.raw
		if throw.faces.size() > 1 or (result.has("raw") and result.raw != result.total):
			detail += "  →  %d" % result.total
		summary.append(detail)
	caption.text = "     •     ".join(summary)
	readouts.scroll_vertical = 0

func change_page(direction: int) -> void:
	page += direction
	render_page(false)

func dismiss() -> void:
	if animation and animation.is_valid():
		animation.kill()
	if not queue.is_empty():
		open(queue.pop_front())
	else:
		hide()

func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		dismiss()
		get_viewport().set_input_as_handled()
