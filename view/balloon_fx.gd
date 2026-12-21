extends Node3D
## Les ballons éclatent un à un pendant le vol. Le rouge central annonce la chute.

const Run := preload("res://arcade/run.gd")
const LATEX := preload("res://view/balloon.gdshader")
const CENTERS := [
	Vector3(0.0, 2.57, -0.55),
	Vector3(-0.96, 2.29, -0.35), Vector3(0.99, 2.22, -0.40),
	Vector3(-1.59, 1.61, 0.48), Vector3(1.57, 1.54, 0.48),
	Vector3(-0.53, 1.74, 0.73), Vector3(0.55, 1.57, 0.80),
]
const COLORS := [
	Color("#ff3047"), Color("#ffcf24"), Color("#27cbff"), Color("#9262ff"),
	Color("#ff832d"), Color("#12de99"), Color("#ff5ab5"),
]
const FRAGMENTS := 8
const INFLATION_SECONDS := 0.21
const BURST_SECONDS := 0.36

var _balloons: MultiMesh
var _strings: MultiMesh
var _fragments: MultiMesh


func _ready() -> void:
	hide()
	var latex := ShaderMaterial.new()
	latex.shader = LATEX
	_balloons = _batch(_balloon_mesh(), latex, CENTERS.size())
	var thread := CylinderMesh.new()
	thread.radial_segments = 5
	thread.height = 1.0
	thread.top_radius = 0.018
	thread.bottom_radius = 0.018
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_strings = _batch(thread, paint, CENTERS.size())
	_fragments = _batch(BoxMesh.new(), paint, CENTERS.size() * FRAGMENTS)
	for i in CENTERS.size():
		_balloons.set_instance_color(i, COLORS[i])
		_strings.set_instance_color(i, Color("#fff1cc"))


func _batch(mesh: Mesh, paint: Material, count: int) -> MultiMesh:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = mesh
	batch.instance_count = count
	var node := MultiMeshInstance3D.new()
	node.multimesh = batch
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return batch


static func _balloon_mesh() -> ArrayMesh:
	var sphere := SphereMesh.new()
	sphere.height = 1.18
	sphere.radial_segments = 20
	sphere.rings = 12
	var knot := CylinderMesh.new()
	knot.radial_segments = 8
	knot.top_radius = 0.045
	knot.bottom_radius = 0.115
	knot.height = 0.13
	var surface := SurfaceTool.new()
	surface.append_from(sphere, 0, Transform3D.IDENTITY)
	surface.append_from(knot, 0, Transform3D(Basis.IDENTITY, Vector3.DOWN * 0.63))
	return surface.commit()


func render_run(run: Run, reduced_motion: bool) -> void:
	var elapsed := run.balloon_elapsed
	visible = elapsed >= 0.0 and elapsed < Run.BALLOON_BURST_AT + BURST_SECONDS
	if not visible:
		return
	var pop_interval := (Run.BALLOON_BURST_AT - Run.BALLOON_TRANSITION_SECONDS) / CENTERS.size()
	var count := 0
	var pieces := 0
	for i in CENTERS.size():
		var age := elapsed - i * 0.022
		var pop_at := Run.BALLOON_BURST_AT - i * pop_interval
		var burst := elapsed - pop_at
		if age <= 0.0 or burst >= BURST_SECONDS:
			continue
		var center: Vector3 = CENTERS[i]
		var anchor := Vector3(center.x * 0.33, -0.78, center.z * 0.50)
		var tilt := -0.11 * center.x
		if not reduced_motion:
			var t := minf(elapsed, pop_at)
			center.x += 0.09 * sin(t * 3.6 + i)
			center.y += 0.08 * sin(t * 4.8 + i * 2.2)
			center.z += 0.42 * minf(run.speed / 90.0, 1.0)
			tilt += 0.08 * sin(t * 3.2 + i)
		if burst >= 0.0:
			if not reduced_motion:
				# Les confettis restent en l'air quand le bus tombe.
				center.y += Run.BALLOON_HEIGHT - run.jump_height
				pieces = _burst(i, center, burst, pieces)
			continue
		var fill := smoothstep(0.0, INFLATION_SECONDS, age)
		var size := fill * (1.12 if i == 0 else 1.0)
		if not reduced_motion:
			size *= 1.0 + 0.14 * smoothstep(-0.09, 0.0, burst)
		center = Vector3(anchor.x, 0.0, anchor.z).lerp(center, fill)
		var basis := Basis(Vector3.BACK, tilt).scaled(Vector3.ONE * size)
		_balloons.set_instance_transform(i, Transform3D(basis, center))
		var knot := center - basis.y * 0.65
		var line := knot - anchor
		var thread := Basis(Quaternion(Vector3.UP, line.normalized())) \
			* Basis.from_scale(Vector3(1, line.length(), 1))
		_strings.set_instance_transform(i, Transform3D(thread, (knot + anchor) * 0.5))
		count += 1
	_balloons.visible_instance_count = count
	_strings.visible_instance_count = count
	_fragments.visible_instance_count = pieces


func _burst(i: int, center: Vector3, age: float, pieces: int) -> int:
	var progress := age / BURST_SECONDS
	for j in FRAGMENTS:
		var angle := TAU * j / FRAGMENTS + i * 2.4
		var radial := Vector3(cos(angle), sin(angle), 0.42 * sin(angle * 3.0))
		var point := center + radial * (0.32 + age * (4.0 + j % 3))
		point += Vector3(0.0, age * (1.6 - 12.0 * age), 4.0 * age)
		var size := Vector3(0.42, 0.105, 0.065) * (1.0 - progress)
		var spin := Basis.from_euler(Vector3(age * 17.0, age * j, angle + age * j))
		_fragments.set_instance_transform(pieces, Transform3D(spin * Basis.from_scale(size), point))
		_fragments.set_instance_color(pieces, Color("#fff5ae") if j % 3 == 0 else COLORS[i])
		pieces += 1
	return pieces
