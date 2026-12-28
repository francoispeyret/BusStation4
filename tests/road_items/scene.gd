extends "../support/check_group.gd"

const Pixel := preload("res://ui/pixel.gd")
const Run := preload("res://arcade/run.gd")
const Audio := preload("res://audio/arcade_audio.gd")
const Scene := preload("res://arcade.tscn")
const Models := preload("res://view/road_item_models.gd")
const FRAME := 1.0 / 60.0


func check_scene() -> void:
	var arcade := Scene.instantiate()
	var temp := OS.get_temp_dir().path_join("bs4-road-items-%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(temp)
	arcade.storage_dir = temp
	_tree.root.add_child(arcade)
	arcade.set_physics_process(false)
	arcade.screen = arcade.Screen.DRIVING
	arcade._show_drive()
	var run: Run = arcade.run
	run.start(41)
	run.speed = 55.0
	run.objects.clear()
	var types := ["ticket", "shield", "radar", "rockfall"] + Run.RARE_HAZARDS + ["alien"]
	for i in types.size():
		run.objects.append({"id": i, "type": types[i], "lane": 0.0, "z": 24.0 + i * 12.0, "passed": false})
	run.objects[2].merge({"lane_count": 3, "speed_limit": 60})
	run.objects.append({"id": types.size(), "type": "radar", "lane": 0.5, "z": 108.0, "passed": false,
		"lane_count": 2, "speed_limit": 90})
	var oil_id := types.size() + 1
	run.objects.append({"id": oil_id, "type": Run.OIL_SPILL, "lane": 1.0, "z": 17.0, "passed": false})
	run.objects.append({"id": oil_id + 1, "type": "oil", "lane": -1.0, "z": 17.0, "passed": false})
	var road := arcade.get_node("Road")
	road.render_run(run)
	for kind: String in Run.FOOTPRINTS.keys() + ["ramp", "radar"]:
		var mesh: Mesh = road._props.model(kind)
		_check(mesh != null and mesh.get_surface_count() > 0 and mesh.get_aabb().size.length_squared() > 0.0,
			"Le modèle de route est disponible pour " + kind)
	var slick: MeshInstance3D = road._visible_props.get(oil_id)
	var water: MeshInstance3D = road._visible_props.get(oil_id + 1)
	_check(slick != null and water != null and slick.mesh is ArrayMesh and slick.mesh != water.mesh
		and slick.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		and slick.mesh.get_aabb().size.y < 0.10, "La flaque d’huile a un maillage plat distinct de l’eau")
	var film := slick.get_active_material(0) as ShaderMaterial
	var wet := water.get_active_material(0) as ShaderMaterial
	_check(film != null and film.shader == preload("res://view/items/oil_film.gdshader")
		and slick.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV] != null
		and wet != null and wet.shader != film.shader and wet.get_shader_parameter("wet_surface"),
		"Seule l’huile porte les reflets irisés, l’eau garde son aspect mouillé")
	var minimum_depth := {"shield": 0.35, "hypnosis": 0.5, "alien": 0.6, "stop_sign": 0.3}
	for i in types.size():
		var prop: MeshInstance3D = road._visible_props.get(i)
		var surfaces := 3 if types[i] == "radar" else 2
		_check(prop != null and prop.mesh != null and prop.mesh.get_surface_count() == surfaces,
			"Maillage et signalétique affichés pour " + types[i])
		if types[i] in minimum_depth and prop != null and prop.mesh != null:
			_check(_prop_body_depth(prop.mesh, types[i] == "stop_sign") > minimum_depth[types[i]],
				"Le corps présente du relief pour " + types[i])
	var radar: MeshInstance3D = road._visible_props[2]
	var other_radar: MeshInstance3D = road._visible_props[types.size()]
	var radar_mesh := radar.mesh
	var bounds := radar_mesh.get_aabb()
	_check(bounds.size.y > 4.0 and bounds.size.x > 3.0 * Run.LANE_WIDTH
		and is_equal_approx(bounds.size.x - other_radar.mesh.get_aabb().size.x, Run.LANE_WIDTH),
		"Le portique s’élargit d’une voie sans changer sa hauteur")
	var status := Models.RADAR_STATUS_SURFACE
	_check(radar.get_surface_override_material(status) != null, "Le radar est vert en dessous de sa limite")
	run.speed = 90.0
	road.render_run(run)
	_check(radar.get_surface_override_material(status) == null and radar.mesh == radar_mesh
		and other_radar.get_surface_override_material(status) != null,
		"À 90 km/h, le radar à 60 passe au rouge et celui à 90 reste vert")
	var flash := arcade.get_node("%RadarFlash") as ColorRect
	_check(not flash.visible, "Le radar ne flashe pas avant le franchissement")
	run.distance = 250.0
	run.objects[2].z = 0.1
	run.objects[2].lane = -1.0
	arcade._physics_process(FRAME)
	_check(not arcade.get_node("%Notice").visible, "Le radar ne déclenche pas de notification")
	_check(arcade.get_node("%ScoreGains").get_child_count() == 0,
		"Ni les mètres ni la pénalité du radar ne font apparaître de gain")
	var camera: Camera3D = road._stage.camera
	var projected := camera.unproject_position(radar.to_global(Vector3(0, Models.RADAR_PANEL_Y, 0.32)))
	var origin: Vector2 = flash.material.get_shader_parameter("origin")
	_check(flash.visible and origin.is_equal_approx((projected / flash.size).clamp(Vector2.ZERO, Vector2.ONE)),
		"L’éclair part du portique en excès, sur la gauche de la route")
	flash._process(0.0)
	flash._process(0.25)
	_check(not flash.visible, "L’éclair s’efface en moins d’un quart de seconde")
	arcade.get_node("%Notice").reset_notices()
	run.objects[1].z = 0.1
	arcade._physics_process(FRAME)
	_check(arcade.get_node("%Notice").text == "Bouclier activé · +53 pts"
		and arcade.get_node("%Effect").text == "Bouclier actif", "Le HUD annonce la protection dès le ramassage")
	var combo = arcade.get_node("%Combo")
	_check(combo.accessibility_name == "COMBO ×1,05" and combo._gain_text == "+0,05",
		"Le ramassage actualise le multiplicateur et affiche le gain")
	_test_shield_effect(arcade, road, run)
	_test_bumper_feedback(arcade, run)
	_test_score_gains(arcade, run)
	var options := arcade.get_node("%CabinetOptions")
	options._change("reduced_motion", true)
	arcade.get_node("%Notice").reset_notices()
	run.start(41)
	run.distance = 250.0
	run.objects.assign([{"id": 0, "type": "radar", "lane": 0.0, "z": 0.1, "passed": false, "speed_limit": 40}])
	arcade._physics_process(FRAME)
	_check(not flash.visible and not arcade.get_node("%Notice").visible,
		"Les animations réduites masquent aussi l’éclair")
	run.contacts.encounter({"type": "ticket"})
	arcade._render_drive_road(run)
	var gain: Label = arcade.get_node("%ScoreGains").get_child(0)
	var position := gain.position
	run.time += 0.6
	arcade._render_drive_road(run)
	_check(gain.is_visible_in_tree() and gain.position.is_equal_approx(position)
		and gain.scale.is_equal_approx(Vector2.ONE * Pixel.UI_SCALE),
		"Les animations réduites conservent le montant sans grossissement ni dérive")
	arcade.queue_free()
	await preload("../support/audio_cleanup.gd").drain(_tree)
	for filename in DirAccess.get_files_at(temp):
		DirAccess.remove_absolute(temp.path_join(filename))
	DirAccess.remove_absolute(temp)


