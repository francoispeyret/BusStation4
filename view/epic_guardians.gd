extends Node3D
## Invocations attachées au pilote. Les trajectoires se déduisent de l’âge du
## sort et des cibles enregistrées par la simulation, même après une reprise.

const Epic := preload("res://arcade/epic_spell.gd")
const Road := preload("res://arcade/road.gd")
const Actor := preload("res://view/boss_actor.gd")
const FX := preload("res://view/projectile_fx.gd")
const Cat := preload("res://view/giants/seated_cat.gd")
const Turtle := preload("res://view/giants/turtle.gd")
const Rabbit := preload("res://view/giants/rabbit.gd")
const Griffin := preload("res://view/storm_griffin.gd")
const Armor := preload("res://view/turtle_armor.gd")
const Ball := preload("res://view/surfer_ball_mesh.gd")
const GOLD := Color("#ffd745")
const JADE := Color("#10ff97")
const CYAN := Color("#22daff")
const BLUE := Color("#503aff")
const PINK := Color("#ff3886")
const FORMS := {"ultra_rabbit": Rabbit, "ultra_turtle": Turtle, "ultra_cat": Cat,
	Epic.GIGA: Griffin, "armor": Armor}

var _models: Dictionary[String, Node3D] = {}
var _fx := FX.new()
var _camera: Camera3D
var _screen := Vector2.ZERO
var _reduced := false


func _ready() -> void:
	add_child(_fx)


func _model(kind: String, index: int) -> Node3D:
	var key := kind + str(index)
	if not _models.has(key):
		var node: Node3D
		if kind == "ball":
			var ball := MeshInstance3D.new()
			ball.mesh = Ball.projectile()
			ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node = ball
		else:
			node = FORMS[kind].new()
		node.name = key
		add_child(node)
		if node is Rabbit:
			node._glow.hide()
			node._rim.hide()
		for piece: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_models[key] = node
	var result := _models[key]
	result.show()
	return result


func render_run(run, camera: Camera3D, showroom: bool, reduced: bool, stage, partner_stage) -> void:
	for node: Node3D in _models.values():
		node.hide()
	_camera = camera
	_reduced = reduced
	_fx.begin_frame()
	if not showroom:
		_screen = camera.get_viewport().get_visible_rect().size
		var players: Array = run.contact_drivers()
		var armored := false
		for player in players:
			for kind: String in player.epics:
				if kind not in FORMS:
					continue
				var spell: Dictionary = player.epics[kind]
				var index: int = player.player_index
				var t: float = 0.0 if reduced else spell.age
				var left: float = spell.duration - spell.age
				var reveal := 1.0 if reduced else clampf(smoothstep(-0.02, 0.27, t) * smoothstep(0.0, 0.30, left), 0.001, 1.0)
				var model := _model(kind, index)
				match kind:
					"ultra_cat":
						_cat(model, run, spell, index, t, reveal)
					"ultra_rabbit":
						var coach = stage if player == run else partner_stage
						_rabbit(model, player, coach, t, reveal)
					"ultra_turtle":
						_turtle(model, run, players, stage, partner_stage, t, left, reveal, index, armored)
						armored = true
					Epic.GIGA:
						_griffin(model, run, spell, index, t, reveal)
	_fx.end_frame()


func _target(run, shot: Dictionary) -> Vector3:
	return Actor.road_pose(run.road_z, shot.lane, shot.z - run.road_z, shot.height, _camera).origin


func _screen_pose(x: float, y: float, depth: float, width: float, extent: float) -> Transform3D:
	var point := _camera.project_position(_screen * Vector2(x, y), depth)
	var span := minf(_screen.x, _screen.y * 1.72) * width
	var end := _camera.project_position(_screen * Vector2(x, y) + Vector2(span, 0.0), depth)
	var basis := _camera.global_basis.scaled(Vector3.ONE * point.distance_to(end) / extent)
	return Transform3D(basis, point)


