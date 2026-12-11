extends RefCounted

const SET := preload("res://assets/dice/dice_set.glb")
const PATTERNS := preload("res://assets/dice/dice_patterns.png")
const NUMBERS := preload("res://assets/dice/numbers.png")
const ALLIANCE_D20 := preload("res://assets/dice/d20_alliance.png")
const HORDE_D20 := preload("res://assets/dice/d20_horde.png")
const SIDES := [4, 6, 8, 10, 12, 20]

var shapes := {}

func load_shapes() -> void:
	if not shapes.is_empty():
		return
	var imported := SET.instantiate()
	for sides: int in SIDES:
		var body := imported.find_child("d%d_dice_0" % sides, true, false) as MeshInstance3D
		var outline := imported.find_child("d%d_outline_0" % sides, true, false) as MeshInstance3D
		if body == null:
			continue
		var arrays := body.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bounds := body.mesh.get_aabb()
		var faces := read_faces(points, arrays[Mesh.ARRAY_NORMAL])
		var center := bounds.get_center()
		var hull := points
		var markings := SurfaceTool.new()
		markings.begin(Mesh.PRIMITIVE_TRIANGLES)
		var poses: Array[Quaternion] = []
		poses.resize(sides)
		if sides == 4:
			var tips := number_tetrahedron(faces, points, markings, poses)
			center = Vector3.ZERO
			for tip in tips:
				center += tip
			center /= tips.size()
			hull = balanced_tetrahedron(tips, center)
		else:
			number_opposite_faces(faces, markings, poses)
		shapes[sides] = {
			"body": body.mesh, "outline": outline.mesh if outline else null,
			"markings": markings.commit(), "poses": poses, "points": hull,
			"center": center, "scale": 1.45 / maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z)),
		}
	imported.free()

func read_faces(points: PackedVector3Array, normals: PackedVector3Array) -> Array:
	var by_normal := {}
	for index in range(points.size()):
		var normal := normals[index].snapped(Vector3.ONE * 0.002)
		if not by_normal.has(normal):
			by_normal[normal] = {}
		by_normal[normal][points[index].snapped(Vector3.ONE * 0.0001)] = true
	var normals_sorted: Array = by_normal.keys()
	normals_sorted.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return a.x < b.x if a.x != b.x else (a.y < b.y if a.y != b.y else a.z < b.z))
	var faces: Array = []
	for normal: Vector3 in normals_sorted:
		var center := Vector3.ZERO
		var corners: Array = by_normal[normal].keys()
		for point: Vector3 in corners:
			center += point
		center /= corners.size()
		var radius := INF
		for point: Vector3 in corners:
			radius = minf(radius, center.distance_to(point))
		faces.append({"normal": normal.normalized(), "center": center, "radius": radius})
	return faces

func tangent(up: Vector3, normal: Vector3) -> Vector3:
	return (up - normal * up.dot(normal)).normalized()

func landing(normal: Vector3, up: Vector3, vertical: Vector3) -> Quaternion:
	var source := Basis(up.cross(normal).normalized(), up, normal)
	var target := Basis(Vector3.FORWARD.cross(vertical), Vector3.FORWARD, vertical)
	return (target * source.transposed()).orthonormalized().get_rotation_quaternion()

func number_opposite_faces(faces: Array, markings: SurfaceTool, poses: Array[Quaternion]) -> void:
	var remaining := faces.duplicate()
	for number in range(1, poses.size() / 2 + 1):
		var first: Dictionary = remaining.pop_front()
		var partner := 0
		for index in range(1, remaining.size()):
			if first.normal.dot(remaining[index].normal) < first.normal.dot(remaining[partner].normal):
				partner = index
		var opposite: Dictionary = remaining.pop_at(partner)
		for pair: Array in [[first, number], [opposite, poses.size() + 1 - number]]:
			var face: Dictionary = pair[0]
			var value: int = pair[1]
			var normal: Vector3 = face.normal
			var up := tangent(Vector3.UP if absf(normal.y) < 0.88 else Vector3.FORWARD, normal)
			quad(markings, value, face.center, normal, up, face.radius * 0.47)
			poses[value - 1] = landing(normal, up, Vector3.UP)

func number_tetrahedron(faces: Array, points: PackedVector3Array, markings: SurfaceTool, poses: Array[Quaternion]) -> Array[Vector3]:
	# The number at the uppermost tip is printed on all three faces meeting at that tip.
	var tips: Array[Vector3] = []
	for face: Dictionary in faces:
		var normal: Vector3 = face.normal
		var tip := points[0]
		for point: Vector3 in points:
			if point.dot(normal) < tip.dot(normal):
				tip = point
		tips.append(tip)
	for index in range(faces.size()):
		var face: Dictionary = faces[index]
		var normal: Vector3 = face.normal
		var center: Vector3 = face.center
		var next_tip := tips[(index + 1) % tips.size()]
		poses[index] = landing(normal, tangent(next_tip - center, normal), Vector3.DOWN)
		for tip_index in range(tips.size()):
			if tip_index == index:
				continue
			var toward := tips[tip_index] - center
			var in_plane := toward - normal * toward.dot(normal)
			quad(markings, tip_index + 1, center + in_plane * 0.44, normal, in_plane.normalized(), 0.245)
	return tips