func _check_ticket_preview(gains: Control, ticket: Label) -> void:
	var preview := SubViewport.new()
	_tree.root.add_child(preview)
	gains.add_start_previews(preview)
	var prepared := false
	for label: Label in preview.get_children():
		if label.get_theme_font_size("font_size") == ticket.get_theme_font_size("font_size"):
			prepared = label.get_theme_font("font") == ticket.get_theme_font("font") \
				and label.get_theme_constant("outline_size") == ticket.get_theme_constant("outline_size") \
				and label.get_theme_constant("shadow_outline_size") == ticket.get_theme_constant("shadow_outline_size")
	_check(prepared and is_equal_approx(preview.get_oversampling(), ticket.get_viewport().get_oversampling()),
		"Le chargement prépare la police du ticket et ses deux contours à la résolution de la fenêtre")
	preview.free()


func _test_score_gains(arcade: Node, run: Run) -> void:
	var gains := arcade.get_node("%ScoreGains")
	arcade._reset_run_ui()
	_check(gains.get_child_count() == 0, "Les gains de la course précédente sont effacés au départ")
	run.start(41)
	run.objects.clear()
	run.spawns.add_object(0.0, 0.1, "ticket")
	run.spawns.add_object(1.0, -4.6, "barrier")
	run.spawns.add_object(-1.0, -4.6, "oil")
	arcade._physics_process(FRAME)
	_check(gains.get_child_count() == 2, "Un ramassage et deux esquives groupées ont chacun leur montant")
	if gains.get_child_count() != 2:
		return
	var ticket: Label = gains.get_child(0)
	_check_ticket_preview(gains, ticket)
	var dodge: Label = gains.get_child(1)
	_check(ticket.text == "+126pts" and dodge.text == "+22pts" and not ticket.get_rect().intersects(dodge.get_rect()),
		"Les deux gains intègrent le combo et apparaissent de part et d’autre du bus")
	_check(ticket.get_theme_color("font_color") == preload("res://ui/pixel.gd").GOLD and dodge.get_theme_color("font_color") == preload("res://ui/pixel.gd").GOLD,
		"Les petits et les gros gains s’affichent en jaune")
	gains.add_gain(run, 50)
	var medium: Label = gains.get_child(2)
	_check(dodge.get_theme_font_size("font_size") < medium.get_theme_font_size("font_size")
		and medium.get_theme_font_size("font_size") < ticket.get_theme_font_size("font_size")
		and ticket.get_theme_font_size("font_size") == 40,
		"La taille progresse de 22 à 50 points et conserve son maximum pour le ticket de 126 points")
	var road := arcade.get_node("Road")
	var side: int = ticket.side
	var start := run.time
	var initial: Vector2 = ticket.position + ticket.pivot_offset - road.score_anchor(run, side)
	run.lane_x = 1.0
	run.time = start + 0.75
	arcade._render_drive_road(run)
	var drift: Vector2 = ticket.position + ticket.pivot_offset - road.score_anchor(run, side)
	_check(initial.x * side > 0.0 and (drift.x - initial.x) * side > 0.0 and absf(drift.y) < 20.0,
		"Le gain suit le changement de voie et s’éloigne du flanc choisi")
	run.time = start + 1.3
	arcade._render_drive_road(run)
	_check(ticket.modulate.a > 0.0 and ticket.modulate.a < 1.0, "Le gain s’estompe en fin de parcours")
	run.time = start + 1.5
	arcade._render_drive_road(run)
	_check(gains.get_child_count() == 0, "Les gains disparaissent après 1,5 s de course")

	run.start(41)
	run.objects.clear()
	run.speed = 90.0
	run.jumps.take_off()
	run.step(0.15, 1.0, false)
	arcade._render_drive_road(run)
	_check(gains.get_child_count() == 2 and gains.get_child(0).text == "+110pts" and gains.get_child(1).text == "+58pts",
		"Le saut et le tonneau affichent chacun leur gain une seule fois")
	var coach: Node3D = road._stage.coach
	var pivot := coach.to_global(Vector3.UP * float(road._stage.model.height) * 0.5)
	var camera: Camera3D = road._stage.camera
	var middle: Vector2 = (road.score_anchor(run, -1) + road.score_anchor(run, 1)) * 0.5
	_check(absf(middle.x - camera.unproject_position(pivot).x) < 1.0,
		"Pendant le tonneau, les gains restent centrés sur l’axe de rotation du bus")
	arcade._reset_run_ui()


