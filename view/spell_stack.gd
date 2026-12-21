extends Node3D
## Les sorts suivent les socles de la galerie ou, à défaut, la pile arrière.

const Run := preload("res://arcade/run.gd")
const Models := preload("res://view/road_item_models.gd")
const GLASS := preload("res://view/spell_glass.gdshader")
const RING := preload("res://view/spell_ring.gdshader")
const RING_COLORS := {
	"snowflake": Color("#19ceff"), "alien": Color("#4bfb74"), "balloon": Color("#ff5035"),
	Run.AttackSpell.SAW: Color("#c1dfff"), Run.AttackSpell.EAGLE: Color("#ffc244"),
}
const SECONDARY_RADIUS_RATIO := 0.78
const BASE_HEIGHT := 0.17
const SLOT_SPACING := 1.03
const FILL_SECONDS := 0.32
const SHIFT_SECONDS := 0.42

var _globes: Array[MeshInstance3D] = []
var _bases: Array[MeshInstance3D] = []
var _icons: Array[MeshInstance3D] = []
var _on_roof := false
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
	# Le liseré et le socle forment une seule pièce, indépendante de la caisse.
	var base := CylinderMesh.new()
	base.top_radius = 0.96
	base.bottom_radius = 1.0
	base.height = BASE_HEIGHT
	base.radial_segments = 24
	base.rings = 0
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 24
	sphere.rings = 16
	for index in Run.MAX_SPELL_CAPACITY:
		_globes.append(_marker("Globe%d" % (index + 1), sphere, GLASS))
		_bases.append(_marker("Base%d" % (index + 1), base, RING))

		var icon := MeshInstance3D.new()
		icon.name = "Power%d" % (index + 1)
		icon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(icon)
		_icons.append(icon)
		_fill_started_at.append(-INF)
	hide()


func _marker(label: String, mesh: Mesh, shader: Shader) -> MeshInstance3D:
	var marker := MeshInstance3D.new()
	marker.name = label
	marker.mesh = mesh
	var paint := ShaderMaterial.new()
	paint.shader = shader
	marker.material_override = paint
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(marker)
	return marker


func preview_materials(sample: Run, model: Dictionary) -> void:
	# Préparer le verre et le liseré avant le premier ramassage, quel que soit le bus choisi.
	mount(0.0, model.width, model.height, model.taillamp[1])
	render_run(sample, false)
	_bases[0].position.y = 0.5
	_bases[0].show()


func mount_roof(slots: Array) -> void:
	_on_roof = true
	_centres.clear()
	_radii.clear()
	for slot: Dictionary in slots:
		# La fabrique de la flotte oriente l'avant vers +Z, Godot vers −Z.
		_centres.append(Vector3(slot.x, slot.y, -slot.z))
		_radii.append(slot.radius)


func mount(rear_z: float, width: float, height: float, lamp_height: float) -> void:
	_on_roof = false
	var base := maxf(lamp_height, height * 0.31)
	var ceiling := height * 0.94
	# La pile entière doit tenir entre la base et la toiture, rebond compris.
	var height_per_radius := 1.0 + SECONDARY_RADIUS_RATIO + SLOT_SPACING * (1.0 + 3.0 * SECONDARY_RADIUS_RATIO)
	var large := minf(0.21 * width, (ceiling - base) / height_per_radius)
	var small := large * SECONDARY_RADIUS_RATIO
	_radii = PackedFloat32Array([large, small, small])
	var bottom := base + small
	var middle := bottom + 2.0 * SLOT_SPACING * small
	var top := middle + SLOT_SPACING * (large + small)
	var depth := rear_z + small * 0.86
	# Même profondeur pour les trois sphères et léger emboîtement dans le dos du car.
	_centres = PackedVector3Array([Vector3(0.0, top, depth), Vector3(0.0, middle, depth), Vector3(0.0, bottom, depth)])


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
	# Un nouveau ramassage doit pouvoir occuper la dernière place immédiatement.
	if reduced_motion or shift >= SHIFT_SECONDS or (_on_roof and count > _shifted_icons):
		_shifted_icons = 0

	for index in Run.MAX_SPELL_CAPACITY:
		var globe := _globes[index]
		var base := _bases[index]
		var icon := _icons[index]
		var occupied := index < count
		globe.visible = occupied and not _on_roof
		base.visible = occupied and _on_roof
		icon.visible = occupied
		if not occupied:
			continue
		var kind := run.spell_queue[index]
		var mesh := Models.spell_icon(kind)
		if icon.mesh != mesh:
			icon.mesh = mesh
		var centre := _centres[index]
		var radius := _radii[index]
		if index < _shifted_icons and index + 1 < Run.MAX_SPELL_CAPACITY:
			var travel := _shift_progress(index, shift)
			centre = _centres[index + 1].lerp(centre, travel)
			radius = lerpf(_radii[index + 1], radius, travel)
		var fill := 1.0 if reduced_motion else clampf((run.time - _fill_started_at[index]) / FILL_SECONDS, 0.0, 1.0)
		var paint: ShaderMaterial = base.material_override if _on_roof else globe.material_override
		if _on_roof:
			# Chaque sort emporte son support lorsque la file avance.
			base.position = centre - Vector3.UP * (BASE_HEIGHT * 0.5)
			base.scale = Vector3(radius, 1.0, radius)
			centre.y += 0.92 * radius
			paint.set_shader_parameter("tint", RING_COLORS.get(kind, Color.WHITE))
		else:
			globe.position = centre
			globe.scale = Vector3.ONE * radius
		paint.set_shader_parameter("fill", fill)
		var is_active := index == 0 and not run.active_spell.is_empty()
		paint.set_shader_parameter("elapsed", run.spell_progress if is_active else 0.0)
		if mesh == null:
			continue
		var bounds := mesh.get_aabb()
		var diameter := maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z))
		var icon_scale := (1.76 if _on_roof else 1.43) * radius / diameter * lerpf(0.45, 1.0, smoothstep(0.0, 1.0, fill))
		var tilt := 0.0
		if _on_roof:
			# Présenter la face du flocon et de la scie à la caméra de poursuite.
			match kind:
				"alien": tilt = -0.29
				Run.AttackSpell.EAGLE: tilt = 0.23
				_: tilt = -0.62
		var icon_basis := Basis(Vector3.RIGHT, tilt).scaled(Vector3.ONE * icon_scale)
		icon.transform = Transform3D(icon_basis, centre - icon_basis * bounds.get_center())


func _shift_progress(index: int, shift: float) -> float:
	if not _on_roof:
		return minf(1.15, Tween.interpolate_value(0.0, 1.0, shift, SHIFT_SECONDS,
			Tween.TRANS_ELASTIC, Tween.EASE_OUT))
	# En zigzag, le premier socle libère l’axe du toit avant que le suivant ne le traverse.
	var delay := 0.3 * SHIFT_SECONDS if _shifted_icons > 1 else 0.0
	return smoothstep(0.0, SHIFT_SECONDS - delay, shift - index * delay)