func _cat(cat: Cat, run, spell: Dictionary, index: int, t: float, reveal: float) -> void:
	# La barre lumineuse sert de rebord au chat. La patte libre pointe vers le jeu.
	var side := 1.0 if index == 0 else -1.0
	var pose := _screen_pose(0.5 + side * (0.63 - 0.245 * reveal), 0.37, 4.0, 0.115, 26.0)
	pose.basis.x *= side
	# Tenir compte de la perspective en bord d’écran pour poser les pattes sur la barre.
	var pixels := pose.basis.y.length()
	var facing := Basis.looking_at(_camera.global_position - pose.origin, _camera.global_basis.y, true)
	cat.global_transform = Transform3D(facing.scaled_local(Vector3(side, 1, 1) * pixels), pose.origin)
	var strike := 0.0
	if not _reduced and not spell.shots.is_empty():
		var elapsed: float = t - spell.shots.back().start
		strike = 1.0 - smoothstep(0.0, 0.25, elapsed)
	cat.sample_spell(t, _reduced, strike)
	var paw := cat.to_global(cat.paw_position())
	var edge := pose * Vector3(-17.0, -0.5, 0.0)
	_fx._ribbon(edge, pose * Vector3(17.0, -0.5, 0.0), pixels * 1.8, PINK, 1.0)
	_fx._stamp(FX.Form.STAR, edge, pixels * 2.4, GOLD, 0.96)
	for shot: Dictionary in spell.shots:
		var age: float = spell.age - shot.start
		var target := _target(run, shot)
		if age < Epic.CAT_FLIGHT and not _camera.is_position_behind(target):
			var progress := age / Epic.CAT_FLIGHT
			var point := _ball_path(paw, target, progress)
			var ball := _model("ball", index)
			ball.position = point
			ball.rotation.x = -TAU * progress if not _reduced else 0.0
			ball.scale = Vector3.ONE * clampf(_camera.global_position.distance_to(point) * 0.068, 0.22, 1.48)
			_fx._stamp(FX.Form.HALO, point, 1.45 * ball.scale.x, GOLD, 0.72)
			if not _reduced:
				for j in 10:
					var f := 1.0 - j * 0.1
					var tail := _ball_path(paw, target, maxf(0.0, progress - 0.032 * (j + 1)))
					_fx._ribbon(tail, point, ball.scale.x * 0.48 * f, PINK.lerp(GOLD, f), f)
					point = tail
		elif age >= Epic.CAT_FLIGHT:
			_impact(target, (age - Epic.CAT_FLIGHT) / 0.30, PINK)


func _ball_path(paw: Vector3, target: Vector3, p: float) -> Vector3:
	# Répartir le trajet à l’écran, même pour la balle la plus lointaine.
	var from := _camera.unproject_position(paw)
	var to := _camera.unproject_position(target)
	var depth := lerpf(-_camera.to_local(paw).z, -_camera.to_local(target).z, p * p)
	var arc := Vector2.UP * (0.40 * _screen.y * p * (1.0 - p))
	return _camera.project_position(from.lerp(to, p) + arc, depth)


func _rabbit(rabbit: Rabbit, player, stage, t: float, reveal: float) -> void:
	if stage == null:
		rabbit.hide()
		return
	var coach: Transform3D = stage.coach.global_transform
	var side := -1.0 if player.player_index == 0 else 1.0
	var bob := absf(sin(t * 3.1))
	var anchor := coach * Vector3(side * 2.52, stage.model.height * 0.79 + bob * 0.42, 0.12)
	var basis := Basis.from_scale(Vector3(-side, 1, 1) * 0.066 * reveal) * Basis(Vector3.UP, -0.58)
	rabbit.global_transform = Transform3D(coach.basis * basis, anchor)
	rabbit.sample(t * 1.75, _reduced)
	_fx._stamp(FX.Form.RING, anchor, reveal * 1.28, PINK, 0.92, coach.basis)
	_fx._stamp(FX.Form.HALO, anchor + coach.basis.y, 1.72, PINK, 0.32)
	if _reduced:
		return
	# Une spirale de ressort comprime puis soulève le familier.
	var point := anchor
	for j in 36:
		var p := (j + 1.0) / 36.0
		var a := p * TAU * 3.0 - t * 5.0
		var next := anchor + coach.basis * Vector3(cos(a) * 0.57, -p * (0.68 + bob * 0.85), sin(a) * 0.57)
		_fx._ribbon(point, next, 0.13, PINK.lerp(GOLD, p), reveal * (1.0 - p * 0.65))
		point = next
	for j in 26:
		var p := fposmod(t * 0.94 + j * 0.618, 1.0)
		var a := j * 2.399 + t * 1.4
		var star := anchor + coach.basis * Vector3(cos(a) * 1.34, p * 3.10, sin(a) * 1.34)
		_fx._stamp(FX.Form.STAR, star, 0.30 * (1.0 - p), PINK if j % 3 else GOLD, 0.90 * reveal)