func _test_bumper_feedback(arcade: Node, run: Run) -> void:
	run.start(41)
	run.objects.clear()
	run.traffic.clear()
	var notice := arcade.get_node("%Notice")
	var hits := ["bumper", "barrier", "rockfall", "rockfall"]
	var protection := [1.0, 0.75, 0.25, 0.0]
	for i in hits.size():
		notice.reset_notices()
		run.spawns.add_object(run.lane_x, 1.0, hits[i])
		arcade._physics_process(FRAME)
		_check(run.bumper_health == protection[i], "Le pare-choc absorbe la part prévue du choc.")
		match i:
			1, 2:
				_check(run.health == Run.MAX_HEALTH and run.combo_hundredths == 105
					and notice.text.ends_with("Pare-choc touché"),
					"Un choc absorbé signale le pare-choc et préserve le combo.")
			3:
				_check(run.health == 2.75 and run.combo_hundredths == 100,
					"Seul le surplus de dégâts atteint les cœurs et réinitialise le combo.")
				notice.advance(notice._duration)
				_check(notice.text == "Éboulis · Pare-choc touché · −¼ cœur",
					"Le HUD affiche exactement la part du choc qui atteint les cœurs.")


func _prop_body_depth(mesh: Mesh, is_stop_sign: bool) -> float:
	var vertices: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var min_z := INF
	var max_z := -INF
	for vertex in vertices:
		# Mesurer l’octogone du STOP, à l’écart de son pied et de son support.
		if not is_stop_sign or (vertex.y > 0.9 and absf(vertex.x) > 0.5):
			min_z = minf(min_z, vertex.z)
			max_z = maxf(max_z, vertex.z)
	return max_z - min_z


