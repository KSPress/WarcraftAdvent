extends ColorRect

const WATERCOLOUR := preload("res://scripts/dice_watercolour.gdshader")
const ALLIANCE := [Color("#184cb6"), Color("#f5bf4f")]
const HORDE := [Color("#b5162c"), Color("#fffafa")]
const FAILURE := [Color("#07050b"), Color("#a857e0")]

var camera: Camera3D
var die: RigidBody3D
var fire := false
var failure := false
var horde := false

func _ready() -> void:
	var wash := ShaderMaterial.new()
	wash.shader = WATERCOLOUR
	var pigments := FAILURE if failure else (HORDE if horde else ALLIANCE)
	if fire: pigments = [Color("#ef370a"),Color("#ffcb32")]
	wash.set_shader_parameter("fire",fire)
	wash.set_shader_parameter("first_ink", pigments[0])
	wash.set_shader_parameter("second_ink", pigments[1])
	wash.set_shader_parameter("direction", 1.35 if failure else (-0.85 if horde else 0.36))
	material = wash
	update_progress(0.0)

func update_progress(value: float) -> void:
	var origin := camera.unproject_position(die.global_position)
	var unit := camera.unproject_position(die.global_position + Vector3.RIGHT).distance_to(origin)
	size = Vector2.ONE * unit * (7.8 if fire else 6.6)
	position = origin - size * 0.5
	(material as ShaderMaterial).set_shader_parameter("progress", value)
