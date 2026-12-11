extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var hub := (load("res://hub.tscn") as PackedScene).instantiate()
	root.add_child(hub)
	var tray: Control = hub.dice_tray
	var models: RefCounted = tray.models
	var skull_cell := Rect2i(0, 0, 64, 64)
	var crest_cell := Rect2i(192, 128, 64, 64)
	var numbers: Image = models.NUMBERS.get_image()
	var alliance: Image = models.ALLIANCE_D20.get_image()
	var horde: Image = models.HORDE_D20.get_image()
	if not require(alliance.get_region(skull_cell).get_data() == horde.get_region(skull_cell).get_data(), "The factions must use the same skull"):
		return
	if not require(alliance.get_region(crest_cell).get_data() != horde.get_region(crest_cell).get_data(), "The factions must have distinct crests"):
		return
	for face in range(2, 20):
		var cell := Rect2i((face - 1) % 8 * 64, (face - 1) / 8 * 64, 64, 64)
		var original := numbers.get_region(cell).get_data()
		if not require(alliance.get_region(cell).get_data() == original and horde.get_region(cell).get_data() == original, "A regular face changed"):
			return
	var rules := FourRules.new()
	var sequence := []
	var rolled_pool := [20, 7, 1]
	rules.throw_faces = func(_sides: int, _count: int) -> Array: return rolled_pool
	rules.play_d20_critical = func(index: int, value: int) -> void:
		sequence.append([index, value])
		await process_frame
		sequence.append("animation ended")
	rules.rolled.connect(func(_sides: int, _faces: Array, _result: Dictionary) -> void: sequence.append("recorded"))
	var success := await rules.check(-3, 3)
	if not require(success.raw == 20 and success.total == 17 and sequence == [[0, 20], "animation ended", "recorded"], "Natural 20 was not shown before recording"):
		return
	sequence.clear()
	var failure := await rules.check(8, 4)
	if not require(failure.raw == 1 and failure.total == 9 and sequence == [[2, 1], "animation ended", "recorded"], "Natural 1 was not shown before recording"):
		return
	sequence.clear()
	rolled_pool.assign([1, 7])
	await rules.check(0, 1)
	if not require(sequence == ["recorded"], "An ignored 1 triggered a burst"):
		return
	sequence.clear()
	rolled_pool.assign([1, 7])
	await rules.check(0, 2, 8)
	if not require(sequence == ["recorded"], "A non-d20 triggered a burst"):
		return
	tray.horde = true
	await tray.throw_faces(20, 1)
	var move: Dictionary = tray.movers[0]
	var body: RigidBody3D = move.die
	var pose := body.quaternion
	if not require(body.get_child(1).get_child(1).material_override.albedo_texture == models.HORDE_D20, "A Horde roll did not use the Horde crest"):
		return
	# Use a staged value to exercise the effect independently of random results.
	move.value = 1
	await tray.play_critical(0, 1)
	if not require(not tray.viewport_ui.visible and not tray.rolling and body.quaternion.angle_to(pose) < 0.001, "The animation did not fade cleanly or altered the resting pose"):
		return
	tray.motion = false
	await tray.play_critical(0, 1)
	if not require(not tray.rolling, "Reduced motion played the critical animation"):
		return
	print("Faction crest and skull faces, kept results, fade, and recording order verified.")
	quit()

func require(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
		quit(1)
	return condition
