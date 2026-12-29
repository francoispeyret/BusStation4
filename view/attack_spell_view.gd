extends Node3D

const AttackSpell := preload("res://arcade/attack_spell.gd")
const BossActor := preload("res://view/boss_actor.gd")
const Models := preload("res://view/gwen_model.gd")
const SurferBall := preload("res://view/surfer_ball_mesh.gd")
const Items := preload("res://view/road_item_models.gd")
const ProjectileFX := preload("res://view/projectile_fx.gd")
const PaintedMesh := preload("res://view/painted_mesh.gd")

# Les deux premiers modèles restent réservés à J1 et J2. Les suivants se réutilisent par paire.
var _saws: Array[Node3D] = []
var _twins: Array[Node3D] = []
var _eagles: Array[Node3D] = []
var _ultras: Array[Node3D] = []
var _balls: Array[Node3D] = []
var _bikes: Array[Node3D] = []
var _used: Dictionary[Node3D, bool] = {}
var _fx := ProjectileFX.new()


func _ready() -> void:
	_prepare_pair(_saws, Models.flying_saw(), "ScieCirculaire")
	_prepare_pair(_twins, Models.flying_saw(), "SecondeScie")
	_prepare_pair(_eagles, Models.eagle_projectile(), "Aigle")
	var dark := Models.eagle_projectile()
	var feather := StandardMaterial3D.new()
	feather.cull_mode = BaseMaterial3D.CULL_DISABLED
	feather.albedo_color = Color("#170b21")
	var streak := StandardMaterial3D.new()
	streak.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	streak.albedo_color = Color("#ff1539")
	for part: MeshInstance3D in dark.get_children():
		part.material_override = streak if part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF else feather
	dark.hide()
	for i in 6:
		var bird := dark if i == 0 else dark.duplicate()
		bird.name = "UltraAigle%d" % i
		_ultras.append(bird)
		add_child(bird)
	var ball := MeshInstance3D.new()
	ball.mesh = SurferBall.projectile()
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_prepare_pair(_balls, ball, "BallonDePlage")
	var bike := MeshInstance3D.new()
	bike.mesh = Items.bike_mesh(false)
	_prepare_pair(_bikes, bike, "Velo")
	add_child(_fx)


func _prepare_pair(pool: Array[Node3D], first: Node3D, label: String) -> void:
	first.name = label
	first.hide()
	pool.append(first)
	pool.append(first.duplicate())
	for model in pool:
		add_child(model)


func add_previews(parent: Node3D) -> void:
	# Les traînées utilisent un shader distinct des modèles des projectiles.
	var trail := PaintedMesh.preview_particle(parent, _fx)
	trail.set_instance_color(0, Color.WHITE)
	trail.set_instance_custom_data(0, Color(ProjectileFX.Form.HALO, 1.0, 0.0, 0.0))
	for source in [_saws[0], _eagles[0], _ultras[0], _balls[0], _bikes[0]]:
		var copy: Node3D = source.duplicate()
		parent.add_child(copy)
		copy.show()
	var bike := MeshInstance3D.new()
	bike.mesh = Items.bike_mesh(true)
	parent.add_child(bike)


