extends "res://view/road_view.gd"
## Les changements de paysage sont trop rapprochés pour construire les
## tronçons à chaque coupe. Garder les prises à venir invisibles dans ce monde.

var _prepared: Dictionary[Run, Dictionary] = {}
var _encounters: Dictionary[Run, BossView] = {}


func prepare_encounter(run: Run) -> void:
	var actor := BossView.new()
	actor.reduced_motion = _stage.reduced_motion
	add_child(actor)
	actor.rotation.y = PI
	actor.render_run(run, _stage.camera, false)
	_encounters[run] = actor


func hide_encounters() -> void:
	for actor: BossView in _encounters.values():
		actor.hide()
		actor.rotation.y = 0


func begin_shot(run: Run, coach: String) -> void:
	clear_partner()
	set_coach(coach)
	if _encounters.has(run):
		_boss_view.hide()
		_boss_view.queue_free()
		_boss_view = _encounters[run]
		_encounters.erase(run)
		_boss_view.show()


func prepare_cut(run: Run, deadline: int) -> bool:
	var sections: Dictionary = _prepared.get_or_add(run, {})
	var first := floori(run.road_z / Section.CHUNK) - 1
	for index in range(first, first + 2 + CHUNKS_AHEAD[_detail]):
		if super._opening_section(run, index):
			continue
		if not sections.has(index):
			sections[index] = _new_section(index)
			sections[index].begin_build(run, index, _road_paint)
		var section: Section = sections[index]
		while not section.advance_build(1, deadline):
			if Time.get_ticks_usec() >= deadline:
				return false
	return true


func _opening_section(run, index: int) -> Section:
	if not _prepared.has(run) or not _prepared[run].has(index):
		return super._opening_section(run, index)
	var section: Section = _prepared[run][index]
	_prepared[run].erase(index)
	# Une image lente peut amener la coupe avant la fin du dernier tronçon.
	while not section.advance_build(Section.CHUNK / 4):
		pass
	return section


func discard_unused(run: Run) -> void:
	if _prepared.has(run):
		for section: Section in _prepared[run].values():
			section.queue_free()
		_prepared.erase(run)
