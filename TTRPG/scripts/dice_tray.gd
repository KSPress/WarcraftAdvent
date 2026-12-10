extends Control

const Models := preload("res://scripts/dice_models.gd")
const PAGE_SIZE := 6
const PHYSICS_TIME := 0.53
const SETTLE_TIME := 0.62

var models := Models.new()
var visual_random := RandomNumberGenerator.new()
var ui: Control
var incoming: Array[Dictionary] = []
var rolls: Array
var dice: Array[Vector2i] = []
var page := 0
var shell := Color("#284eae")
var ink := Color("#ffd76d")
var finish := 1
var motion := true
var animation: Tween
var linger: Timer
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
var readout_anchor: CenterContainer
var world_width := 8.0
var movers: Array[Dictionary] = []

func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 40
	resized.connect(fit)

func record(sides: int, faces: Array, result: Dictionary) -> void:
	incoming.append({"die": sides, "faces": faces.duplicate(), "result": result.duplicate()})
	if incoming.size() == 1:
		flush.call_deferred()

func flush() -> void:
	if incoming.is_empty():
		return
	var batch := incoming.duplicate()
	incoming.clear()
	open(batch)

func show_preview() -> void:
	var sample: Array[Dictionary] = []
	for sides: int in Models.SIDES:
		var value := visual_random.randi_range(1, sides)
		sample.append({"die": sides, "faces": [value], "result": {"total": value}})
	open(sample)

func open(batch: Array) -> void:
	rolls = batch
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

func fit() -> void:
	if is_instance_valid(card):
		card.custom_minimum_size.x = clampf(size.x - 22.0, 220.0, 570.0)
		var pixels_per_unit := clampf(size.x / 5.65, 40.0, 95.0)
		camera.size = maxf(1.0, size.y / pixels_per_unit)
		world_width = size.x / pixels_per_unit
		readout_anchor.offset_bottom = -32 if size.y < 530 else -89

func build() -> void:
	viewport_ui = SubViewportContainer.new()
	viewport_ui.name = "OnScreenDice"
	viewport_ui.stretch = true
	viewport_ui.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(viewport_ui)
	viewport_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.gui_disable_input = true
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	viewport_ui.add_child(viewport)
	stage = Node3D.new()
	viewport.add_child(stage)
	var floor_body := StaticBody3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(120, 0.2, 35)
	var floor_collider := CollisionShape3D.new()
	floor_collider.shape = floor_shape
	floor_body.position.y = -0.1
	floor_body.add_child(floor_collider)
	viewport.add_child(floor_body)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_CLEAR_COLOR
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
	readout_anchor = CenterContainer.new()
	readout_anchor.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(readout_anchor)
	readout_anchor.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	readout_anchor.grow_vertical = GROW_DIRECTION_BEGIN
	var panel: VBoxContainer = ui.wood(readout_anchor, 7)
	panel.add_theme_constant_override("separation", 3)
	card = panel.get_parent()
	readouts = ScrollContainer.new()
	readouts.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	readouts.custom_minimum_size.y = 39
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
	close_button = ui.action(controls, "×", dismiss)
	close_button.name = "ClearDice"
	close_button.accessibility_name = "Clear dice"
	close_button.custom_minimum_size = Vector2(36, 30)
	linger = Timer.new()
	linger.one_shot = true
	linger.timeout.connect(dismiss)
	add_child(linger)