func balanced_tetrahedron(tips: Array[Vector3], center: Vector3) -> PackedVector3Array:
	# Model seams leave extra contact vertices. Use its four tip directions to fit a regular hull.
	var x := (tips[0] - tips[3]).normalized()
	var z := (tips[0] + tips[3] - tips[1] - tips[2]).normalized()
	var y := z.cross(x).normalized()
	z = x.cross(y)
	if y.dot(tips[1] - tips[2]) < 0.0:
		y = -y
	var radius := 0.0
	for tip in tips:
		radius += tip.distance_to(center) / 4.0
	var half_edge := radius * sqrt(2.0 / 3.0)
	var half_gap := z * (radius / sqrt(3.0))
	return PackedVector3Array([
		center + half_gap + x * half_edge, center + half_gap - x * half_edge,
		center - half_gap + y * half_edge, center - half_gap - y * half_edge,
	])

func quad(markings: SurfaceTool, number: int, center: Vector3, normal: Vector3, up: Vector3, half_size: float) -> void:
	var right := up.cross(normal) * half_size
	var upper := up * half_size
	center += normal * 0.009
	var corners := [center - right + upper, center + right + upper, center - right - upper, center + right - upper]
	var index := number - 1
	var uv_origin := Vector2(index % 8, int(index / 8.0)) / Vector2(8, 4)
	var uv_step := Vector2(1.0 / 8.0, 1.0 / 4.0)
	for corner: int in [0, 1, 2, 1, 3, 2]:
		markings.set_normal(normal)
		markings.set_uv(uv_origin + Vector2(corner % 2, int(corner / 2.0)) * uv_step)
		markings.add_vertex(corners[corner])

func material(shell: Color, finish: int) -> StandardMaterial3D:
	var surface := StandardMaterial3D.new()
	surface.albedo_color = shell
	surface.albedo_texture = PATTERNS
	surface.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	surface.metallic = [0.0, 0.08, 0.23][finish]
	surface.roughness = [0.93, 0.48, 0.22][finish]
	return surface

func ink_material(ink: Color, atlas: Texture2D = NUMBERS) -> StandardMaterial3D:
	var surface := StandardMaterial3D.new()
	surface.albedo_color = ink
	surface.albedo_texture = atlas
	surface.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	surface.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	surface.alpha_scissor_threshold = 0.38
	surface.cull_mode = BaseMaterial3D.CULL_BACK
	return surface

static func face_label(sides: int, face: int, offset: int) -> int:
	if face == 0:
		return 0
	if sides == 4:
		return posmod(face - 1 + offset, sides) + 1
	# Shift opposite pairs together so the two sides still sum to sides + 1.
	var lower := mini(face, sides + 1 - face)
	var shifted := posmod(lower - 1 + offset, sides / 2) + 1
	var upper := (face > sides / 2) != (offset >= sides / 2)
	return sides + 1 - shifted if upper else shifted

func shifted_markings(sides: int, offset: int) -> ArrayMesh:
	var original: ArrayMesh = shapes[sides].markings
	if offset == 0:
		return original
	var arrays := original.surface_get_arrays(0)
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var grid := Vector2(8.0, 4.0)
	for start in range(0, uv.size(), 6):
		var cell := Vector2i(uv[start] * grid)
		var label := face_label(sides, cell.y * 8 + cell.x + 1, offset) - 1
		var shift := (Vector2(label % 8, label / 8) - Vector2(cell)) / grid
		for vertex in range(start, start + 6):
			uv[vertex] += shift
	arrays[Mesh.ARRAY_TEX_UV] = uv
	var shifted := ArrayMesh.new()
	shifted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return shifted

func die(sides: int, shell: Material, ink: Material, offset: int = 0) -> Node3D:
	var shape: Dictionary = shapes[sides]
	var pivot := Node3D.new()
	var colored := MeshInstance3D.new()
	colored.mesh = shape.body
	colored.material_override = shell
	pivot.add_child(colored)
	var number_layer := MeshInstance3D.new()
	number_layer.mesh = shifted_markings(sides, offset)
	number_layer.material_override = ink
	pivot.add_child(number_layer)
	if shape.outline:
		var edge := MeshInstance3D.new()
		edge.mesh = shape.outline
		pivot.add_child(edge)
	for piece: Node3D in pivot.get_children():
		piece.position = -shape.center * shape.scale
		piece.scale = Vector3.ONE * shape.scale
	return pivot

func rest_height(shape: Dictionary, pose: Quaternion) -> float:
	var lowest := INF
	for point: Vector3 in shape.points:
		lowest = minf(lowest, (pose * (point - shape.center)).y)
	return -lowest * shape.scale

func upward_face(sides: int, basis: Basis) -> int:
	var vertical := Vector3.DOWN if sides == 4 else Vector3.UP
	var best_alignment := 0.97
	var value := 0
	var poses: Array = shapes[sides].poses
	for index in range(poses.size()):
		var pose: Quaternion = poses[index]
		var alignment := (basis * (pose.inverse() * vertical)).dot(vertical)
		if alignment > best_alignment:
			best_alignment = alignment
			value = index + 1
	return value
