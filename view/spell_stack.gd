extends Node3D
## Les sphères et leurs icônes sont dans le repère de la carrosserie.

const Run := preload("res://arcade/run.gd")
const Models := preload("res://view/road_item_models.gd")
const GLASS := preload("res://view/spell_glass.gdshader")
const EMPTY_OPACITY := 0.30
const SHIFT_SECONDS := 0.42

var _globes: Array[MeshInstance3D] = []
var _icons: Array[MeshInstance3D] = []
var _radii := PackedFloat32Array()
var _run_id := 0
var _sequence := -1
var _completed := 0
var _previous_count := 0
var _shift_at := 0.0
var _shifted_icons := 0


func _ready() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 24
	sphere.rings = 16
	for index in Run.SPELL_CAPACITY:
		var globe := MeshInstance3D.new()
		globe.name = "Globe%d" % (index + 1)
		globe.mesh = sphere
		var glass := ShaderMaterial.new()
		glass.shader = GLASS
		globe.material_override = glass
		globe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(globe)
		_globes.append(globe)

		var icon := MeshInstance3D.new()
		icon.name = "Power%d" % (index + 1)
		icon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(icon)
		_icons.append(icon)
	hide()


func mount(rear_z: float, width: float, height: float, lamp_height: float) -> void:
	var large := minf(0.24 * width, 0.18 * height)
	var small := large * 0.78
	_radii = PackedFloat32Array([large, small, small])
	var bottom := maxf(lamp_height + 0.49, height * 0.48)
	var middle := bottom + 2.06 * small
	var top := middle + 1.03 * (large + small)
	var heights := [top, middle, bottom]
	# Même profondeur pour les trois sphères et léger emboîtement dans le dos du car.
	for index in Run.SPELL_CAPACITY:
		_globes[index].position = Vector3(0.0, heights[index], rear_z + small * 0.86)
		_globes[index].scale = Vector3.ONE * _radii[index]


func render_run(run: Run, reduced_motion: bool) -> void:
	show()
	var count := run.spell_queue.size()
	if _run_id != run.get_instance_id() or _sequence != run.sequence:
		_run_id = run.get_instance_id()
		_sequence = run.sequence
		_shifted_icons = 0
	elif run.spell_completed > _completed:
		_shift_at = run.time
		_shifted_icons = mini(count, maxi(_previous_count - (run.spell_completed - _completed), 0))
	_completed = run.spell_completed
	_previous_count = count

	var shift := run.time - _shift_at
	var travel := 1.0
	if not reduced_motion and _shifted_icons > 0 and shift < SHIFT_SECONDS:
		travel = Tween.interpolate_value(0.0, 1.0, shift, SHIFT_SECONDS,
			Tween.TRANS_ELASTIC, Tween.EASE_OUT)
	else:
		_shifted_icons = 0

	for index in Run.SPELL_CAPACITY:
		var globe := _globes[index]
		var glass: ShaderMaterial = globe.material_override
		glass.set_shader_parameter("opacity", EMPTY_OPACITY if count == 0 else 1.0)
		var is_active := index == 0 and not run.active_spell.is_empty()
		glass.set_shader_parameter("elapsed", run.spell_progress if is_active else 0.0)
		var icon := _icons[index]
		icon.visible = index < count
		if not icon.visible:
			continue
		var mesh := Models.spell_icon(run.spell_queue[index])
		if icon.mesh != mesh:
			icon.mesh = mesh
		if mesh == null:
			continue
		var centre := globe.position
		var radius := _radii[index]
		if index < _shifted_icons and index + 1 < Run.SPELL_CAPACITY:
			centre = _globes[index + 1].position.lerp(centre, travel)
			radius = lerpf(_radii[index + 1], radius, travel)
		var bounds := mesh.get_aabb()
		var diameter := maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z))
		var icon_scale := 1.43 * radius / diameter
		icon.scale = Vector3.ONE * icon_scale
		icon.position = centre - bounds.get_center() * icon_scale
