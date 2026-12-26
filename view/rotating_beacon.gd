extends RefCounted

const TURNS_PER_SECOND := 1.4

static func spotlight(parent: Node3D, center: Vector3) -> SpotLight3D:
	var light := SpotLight3D.new()
	light.position = center
	light.rotation_degrees.x = -34.0
	light.light_color = Color("#ffcf49")
	light.spot_range = 22.0
	light.spot_angle = 34.0
	light.spot_attenuation = 0.7
	light.spot_angle_attenuation = 0.65
	parent.add_child(light)
	return light


static func animate(light: SpotLight3D, time: float, opacity: float, reduced_motion: bool, phase := 0.0) -> void:
	var spin := 0.0 if reduced_motion else TAU * TURNS_PER_SECOND * time
	light.rotation.y = spin + phase
	light.light_energy = 7.0 * opacity
