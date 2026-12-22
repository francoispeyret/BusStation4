extends Node3D
## Chaque pouvoir emporte son socle en avançant sur le toit du bus.

const Run := preload("res://arcade/run.gd")
const Models := preload("res://view/road_item_models.gd")
const RING := preload("res://view/spell_ring.gdshader")
const BASE_HEIGHT := 0.17
const FILL_SECONDS := 0.32
const SHIFT_SECONDS := 0.42

var _bases: Array[MeshInstance3D] = []
var _icons: Array[MeshInstance3D] = []
var _fill_started_at := PackedFloat64Array()
var _run_id := 0
var _sequence := -1
var _completed := 0
var _previous_count := 0
var _shift_at := 0.0
var _shift_from := 0
var _shifted_icons := 0


func _ready() -> void:
	# Le liseré et le socle forment une seule pièce, indépendante de la caisse.
	var base := CylinderMesh.new()
	base.top_radius = 0.96
	base.bottom_radius = 1.0
	base.height = BASE_HEIGHT
	base.radial_segments = 24
	base.rings = 0
	for index in Run.MAX_SPELL_CAPACITY:
		var marker := MeshInstance3D.new()
		marker.name = "Base%d" % (index + 1)
		marker.mesh = base
		var paint := ShaderMaterial.new()
		paint.shader = RING
		marker.material_override = paint
		marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(marker)
		_bases.append(marker)

		var icon := MeshInstance3D.new()
		icon.name = "Power%d" % (index + 1)
		icon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(icon)
		_icons.append(icon)
		_fill_started_at.append(-INF)
	hide()


func _centre(slot: Dictionary, model: Dictionary, trailer_pose: Transform3D) -> Vector3:
	# La flotte oriente l’avant vers +Z, Godot vers −Z. Sur La Mue, seul
	# un emplacement derrière le soufflet suit la rotation de la remorque.
	var point := Vector3(slot.x, slot.y, -slot.z)
	return trailer_pose * point if slot.z < model.get("jointZ", -INF) else point


func render_run(run: Run, reduced_motion: bool, model: Dictionary,
		trailer_pose := Transform3D.IDENTITY) -> void:
	var slots: Array = model.spellSlots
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
			# Un aimant ou une fusée lancé directement peut libérer le deuxième
			# ou le troisième socle sans déplacer les pouvoirs placés devant.
			_shift_from = 0
			while _shift_from < retained and _icons[_shift_from].mesh == Models.spell_icon(run.spell_queue[_shift_from]):
				_shift_from += 1
			for index in range(_shift_from, retained):
				_fill_started_at[index] = _fill_started_at[index + removed]
		for index in range(retained, count):
			_fill_started_at[index] = run.time
	_completed = run.spell_completed
	_previous_count = count

	var shift := run.time - _shift_at
	# Un nouveau ramassage doit pouvoir occuper la dernière place immédiatement.
	if reduced_motion or shift >= SHIFT_SECONDS or count > _shifted_icons:
		_shifted_icons = 0

	for index in Run.MAX_SPELL_CAPACITY:
		var base := _bases[index]
		var icon := _icons[index]
		var occupied := index < count
		base.visible = occupied
		icon.visible = occupied
		if not occupied:
			continue
		var kind := run.spell_queue[index]
		var mesh := Models.spell_icon(kind)
		if icon.mesh != mesh:
			icon.mesh = mesh
		var centre := _centre(slots[index], model, trailer_pose)
		var radius: float = slots[index].radius
		if index >= _shift_from and index < _shifted_icons:
			var previous: Dictionary = slots[index + 1]
			var travel := _shift_progress(index, shift)
			centre = _centre(previous, model, trailer_pose).lerp(centre, travel)
			# Les toits en relief demandent un arc pour franchir les accessoires.
			centre.y += float(previous.get("lift", 0.0)) * sqrt(4.0 * travel * (1.0 - travel))
			radius = lerpf(previous.radius, radius, travel)
		base.position = centre - Vector3.UP * (BASE_HEIGHT * 0.5)
		base.scale = Vector3(radius, 1.0, radius)
		var fill := 1.0 if reduced_motion else clampf((run.time - _fill_started_at[index]) / FILL_SECONDS, 0.0, 1.0)
		var paint := base.material_override as ShaderMaterial
		paint.set_shader_parameter("tint", Models.PICKUP_COLORS.get(kind, Color.WHITE))
		paint.set_shader_parameter("fill", fill)
		var is_active := index == 0 and not run.active_spell.is_empty()
		paint.set_shader_parameter("elapsed", run.spell_progress if is_active else 0.0)
		if mesh == null:
			continue
		var bounds := mesh.get_aabb()
		var diameter := maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z))
		var icon_scale := 1.76 * radius / diameter * lerpf(0.45, 1.0, smoothstep(0.0, 1.0, fill))
		# Présenter la face du flocon et de la scie à la caméra de poursuite.
		var tilt := -0.62
		if kind == "alien":
			tilt = -0.29
		elif kind in Models.EAGLES:
			tilt = 0.23
		centre.y += 0.92 * radius
		var icon_basis := Basis(Vector3.RIGHT, tilt).scaled(Vector3.ONE * icon_scale)
		icon.transform = Transform3D(icon_basis, centre - icon_basis * bounds.get_center())


func _shift_progress(index: int, shift: float) -> float:
	# En zigzag, le premier socle libère l’axe du toit avant que le suivant ne le traverse.
	var delay := 0.3 * SHIFT_SECONDS if _shifted_icons - _shift_from > 1 else 0.0
	return smoothstep(0.0, SHIFT_SECONDS - delay, shift - (index - _shift_from) * delay)
