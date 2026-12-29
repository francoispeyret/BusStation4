extends "res://view/ultra/landscape.gd"
## Une balle rebondit près du beffroi. Le chat la guette, arme la patte,
## puis la renvoie droit sur l’objectif en laissant sa traînée rose et or.

const Square := preload("res://view/giants/clock_square.gd")
const Cat := preload("res://view/giants/cat.gd")
const Ball := preload("res://view/surfer_ball_mesh.gd")
const CONTACT := Vector3(-19.1, 10.1, 8.6)
const STRIKE := 2.68
const LENS := Vector3(-8, 8, 42)
var cat := Cat.new()
var ball := MeshInstance3D.new()


func setup() -> void:
	var village := Node3D.new()
	var houses := MeshInstance3D.new()
	houses.mesh = Square.new().build()
	village.add_child(houses)
	cat.position.y = Square.RIDGE
	village.add_child(cat)
	mount(village)
	ball.mesh = Ball.projectile()
	ball.scale = Vector3.ONE * 2.45
	add_child(ball)
	var garden := Shape.new()
	garden.box(Vector3(0, -0.5, 0), Vector3(300, 0.9, 300), Color("#667243"))
	for i in range(-5, 6):
		var spot := Vector3(15 * i, -3, -45 + 6 * cos(i))
		garden.oval(spot, Vector3(19, 16 + 7 * sin(i * 5), 18), Color("#799452"), 9, i)
		place(Scenery.mesh_for("oak"), spot + Vector3(0, 0, 24), 1.15 + 0.49 * sin(i * 8.6), i)
		place(Scenery.mesh_for("village_cottage"), spot + Vector3(4, 3, 29), 1.5, i)
	place(garden.mesh(), Vector3.ZERO)
	for side: int in [-1, 1]:
		place(Scenery.mesh_for("cypresses"), Vector3(30 * side, 0, 11), 1.43, 0.7)
		place(Scenery.mesh_for("street_tree"), Vector3(23 * side, 0, 18), 1.23)
		place(Scenery.mesh_for("village_garden"), Vector3(12 * side, 0, 12), 2)


func _path(t: float) -> Vector3:
	if t < STRIKE:
		var left := STRIKE - t
		return CONTACT + Vector3(-5.4 * left, 11 * left - 4.9 * left * left, 1.7 * left)
	var u := clampf((t - STRIKE) / 1.32, 0, 1)
	return CONTACT.lerp(LENS, u) + Vector3(2.5, 3.8, 0) * sin(PI * u)


func sample(camera: Camera3D, t: float) -> void:
	cat.sample(1.0 + t * 0.93, false)
	var pull := smoothstep(0.52, 2.39, t) - smoothstep(2.40, STRIKE, t)
	var follow := smoothstep(2.41, STRIKE, t) - smoothstep(2.74, 3.8, t)
	cat._rig.set_bone_pose_rotation(cat._foreleg, Quaternion(Vector3.UP, 0.59 * pull - 0.05 * follow)
		* Quaternion(Vector3.BACK, -0.34 * pull + 0.17 * follow))
	cat._rig.set_bone_pose_rotation(cat._paw, Quaternion(Vector3.UP, 0.07 * pull + 0.58 * follow))
	ball.position = _path(t)
	ball.rotation = Vector3(-t * 3.2 - 7 * follow, t * 0.65, 0.66)
	if t < 1.11:
		camera.position = Vector3(-17 + 3 * t, 14 - t, 22.0)
		camera.look_at(Vector3(-7.3, 12.5 + t * 0.48, 5))
		camera.fov = 34.0
	else:
		var dolly := smoothstep(1.11, 3.46, t)
		camera.position = LENS.lerp(Vector3(-21, 17, 47), 1.0 - dolly)
		camera.look_at(Vector3(-6, 11.6, 3).lerp(Vector3(-11, 20, 3), smoothstep(2.8, 3.86, t)))
		camera.fov = 39.0
	fx.begin_frame()
	fx._stamp(FX.Form.HALO, ball.position, 4.5, GOLD, 0.53)
	if t >= STRIKE:
		for i in 22:
			var a := t - 0.019 * i
			var weight := 1.0 - i / 22.0
			fx._ribbon(_path(maxf(STRIKE, a - 0.019)), _path(maxf(STRIKE, a)),
				1.27 * weight, CORAL.lerp(GOLD, weight), weight)
		var pulse := clampf((t - STRIKE) / 0.82, 0, 1)
		for i in 36:
			var direction := Vector3(cos(i * 2.4), sin(i * 2.4), 0.6)
			var point := CONTACT + direction * pulse * (8.0 + sin(i) * 4.0)
			fx._stamp(FX.Form.STAR, point, 1.23, CORAL if i % 2 else GOLD, 1.0 - pulse)
	fx.end_frame()
