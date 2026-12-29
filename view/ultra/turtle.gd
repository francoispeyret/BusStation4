extends "res://view/ultra/landscape.gd"
## Une écaille dorée s’allume sous le regard de la tortue. La même armure
## que celle des bus se referme sur son dos et illumine le lac.

const Turtle := preload("res://view/giants/turtle.gd")
const Shell := preload("res://view/turtle_armor.gd")
var turtle := Turtle.new()
var armor := Shell.new()
var lake := ShaderMaterial.new()


func setup() -> void:
	mount(turtle)
	mesas()
	var water := PlaneMesh.new()
	water.size = Vector2.ONE * 280
	lake.shader = preload("res://view/ultra/lake.gdshader")
	place(water, Vector3.UP * Turtle.WATERLINE).material_override = lake
	for i in range(-8, 9):
		var bank := Vector3(i * 6, 0, -33 + 7 * sin(i * 1.34))
		place(Scenery.mesh_for("mesa_hoodoo"), bank, 1.2 + 0.7 * sin(i), i)
		if i % 3:
			place(Scenery.mesh_for("cactus0"), bank + Vector3(3, 1, 1), 1.1 + 0.7 * sin(i), -i)
	armor.position = Vector3(-3.2, 3, 0)
	armor.rotation.y = PI / 2
	armor.scale = Vector3(17, 25.5, 25)
	add_child(armor)


func sample(camera: Camera3D, t: float) -> void:
	turtle.sample(1.4 + t * 1.91, false)
	lake.set_shader_parameter(&"elapsed", t)
	var growth := smoothstep(1.35, 3.1, t)
	armor.material_override.set_shader_parameter(&"growth", growth)
	armor.material_override.set_shader_parameter(&"wave", (t - 2.35) * 0.98)
	armor.material_override.set_shader_parameter(&"charge", 0.96 - 0.55 * smoothstep(3.2, 4.0, t))
	if t < 1.23:
		camera.position = Vector3(31 - t * 5, 11 + t * 2.5, 21)
		camera.look_at(Vector3(19, 13 + t, 6))
		camera.fov = 39
	else:
		var u := (t - 1.23) / 2.77
		camera.position = Vector3(45 - 34 * u, 9 + 30 * u, 44 + 9 * u)
		camera.look_at(Vector3(0, 13.8, 0))
		camera.fov = 38.0
	fx.begin_frame()
	for i in 4:
		var phase := (t - 0.75 - i * 0.62) / 1.9
		if phase > 0 and phase < 1:
			fx._stamp(FX.Form.RING, Vector3(12, 1.66, 10), 29 * phase, JADE, sin(phase * PI))
	for i in 75:
		var age := (t - 1.2 - fposmod(9.71 * i, 1.6)) / 1.6
		if age > 0 and age < 1:
			var angle := i * 2.4 + age * 0.65
			var point := Vector3(cos(angle) * 23, 1.66 + 22 * age, sin(angle) * 17)
			fx._stamp(FX.Form.STAR, point, 1.0, GOLD if i % 3 else JADE, sin(PI * age))
	fx.end_frame()
