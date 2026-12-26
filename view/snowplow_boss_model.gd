extends Node3D
## Le Flocon et le boss du tour 20 partagent le camion et ses articulations.

const MODEL := preload("res://assets/bosses/snowplow.glb")
const PAINT := preload("res://view/snowplow_boss.gdshader")
const SHADOW := preload("res://view/snowplow_shadow.gdshader")
const Beacon := preload("res://view/rotating_beacon.gd")
const Lights := preload("res://view/vehicle_lights.gd")
const WHEEL_RADIUS := 1.065

var _wheels: Array[Node3D] = []
var _rotors: Array[Node3D] = []
var _outlets: Array[Node3D] = []
var _domes: Array[Node3D] = []
var _beams: Array[SpotLight3D] = []
var _beacons: Array[SpotLight3D] = []
var _paints: Dictionary[StandardMaterial3D, ShaderMaterial] = {}
var _shade := ShaderMaterial.new()
var _last_flash := 0.0
var _last_opacity := 1.0


func _ready() -> void:
	var shadow := MeshInstance3D.new()
	var footprint := PlaneMesh.new()
	footprint.size = Vector2(10.0, 13.0)
	footprint.subdivide_depth = 5
	footprint.subdivide_width = 4
	_shade.shader = SHADOW
	shadow.mesh = footprint
	shadow.material_override = _shade
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)
	var model := MODEL.instantiate() as Node3D
	add_child(model)
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D"):
		# Une peinture par matériau, même si plusieurs pièces le partagent. Les coups
		# et le fondu de sortie n'altèrent jamais les ressources du prochain combat.
		for i in part.mesh.get_surface_count():
			var source := part.mesh.surface_get_material(i) as StandardMaterial3D
			if not _paints.has(source):
				var paint := ShaderMaterial.new()
				paint.shader = PAINT
				paint.set_shader_parameter(&"roughness", source.roughness)
				paint.set_shader_parameter(&"metallic", source.metallic)
				paint.set_shader_parameter(&"glow", source.emission)
				paint.set_shader_parameter(&"energy", source.emission_energy_multiplier)
				_paints[source] = paint
			part.set_surface_override_material(i, _paints[source])
		if part.name.begins_with("Roue_"):
			_wheels.append(part)
		elif part.name.begins_with("Gyro_"):
			_domes.append(part)
	for suffix: String in ["G", "D"]:
		_outlets.append(model.find_child("Jet_" + suffix))
		_rotors.append(model.find_child("Turbine_" + suffix))
		var roof := model.find_child("Gyro_Toit_" + suffix) as Node3D
		_beacons.append(Beacon.spotlight(self, to_local(roof.global_position) + Vector3.UP * 0.48))
		var side := -1.0 if suffix == "G" else 1.0
		var beam := Lights.traffic_beam(Vector3(side * 2.14, 2.66, -4.4))
		beam.rotation_degrees = Vector3(-8.0, -side * 7.0, 0.0)
		add_child(beam)
		_beams.append(beam)


func outlet(side: int) -> Transform3D:
	return _outlets[0 if side < 0 else 1].global_transform


func animate(time: float, metres: float, jet_time: float, lamps: float, reduced: bool, opacity: float, flash: float) -> void:
	visible = opacity > 0.0
	if not visible:
		return
	var roll := 0.0 if reduced else -fmod(metres / WHEEL_RADIUS, TAU)
	for wheel in _wheels:
		wheel.rotation.x = roll
	var spin := 0.0 if reduced else fmod(time * TAU * Beacon.TURNS_PER_SECOND, TAU)
	for dome in _domes:
		dome.rotation.y = spin
	for i in _rotors.size():
		_rotors[i].rotation.y = 0.0 if reduced else (1.0 if i == 0 else -1.0) * jet_time * 7.5
		Beacon.animate(_beacons[i], time, opacity, reduced, i * PI)
		_beams[i].light_energy = 4.5 * lamps * opacity
		_beams[i].visible = _beams[i].light_energy > 0.01
	if opacity == _last_opacity and flash == _last_flash:
		return
	_shade.set_shader_parameter(&"opacity", opacity)
	for paint: ShaderMaterial in _paints.values():
		paint.set_shader_parameter(&"opacity", opacity)
		paint.set_shader_parameter(&"flash", flash)
	_last_opacity = opacity
	_last_flash = flash
