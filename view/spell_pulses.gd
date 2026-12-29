extends MultiMeshInstance3D
## Les anneaux, les traînées et les étoiles d'un pilote partagent un seul dessin.
## Le temps de course pilote les poses, hors aspiration du warp avant le changement de décor.

const Run := preload("res://arcade/run.gd")
const Props := preload("res://view/road_props.gd")
const WarpBeam := preload("res://view/warp_beam.gd")
const CAPACITY := 256
const MAGNET_PULL_SECONDS := 0.70
const GOLD := Color("#ffb122")
const ICE := Color("#27dcff")
const PINK := Color("#ff318b")
const VIOLET := Color("#8757ff")
const LIME := Color("#9cff27")
const MINT := Color("#34ffcc")
const SUPER_FIELD := [PINK, GOLD, VIOLET, ICE, Color("#ff7759"), MINT]
const AIRSTYLE_COLORS := [
	[Color("#22f294"), LIME, ICE, GOLD],
	[Color("#109aff"), ICE, MINT, VIOLET],
	[Color("#9337ff"), PINK, ICE, GOLD],
	[GOLD, Color("#ff6944"), PINK, MINT],
]

var warp_tunnel := MeshInstance3D.new()
var warp_beam := WarpBeam.new()
var _count := 0
var _items: Array[MeshInstance3D] = []
var _used := 0
var _ripples: Array[MeshInstance3D] = []
var _ripple_count := 0
var _reduced := false


func _init() -> void:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://view/spell_pulses.gdshader")
	material_override = paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = QuadMesh.new()
	multimesh.instance_count = CAPACITY
	multimesh.visible_instance_count = 0
	var tunnel_paint := ShaderMaterial.new()
	tunnel_paint.shader = preload("res://view/warp_tunnel.gdshader")
	tunnel_paint.render_priority = 2
	warp_tunnel.material_override = tunnel_paint
	warp_tunnel.mesh = QuadMesh.new()
	warp_tunnel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	warp_tunnel.hide()
	add_child(warp_tunnel)
	add_child(warp_beam)
	hide()


func render_run(run: Run, coach: Transform3D, model: Dictionary, props: Props, reduced: bool) -> void:
	var spring_flight := not reduced and run.jump_scale == Run.SPRING_JUMP_SCALE and run.jump_height > 0.0
	if not visible and run.impacts.is_empty() and run.super_shield_charges == 0 and not spring_flight:
		return
	_count = 0
	_used = 0
	_ripple_count = 0
	_reduced = reduced
	if run.super_shield_charges > 0 and not run.finished and not run.alien_transport_active():
		_golden_shield(coach, model, run.super_shield_charges, run.time)
	if spring_flight:
		_spring_trails(coach, model, run)
	var warp_progress := WarpBeam.arrival(run)
	for hit in run.impacts:
		var p: float = (run.time - hit.start) / hit.duration
		if p < 0.0 or p >= 1.0:
			continue
		match hit.type:
			"airstyle":
				_airstyle(coach, model, _origin(run, hit), hit, p)
			"spell_jump":
				_jump(coach, model, _origin(run, hit), p, hit.second, hit.spring)
			"spell_magnet", "spell_super_magnet":
				_magnet(run, coach, model, props, hit, p)
			"shield_used":
				if hit.get("golden", false):
					_burst(coach * Vector3(0, model.height * 0.63, -model.headlamp[2]), p, GOLD, 4.8)
			"super_shield", "super_spring", "bumper":
				var tint: Color = Props.ROAD_ITEMS.PICKUP_COLORS.get(hit.type, MINT)
				_burst(coach.origin + Vector3.UP * 0.35, p, tint, 3.2)
	# Chaque bus descend dans son rayon, la caméra commune ne voit qu’un tunnel.
	warp_beam.hide()
	warp_tunnel.visible = warp_progress < 1.0 and not reduced and run.world_driver() == run
	if warp_tunnel.visible:
		warp_tunnel.position = coach.origin
		warp_tunnel.material_override.set_shader_parameter(&"progress", warp_progress)
	if warp_progress < 1.0:
		_warp(coach, model, warp_progress, run.jump_height)
	for i in range(_used, _items.size()):
		_items[i].hide()
	for i in range(_ripple_count, _ripples.size()):
		_ripples[i].hide()
	multimesh.visible_instance_count = _count
	visible = _count > 0 or _used > 0 or warp_tunnel.visible or warp_beam.visible