func _turtle(turtle: Turtle, run, players: Array, stage, partner_stage, t: float, left: float,
		reveal: float, index: int, armored: bool) -> void:
	var side := -1.0 if index == 0 else 1.0
	var lane: float = side * (run.road_half_width + 3.4) / Road.LANE_WIDTH
	var pose := Actor.road_pose(run.road_z, lane, 15.0, 0.0, _camera)
	var basis := Basis.from_scale(Vector3(-side, 1, 1) * 0.194 * reveal) * Basis(Vector3.UP, -0.44)
	turtle.transform = pose * Transform3D(basis, Vector3.ZERO)
	turtle.sample(t, _reduced)
	turtle._water.hide()
	var neck := turtle._rig.get_bone_pose(turtle._neck) * turtle._rig.get_bone_pose(turtle._head)
	var rest := turtle._rig.get_bone_global_rest(turtle._head)
	var mouth := turtle.transform * neck * rest.affine_inverse() * Vector3(23.26, 12.69, 6.23)
	_fx._stamp(FX.Form.HALO, mouth, 1.94, JADE, 0.65 * reveal)
	for bus in players:
		var source = stage if bus == run else partner_stage
		if not source or not source.coach.visible:
			continue
		var coach: Transform3D = source.coach.global_transform
		if not armored:
			var armor := _model("armor", bus.player_index) as Armor
			armor.fit(coach, source.model, t, left, _reduced)
		if _reduced:
			continue
		var center := coach * Vector3(0, source.model.height * 0.62, -source.model.length * 0.25)
		var current := mouth
		var strength := reveal * (0.92 - smoothstep(0.55, 1.64, t) * 0.64)
		for j in 26:
			var p := (j + 1.0) / 26.0
			var a := t * 9.0 - p * 14.0
			var point := mouth.lerp(center, p) + Vector3(cos(a), 1.72 + sin(a), 0.0) * sin(p * PI) * 0.74
			_fx._ribbon(current, point, 0.39, JADE.lerp(GOLD, p), strength)
			if j % 3 == 0:
				_fx._stamp(FX.Form.STAR, point, 0.64, GOLD, strength)
			current = point
		for i in 12:
			var p := fposmod(2.0 * t + i * 0.33, 1.0)
			var point := coach * Vector3(1.73 if i % 2 else -1.73, 1.3 + p * 2.5, (i - 5.5) * 0.51)
			var color := JADE if i % 3 else GOLD
			_fx._ribbon(point - Vector3.RIGHT * 0.20, point + Vector3.RIGHT * 0.20, 0.13, color, 1.0 - p)
			_fx._ribbon(point - Vector3.UP * 0.20, point + Vector3.UP * 0.20, 0.13, color, 1.0 - p)


func _griffin(griffin: Griffin, run, spell: Dictionary, index: int, t: float, reveal: float) -> void:
	var side := -1.0 if index == 0 else 1.0
	var turn := fposmod(t - 0.25, Epic.THUNDER_INTERVAL)
	var swing := (1.0 - smoothstep(0.06, 0.33, turn)) + smoothstep(0.44, Epic.THUNDER_INTERVAL, turn)
	var pose := _screen_pose(0.5 + side * (0.236 + sin(t * 1.63) * 0.028),
		0.326 + 0.021 * sin(7.5 * t) - 0.58 * (1.0 - reveal), 15.0, 0.37, 16.0)
	pose.basis.x *= -side
	pose.basis *= Basis.from_euler(Vector3(-0.04, 0.37, 0.07))
	griffin.global_transform = pose
	var hammer := griffin.sample(t, 0.0 if _reduced else swing)
	_fx._stamp(FX.Form.HALO, hammer, 3.2, CYAN, 0.35 + 0.3 * swing)
	_fx._stamp(FX.Form.STAR, hammer, 0.94, GOLD, 0.82)
	for shot: Dictionary in spell.shots:
		var age: float = spell.age - shot.start
		var target := _target(run, shot)
		if _camera.is_position_behind(target):
			continue
		if age < 0.29 and not _reduced:
			var alpha := 1.0 - smoothstep(0.08, 0.29, age)
			var current := hammer
			var width := clampf(hammer.distance_to(target) * 0.012, 0.38, 0.94)
			for i in 12:
				var p := (i + 1.0) / 12.0
				var a: float = i * 7.94 + shot.z * 1.69 + floorf(age * 20.0)
				var point := hammer.lerp(target, p) + Vector3(cos(a), sin(a * 1.58), 0.0) * sin(PI * p) * width * 2.8
				_fx._ribbon(current, point, width * 1.75, BLUE, alpha * 0.5)
				_fx._ribbon(current, point, width * 0.57, CYAN, alpha * 0.95)
				if i % 4 == 2:
					_fx._ribbon(point, point + Vector3(sin(a), -1.0, 0.0) * width * 3.0, width * 0.38, CYAN, alpha * 0.66)
				current = point
		_impact(target, age / 0.49, CYAN)


func _impact(point: Vector3, p: float, color: Color) -> void:
	if p >= 1.0:
		return
	var radius := 1.2 + 3.0 * p
	_fx._stamp(FX.Form.RING, point, radius, color, 1.0 - p)
	if _reduced:
		return
	_fx._stamp(FX.Form.HALO, point, radius * 2.15, color, 0.84 * (1.0 - p))
	for i in 9:
		var a := i * 2.399
		var end := point + Vector3(cos(a), 0.6 + 0.16 * (i % 5), sin(a)) * p * 3.7
		_fx._stamp(FX.Form.STAR, end, 0.85 * (1.0 - p), GOLD if i % 2 else color, 1.0 - p)
