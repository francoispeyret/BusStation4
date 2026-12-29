extends "res://view/ultra/landscape.gd"
## Des ocelles du papillon aux deux nappes de pollen qui traversent la gorge.

const Butterfly := preload("res://view/giants/butterfly.gd")
const COLORS := [GOLD, CORAL, JADE, Color("#ef93ff"), Color("#fff9d8")]
var butterfly := Butterfly.new()


func setup() -> void:
	mount(butterfly)
	mesas()
	var floor_ := Shape.new()
	floor_.box(Vector3(0, -1.02, 0), Vector3(300, 2, 300), Color("#be674f"))
	place(floor_.mesh(), Vector3.ZERO)
	for i in range(-4, 5):
		if i == 0:
			continue
		place(Scenery.mesh_for("canyon_tree"), Vector3(10 * i + 2 * cos(i * 6), 0, 10 * cos(i * 2.3)), 1.32 + 0.7 * sin(i * 4), i)
		for j in 6:
			var point := Vector3(i * 8 + sin(i * j) * 4, 0, 7 + j * 2.8)
			place(Scenery.mesh_for("canyon_grass"), point, 1.75 + sin(i + j), j)


func sample(camera: Camera3D, t: float) -> void:
	# Replier les ailes avant le plan large, puis deux grands battements.
	butterfly.sample(1.55 + t * 2.50, false)
	if t < 1.15:
		camera.position = Vector3(-14 + 4 * t, 18 - 2 * t, 19.0)
		camera.look_at(Vector3(-2.8 + t * 2, 8.3, 4))
		camera.fov = 36
	else:
		var u := (t - 1.15) / 2.85
		camera.position = Vector3(-16 + u * 31, 33 - u * 17, 37 - u * 4)
		camera.look_at(Vector3(0, 8.4, 0))
		camera.fov = 43.0
	fx.begin_frame()
	for i in 440:
		var age := (t - 1.48 - (i % 2) * 0.97 - fposmod(i * 0.723, 0.56)) / 1.68
		if age <= 0.0 or age >= 1.0:
			continue
		var side := 1 if i % 4 < 2 else -1
		var fan := 0.5 + 0.5 * sin(i * 73.11)
		var point := Vector3(side * (3 + 13 * fan + 8 * sin(PI * age)), 9 + 6 * sin(i) - 9 * age * age, 2 + 30 * age)
		point.y += 6 * sin(PI * age + 0.6 * cos(i * 3.24))
		point.x += sin(i + age * TAU) * 2.4
		var size := (0.49 + 0.29 * sin(i + t * 12.0)) * sin(age * PI)
		fx._stamp(FX.Form.STAR, point, size, COLORS[i % COLORS.size()], 1.0)
		if i % 4 == 0:
			fx._ribbon(point - Vector3(0, -0.9, 1.7), point, size * 0.24, COLORS[i % COLORS.size()], 0.67)
	fx.end_frame()
