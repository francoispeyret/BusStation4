extends SceneTree

const Run := preload("res://arcade/run.gd")
const Coop := preload("res://arcade/coop_run.gd")
const RoadView := preload("res://view/road_view.gd")
const Hazards := Run.RoadHazards

var failed := false
var road := RoadView.new()


func _initialize() -> void:
	_test.call_deferred()


func _check(condition: bool, label: String) -> void:
	if not condition:
		failed = true
		printerr(label)


func _test() -> void:
	root.add_child(road)
	for kind: String in Run.FOOTPRINTS.keys() + Hazards.DEFINITIONS.keys():
		_test_contact(kind)
	_test_gates()
	_test_coop()
	_test_visibility()
	road.free()
	if not failed:
		print("Réactions des objets, passages sans contact et visibilité des motifs vérifiés.")
	quit(1 if failed else 0)


func _render(run: Run) -> void:
	road._update_props(run)
	road._effects.render_run(run, road._stage.coach, road._stage.model, RoadView.Biomes.shoulder_color_at.bind(run))


func _test_contact(kind: String) -> void:
	var run := Run.new(true, false)
	run.start(21)
	run.objects.clear()
	run.spawns.add_object(0.0, 0.1, kind)
	var item := run.objects[0]
	var state := run.spawns._placement_rng.state
	run.contacts.check_objects(0.0)
	run.contacts.check_objects(0.0)
	var expected := [kind, "spell_warp"] if kind == "warp" else [kind]
	_check(run.impacts.map(func(hit): return hit.type) == expected, "Un seul contact et ses effets sur " + kind)
	_check(run.spawns._placement_rng.state == state, "Aucun tirage de placement au choc sur " + kind)
	var persistent := (kind in ["pothole", "rockfall"] or kind in Hazards.DEFINITIONS) and kind != Hazards.DELIVERY_BOX
	_check(run.objects.has(item) == persistent, "Persistance de " + kind)
	run._advance_clock(0.12)
	_render(run)
	var effects := road._effects
	if kind in RoadView.RoadCreature.SCENES:
		var animal: MeshInstance3D = road._visible_props[item.id]
		_check(animal.position.y > 1.0 and run.dodging and run.health == Run.MAX_HEALTH, "Bond de " + kind)
		road.set_reduced_motion(true)
		_render(run)
		_check(is_zero_approx(animal.position.y), "Pas de sursaut en animations réduites pour " + kind)
		road.set_reduced_motion(false)
		_render(run)
	else:
		_check(effects._debris.count > 0 or effects._contact_spark_count > 0 or not effects._drawn.is_empty(),
			"Réaction visuelle absente pour " + kind)
	if persistent:
		var prop: MeshInstance3D = road._visible_props[item.id]
		var pose := prop.transform
		_render(run)
		_check(prop.transform.is_equal_approx(pose), "La pose reste stable en pause pour " + kind)
	run._advance_clock(1.0)
	_render(run)
	_check(run.impacts.is_empty() and not effects._debris.visible and not effects._contact_sparks.visible
		and effects._drawn.is_empty(), "Fin des effets de " + kind)
	run.objects.clear()
	road._update_props(run)


func _test_gates() -> void:
	var run := Run.new(true, false)
	run.start(21)
	run.objects.clear()
	var flashes := []
	run.radar_speeding.connect(func(lane: float, z: float): flashes.append(Vector2(lane, z)))
	run.spawns.add_object(0.0, 0.0, "radar", {"speed_limit": 40})
	run.contacts.check_objects(0.0)
	run.spawns.add_object(0.0, 0.0, "ramp")
	run.contacts.check_objects(0.0)
	_check(flashes.size() == 1 and run.jump_height > 0.0 and run.impacts.is_empty(),
		"Le radar déclenche son flash et le tremplin le saut, sans effet de collision.")


func _test_coop() -> void:
	var race := Coop.new()
	race.start(42)
	var a := race.players[0]
	var b := race.players[1]
	a.objects.clear()
	a.spawns.add_object(0.0, 0.1, "duck")
	var item := a.objects[0]
	b.lane_x = 0.0
	b.contacts.check_objects(0.0)
	b._advance_clock(0.26)
	road._update_props(a)
	var duck: MeshInstance3D = road._visible_props[item.id]
	_check(duck.position.y > 3.0 and a.impacts.is_empty() and not item.passed,
		"Le contact de J2 anime le canard partagé et laisse la collision de J1 disponible.")
	a.lane_x = 0.0
	a.contacts.check_objects(0.0)
	_check(a.impacts.size() == 1 and item.passed, "Le deuxième passage déclenche son propre rebond.")
	a.objects.clear()
	a.spawns.add_object(0.0, 0.1, "rockfall")
	b.active_bonus = "ghost"
	b.contacts.check_objects(0.0)
	a.jump_height = 2.0
	a.contacts.check_objects(0.0)
	_check(a.impacts.size() == 1 and b.impacts.size() == 1, "Ni le fantôme ni le saut ne déclenchent un choc.")


func _test_visibility() -> void:
	for wide in [false, true]:
		var run := Run.new(true, false, wide)
		run.start(21)
		run.objects.clear()
		run.spawns.add_object(0.0, 245.0, "barrier")
		run.spawns.add_object(0.0, 350.0, "cone")
		road._update_props(run)
		_check(road._visible_props.size() == 1 and road._visible_props.has(run.objects[0].id)
			and run.objects.size() == 2, "Les objets préchargés au-delà de 245 m attendent avant le rendu.")