static func _origin(run: Run, record: Dictionary) -> Vector3:
	return Vector3(record.x, record.get("height", 0.0), run.road_z - record.z)


func _draw_piece(pose: Transform3D, tint: Color, strength: float, pattern: Color) -> void:
	if _count == CAPACITY or strength <= 0.001:
		return
	multimesh.set_instance_transform(_count, pose)
	multimesh.set_instance_color(_count, Color(tint, strength))
	multimesh.set_instance_custom_data(_count, pattern)
	_count += 1


func _star(point: Vector3, size: float, tint: Color, strength: float, stretch := 1.0, turn := 0.0) -> void:
	var axes := Basis.from_scale(Vector3(size, size * stretch, 1.0))
	_draw_piece(Transform3D(axes, point), tint, strength, Color(0, 0, fposmod(turn, 1.0), 0))


func _streak(tail: Vector3, head: Vector3, width: float, tint: Color, strength: float, taper: bool) -> void:
	var axis := head - tail
	if axis.length_squared() < 0.00001:
		return
	var axes := Basis.looking_at(axis, Vector3.RIGHT if absf(axis.normalized().y) > 0.95 else Vector3.UP)
	axes.z = axis
	axes.y *= width
	_draw_piece(Transform3D(axes, (head + tail) * 0.5), tint, strength, Color(0.18, float(taper), 0, 0))


func _ring(point: Vector3, radius: float, tint: Color, strength: float, count := 0, phase := 0.0,
		width := 0.25, vortex := false, tilt := -PI * 0.5) -> void:
	var axes := Basis(Vector3.RIGHT, tilt).scaled(Vector3.ONE * radius * (2.0 / 0.82))
	_draw_piece(Transform3D(axes, point), tint, strength,
		Color(1.0 if vortex else 0.5, count / 32.0, fposmod(phase, 1.0), width))


func _burst(center: Vector3, p: float, tint: Color, radius: float) -> void:
	if _reduced or p >= 1.0 or _count == CAPACITY:
		return
	for i in 32:
		var a := i * 2.399963
		var variation := fposmod(i * 0.414214, 1.0)
		var t := p / (0.65 + 0.35 * variation)
		if t >= 1.0:
			continue
		var reach := radius * (0.54 + 0.64 * variation) * t * (2.0 - t)
		var lift := t * (5.0 + 1.8 * (i % 3) - 5.2 * t)
		var point := center + Vector3(cos(a) * reach, lift, sin(a) * reach)
		var size := (0.65 + 0.54 * variation) * (1.0 - t * 0.85)
		_star(point, size, tint if i % 4 else Color("#fff9ba"), 1.0 - t * t, 1.38, t * 0.25)


