extends Node3D

const AttackSpell := preload("res://arcade/attack_spell.gd")
const BossActor := preload("res://view/boss_actor.gd")
const Models := preload("res://view/gwen_model.gd")

var _models: Dictionary[int, Node3D] = {}


func render_run(run, camera: Camera3D, showroom: bool, reduced_motion: bool) -> void:
	var seen := {}
	if not showroom:
		for player in run.contact_drivers():
			var shot: AttackSpell = player.attack_spell
			if shot == null:
				continue
			var model := _model_for(player.player_index, shot.kind)
			_render_shot(run, shot, model, camera, reduced_motion)
			seen[player.player_index] = true
	for index in _models.keys():
		if not seen.has(index):
			_models[index].queue_free()
			_models.erase(index)


func _model_for(index: int, kind: String) -> Node3D:
	var model: Node3D = _models.get(index)
	if model != null and model.get_meta("kind") == kind:
		return model
	if model != null:
		model.queue_free()
	model = Models.flying_saw() if kind == AttackSpell.SAW else Models.eagle_projectile()
	model.name = "ScieCirculaire" if kind == AttackSpell.SAW else "Aigle"
	model.set_meta("kind", kind)
	add_child(model)
	_models[index] = model
	return model


func _render_shot(run, shot: AttackSpell, model: Node3D, camera: Camera3D, reduced_motion: bool) -> void:
	var lane: float = shot.position.x / run.LANE_WIDTH
	var pose := BossActor.road_pose(run.road_z, lane, shot.absolute_z() - run.road_z, shot.position.y, camera)
	var onward := Vector3(shot.direction.x, shot.direction.y, -shot.direction.z)
	var up := Vector3.FORWARD if absf(onward.y) > 0.96 else Vector3.UP
	pose.basis *= Basis.looking_at(onward, up)
	model.transform = pose
	if reduced_motion:
		return
	if shot.kind == AttackSpell.SAW:
		model.rotate_object_local(Vector3.BACK, 39.0 * shot.age)
	else:
		var flap := 0.62 * sin(shot.age * 7.0 * TAU)
		model.get_node("LeftWing").rotation.z = -flap
		model.get_node("RightWing").rotation.z = flap