func _test_shield_effect(arcade: Node, road: Node3D, run: Run) -> void:
	var shield: Node3D = road._effects._shield
	var panel: MeshInstance3D = shield._panel
	var coach: Node3D = road._stage.coach
	var camera: Camera3D = road._stage.camera
	var mount := coach.global_transform.affine_inverse() * panel.global_transform
	var top := panel.to_global(Vector3(0, 1.10, -0.46))
	_check(panel.is_visible_in_tree() and mount.origin.z < -float(road._stage.model.headlamp[2])
		and camera.is_position_in_frustum(top), "Le bouclier apparaît devant le bus, dans le cadre de la caméra")
	run.world_heading += 0.3
	run.heading += 0.3
	run.jump_height = 1.8
	road.render_run(run)
	_check(mount.is_equal_approx(coach.global_transform.affine_inverse() * panel.global_transform),
		"Le bouclier reste fixé à l’avant quand le bus pivote et décolle")
	run.jump_height = 0.0

	arcade.get_node("%Notice").reset_notices()
	run.objects.clear()
	run.objects.append({"id": -1, "type": "barrier", "lane": run.lane_x, "z": 0.1, "passed": false})
	arcade._physics_process(FRAME)
	_check(not panel.visible and shield._burst.is_visible_in_tree() and shield._shards.size() > 1
		and run.health == Run.MAX_HEALTH and arcade.get_node("%Notice").text == "Bouclier brisé · Choc absorbé",
		"Le choc remplace le bouclier par des éclats et préserve les cœurs")
	var first: MeshInstance3D = shield._shards[0]
	var offset := first.position
	for i in 8:
		arcade._physics_process(FRAME)
	_check(shield._burst.visible and not first.position.is_equal_approx(offset), "Les éclats s’écartent après le choc")
	var pose := first.global_transform
	road.render_run(run)
	_check(first.global_transform.is_equal_approx(pose), "Le rendu des éclats suit l’horloge de course")
	for i in ceili(Run.SHIELD_BREAK_SECONDS / FRAME):
		arcade._physics_process(FRAME)
	_check(not shield._burst.visible and not panel.visible, "Les éclats disparaissent après l’impact")
	var crack: AudioStreamWAV = arcade.get_node("Audio")._samples.get("shield_used")
	_check(crack == Audio.SHIELD_BREAK and crack.get_length() > 0.6 and crack.loop_mode == AudioStreamWAV.LOOP_DISABLED,
		"Le craquement importé est associé à la rupture du bouclier")