func _airstyle(coach: Transform3D, model: Dictionary, landing: Vector3, hit: Dictionary, p: float) -> void:
	# L’onde reste au sol. Les ailes du pilote se déploient au-dessus des roues.
	var rank := 3 if hit.rarity == "EPIC" else 2 if hit.rarity == "R" else 1 if hit.rarity == "U" else 0
	var palette: Array = AIRSTYLE_COLORS[rank]
	var tint: Color = palette[0]
	var feathers := clampi(hit.figures, 3, 6 if rank == 3 else 4)
	var span := 2.6 + (feathers - 3) * 0.85 + rank * 0.36
	var strength := 1.0 - smoothstep(0.52, 1.0, p)
	if not _reduced:
		var shock := minf(1.0, p * 2.25)
		_ring(landing + Vector3.UP * 0.11, 1.6 + span * shock * (2.0 - shock), tint,
			1.0 - shock * shock, 8, shock, 0.42)
	for side: float in [-1, 1]:
		for i in feathers:
			var t := float(i) / (feathers - 1)
			var open := 0.55 if _reduced else smoothstep(0.05 * t, 0.19 + 0.05 * t, p)
			if open < 0.001:
				continue
			var base := Vector3(side * model.width * 0.45, model.height * 0.59 - t * 0.73, 0.25 + t * 1.06)
			var reach := Vector3(side * span * (1.0 - 0.42 * t), 2.6 - 2.0 * t, -1.75 + 2.15 * t)
			var tip := base + reach * open
			var across := tip - base
			var normal := Vector3(0, 0.65, 0.76)
			var axes := Basis(across, normal.cross(across).normalized() * 0.88, normal)
			var paint := tint.lerp(palette[i % palette.size()], 0.64)
			_draw_piece(coach * Transform3D(axes, base.lerp(tip, 0.5)), paint, strength, Color(0.32, 0, 0, 0))
			if not _reduced:
				_star(coach * tip, 0.76 - 0.32 * t, palette[(i + 1) % palette.size()], strength, 1.25, side * p * 0.4)
	if _reduced:
		return
	# Les grandes étoiles laissent des comètes, les petites retombent librement.
	for i in (feathers * 8 + rank * 10):
		var t := clampf((p - 0.14 * fposmod(i * 0.317, 1.0)) * 1.28, 0.0, 1.0)
		if t <= 0.0 or t >= 1.0:
			continue
		var point := coach * _comet(i, t, span, model.width)
		var hue: Color = palette[(i / 2) % palette.size()]
		var bright := i < feathers * 2
		if bright:
			var tail := coach * _comet(i, maxf(0.0, t - 0.16), span, model.width)
			_streak(tail, point, 0.34, hue, 1.0 - t * t, true)
		_star(point, 0.78 if bright else 0.32 + 0.06 * (i % 4),
			hue.lerp(Color.WHITE, 0.26 if bright else 0.0), 1.0 - t * t, 1.36, t)


static func _comet(i: int, t: float, span: float, width: float) -> Vector3:
	var side := 1.0 if i % 2 else -1.0
	var x := width * 0.45 + span * (0.48 + fposmod(i * 0.618, 1.0)) * t * (2.0 - t)
	var lift := t * (1.0 - t) * (4.0 + 10.0 * fposmod(i * 0.414, 1.0))
	return Vector3(side * x, 0.62 + lift, -0.5 + t * (2.0 + i % 7))


func _golden_shield(coach: Transform3D, model: Dictionary, charges: int, time: float) -> void:
	# Autant de pierreries que de chocs restants, visibles au-dessus du pare-brise.
	var crown := coach * Vector3(0, model.height * 1.10 + 0.32, -model.headlamp[2] - 0.9)
	for i in charges:
		var offset := i - (charges - 1) * 0.5
		var size := 0.65 if _reduced else 0.77 + 0.16 * sin(time * 5.0 + i)
		_star(crown + coach.basis.x * (offset * 0.55), size, GOLD, 1.0, 1.48)
	if not _reduced:
		var foot := coach * Vector3(0, 0.20, -model.headlamp[2] + 0.3)
		_ring(foot, model.width * 0.85, GOLD, 0.62, 6, time * 0.75, 0.37)


func _jump(coach: Transform3D, model: Dictionary, launch: Vector3, p: float, second: bool, spring: bool) -> void:
	var tint := LIME if spring else VIOLET if second else ICE
	var strength := 1.0 - smoothstep(0.15, 1.0, p)
	var radius := 1.6 if _reduced else 1.5 + (4.8 if spring else 3.2) * p * (2.0 - p)
	_ring(launch + Vector3.UP * 0.12, radius, tint, strength, 0, 0.0, 0.30)
	if _reduced:
		return
	_ring(launch + Vector3.UP * 0.18, radius * 0.83, tint, strength, 18, p, 0.54)
	_burst(launch, p, tint, radius)
	# Des impulsions partent des flancs et suivent le car pendant la montée.
	for i in 18:
		var side := 1.0 if i % 2 else -1.0
		var t := fposmod(p * 1.65 + i * 0.618034, 1.0)
		var point := coach * Vector3(side * (0.55 * model.width + t), 0.6 - 1.6 * t, (t - 0.28) * model.length)
		var streak := tint.lerp(GOLD if spring else PINK if second else MINT, 0.45 * (i % 3))
		_star(point, 0.35 * (1.0 - t), streak, strength, 8.0, side * 0.066)


