extends SceneTree

const Rules := preload("res://scripts/four_rules.gd")
const Kit := preload("res://scripts/class_kit.gd")
const Models := preload("res://scripts/dice_models.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func verify(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		push_error(description)

func run() -> void:
	var rules := Rules.new()
	rules.random.seed = 201019
	for sides: int in Models.SIDES:
		var outcomes := PackedInt32Array()
		outcomes.resize(sides)
		for attempt in range(sides * 5000):
			outcomes[rules.uniform_face(sides) - 1] += 1
		for count in outcomes:
			verify(absi(count - 5000) < 300, "Uniform die frequency outside tolerance on d%d" % sides)
	var reference_rng := RandomNumberGenerator.new()
	reference_rng.seed = rules.random.seed
	reference_rng.state = rules.random.state
	var acceptance_limit := 0x80000001
	var rejected := 0
	for attempt in range(32):
		var reference := reference_rng.randi()
		while reference >= acceptance_limit:
			rejected += 1
			reference = reference_rng.randi()
		verify(rules.uniform_face(acceptance_limit) == reference + 1, "Incomplete random blocks must be rejected")
	verify(rejected > 0, "The deterministic sequence must exercise the rejection path")
	var calls: Array = []
	rules.rolled.connect(func(sides: int, faces: Array, result: Dictionary) -> void:
		calls.append([sides, faces.duplicate(), result.duplicate()]))
	var advantage := (await rules.check(3, 1))
	verify(calls[0][1] == advantage.rolls and advantage.raw == advantage.rolls.max() and advantage.total == advantage.raw + 3,
		"Advantage must show both dice and preserve the kept result")
	var disadvantage := (await rules.check(2, 2))
	verify(calls[1][1] == disadvantage.rolls and disadvantage.raw == disadvantage.rolls.min(),
		"Disadvantage must show both dice and preserve the lower result")
	var exploding := (await rules.dice_roll(4, 24, true))
	var faces: Array = calls[2][1]
	verify(calls[2][0] == 4 and faces.size() > 24 and faces.reduce(func(sum, face): return sum + face, 0) == exploding.total,
		"The displayed dice must include every explosion and match the damage total")

	root.size = Vector2i(456, 860)
	var hub = preload("res://hub.tscn").instantiate()
	root.add_child(hub)
	await process_frame
	await process_frame
	var book: Chronicle = hub.book
	(await book.create_hero("Alenna", "Alliance", book.origins.Alliance[0],
		book.origins.classes.filter(func(job: Array) -> bool: return job[0] == "Mage")[0],
		{"Strength": 0, "Intellect": 3, "Spirit": 1, "Agility": 0}, "9"))
	await process_frame
	var caster := book.hero()
	var tray = hub.dice_tray
	book.rules.throw_faces = tray.throw_faces
	book.rules.rolled.connect(tray.record)
	tray.motion = false
	await hub.tabletop.stat_roll(caster, "Intellect", "", 1)
	verify(tray.visible and tray.movers.size() == 2 and tray.movers[0].sides == 20 and tray.caption.text.contains("kept"),
		"A stat check must display two physical d20 results and the kept face")
	var viewport := tray.viewport_ui.get_child(0) as SubViewport
	verify(viewport.transparent_bg and viewport.gui_disable_input
		and tray.mouse_filter == Control.MOUSE_FILTER_IGNORE and tray.viewport_ui.mouse_filter == Control.MOUSE_FILTER_IGNORE
		and tray.linger.time_left > 0 and not tray.viewport_ui.visible,
		"Reduced motion must still report dice, leave the character pane usable, and clear automatically")
	tray.dismiss()
	book.add_companion("Test opponent", "Beast", caster.identity)
	var foe: Dictionary = book.party[1]
	foe.kind = "Enemy"
	var spell: Dictionary = book.class_kits.Mage.Shared.filter(func(entry: Dictionary) -> bool: return entry.id == "fireball")[0]
	await hub.finish_class_cast(caster, spell, [foe])
	verify(tray.visible and not tray.movers.is_empty() and book.roll_log.front().text.contains("Fireball"),
		"Spell attacks must report the physical dice used by the spell")
	tray.dismiss()

	await tray.show_preview()
	verify(tray.visible and tray.movers.size() == 6 and tray.models.shapes.size() == 6,
		"The preview must contain every provided 3D model")
	verify(tray.models.material(tray.shell, tray.finish).albedo_texture == Models.PATTERNS,
		"The original surface patterns must be visible beneath the color")
	for sides: int in Models.SIDES:
		var shape: Dictionary = tray.models.shapes.get(sides, {})
		verify(not shape.is_empty() and shape.poses.size() == sides and shape.markings != null,
			"Every face must be numbered and mapped on d%d" % sides)
		for pose: Quaternion in shape.get("poses", []):
			verify(pose.is_normalized(), "Dice face mappings must use normalized rotations")
	tray.dismiss()
	hub.go("Settings")
	hub.settings_page("Dice")
	await process_frame
	await process_frame
	verify(hub.find_children("*", "ColorPickerButton", true, false).size() == 2, "Settings must expose both custom colors")
	verify(tray.shell.to_html(false) == "284eae" and tray.ink.to_html(false) == "ffd76d", "Alliance defaults must be blue and gold")
	caster.faction = "Horde"
	hub.apply_dice_palette()
	verify(tray.shell.to_html(false) == "b22f41" and tray.ink.to_html(false) == "d3dce4", "Horde defaults must be red and steel")
	hub.change_dice_color(Color("#f43361"), true)
	hub.change_dice_color(Color("#2c1810"), false)
	tray.finish = 2
	hub.save_dice_preferences()
	tray.shell = Color.BLACK
	hub.load_dice_preferences()
	verify(hub.dice_palette == "Custom" and tray.shell.to_html(false) == "f43361" and tray.ink.to_html(false) == "2c1810"
		and tray.finish == 2 and not tray.motion,
		"Dice colors, finish, and animation preference must survive reload")
	if failures == 0:
		print("Verified dice distribution, advantage and disadvantage, explosions, spell and stat rolls, all six models, and saved dice preferences.")
	quit(1 if failures else 0)
