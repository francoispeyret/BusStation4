extends Node3D

const AttackSpell := preload("res://arcade/attack_spell.gd")
const BossActor := preload("res://view/boss_actor.gd")
const Models := preload("res://view/gwen_model.gd")

# Deux projectiles identiques peuvent coexister en coop. Seules les poses sont individuelles.
var _saws: Array[Node3D] = []
var _eagles: Array[Node3D] = []


func _ready() -> void:
	_prepare_pair(_saws, Models.flying_saw(), "ScieCirculaire")
	_prepare_pair(_eagles, Models.eagle_projectile(), "Aigle")


func _prepare_pair(pool: Array[Node3D], first: Node3D, label: String) -> void:
	first.name = label
	first.hide()
	pool.append(first)
	pool.append(first.duplicate())
	for model in pool:
		add_child(model)


func add_previews(parent: Node3D) -> void:
	for source in [_saws[0], _eagles[0]]:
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
		_saws[index].visible = shot != null and shot.kind == AttackSpell.SAW
		_eagles[index].visible = shot != null and shot.kind == AttackSpell.EAGLE
		if shot != null:
			var model := _saws[index] if shot.kind == AttackSpell.SAW else _eagles[index]
			_render_shot(run, shot, model, camera, reduced_motion)


func _render_shot(run, shot: AttackSpell, model: Node3D, camera: Camera3D, reduced_motion: bool) -> void:
	var lane: float = shot.position.x / run.LANE_WIDTH
	var pose := BossActor.road_pose(run.road_z, lane, shot.absolute_z() - run.road_z, shot.position.y, camera)
	var onward := Vector3(shot.direction.x, shot.direction.y, -shot.direction.z)
	var up := Vector3.FORWARD if absf(onward.y) > 0.96 else Vector3.UP
	pose.basis *= Basis.looking_at(onward, up)
	model.transform = pose
	if shot.kind == AttackSpell.SAW:
		if not reduced_motion:
			model.rotate_object_local(Vector3.BACK, 39.0 * shot.age)
	else:
		var flap := 0.0 if reduced_motion else 0.62 * sin(shot.age * 7.0 * TAU)
		model.get_node("LeftWing").rotation.z = -flap
		model.get_node("RightWing").rotation.z = flap
