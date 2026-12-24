extends Node3D
## Le Delta sert au combat et au bonus. Son envergure vaut cinq voies.

const VEHICLE := preload("res://assets/alien-saucer.glb")
const HULL_SHADER := preload("res://view/alien_hull.gdshader")
const LAMP_SHADER := preload("res://view/alien_saucer_lights.gdshader")
const CANOPY_SHADER := preload("res://view/alien_canopy.gdshader")
const PILOT_SCENE := preload("res://assets/alien-tourist.glb")
const PILOT_SHADER := preload("res://view/alien_pilot.gdshader")
const PILOT_IDLE := &"ChairSitIdle"
const PILOT_SCALE := 4.35
const COCKPIT_LAYER := 1 << 1
const COCKPIT_FLOOR := 0.40
const BOSS_BLUE := Color("#2dbdff")
const BOSS_YELLOW := Color("#ffbc49")
const BEACON_PERIOD := 3.6
const CABIN_IDLE := Color("#fff1db")
const CABIN_ACTIVE := Color("#88e8ff")

var is_boss := false
var _pilot_animation: AnimationPlayer
var _pilot_idle_length := 0.0
var _pilot_idle_time := -1.0
var _cockpit_light := OmniLight3D.new()
var _canopy_paint: ShaderMaterial
var _lamp_paint := ShaderMaterial.new()
var _fins: Array[Node3D] = []
var _emitters: Array[Node3D] = []
var _irises: Array[ShaderMaterial] = []
var _ground_lights: Array[SpotLight3D] = []


