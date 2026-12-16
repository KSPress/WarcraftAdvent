extends SceneTree
# Run with --fixed-fps 60 in a disposable profile.
var tray
var frames := 0
var overlaps := 0
var outside := 0
var invalid := 0

func _initialize():
	run.call_deferred()

func inspect_frame():
	if not tray.rolling: return
	frames += 1
	for i in range(tray.movers.size()):
		var a = tray.movers[i]
		var p = a.die.position
		if not p.is_finite() or not a.die.basis.is_finite(): invalid += 1
		if absf(p.x)+a.radius>tray.world_width*.5+.01 or absf(p.z)+a.radius>tray.camera.size*.5+.01: outside += 1
		for j in range(i):
			var b = tray.movers[j]
			var v = p-b.die.position
			v.y = 0
			if v.length()+.015 < a.radius+b.radius: overlaps += 1

func run():
	root.position = Vector2i(-10000,-10000)
	root.size = Vector2i(360,630)
	var hub = load("res://hub.tscn").instantiate()
	root.add_child(hub)
	tray = hub.dice_tray
	process_frame.connect(inspect_frame,CONNECT_DEFERRED)
	var total = 0
	for sides in [4,6,8,10,12,20]:
		var count = 400 if sides==20 else 320
		var bins = []
		bins.resize(sides)
		bins.fill(0)
		var sum = 0
		for first in range(0,count,6):
			if first%120==0:
				root.size = Vector2i(360,630) if first%240==0 else Vector2i(640,360)
				await process_frame
			var values = await tray.throw_faces(sides,mini(6,count-first))
			for i in range(values.size()):
				var m = tray.movers[i]
				if values[i]!=tray.models.face_label(sides,tray.models.upward_face(sides,m.die.basis),m.label_offset): invalid+=1
				bins[values[i]-1]+=1
				sum += values[i]
				total += 1
		print("d",sides," count ",count," mean ",float(sum)/count," expected ",(sides+1)*.5," bins ",bins)
	print("Total ",total," frames ",frames," overlapping ",overlaps," outside ",outside," invalid ",invalid)
	quit(int(overlaps+outside+invalid>0 or total!=2000))
