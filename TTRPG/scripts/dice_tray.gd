extends Control

const Models := preload("res://scripts/dice_models.gd")
const CriticalBurst := preload("res://scripts/dice_critical_burst.gd")
const PAGE_SIZE := 6
const QUIET_SECONDS := 0.30
const MIN_ROLL_SECONDS := 0.85
const COCKED_SECONDS := 2.7

var models := Models.new()
var visual_random := RandomNumberGenerator.new()
var label_random := FourRules.new()
var ui: Control
var rolling := false
var shell := Color("#284eae")
var ink := Color("#ffd76d")
var finish := 1
var motion := true
var horde := false
var linger: Timer
var stage: Node3D
var camera: Camera3D
var viewport_ui: SubViewportContainer
var caption: Label
var readouts: ScrollContainer
var close_button: Button
var card: Control
var readout_anchor: Control
var world_width := 8.0
var movers: Array[Dictionary] = []

func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 40
	resized.connect(fit)

func show_preview() -> void:
	if rolling:
		return
	var summary := PackedStringArray()
	for i in range(0, Models.SIDES.size(), PAGE_SIZE):
		var sides: Array = Models.SIDES.slice(i, i + PAGE_SIZE)
		var values := await throw_batch(sides)
		for index in range(sides.size()):
			summary.append("d%d = %d" % [sides[index], values[index]])
	caption.text = "   •   ".join(summary)
	linger.start(5.0)

func throw_faces(sides: int, count: int) -> Array:
	var faces: Array = []
	for first in range(0, count, PAGE_SIZE):
		var batch: Array = []
		batch.resize(mini(PAGE_SIZE, count - first))
		batch.fill(sides)
		faces.append_array(await throw_batch(batch))
	return faces

func record(sides: int, faces: Array, result: Dictionary) -> void:
	if not is_instance_valid(caption) or not visible:
		return
	var numbers := PackedStringArray()
	for value: int in faces:
		numbers.append(str(value))
	var detail := "d%d  [%s]" % [sides, ", ".join(numbers)]
	if sides == 20 and result.has("raw") and result.raw in [1, 20]:
		detail = critical_label(result.raw) + "\n" + detail
	if result.has("raw") and faces.size() > 1:
		detail += "  kept %d" % result.raw
	if faces.size() > 1 or (result.has("raw") and result.raw != result.total):
		detail += "   Total %d" % result.total
	caption.text = detail
	readouts.scroll_vertical = 0
	linger.start(5.0)

func fit() -> void:
	if is_instance_valid(card):
		var pixels_per_unit := minf(95.0,minf(size.x/9.2,size.y/7.4))
		camera.size = size.y / maxf(.01,pixels_per_unit)
		world_width = size.x / maxf(.01,pixels_per_unit)
		var sheet = ui.panes.panel if ui.tab=="Party" and not ui.panes.detailed else null
		var factor = minf(1,size.x/450)
		var origin = Vector2((size.x-408*factor)/2,size.y-165*factor)
		if is_instance_valid(sheet) and sheet.is_inside_tree():
			var landscape = ui.panes.wide
			origin = sheet.get_global_transform_with_canvas()*Vector2(516 if landscape else 156,385 if landscape else 833)
			factor = sheet.scale.x
		card.custom_minimum_size = Vector2(408,112)
		readout_anchor.scale = Vector2.ONE*factor
		readout_anchor.position = origin
		readout_anchor.size = Vector2(408,112)

func summary(message: String) -> void:
	var prefix = str(ui.book.hero().get("name",""))+" · "
	var line := message.trim_prefix(prefix)
	caption.text = line.replace(" · ","\n") if line.count(" · ") == 1 else line
	readouts.scroll_vertical = 0
	linger.start(6)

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
	camera.position = Vector3(0, 9, 0)
	camera.rotation_degrees.x = -90.0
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
	readout_anchor = Control.new()
	readout_anchor.clip_contents = true
	readout_anchor.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(readout_anchor)
	readout_anchor.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	readout_anchor.grow_vertical = GROW_DIRECTION_BEGIN
	var panel: VBoxContainer = ui.wood(readout_anchor, 7)
	panel.add_theme_constant_override("separation", 3)
	card = panel.get_parent()
	var line = ui.row(panel,4)
	readouts = ScrollContainer.new()
	readouts.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	readouts.custom_minimum_size = Vector2(280,92)
	readouts.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(readouts)
	caption = ui.text(readouts, "", 16, ui.CREAM)
	caption.name = "DiceResults"
	caption.add_theme_font_size_override("font_size",21)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.size_flags_horizontal = SIZE_EXPAND_FILL
	close_button = ui.action(line, "×", dismiss)
	close_button.size_flags_vertical = SIZE_SHRINK_CENTER
	close_button.name = "ClearDice"
	close_button.accessibility_name = "Clear dice"
	close_button.custom_minimum_size = Vector2(56, 52)
	linger = Timer.new()
	linger.one_shot = true
	linger.timeout.connect(dismiss)
	add_child(linger)

