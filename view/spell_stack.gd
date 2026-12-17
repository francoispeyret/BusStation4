extends Node3D
## Les sphères et leurs icônes sont dans le repère de la carrosserie.

const Run := preload("res://arcade/run.gd")
const Models := preload("res://view/road_item_models.gd")
const GLASS := preload("res://view/spell_glass.gdshader")
const SECONDARY_RADIUS_RATIO := 0.78
const SLOT_SPACING := 1.03
const FILL_SECONDS := 0.32
const SHIFT_SECONDS := 0.42

var _globes: Array[MeshInstance3D] = []
var _icons: Array[MeshInstance3D] = []
var _centres := PackedVector3Array()
var _radii := PackedFloat32Array()
var _fill_started_at := PackedFloat64Array()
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
	for index in Run.MAX_SPELL_CAPACITY:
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
		_fill_started_at.append(-INF)
	hide()


func mount(rear_z: float, width: float, height: float, lamp_height: float) -> void:
	var base := maxf(lamp_height, height * 0.31)
	var ceiling := height * 0.94
	# La pile entière doit tenir entre la base et la toiture, rebond compris.
	var height_per_radius := 1.0 + SECONDARY_RADIUS_RATIO + SLOT_SPACING * (1.0 + 3.0 * SECONDARY_RADIUS_RATIO)
	var large := minf(0.21 * width, (ceiling - base) / height_per_radius)
	var small := large * SECONDARY_RADIUS_RATIO
	_radii = PackedFloat32Array([large, small, small, small, small, small])
	var bottom := base + small
	var middle := bottom + 2.0 * SLOT_SPACING * small
	var top := middle + SLOT_SPACING * (large + small)
	var depth := rear_z + small * 0.86
	# La file étendue occupe deux colonnes. Même emboîtement pour les six sphères.
	_centres = PackedVector3Array()
	for y: float in [top, middle, bottom]:
		_centres.append(Vector3(0.0, y, depth))
	for y: float in [top, middle, bottom]:
		_centres.append(Vector3((large + small) * SLOT_SPACING, y, depth))


func render_run(run: Run, reduced_motion: bool) -> void:
	var count := run.spell_queue.size()
	visible = count > 0
	if _run_id != run.get_instance_id() or _sequence != run.sequence:
		_run_id = run.get_instance_id()
		_sequence = run.sequence
		_shifted_icons = 0
		_fill_started_at.fill(-INF)
	else:
		var removed := maxi(0, run.spell_completed - _completed)
		var retained := mini(count, maxi(0, _previous_count - removed))
		if removed > 0:
			_shift_at = run.time
			_shifted_icons = retained if removed == 1 else 0
			for index in retained:
				_fill_started_at[index] = _fill_started_at[index + removed]
		for index in range(retained, count):
			_fill_started_at[index] = run.time
	_completed = run.spell_completed
	_previous_count = count

	var shift := run.time - _shift_at
	var travel := 1.0
	if not reduced_motion and _shifted_icons > 0 and shift < SHIFT_SECONDS:
		travel = minf(1.15, Tween.interpolate_value(0.0, 1.0, shift, SHIFT_SECONDS,
			Tween.TRANS_ELASTIC, Tween.EASE_OUT))
	else:
		_shifted_icons = 0

	for index in Run.MAX_SPELL_CAPACITY:
		var globe := _globes[index]
		var icon := _icons[index]
		var occupied := index < count
		globe.visible = occupied
		icon.visible = occupied
		if not occupied:
			continue
		var mesh := Models.spell_icon(run.spell_queue[index])
		if icon.mesh != mesh:
			icon.mesh = mesh
		var centre := _centres[index]
		var radius := _radii[index]
		if index < _shifted_icons and index + 1 < Run.MAX_SPELL_CAPACITY:
			centre = _centres[index + 1].lerp(centre, travel)
			radius = lerpf(_radii[index + 1], radius, travel)
		if run.spell_capacity() > Run.SPELL_CAPACITY:
			centre.x -= _radii[1] * SLOT_SPACING
		globe.position = centre
		globe.scale = Vector3.ONE * radius
		var fill := 1.0 if reduced_motion else clampf((run.time - _fill_started_at[index]) / FILL_SECONDS, 0.0, 1.0)
		var glass: ShaderMaterial = globe.material_override
		glass.set_shader_parameter("fill", fill)
		var is_active := index == 0 and not run.active_spell.is_empty()
		glass.set_shader_parameter("elapsed", run.spell_progress if is_active else 0.0)
		if mesh == null:
			continue
		var bounds := mesh.get_aabb()
		var diameter := maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z))
		var icon_scale := 1.43 * radius / diameter * lerpf(0.45, 1.0, smoothstep(0.0, 1.0, fill))
		icon.scale = Vector3.ONE * icon_scale
		icon.position = centre - bounds.get_center() * icon_scale