func render_run(run, camera: Camera3D, showroom: bool, reduced_motion: bool) -> void:
	var drivers: Array = [] if showroom else run.contact_drivers()
	var count := 0
	for player in drivers:
		count += player.attack_spells.size()
	_fx.begin_frame(count)
	_used.clear()
	for player in drivers:
		var index: int = player.player_index
		for shot: AttackSpell in player.attack_spells:
			match shot.kind:
				AttackSpell.SAW, AttackSpell.SUPER_SAW:
					if not shot._boss_hit:
						_render_shot(index, run, shot, _saws, camera, reduced_motion)
					if shot.twin != null and not shot.twin.finished:
						_render_shot(index, run, shot.twin, _twins, camera, reduced_motion)
				AttackSpell.EAGLE, AttackSpell.SUPER_EAGLE, AttackSpell.MEGA_EAGLE:
					_render_shot(index, run, shot, _eagles, camera, reduced_motion)
				AttackSpell.ULTRA_EAGLE:
					for bird: AttackSpell in [shot, shot.left_wing, shot.right_wing]:
						if bird._remaining_hits > 0:
							_render_shot(index, run, bird, _ultras, camera, reduced_motion)
				AttackSpell.BALL:
					_render_shot(index, run, shot, _balls, camera, reduced_motion)
				AttackSpell.BIKE, AttackSpell.SUPER_BIKE:
					_render_shot(index, run, shot, _bikes, camera, reduced_motion)
	for pool in [_saws, _twins, _eagles, _ultras, _balls, _bikes]:
		for model: Node3D in pool:
			model.visible = _used.has(model)
	if not reduced_motion:
		for player in drivers:
			for hit in player.impacts:
				if hit.type == "spell_sparks" and hit.has("spell"):
					_fx.impact(hit, player.time - hit.start, run.road_z, camera)
	_fx.end_frame()


func _render_shot(index: int, run, shot: AttackSpell, pool: Array[Node3D], camera: Camera3D, reduced_motion: bool) -> void:
	while index < pool.size() and _used.has(pool[index]):
		index += 2
	while index >= pool.size():
		var extra := pool[0].duplicate() as Node3D
		pool.append(extra)
		add_child(extra)
	var model := pool[index]
	_used[model] = true
	var lane: float = shot.position.x / run.LANE_WIDTH
	var z: float = shot.absolute_z() - run.road_z
	var pose := BossActor.road_pose(run.road_z, lane, z, shot.position.y, camera)
	var onward := Vector3(shot.direction.x, shot.direction.y, -shot.direction.z)
	var up := Vector3.FORWARD if absf(onward.y) > 0.96 else Vector3.UP
	pose.basis *= Basis.looking_at(onward, up)
	model.transform = pose
	if shot.kind in AttackSpell.EAGLES:
		var phase := index * 0.55 if shot.kind == AttackSpell.ULTRA_EAGLE else 0.0
		var flap := 0.0 if reduced_motion else lerpf(0.66, 0.065, smoothstep(0.10, 0.28, shot.age)) \
			* sin(shot.age * 7.0 * TAU + phase)
		model.get_node("LeftWing").rotation.z = -flap
		model.get_node("RightWing").rotation.z = flap
	elif shot.kind in [AttackSpell.BIKE, AttackSpell.SUPER_BIKE]:
		model.mesh = Items.bike_mesh(shot.kind == AttackSpell.SUPER_BIKE)
		# Compenser la perspective pour garder les roues lisibles au loin.
		model.scale_object_local(Vector3.ONE * (1.0 + smoothstep(8.0, 50.0, z)))
		if shot.kind == AttackSpell.BIKE:
			var pivot := Vector3.UP * 0.76
			model.translate_object_local(pivot)
			model.rotate_object_local(Vector3.UP, 1.28)
			if not reduced_motion:
				model.rotate_object_local(Vector3.RIGHT, TAU * shot.progress)
			model.translate_object_local(-pivot)
		else:
			# Roue arrière au sol, roue avant levée. Le léger biais garde
			# le cadre lisible depuis la caméra de poursuite.
			var pivot := Vector3(0, Items.BIKE_RADIUS, 0.5 * Items.BIKE_WHEELBASE)
			model.translate_object_local(pivot)
			model.rotate_object_local(Vector3.UP, -0.61)
			model.rotate_object_local(Vector3.RIGHT, 0.64 if reduced_motion else 0.85 * sin(PI * shot.progress))
			model.translate_object_local(-pivot)
	elif not reduced_motion:
		if shot.kind == AttackSpell.BALL:
			model.rotate_object_local(Vector3.LEFT, AttackSpell.BALL_BOUNCES * TAU * shot.progress)
		else:
			model.rotate_object_local(Vector3.BACK, 39.0 * shot.age)
	_fx.shoot(index, run, shot, model.transform, camera, reduced_motion, is_same(pool, _twins))