func throw_batch(sides: Array) -> Array:
	if not sides.is_empty(): ui.sound_effects.play_effect("dice")
	if not is_instance_valid(card):
		build()
	var slide := not visible
	show()
	viewport_ui.modulate.a = 1.0
	fit()
	if slide and motion:
		card.position.y = 112
		create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).tween_property(card,"position:y",0,.25)
	rolling = true
	close_button.disabled = true
	linger.stop()
	caption.text = "Rolling…"
	for child in stage.get_children():
		stage.remove_child(child)
		child.queue_free()
	movers.clear()
	models.load_shapes()
	var body := models.material(shell, finish)
	var numbers := models.ink_material(ink)
	var d20_marks := models.ink_material(ink, Models.HORDE_D20 if horde else Models.ALLIANCE_D20)
	var shadow_material := StandardMaterial3D.new()
	shadow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_material.albedo_color = Color("#09060362")
	var shadow_mesh := CylinderMesh.new()
	shadow_mesh.top_radius = 0.60
	shadow_mesh.bottom_radius = 0.60
	shadow_mesh.height = 0.01
	shadow_mesh.radial_segments = 32
	var rows := ceili(float(sides.size()) / 3.0)
	for index in range(sides.size()):
		var die_sides: int = sides[index]
		var row_index := index / 3
		var columns := mini(3, sides.size() - row_index * 3)
		var spacing := 2.65
		var spot := Vector3((index % 3 - (columns - 1) * 0.5) * spacing, 0.0,
			(row_index - (rows - 1) * 0.5) * 2.65)
		var shadow := MeshInstance3D.new()
		shadow.mesh = shadow_mesh
		shadow.material_override = shadow_material
		stage.add_child(shadow)
		var shape: Dictionary = models.shapes[die_sides]
		var die := RigidBody3D.new()
		var hull := ConvexPolygonShape3D.new()
		var points := PackedVector3Array()
		for point: Vector3 in shape.points:
			points.append((point - shape.center) * shape.scale)
		hull.points = points
		var collision := CollisionShape3D.new()
		collision.shape = hull
		die.add_child(collision)
		# Each physical resting face gets each label with the same probability.
		# Draw independently of the launch and bind the labels before the first frame.
		var offset := label_random.uniform_face(die_sides) - 1
		die.add_child(models.die(die_sides, body, d20_marks if die_sides == 20 else numbers, offset))
		var surface := PhysicsMaterial.new()
		surface.bounce = 0.42
		surface.friction = 0.83
		die.physics_material_override = surface
		# Layer 1 is the floor. Layer 2 contains the other convex dice.
		die.collision_layer = 2
		die.collision_mask = 3
		die.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
		die.center_of_mass = Vector3.ZERO
		die.inertia = Vector3.ONE * 0.16
		die.linear_damp = 1.35
		die.angular_damp = 1.45
		die.gravity_scale = 1.8
		die.continuous_cd = true
		stage.add_child(die)
		launch(die, spot)
		var radius := 0.0
		for point in points: radius = maxf(radius,point.length())
		movers.append({"die": die, "shadow": shadow, "sides": die_sides, "spot": spot, "radius":radius+.035,
			"quiet": 0.0, "age": 0.0, "value": 0, "label_offset": offset})
	separate_dice()
	var values: Array = []
	while values.size() != movers.size():
		await get_tree().physics_frame
		step_roll(1.0 / Engine.physics_ticks_per_second)
		values.clear()
		for move: Dictionary in movers:
			if int(move.value) > 0:
				values.append(move.value)
	rolling = false
	close_button.disabled = false
	if not motion:
		viewport_ui.hide()
	linger.start(5.0)
	return values

func critical_label(value: int) -> String:
	return "Critical success · Natural 20" if value == 20 else "Critical failure · Natural 1"

func play_critical(index: int, value: int) -> void:
	await play_bursts({index:value},false)

func play_bursts(events: Dictionary, weapon := true) -> void:
	if not motion or not visible: return
	var bursts: Array = []
	var maximum := 0
	for index in events:
		if index < 0 or index >= movers.size(): continue
		var move := movers[index]
		var value: int = events[index]
		if (not weapon and move.sides != 20) or move.value != value: continue
		var burst := CriticalBurst.new()
		burst.mouse_filter = MOUSE_FILTER_IGNORE
		burst.camera = camera
		burst.die = move.die
		burst.fire = weapon and value != 1
		burst.failure = value == 1
		burst.horde = horde
		add_child(burst)
		move_child(burst, viewport_ui.get_index())
		bursts.append(burst)
		maximum = maxi(maximum,value)
	if bursts.is_empty(): return
	rolling = true
	close_button.disabled = true
	linger.stop()
	caption.text = "Critical hit · %d! Roll again"%maximum if weapon and maximum > 1 else critical_label(maximum)
	var sequence := create_tween()
	for burst in bursts:
		sequence.parallel().tween_method(burst.update_progress, 0.0, 1.0, 0.95)
	sequence.tween_interval(0.10)
	sequence.tween_property(viewport_ui, "modulate:a", 0.0, 0.34).set_trans(Tween.TRANS_SINE)
	await sequence.finished
	for burst in bursts: burst.queue_free()
	viewport_ui.hide()
	close_button.disabled = false
	rolling = false
	linger.start(5.0)