func render_page(animated: bool) -> void:
	linger.stop()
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
	shadow_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_material.albedo_color = Color("#09060362")
	var shadow_mesh := CylinderMesh.new()
	shadow_mesh.top_radius = 0.60
	shadow_mesh.bottom_radius = 0.60
	shadow_mesh.height = 0.01
	shadow_mesh.radial_segments = 32
	var shown := dice.slice(page * PAGE_SIZE, (page + 1) * PAGE_SIZE)
	var rows := ceili(float(shown.size()) / 3.0)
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
		var shape: Dictionary = models.shapes[record.x]
		var pose: Quaternion = shape.poses[record.y - 1]
		var landing_spot := spot + Vector3.UP * models.rest_height(shape, pose)
		var die := RigidBody3D.new()
		die.freeze = not animated
		var hull := ConvexPolygonShape3D.new()
		var points := PackedVector3Array()
		for point: Vector3 in shape.points:
			points.append((point - shape.center) * shape.scale)
		hull.points = points
		var collision := CollisionShape3D.new()
		collision.shape = hull
		die.add_child(collision)
		die.add_child(models.die(record.x, body, numbers))
		var surface := PhysicsMaterial.new()
		surface.bounce = 0.48
		surface.friction = 0.78
		die.physics_material_override = surface
		die.linear_damp = 1.0
		die.angular_damp = 1.65
		die.gravity_scale = 1.8
		stage.add_child(die)
		if animated:
			var launch := Vector3(-world_width * 0.46 + 0.46 * (index % 3), 2.75 + row_index * 0.72, spot.z - 1.85)
			var travel := landing_spot - launch
			die.position = launch
			die.rotation = Vector3(visual_random.randf_range(-PI, PI), visual_random.randf_range(-PI, PI), visual_random.randf_range(-PI, PI))
			die.linear_velocity = Vector3(travel.x * 1.9, -2.4, travel.z * 1.6)
			die.angular_velocity = Vector3(visual_random.randf_range(9.0, 18.0), visual_random.randf_range(-12.0, 12.0), visual_random.randf_range(-18.0, -8.0))
		else:
			die.position = landing_spot
			die.quaternion = pose
		movers.append({"die": die, "shadow": shadow, "spot": landing_spot, "pose": pose, "sides": record.x})
	var pages := ceili(float(dice.size()) / PAGE_SIZE)
	navigation.text = "%d / %d" % [page + 1, pages]
	previous.visible = pages > 1
	next.visible = pages > 1
	navigation.visible = pages > 1
	previous.disabled = page == 0
	next.disabled = page + 1 >= pages
	if animated and not movers.is_empty():
		caption.text = "Rolling…"
		animation = create_tween()
		animation.tween_method(update_shadows, 0.0, 1.0, PHYSICS_TIME)
		animation.tween_callback(begin_settle)
		animation.tween_method(settle, 0.0, 1.0, SETTLE_TIME)
		animation.tween_callback(reveal)
	else:
		update_shadows(1.0)
		reveal()

func update_shadows(_progress: float) -> void:
	for move: Dictionary in movers:
		var die: RigidBody3D = move.die
		var shadow: MeshInstance3D = move.shadow
		var lift := maxf(0.0, die.position.y - float(move.spot.y))
		shadow.position = Vector3(die.position.x + lift * 0.18, 0.0, die.position.z + lift * 0.08)
		shadow.scale = Vector3.ONE * (1.0 + lift * 0.16)

func begin_settle() -> void:
	for move: Dictionary in movers:
		var die: RigidBody3D = move.die
		move.exit_spin = die.angular_velocity.limit_length(16.0)
		move.from_position = die.position
		move.from_pose = die.quaternion.normalized()
		die.freeze = true

func settle(progress: float) -> void:
	for move: Dictionary in movers:
		var die: RigidBody3D = move.die
		var fall := smoothstep(0.0, 1.0, progress)
		var steer := smoothstep(0.04, 0.84, progress)
		var spin: Vector3 = move.exit_spin
		var carried: Quaternion = move.from_pose
		if spin.length_squared() > 0.001:
			carried = Quaternion(spin.normalized(), spin.length() * progress * 0.28) * carried
		die.quaternion = carried.slerp(move.pose, steer)
		var position: Vector3 = move.from_position.lerp(move.spot, fall)
		var shape: Dictionary = models.shapes[move.sides]
		var floor := models.rest_height(shape, die.quaternion)
		position.y = maxf(position.y, floor) + 0.55 * sin(PI * progress)
		die.position = position
	update_shadows(progress)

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
	linger.start(9.0 if dice.size() > PAGE_SIZE else 4.5)

func change_page(direction: int) -> void:
	page += direction
	render_page(false)

func dismiss() -> void:
	if animation and animation.is_valid():
		animation.kill()
	linger.stop()
	hide()

func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		dismiss()
