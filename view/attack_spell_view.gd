extends Node3D

const AttackSpell := preload("res://arcade/attack_spell.gd")
const BossActor := preload("res://view/boss_actor.gd")
const Models := preload("res://view/gwen_model.gd")
const SurferBall := preload("res://view/surfer_ball_mesh.gd")

# Deux projectiles identiques peuvent coexister en coop. Seules les poses sont individuelles.
var _saws: Array[Node3D] = []
var _eagles: Array[Node3D] = []
var _balls: Array[Node3D] = []


func _ready() -> void:
	_prepare_pair(_saws, Models.flying_saw(), "ScieCirculaire")
	_prepare_pair(_eagles, Models.eagle_projectile(), "Aigle")
	var ball := MeshInstance3D.new()
	ball.mesh = SurferBall.projectile()
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_prepare_pair(_balls, ball, "BallonDePlage")


func _prepare_pair(pool: Array[Node3D], first: Node3D, label: String) -> void:
	first.name = label
	first.hide()
	pool.append(first)
	pool.append(first.duplicate())
	for model in pool:
		add_child(model)


func add_previews(parent: Node3D) -> void:
	for source in [_saws[0], _eagles[0], _balls[0]]:
		var copy: Node3D = source.duplicate()
		parent.add_child(copy)
		copy.show()


func render_run(run, camera: Camera3D, showroom: bool, reduced_motion: bool) -> void:
	var drivers: Array = [] if showroom else run.contact_drivers()
	for index in _saws.size():
		var shot: AttackSpell
		for player in drivers:
			if player.player_index == index:
				shot = player.attack_spell
				break
		var model: Node3D
		if shot != null:
			match shot.kind:
				AttackSpell.SAW: model = _saws[index]
				AttackSpell.EAGLE: model = _eagles[index]
				AttackSpell.BALL: model = _balls[index]
		_saws[index].visible = model == _saws[index]
		_eagles[index].visible = model == _eagles[index]
		_balls[index].visible = model == _balls[index]
		if model != null:
			_render_shot(run, shot, model, camera, reduced_motion)


func _render_shot(run, shot: AttackSpell, model: Node3D, camera: Camera3D, reduced_motion: bool) -> void:
	var lane: float = shot.position.x / run.LANE_WIDTH
	var pose := BossActor.road_pose(run.road_z, lane, shot.absolute_z() - run.road_z, shot.position.y, camera)
	var onward := Vector3(shot.direction.x, shot.direction.y, -shot.direction.z)
	var up := Vector3.FORWARD if absf(onward.y) > 0.96 else Vector3.UP
	pose.basis *= Basis.looking_at(onward, up)
	model.transform = pose
	if shot.kind == AttackSpell.EAGLE:
		var flap := 0.0 if reduced_motion else 0.62 * sin(shot.age * 7.0 * TAU)
		model.get_node("LeftWing").rotation.z = -flap
		model.get_node("RightWing").rotation.z = flap
	elif not reduced_motion:
		if shot.kind == AttackSpell.BALL:
			model.rotate_object_local(Vector3.LEFT, AttackSpell.BALL_BOUNCES * TAU * shot.progress)
		else:
			model.rotate_object_local(Vector3.BACK, 39.0 * shot.age)
