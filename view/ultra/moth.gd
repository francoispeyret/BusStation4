extends "res://view/ultra/landscape.gd"
## Le sphynx réveille la ville. Les ondes quittent sa tour à chaque battement.

const Tower := preload("res://view/giants/moth_tower.gd")
const HEART := Vector3(0, 23, -8.0)
var tower := Tower.Model.new()
var light := OmniLight3D.new()


func setup() -> void:
	mount(tower)
	light.position = HEART + Vector3.FORWARD * 6.0
	light.light_color = Color("#d65aff")
	light.omni_range = 29
	add_child(light)
	var city := Shape.new()
	var lights := Shape.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 797
	city.box(Vector3(0, -1, 40), Vector3(400, 2, 300), Color("#273061"))
	for row in 3:
		for i in range(-6, 7):
			if row == 0 and abs(i) < 2:
				continue
			var height := rng.randf_range(14, 33) + 10 * row
			var point := Vector3(i * 15 + row * 4, 0, 3 + 25 * row + rng.randf_range(-6, 9))
			var hue := Color("#313057").lerp(Color("#33619a"), rng.randf())
			city.box(point + Vector3.UP * height * 0.5, Vector3(12, height, 12), hue)
			city.box(point + Vector3.UP * height, Vector3(9, 3, 10), hue.darkened(0.3))
			for j in range(2, int(height), 3):
				for k in range(-4, 6, 2):
					if rng.randf() > 0.55:
						var color := Color("#ffb56a") if rng.randf() < 0.45 else Color("#6095ff")
						lights.box(point + Vector3(k, j, -6.03), Vector3(1.47, 1.4, 0.1), color)
	place(city.mesh(), Vector3.ZERO)
	var lamps := place(lights.mesh(), Vector3.ZERO)
	lamps.material_override = paint.duplicate()
	lamps.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


func sample(camera: Camera3D, t: float) -> void:
	var pulse := maxf(0, t - 0.39)
	var spread := 0.5 - 0.5 * cos(pulse * TAU / 1.23)
	tower.moth.sample(t, false)
	for side: int in [-1, 1]:
		var bone := &"WingNear" if side < 0 else &"WingFar"
		tower.moth._turn(bone, Vector3.UP, -side * (0.03 + 1.05 * spread))
	light.light_energy = 0.45 + 5.0 * spread
	if t < 1.12:
		camera.position = Vector3(14.0 - 2.5 * t, 26.5 + t, -5.0)
		camera.look_at(Vector3(-0.5, 26.9, -4.7))
		camera.fov = 38.0
	else:
		var u := (t - 1.12) / 2.88
		camera.position = Vector3(-23 + 43 * u, 13 + 13 * u, -44 - 11 * u)
		camera.look_at(Vector3(0, 20, -6))
		camera.fov = 44.0
		camera.rotate_object_local(Vector3.BACK, lerpf(-0.08, 0.06, u))
	fx.begin_frame()
	for i in 5:
		var age := (t - 0.82 - 0.615 * i) / 1.72
		if age <= 0 or age >= 1:
			continue
		var color := Color("#ce63ff") if i % 2 == 0 else Color("#3decff")
		var point := HEART + Vector3.FORWARD * (4 + 30 * age)
		var strength := sin(PI * age)
		fx._stamp(FX.Form.RING, point, 2 + 23 * age, color, 0.62 * strength, Basis(Vector3.RIGHT, PI / 2))
		for j in 28:
			var a := t * 1.8 + TAU * j / 28
			var p := point + Vector3(cos(a), sin(a), 0) * (1.8 + 20.5 * age)
			fx._stamp(FX.Form.STAR, p, 0.78, color, strength)
	fx.end_frame()