func _ready() -> void:
	var model := VEHICLE.instantiate() as Node3D
	model.name = "Vehicle"
	add_child(model)
	var hull := model.get_node("Soucoupe_Mesa")
	var enamel := ShaderMaterial.new()
	enamel.shader = HULL_SHADER
	for part: MeshInstance3D in hull.find_children("*", "MeshInstance3D", true, false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if part.name in [&"Body", &"PilotSeat"]:
			part.material_override = enamel
	hull.get_node("PilotSeat").layers = COCKPIT_LAYER
	_add_pilot()
	_prepare_canopy(hull.get_node("Verriere/Canopy"), hull.get_node("Verriere/Glints"))
	_lamp_paint.shader = LAMP_SHADER
	_lamp_paint.set_shader_parameter("boss_lights", is_boss)
	hull.get_node("Lights").material_override = _lamp_paint
	hull.get_node("Controls").material_override = _lamp_paint
	_fins.assign([hull.get_node("Derive_G"), hull.get_node("Derive_D")])
	for label in ["Emetteur_G", "Emetteur_C", "Emetteur_D"]:
		var emitter := hull.get_node(label) as Node3D
		var iris := ShaderMaterial.new()
		iris.shader = LAMP_SHADER
		iris.set_shader_parameter("emitter", true)
		iris.set_shader_parameter("boss_lights", is_boss)
		emitter.get_node("Lights").material_override = iris
		_emitters.append(emitter)
		_irises.append(iris)
	if is_boss:
		_make_boss_details()
	sample(0.0, false, 0.0)


func outlet(index: int) -> Vector3:
	return _emitters[index].position


func sample(time: float, reduced_motion: bool, hit: float, thrust := 0.0, beams := Vector3.ZERO,
		aim := 0.0) -> void:
	var clock := 0.0 if reduced_motion else time
	_sample_pilot(clock, 0.0 if reduced_motion else aim)
	var impact := hit * (0.36 if reduced_motion else 1.0)
	var boost := thrust * (0.46 if reduced_motion else 1.0)
	_canopy_paint.set_shader_parameter("gas_time", clock)
	# L’éclat du faisceau actif se reflète dans le cockpit et sur le triangle de proue.
	var charge := beams[beams.max_axis_index()] * (0.35 if reduced_motion else 1.0)
	_cockpit_light.light_color = CABIN_IDLE.lerp(CABIN_ACTIVE, charge)
	_cockpit_light.light_energy = 2.85 + 1.25 * charge
	_lamp_paint.set_shader_parameter("charge", charge)
	_lamp_paint.set_shader_parameter("sweep", fposmod(clock / BEACON_PERIOD, 1.0))
	_lamp_paint.set_shader_parameter("hit", impact)
	_lamp_paint.set_shader_parameter("thrust", boost)
	# Les dérives s’ouvrent à la poussée. Les iris tournent autour des départs de faisceaux.
	var opening := 0.0 if reduced_motion else 0.025 * sin(clock * 1.85) + 0.078 * maxf(thrust, aim) - 0.06 * hit
	_fins[0].rotation.y = opening
	_fins[1].rotation.y = -opening
	for i in _emitters.size():
		var angle := clock * (0.52 if i == 1 else -0.78)
		_emitters[i].rotation.y = fposmod(angle, TAU)
		_irises[i].set_shader_parameter("charge", beams[i])
		_irises[i].set_shader_parameter("hit", impact)
		_irises[i].set_shader_parameter("thrust", boost)
	if is_boss:
		var wave := 0.5 + 0.5 * cos(TAU * time / BEACON_PERIOD)
		var blue := 0.5 if reduced_motion else smoothstep(0.06, 0.94, wave)
		var pulses := Vector2(blue, 1.0 - blue)
		_lamp_paint.set_shader_parameter("beacon_pulse", pulses)
		for i in _ground_lights.size():
			_ground_lights[i].light_energy = lerpf(lerpf(0.34, 5.2, pulses[i]), 7.3, boost)


func _prepare_canopy(canopy: MeshInstance3D, glints: MeshInstance3D) -> void:
	# La bulle est exprimée par rapport à la charnière et non au centre de la soucoupe.
	var box := canopy.mesh.get_aabb()
	var center := Vector3(box.get_center().x, box.position.y, box.get_center().z)
	for i in canopy.mesh.get_surface_count():
		# La peau intérieure du GLB est plus opaque que la vitre extérieure.
		var glass := canopy.mesh.surface_get_material(i) as StandardMaterial3D
		var inside := glass.albedo_color.a > 0.5
		var paint := ShaderMaterial.new()
		paint.shader = CANOPY_SHADER
		paint.render_priority = -1 if inside else 0
		paint.set_shader_parameter("interior_face", inside)
		paint.set_shader_parameter("profile_center", center)
		paint.set_shader_parameter("profile_radii", box.size * Vector3(0.5, 1.0, 0.5))
		canopy.set_surface_override_material(i, paint)
		if not inside:
			_canopy_paint = paint
	var reflection := _canopy_paint.duplicate() as ShaderMaterial
	reflection.render_priority = 1
	reflection.set_shader_parameter("highlight", true)
	glints.material_override = reflection


func _add_pilot() -> void:
	var pilot := PILOT_SCENE.instantiate() as Node3D
	pilot.name = "Pilot"
	# La racine de l’animation est décalée par rapport au bassin assis.
	pilot.position = Vector3(-0.86, -0.51, 1.37)
	pilot.scale = Vector3.ONE * PILOT_SCALE
	add_child(pilot)
	var cutoff_height := (COCKPIT_FLOOR - 0.10 - pilot.position.y) / PILOT_SCALE
	for mesh: MeshInstance3D in pilot.find_children("*", "MeshInstance3D", true, false):
		var source := mesh.mesh.surface_get_material(0) as BaseMaterial3D
		var paint := ShaderMaterial.new()
		paint.shader = PILOT_SHADER
		paint.set_shader_parameter("albedo_texture", source.albedo_texture)
		paint.set_shader_parameter("roughness", source.roughness)
		paint.set_shader_parameter("cutoff_height", cutoff_height)
		mesh.set_surface_override_material(0, paint)
		mesh.layers = COCKPIT_LAYER
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cockpit_light.name = "CockpitLight"
	_cockpit_light.position = Vector3(1.42, 4.70, 2.85)
	_cockpit_light.light_cull_mask = COCKPIT_LAYER
	_cockpit_light.omni_range = 6.50
	_cockpit_light.omni_attenuation = 0.75
	add_child(_cockpit_light)
	_pilot_animation = pilot.get_node("AnimationPlayer")
	_pilot_animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_pilot_idle_length = _pilot_animation.get_animation(PILOT_IDLE).length
	_pilot_animation.play(PILOT_IDLE)


func _sample_pilot(time: float, aim: float) -> void:
	# La boucle assise se penche au milieu. Le boss regarde le bus de près, puis se
	# penche sur les commandes à distance. Le transport garde la boucle complète.
	var pose := time
	if is_boss:
		var glance := sin(time * 1.15)
		pose = lerpf(1.45 * glance, 0.5 * _pilot_idle_length + 1.85 * glance, aim)
	var idle_time := fposmod(pose, _pilot_idle_length)
	if idle_time != _pilot_idle_time:
		_pilot_animation.seek(idle_time, true)
		_pilot_idle_time = idle_time


func _make_boss_details() -> void:
	for side: int in [1, -1]:
		var light := SpotLight3D.new()
		light.name = "BlueGroundLight" if side > 0 else "YellowGroundLight"
		light.light_color = BOSS_BLUE if side > 0 else BOSS_YELLOW
		light.light_specular = 0.15
		light.spot_range = 42.0
		light.spot_angle = 53.0
		light.spot_attenuation = 0.70
		light.spot_angle_attenuation = 0.85
		light.position = outlet(1 + side)
		light.basis = Basis.looking_at(Vector3(side * 0.24, -1.0, 0.16), Vector3.FORWARD)
		add_child(light)
		_ground_lights.append(light)
