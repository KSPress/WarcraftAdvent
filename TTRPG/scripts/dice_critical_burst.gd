extends Control

const ALLIANCE := [Color("#428bff"), Color("#ffca50"), Color("#fff3b1")]
const HORDE := [Color("#e94231"), Color("#b7bfca"), Color("#ffdfd1")]
const FAILURE := [Color("#e52a31"), Color("#10090c"), Color("#ff6854")]

var camera: Camera3D
var die: RigidBody3D
var failure := false
var horde := false
var progress := 0.0

func update_progress(value: float) -> void:
	progress = value
	queue_redraw()

func _draw() -> void:
	if not is_instance_valid(die):
		return
	var origin := camera.unproject_position(die.global_position)
	var unit := camera.unproject_position(die.global_position + Vector3.RIGHT).distance_to(origin)
	var colors := FAILURE if failure else (HORDE if horde else ALLIANCE)
	var decay := 1.0 - smoothstep(0.35, 1.0, progress)
	var wave := 1.0 - pow(1.0 - progress, 2.5)
	for ring in range(3):
		var time := clampf(progress * 1.35 - ring * 0.15, 0.0, 1.0)
		var radius := unit * (0.68 + time * (1.74 if failure else 1.27))
		var opacity := sin(time * PI) * decay
		var color: Color = colors[ring]
		draw_arc(origin, radius, 0.0, TAU, 64, Color(color, opacity * 0.64), 2.5 + ring, true)
		draw_arc(origin, radius, 0.0, TAU, 64, Color(color, opacity * 0.11), 10.0 + ring * 3.0, true)
	for index in range(32):
		var delay := float(index % 6) * 0.028
		var time := clampf((progress - delay) / (1.0 - delay), 0.0, 1.0)
		if time <= 0.0:
			continue
		var strength := 0.68 + float((index * 13) % 17) / 22.0
		var heading := float(index) * TAU / 32.0 + sin(index * 7.13) * 0.10
		var direction := Vector2.from_angle(heading + sin(index * 2.7) * time * 0.30)
		var reach := unit * (0.49 + (1.0 - pow(1.0 - time, 2.8)) * 2.2 * strength)
		var head := origin + direction * reach
		var opacity := smoothstep(0.0, 0.14, time) * decay
		var color: Color = colors[index % colors.size()]
		if failure and index % 3 == 1:
			draw_circle(head, unit * (0.09 + time * 0.17) * strength, Color(color, opacity * 0.68), true, -1.0, true)
			continue
		var tail := head - direction * minf(reach - unit * 0.45, unit * (0.09 + strength * 0.28) * (1.0 - wave * 0.55))
		draw_line(tail, head, Color(color, opacity * 0.24), 6.0 * strength, true)
		draw_line(tail, head, Color(color, opacity), 2.3 * strength, true)
		draw_circle(head, 2.9 * strength, Color(color, opacity), true, -1.0, true)
