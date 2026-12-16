@tool
extends Node3D
## Décor autonome. Les trois postes partagent le même point de vue pour le rendu et le survol.

const Depot := preload("res://view/garage/depot.gd")
const STATIONS := [
	preload("res://view/garage/wheels.gd"),
	preload("res://view/garage/powertrain.gd"),
	preload("res://view/garage/cabin.gd")
]

var stations: Array[MeshInstance3D] = []
var pit: ArrayMesh


func _ready() -> void:
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.roughness = 0.55
	var depot := Depot.new()
	depot.build()
	pit = depot.pit_mask()
	_piece("Atelier", depot.finish(), paint)
	var light: StandardMaterial3D = paint.duplicate()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_piece("Verrière", depot.luminous.finish(), light).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var floor_material := ShaderMaterial.new()
	floor_material.shader = preload("res://view/garage/concrete.gdshader")
	_piece("Sol", depot.pavement.finish(), floor_material)
	for i in STATIONS.size():
		var model = STATIONS[i].new()
		model.build()
		var station := _piece(["Pneus", "Moteur", "Cabine"][i], model.finish(), paint)
		station.layers = 2
		stations.append(station)
	for x: float in Depot.AISLES:
		_work_light(x)
		var bounce := OmniLight3D.new()
		bounce.light_color = Color("ff9f69")
		bounce.light_energy = 1.08
		bounce.omni_range = 4.0
		bounce.position = Vector3(x * 1.53, 2.48, -7.3)
		add_child(bounce)
	# Reflet du métal sur la flèche et les poulies.
	var glint := OmniLight3D.new()
	glint.position = Vector3(0.65, 3.7, -0.3)
	glint.light_color = Color("ffe6bf")
	glint.light_energy = 1.9
	glint.omni_range = 2.2
	glint.light_cull_mask = 2
	add_child(glint)
	for x in [Depot.LEFT, Depot.RIGHT]:
		var bulb := OmniLight3D.new()
		bulb.position = Vector3(x, -0.31, 1.65)
		bulb.light_color = Color("ff9c43")
		bulb.light_energy = 0.72
		bulb.omni_range = 1.3
		add_child(bulb)


func _piece(title: String, mesh: Mesh, surface: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = title
	part.mesh = mesh
	part.material_override = surface
	add_child(part)
	return part


func _work_light(x: float) -> void:
	var lamp := SpotLight3D.new()
	lamp.light_color = Color("ffbc6a")
	lamp.light_energy = 7.2
	lamp.position = Vector3(x * 0.82, 3.59, 1.25)
	lamp.rotation_degrees.x = -90.0
	lamp.spot_range = 7.0
	lamp.spot_angle = 42.0
	lamp.spot_angle_attenuation = 1.38
	lamp.spot_attenuation = 0.90
	lamp.shadow_enabled = true
	lamp.shadow_bias = 0.035
	lamp.shadow_normal_bias = 0.55
	lamp.shadow_blur = 0.68
	add_child(lamp)
	var overhead: SpotLight3D = lamp.duplicate()
	overhead.position = Vector3(x, 3.46, -0.68)
	overhead.light_color = Color("ffd2a0")
	overhead.light_energy = 4.0
	overhead.spot_angle = 57.0
	overhead.spot_angle_attenuation = 0.82
	overhead.rotation_degrees.x = -68
	add_child(overhead)
	# Diffusion chaude sous l’abat-jour, occultée par le décor au premier plan.
	var cone := QuadMesh.new()
	cone.size = Vector2(2.4, 3.9)
	var haze := ShaderMaterial.new()
	haze.shader = preload("res://view/garage/lamplight.gdshader")
	var light := _piece("Lueur", cone, haze)
	light.position = Vector3(x * 0.97, 2.46, -0.72)
	light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