func _spring_trails(coach: Transform3D, model: Dictionary, run: Run) -> void:
	# Les rubans se courbent avec la trajectoire puis s’écartent à la réception.
	var strength := smoothstep(0.0, 4.0, run.jump_height)
	var backward := Vector3.BACK.rotated(Vector3.UP, -run.world_heading)
	var opening := smoothstep(0.50, 0.95, run.jump_progress)
	for side: float in [-1, 1]:
		var start := coach * Vector3(side * 0.44 * model.width, 0.82, -model.taillamp[2])
		var previous := start
		for i in range(1, 21):
			var t := i / 20.0
			var a := TAU * (t * 0.85 - run.time * 1.36)
			var spread := t * (0.62 + 1.45 * opening) + sin(a) * 0.28 * t
			var lift := (run.jump_progress - 0.5) * 7.5 * t - t * t + cos(a) * 0.44 * t
			var point := start + backward * (6.3 * t) + Vector3(side * spread, lift, 0.0)
			var tint := LIME.lerp(GOLD if side > 0 else ICE, smoothstep(0.0, 0.74, t))
			_streak(point, previous, 0.57 - 0.44 * t, tint, strength * (1.0 - t * t), false)
			if i % 4 == 2:
				_star(point, 0.62 - 0.39 * t, tint, strength * (1.0 - t), 1.22, a / TAU)
			previous = point


func lift_for_warp(coach: Transform3D, ground_y: float, p: float) -> void:
	show()
	warp_tunnel.hide()
	warp_beam.sample(coach, ground_y, p, true)


func _warp(coach: Transform3D, model: Dictionary, p: float, jump_height: float) -> void:
	var strength := 1.0 - smoothstep(0.32, 1.0, p)
	var center: Vector3 = coach.origin + Vector3.UP * (model.height * 0.58)
	if _reduced:
		_ring(center, 2.3, WarpBeam.TRACTOR, strength, 0, 0.0, 0.40, false, -0.75)
		return
	var ground_y := coach.origin.y - WarpBeam.drop_height(p) - jump_height
	warp_beam.sample(coach, ground_y, p, false)
	for i in 28:
		var a := i * 2.399963
		var t := fposmod(i * 0.414214 + p * 1.61, 1.0)
		var point := center + Vector3(cos(a) * 1.9, 8.0 * (1.0 - t) - 1.6, sin(a) * 1.9)
		_star(point, 0.36, WarpBeam.TRACTOR if i % 2 else ICE, strength * sin(t * PI), 2.7)