func launch(die: RigidBody3D, spot: Vector3) -> void:
	# A uniform starting orientation avoids favoring a face before the first bounce.
	var u := visual_random.randf()
	var a := visual_random.randf_range(0.0, TAU)
	var b := visual_random.randf_range(0.0, TAU)
	var first := sqrt(1.0 - u)
	var second := sqrt(u)
	var pose := Quaternion(first * sin(a), first * cos(a), second * sin(b), second * cos(b))
	var origin := spot + Vector3(-0.43, visual_random.randf_range(2.2, 2.95), -0.58)
	die.transform = Transform3D(Basis(pose), origin)
	var axis := Vector3(visual_random.randfn(), visual_random.randfn(), visual_random.randfn()).normalized()
	die.sleeping = false
	die.linear_velocity = Vector3(visual_random.randf_range(.8,2.6), -1.0,visual_random.randf_range(1.0,3.1))
	die.angular_velocity = axis * visual_random.randf_range(12.0, 22.0)

# Preserve the top-down silhouette even while a bouncing die is above a neighbour.
# Resolve only horizontal movement. Orientation and the upward face stay physical.
func _process(_delta: float) -> void:
	if rolling: separate_dice()

func separate_dice() -> void:
	for pass_index in range(20):
		var corrected := false
		for i in range(movers.size()):
			var a := movers[i]
			if a.value: continue
			var body: RigidBody3D = a.die
			var bounds := Vector3(world_width*.5-a.radius,0,camera.size*.5-a.radius)
			var pos := body.position
			for axis in [0,2]:
				if absf(pos[axis])>bounds[axis]:
					pos[axis] = signf(pos[axis])*bounds[axis]
					var speed := body.linear_velocity
					if speed[axis]*pos[axis]>0: speed[axis] *= -.5
					body.linear_velocity = speed
					body.position = pos
					corrected = true
			for j in range(movers.size()):
				if j==i: continue
				var b := movers[j]
				var other: RigidBody3D = b.die
				var diff := body.position-other.position
				diff.y = 0
				var gap := diff.length()
				var depth: float = a.radius+b.radius-gap
				if depth<=.0005: continue
				var normal := diff/gap if gap>.00001 else Vector3.RIGHT
				var share := 1.0 if b.value else .5
				var shift := normal*depth*share
				body.position += shift
				if not b.value: other.position -= shift
				var closing := (other.linear_velocity-body.linear_velocity).dot(normal)
				if closing>0:
					var bounce := normal*closing*1.45*share
					body.linear_velocity += bounce
					if not b.value: other.linear_velocity -= bounce
				corrected = true
		if not corrected: break

func step_roll(delta: float) -> void:
	separate_dice()
	var reduced_motion := not motion
	viewport_ui.visible = not reduced_motion
	for move: Dictionary in movers:
		var die: RigidBody3D = move.die
		var shadow: MeshInstance3D = move.shadow
		var lift := maxf(0.0, die.position.y - 0.65)
		shadow.position = Vector3(die.position.x + lift * 0.18, 0.0, die.position.z + lift * 0.08)
		shadow.scale = Vector3.ONE * (1.0 + lift * 0.16)
		if int(move.value) > 0:
			continue
		move.age += delta
		var quiet := die.linear_velocity.length_squared() < 0.0225 and die.angular_velocity.length_squared() < 0.1225
		move.quiet = float(move.quiet) + delta if quiet else 0.0
		if move.age >= MIN_ROLL_SECONDS and move.quiet >= QUIET_SECONDS:
			var value := models.face_label(int(move.sides), models.upward_face(int(move.sides), die.basis), move.label_offset)
			if value > 0:
				move.value = value
				die.sleeping = true
				die.freeze = true
				continue
		if die.position.y < -2.0:
			move.age = 0.0
			move.quiet = 0.0
			launch(die, move.spot)
		elif (move.age >= COCKED_SECONDS and (die.sleeping or move.quiet >= 0.55)) or move.age >= 5.0:
			# A cocked die gets a new bounce without changing its orientation.
			move.age = 0.0
			move.quiet = 0.0
			die.sleeping = false
			die.apply_central_impulse(Vector3.UP * 2.9)
			die.apply_torque_impulse(Vector3(visual_random.randfn(), visual_random.randfn(), visual_random.randfn()).normalized() * 1.7)

func dismiss() -> void:
	if rolling:
		return
	linger.stop()
	hide()

func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		dismiss()
