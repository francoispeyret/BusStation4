extends RefCounted

const HEADLIGHT := Color("#fff0cf")

static func headlight(point: Vector3, reach: float, angle: float, pitch: float) -> SpotLight3D:
	var lamp := SpotLight3D.new()
	lamp.light_color = HEADLIGHT
	lamp.light_energy = 0.0
	lamp.light_specular = 0.30
	lamp.spot_range = reach
	lamp.spot_angle = angle
	lamp.spot_attenuation = 0.56
	lamp.spot_angle_attenuation = 1.65
	lamp.position = point
	lamp.rotation_degrees.x = -pitch
	return lamp

static func traffic_beam(point: Vector3) -> SpotLight3D:
	var lamp := headlight(point, 40.0, 26.0, 6.0)
	lamp.name = "Headlights"
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 40.0
	lamp.distance_fade_length = 24.0
	return lamp