func _magnet(run: Run, coach: Transform3D, model: Dictionary, props: Props, hit: Dictionary, p: float) -> void:
	var powerful: bool = hit.type == "spell_super_magnet"
	var primary := PINK if powerful else ICE
	var accent := GOLD if powerful else Color("#ff454b")
	var strength := (1.0 if powerful else 0.72) * (1.0 - smoothstep(0.94, 1.0, p))
	var center := coach.origin + Vector3.UP * 0.18
	var radius := Run.MAGNET_RADIUS
	if _reduced:
		_ring(center, radius, primary, strength * 0.65)
		return
	var cycle: float = (run.time - hit.start) / MAGNET_PULL_SECONDS
	var pull := fposmod(cycle, 1.0)
	_ripple(center, pull, strength, powerful)
	_ring(center, radius, primary, 0.62 * strength, 24, cycle * 3.5, 0.13)
	if powerful:
		_ring(center + Vector3.UP * 0.05, radius * 0.96, ICE, 0.48 * strength, 12, -cycle * 2.1, 0.11)
	_ring(center, radius * (1.0 - pull), VIOLET if powerful else primary,
		0.62 * strength * (1.0 - smoothstep(0.8, 1.0, pull)), 4, cycle * 3.8, 0.18, true)
	var destination: Vector3 = center + Vector3.UP * (model.height + 0.38)
	for i in (84 if powerful else 48):
		var t := fposmod(cycle + i * 0.618034, 1.0)
		var a := TAU * (i * 0.25 + t * 0.78 - cycle * 0.95)
		var point := center.lerp(destination, t * t) + Vector3(cos(a), 0, sin(a)) * (radius * (1.0 - t))
		var color: Color = SUPER_FIELD[i % SUPER_FIELD.size()] if powerful else (primary if i % 3 else accent)
		_star(point, 0.52 * (1.0 - t * 0.42), color, strength, 2.0, -a / TAU)
	# Cibler l'autre bus dans le repère du lanceur, même quand J2 est devant.
	var partner: Run = run.teammate()
	var partner_target := destination
	if partner:
		partner_target = Vector3(Run.road_x(partner.road_z) + partner.lane_x * Run.LANE_WIDTH,
			partner.jump_height + model.height, run.road_z - partner.road_z)
	for i in hit.items.size():
		var item: Dictionary = hit.items[i]
		var start: float = item.get("start", hit.start)
		var duration := minf(MAGNET_PULL_SECONDS, hit.start + hit.duration - start)
		var progress := (run.time - start) / duration
		var t := smoothstep(0, 0.71 + 0.045 * (i % 6), progress)
		if t >= 1.0:
			continue
		var src := _origin(run, item) + Vector3.UP * 0.88
		var arc := 4.0 * t * (1.0 - t)
		var target := partner_target if item.get("recipient", run.player_index) != run.player_index else destination
		var point := src.lerp(target, t)
		point += Vector3(0.0, 1.64 + 0.38 * (i % 3), 0.0) * arc
		point += (target - src).cross(Vector3.UP).limit_length(radius) * (0.23 * arc)
		var pickup := Run.is_pickup(item.type)
		_star(point, 2.35 * (1.0 - t), primary if pickup else accent, strength)
		if pickup or item.type in ["barrier", "cone", "stop_sign", "rockfall", "hypnosis"]:
			_absorb(props, item.type, point, t)
		else:
			# Les véhicules et les gros obstacles se désagrègent au contact du champ.
			_burst(src, minf(1.0, progress * 2.3), accent, 1.8)


static func make_ripple() -> MeshInstance3D:
	var lens := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * (2.0 * Run.MAGNET_RADIUS / 0.90)
	lens.mesh = plane
	lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://view/magnet_ripple.gdshader")
	paint.render_priority = -2
	lens.material_override = paint
	return lens


func _ripple(center: Vector3, pull: float, strength: float, powerful: bool) -> void:
	if _ripple_count == _ripples.size():
		var lens := make_ripple()
		add_child(lens)
		_ripples.append(lens)
	var ripple := _ripples[_ripple_count]
	_ripple_count += 1
	ripple.position = center
	ripple.material_override.set_shader_parameter(&"pull", pull)
	ripple.material_override.set_shader_parameter(&"strength", strength)
	ripple.material_override.set_shader_parameter(&"charged", powerful)
	ripple.show()


func _absorb(props: Props, kind: String, point: Vector3, t: float) -> void:
	if _used >= 12:
		return
	if _used == _items.size():
		var item := MeshInstance3D.new()
		item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(item)
		_items.append(item)
	var part := _items[_used]
	_used += 1
	part.mesh = props.model(kind)
	var axes := Basis.from_euler(Vector3(-0.5, t * TAU, t * PI)) * (1.0 - t * t)
	part.transform = Transform3D(axes, point - axes * part.mesh.get_aabb().get_center())
	part.show()
