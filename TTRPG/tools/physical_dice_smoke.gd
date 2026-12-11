extends SceneTree

const Dice := preload("res://scripts/dice_tray.gd")
const Rules := preload("res://scripts/four_rules.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var hub := (load("res://hub.tscn") as PackedScene).instantiate()
	root.add_child(hub)
	var tray: Control = hub.dice_tray
	var rules := Rules.new()
	rules.throw_faces = tray.throw_faces
	var seen := {}
	for die: int in Rules.DICE:
		for face in range(1, die + 1):
			var labels := {}
			for offset in range(die):
				var label: int = tray.models.face_label(die, face, offset)
				labels[label] = true
				if die > 4 and label + tray.models.face_label(die, die + 1 - face, offset) != die + 1:
					fail("Opposite d%d faces no longer sum correctly" % die)
					return
			if labels.size() != die:
				fail("A physical d%d face does not map to all of its labels" % die)
				return
		var faces: Array = await tray.throw_faces(die, 6)
		seen[die] = faces
		for index in range(faces.size()):
			var body: RigidBody3D = tray.movers[index].die
			if faces[index] != tray.models.face_label(die, tray.models.upward_face(die, body.basis), tray.movers[index].label_offset):
				fail("d%d did not report the physical top face" % die)
				return
		if faces.min() < 1 or faces.max() > die or faces.size() != 6:
			fail("d%d returned an invalid result" % die)
			return
		var quaternion: Quaternion = tray.movers[0].die.quaternion
		await create_timer(0.10).timeout
		if tray.movers[0].die.quaternion.angle_to(quaternion) > 0.001:
			fail("d%d turned after its face was read" % die)
			return
	for mode: int in [0, 1, 2, 3, 4]:
		var result := await rules.check(2, mode, 10)
		var expected := Rules.kept_face(result.rolls, mode)
		if result.rolls.size() != Rules.mode_count(mode) or expected != result.raw or expected + 2 != result.total:
			fail("Incorrect die count or selection for " + Rules.ROLLS[mode])
			return
		for index in range(result.rolls.size()):
			var body: RigidBody3D = tray.movers[index].die
			if result.rolls[index] != tray.models.face_label(10, tray.models.upward_face(10, body.basis), tray.movers[index].label_offset):
				fail("Kept-face pool diverged from physical d10s")
				return
	print("Physical dice and all five roll modes verified ", seen)
	quit()

func fail(message: String) -> void:
	push_error(message)
	quit(1)
