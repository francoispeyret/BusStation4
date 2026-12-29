extends WorldEnvironment
## Le ciel, la météo et leurs animations suivent l'horloge de course.
const Run := preload("res://arcade/run.gd")
const CloudShadows := preload("res://view/cloud_shadows.gd")
const SunsetRays := preload("res://view/sunset_rays.gd")
const Terrain := preload("res://view/biomes/terrain.gd")
const Biome := preload("res://view/biomes/biome_atmosphere.gd")
const SkyLight := preload("res://view/sky_light.gd")
const STRIKE_INTERVAL := 7.0
const AMBIENT_ENERGY_SCALE := 0.75
const DAYLIGHT_AMBIENT_SCALE := 0.55
const SUNBREAK_SHADOW_BOOST := 0.08
const SNOWSTORM_HAZE := Vector2(26.0, 52.0)
# Demi-durée du fondu, selon le panorama qui arrive.
const SKY_FADE_HALF_SECONDS := [14.0, 8.0, 8.0, 14.0]
# Les quatre premières entrées suivent Run.LIGHT_PERIOD_STARTS.
enum SkyProfile { MORNING, DAY, EVENING, NIGHT, STORM, SNOWSTORM }
# Pour chaque peinture, couverture nuageuse de 0 à 1 et décalage en radians
# qui place la trouée ou l’amas d’étoiles dans le champ de la caméra de conduite.
const SKY_PANORAMAS := [
	{
		preload("res://assets/skies/aube-corail.png"): Vector2(0.54, 0.0),
		preload("res://assets/skies/brume-de-miel.png"): Vector2(0.72, 0.0),
		preload("res://assets/skies/aube-nacree.png"): Vector2(0.24, 0.06),
	},
	{
		preload("res://assets/skies/eclaircies-turquoise.png"): Vector2(0.43, 0.0),
		preload("res://assets/skies/cumulus-ivoire.png"): Vector2(0.65, 0.0),
		preload("res://assets/skies/cirrus-azur.png"): Vector2(0.08, -0.18),
		preload("res://assets/skies/grain-argente.png"): Vector2(0.94, 0.21),
	},
	{
		preload("res://assets/skies/front-lavande.png"): Vector2(0.31, 0.0),
		preload("res://assets/skies/braise-cuivree.png"): Vector2(0.55, 0.0),
		preload("res://assets/skies/breche-ardente.png"): Vector2(0.91, -0.38),
	},
	{
		preload("res://assets/skies/nuit-de-saphir.png"): Vector2(0.68, -0.18),
		preload("res://assets/skies/nuit-amethyste.png"): Vector2(0.42, 0.12),
		preload("res://assets/skies/voie-lactee.png"): Vector2(0.04, -0.32),
		preload("res://assets/skies/nebuleuse-de-jade.png"): Vector2(0.12, 0.02),
	},
	{
		preload("res://assets/skies/orage-ardoise.png"): Vector2(1.0, 0.0),
		preload("res://assets/skies/orage-pourpre.png"): Vector2(1.0, 0.0),
	},
	{
		preload("res://assets/skies/voile-opalin.png"): Vector2(1.0, 0.0),
		preload("res://assets/skies/tempete-polaire.png"): Vector2(1.0, 0.0),
	},
]
const SKY_SAMPLERS := [&"panorama", &"panorama_next", &"panorama_rain", &"panorama_snow"]
const ALIEN_PANORAMA := preload("res://assets/skies/orage-ardoise.png")

const GLASS_ENERGY := [0.08, 0.18, 0.43]
const MOON_SHADOW_FADE_PHASE := 0.12

var _biome := Biome.new()
var _sky := SkyLight.new()
var sun := DirectionalLight3D.new()
var sky_paint := ShaderMaterial.new()
var water_paint: ShaderMaterial:
	set(value):
		water_paint = value
		if water_paint:
			water_paint.set_shader_parameter(&"panorama_alien", ALIEN_PANORAMA)
var cloud_shadows := CloudShadows.new()
var sunset_rays := SunsetRays.new()
var night := 0.0
var lamp_level := 0.0
var cloud_shafts_enabled := true
var interior := 0.0
var storm := 0.0
var snowstorm := 0.0
var sandstorm := 0.0
var _sand_bank: MeshInstance3D
var aurora := 0.0

# Verre teinté, reflet principal, éclat du haut des baies.
var glass_colors: Array[Color] = [Color.BLACK, Color.BLACK, Color.BLACK]
var _linear_light := RenderingServer.get_current_rendering_method() != "gl_compatibility"
var _clear_haze: Vector2
var _rng := RandomNumberGenerator.new()
var _course_seed := -1
var _cycle := -1
var _stormy := false
var _storm_start := 0.0
var _storm_end := 0.0
var _strike_seed := 0
var _strike_slot := -1
var _strike_time := 0.0
var _bolt_azimuth := 0.0
var _panorama_keys := [Vector2i(-1, -1), Vector2i(-1, -1), Vector2i(-1, -1), Vector2i(-1, -1)]
var _panorama_yaws := Vector4.ZERO
var _panorama_covers := Vector4.ZERO

func _ready() -> void:
	environment = Environment.new()
	if _linear_light:
		# Laisser une réserve au-dessus du blanc pour la neige et les trouées.
		environment.tonemap_mode = Environment.TONE_MAPPER_ACES
		environment.tonemap_white = 2.45
		environment.tonemap_exposure = 1.12
		# Le filtre tournant doit intégrer les quatre phases du tramage des nuages.
		RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_ULTRA)
		sun.shadow_blur = 0.55
		# Avec les 420 m de profondeur en Forward+, le biais par défaut coupe l’ombre des jambes.
		sun.shadow_bias = 0.01
	environment.background_mode = Environment.BG_SKY
	environment.sky = Sky.new()
	environment.sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky_paint.shader = preload("res://view/arcade_sky.gdshader")
	sky_paint.set_shader_parameter("cloud_noise", preload("res://view/cloud_noise.tres"))
	sky_paint.set_shader_parameter(&"panorama_alien", ALIEN_PANORAMA)
	environment.sky.sky_material = sky_paint
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_energy = 0.68 * AMBIENT_ENERGY_SCALE
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment.fog_enabled = true
	# Le ciel applique le voile de distance en fonction de l’élévation du regard.
	environment.fog_sky_affect = 0.0
	_clear_haze = ProjectSettings.get_setting("shader_globals/landscape_haze_distances").value
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	# Réserver la première cascade aux deux bus et aux obstacles proches.
	# Fondre les longues ombres à la jonction puis de 72 à 96 m sur la route.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 96.0
	sun.directional_shadow_split_1 = 0.32
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_fade_start = 0.75
	# Inclure la couche nuageuse située au-dessus du volume cadré.
	sun.directional_shadow_pancake_size = 420.0 if _linear_light else 100.0
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.32
	sun.light_specular = 0.0
	add_child(sun)
	add_child(cloud_shadows)
	add_child(sunset_rays)

func tint_window(paint: StandardMaterial3D, layer: int, opacity := 1.0, reveal := 1.0) -> void:
	# La teinte s’applique par-dessus le bleu, le vert ou le violet propre à chaque bus.
	var tint := Color.WHITE.lerp(glass_colors[1], 0.12 if layer == 0 else 0.30)
	paint.albedo_color = Color(tint * reveal, opacity)
	paint.emission = glass_colors[layer]
	if layer == 0:
		paint.emission = glass_colors[0].lerp(Color("#ed8949"), 0.93 * lamp_level)
	var gain := 1.0 + (0.95 if layer == 0 else -0.54) * lamp_level
	paint.emission_energy_multiplier = GLASS_ENERGY[layer] * gain * opacity * reveal

func align_ground_horizon(camera: Camera3D) -> void:
	_set_reflected_sky_parameter(&"ground_horizon", Terrain.ground_horizon(camera))

func sample(run: Run, reduced_motion := false, showroom := false, cockpit := false) -> void:
	var phase := run.lighting_phase()
	var clear_night := run.is_clear_night()
	var cycle := run.lighting_cycle()
	_biome.sample(run, showroom)
	interior = _biome.geode
	# La courbure découvre le ciel derrière le dernier arc visible.
	# Prolonger la brume du tunnel jusqu’à l’approche du portail de sortie.
	var depth := interior
	if depth > 0.0:
		var marker := Terrain.lap_at(run.road_z)
		if run.biome_for_lap(marker + 1) != "geode":
			depth *= smoothstep(25.0, 130.0, Run.Road.z_for_lap(marker + 1) - run.road_z)
	sky_paint.set_shader_parameter(&"gallery_depth", depth)
	aurora = _biome.aurora
	sky_paint.set_shader_parameter(&"aurora", aurora)
	sky_paint.set_shader_parameter(&"aurora_time", run.time if aurora > 0.0 and not reduced_motion else 0.0)
	if _course_seed != run.course_seed:
		_panorama_keys.fill(Vector2i(-1, -1))
	if _course_seed != run.course_seed or _cycle != cycle:
		_choose_storm(run.course_seed, cycle)
	storm = 0.0
	if _stormy and not clear_night and not run.scenic:
		storm = smoothstep(_storm_start, _storm_start + 0.30, phase) * (1.0 - smoothstep(_storm_end - 0.38, _storm_end, phase))
	var alien_shadow := _alien_shadow(run)
	snowstorm = 0.0 if showroom else _snowstorm_intensity(run)
	_sample_sandstorm(run, showroom, reduced_motion)
	storm *= (1.0 - alien_shadow) * (1.0 - snowstorm) * (1.0 - aurora)
	var weather_time := run.time if run.scenic or run.lighting_time_override >= 0.0 else run.lighting_time()
	var flash := _sample_lightning(weather_time, reduced_motion) * (1.0 - interior)
	var cloud_time := 0.0 if reduced_motion else weather_time
	sky_paint.set_shader_parameter("storm", storm)
	sky_paint.set_shader_parameter("snowstorm", snowstorm)
	sky_paint.set_shader_parameter("cloud_time", cloud_time)
	sky_paint.set_shader_parameter("show_clouds", not clear_night)

	# L’arène de l’Araignée impose une nuit claire sans déplacer la météo de la course.
	if clear_night:
		phase = Run.CLEAR_NIGHT_PHASE
	_sky.track(phase, clear_night, alien_shadow, aurora)
	var cover := _sample_panoramas(phase, 0.0 if clear_night else 1.0 - alien_shadow - aurora)
	_sky.mix(_biome, showroom, storm, snowstorm, sandstorm, cover)
	night = _sky.night
	var shafts := cloud_shafts_enabled and not (showroom or clear_night or reduced_motion)
	_apply_sky(run, phase, alien_shadow, shafts, reduced_motion)
	_apply_glass()
	_apply_ambient(flash)
	_apply_fog(run.player_count, flash)
	_apply_sun(showroom, flash)
	if cockpit:
		# Depuis le pare-brise, les faces à contre-jour des arbres et des
		# maisons occupent presque tout le cadre. Éclaircir leurs ombres.
		environment.ambient_light_color = environment.ambient_light_color.lerp(Color("#ffe7c0"), 0.35 * (1.0 - night))
		environment.ambient_light_energy *= lerpf(2.8, 1.15, night)
		sun.light_energy *= 1.22
	_apply_shadows(phase, cloud_time)


func _apply_sky(run: Run, phase: float, alien_shadow: float, shafts_enabled: bool, reduced_motion: bool) -> void:
	var sun_direction := _sky.sun_direction
	sky_paint.set_shader_parameter("sun_direction", sun_direction)
	sky_paint.set_shader_parameter("moon_direction", _sky.moon_direction)
	_set_reflected_sky_parameter(&"night", night)
	var field_gain := _biome.fields + 0.68 * _biome.village + 0.57 * _biome.desert + 0.42 * _biome.beach
	var land := Vector4(_biome.forest * _sky.clear_day, _biome.mesa, _biome.desert, _biome.village)
	var sea := Vector4(_biome.beach, _biome.bridge, _biome.crossing, _sky.snow)
	var sky := Vector4(_sky.predawn, _sky.winter, _sky.copper, _sky.rain_city)
	RenderingServer.global_shader_parameter_set(&"field_light", _sky.clear_day * field_gain)
	RenderingServer.global_shader_parameter_set(&"land_light", land)
	RenderingServer.global_shader_parameter_set(&"sea_light", sea)
	RenderingServer.global_shader_parameter_set(&"sky_light_mix", sky)
	var morning_rays := _forest_rays(phase, _sky.sun_height) if shafts_enabled else 0.0
	_place_gaps(run, sun_direction, _biome.forest * _sky.clear_day * morning_rays, _sky.copper * (1.0 - interior))
	_set_reflected_sky_parameter(&"sky_exposure", _sky.sky_exposure)
	lamp_level = maxf(smoothstep(0.03, 0.86, night), maxf(0.52 * storm, 0.54 * snowstorm))
	lamp_level = maxf(lamp_level, 0.41 * _sky.twilight)
	lamp_level = maxf(lamp_level, maxf(0.94 * _sky.predawn, 0.88 * _biome.crossing))
	lamp_level = maxf(lamp_level, maxf(0.91 * _sky.rain_city, 0.79 * _biome.village * _sky.warm_air))
	lamp_level = maxf(lamp_level, maxf(0.88 * sandstorm, interior))
	RenderingServer.global_shader_parameter_set(&"fixture_light", lamp_level)
	sky_paint.set_shader_parameter(&"twilight", _sky.warm_air)
	sky_paint.set_shader_parameter(&"twilight_color", _sky.twilight_color)
	sky_paint.set_shader_parameter(&"setting_sun", _sky.setting_sun)
	var shafts := _biome.scatter * _sky.clear_day * smoothstep(0.06, 0.27, sun_direction.y)
	shafts *= lerpf(1.0, morning_rays, _biome.forest)
	shafts = (shafts + 0.7 * _sky.copper) * (1.0 - _biome.crossing)
	if not shafts_enabled:
		shafts = 0.0
	var sunset := _sky.setting_sun * (1.0 - _biome.crossing) * (1.0 - _biome.forest)
	var tint := _biome.sun_color.lerp(_sky.twilight_color, _sky.warm_air)
	sunset_rays.sample(sun_direction, sunset * (1.0 - interior), reduced_motion, shafts * (1.0 - interior), tint)
	if water_paint:
		var glint := Vector4(sun_direction.x, sun_direction.y, sun_direction.z, _sky.warm_air)
		water_paint.set_shader_parameter(&"solar_glint", glint)
	_set_reflected_sky_parameter(&"horizon", _sky.horizon)
	_set_reflected_sky_parameter(&"zenith", _sky.zenith)
	sky_paint.set_shader_parameter("cloud_shadow", _biome.cloud_shadow)
	sky_paint.set_shader_parameter("cloud_light", _biome.cloud_light)
	sky_paint.set_shader_parameter("cloud_cover", _sky.cloud_cover)
	_set_reflected_sky_parameter(&"alien_shadow", alien_shadow)


func _apply_glass() -> void:
	var glass_sky := _sky.zenith.lerp(_sky.overcast, storm).lerp(_sky.snow_cloud, snowstorm)
	var glass_edge := _sky.horizon.lerp(_sky.overcast, 0.72 * storm).lerp(_sky.snow_cloud, snowstorm)
	glass_sky = glass_sky.lerp(Color("#823838"), sandstorm)
	glass_edge = glass_edge.lerp(Color("#ffad50"), sandstorm)
	glass_colors[0] = glass_sky
	glass_colors[1] = glass_edge.lerp(glass_sky, 0.40)
	glass_colors[2] = glass_edge.lightened(0.17)


func _apply_ambient(flash: float) -> void:
	var tint := Color(_biome.haze, 1.0)
	var fill := _sky.ambient.lerp(_sky.overcast, 0.73 * storm).lerp(Color("#d8e5ff"), 0.30 * flash)
	fill = fill.lerp(Color("#93abd7"), 0.26 * _sky.sunbreak)
	fill = fill.lerp(Color("#6576a2"), 0.32 * _sky.moonbreak)
	fill = fill.lerp(_sky.snow_cloud, 0.72 * snowstorm)
	fill = fill.lerp(Color("#8093c4"), 0.61 * _sky.daylight * _sky.clear_sky)
	fill = fill.lerp(Color("#468a98"), 0.60 * _biome.forest).lerp(Color("#975e94"), 0.69 * _biome.mesa)
	fill = fill.lerp(Color("#9ca6c8"), _biome.desert).lerp(Color("#8c86d1"), 0.81 * _sky.snow)
	fill = fill.lerp(Color("#557aa4"), _sky.rain_city).lerp(Color("#4b94a6"), _biome.crossing)
	fill = fill.lerp(Color("#526aa3"), _sky.predawn)
	environment.ambient_light_color = fill * Color.WHITE.lerp(tint, 0.42)
	var fill_reduction := _sky.clear_light * lerpf(0.22, 0.12, night)
	var ambient_energy := 0.68 - 0.15 * _sky.sunbreak - 0.08 * _sky.moonbreak - fill_reduction
	ambient_energy = ambient_energy - 0.05 * _sky.twilight - 0.14 * _sky.last_sun
	var ambient_scale := AMBIENT_ENERGY_SCALE * lerpf(1.0, DAYLIGHT_AMBIENT_SCALE, _sky.daylight)
	environment.ambient_light_energy = ambient_scale * ambient_energy * lerpf(1.0, 0.58, _sky.night_depth * (1.0 - flash))
	environment.ambient_light_energy *= 1.0 - 0.45 * _sky.rain_city - 0.34 * _sky.copper
	environment.ambient_light_energy += 0.038 * _sky.daylight * _sky.clear_sky + 0.14 * _sky.winter
	environment.ambient_light_energy *= 1.0 - 0.16 * _sky.clarity
	environment.ambient_light_color = environment.ambient_light_color.lerp(Color("#85546c"), sandstorm)
	environment.ambient_light_energy = lerpf(environment.ambient_light_energy, 0.40, sandstorm)


func _apply_fog(player_count: int, flash: float) -> void:
	var tint := Color(_biome.haze, 1.0)
	var air := _sky.horizon.lerp(_sky.ambient, 0.22).lerp(_sky.overcast, 0.86 * storm).lerp(Color("#c1cfe3"), 0.28 * flash)
	air = air.lerp(_sky.twilight_color, 0.36 * _sky.warm_air)
	var fog_light := (air * Color.WHITE.lerp(tint, 0.50)).lerp(_sky.snow_cloud, snowstorm)
	fog_light = fog_light.lerp(Color("#a2dada"), _biome.forest * _sky.daylight)
	fog_light = fog_light.lerp(Color("#ffdeaa"), _biome.desert * _sky.daylight)
	fog_light = fog_light.lerp(Color("#37617b"), _sky.rain_city).lerp(Color("#fb9060"), _sky.copper)
	fog_light = fog_light.lerp(Color("#7169a4"), _sky.predawn).lerp(Color("#5ccbc4"), _biome.crossing)
	fog_light = fog_light.lerp(Color("#ffbfaf"), _sky.winter)
	# Le voile du paysage et le brouillard natif partagent la même couleur linéaire.
	var fog := fog_light.srgb_to_linear().lerp(Color.BLACK, (1.0 - _sky.sky_exposure) * (1.0 - flash))
	fog = fog.lerp(Color("#b14c2b").srgb_to_linear(), sandstorm)
	fog = fog.lerp(Color("#213661").srgb_to_linear(), interior)
	environment.fog_light_color = fog.linear_to_srgb()
	var haze_range := _clear_haze.y * lerpf(1.0, _biome.haze_range, _sky.daylight)
	var haze := Vector2(_clear_haze.x, haze_range).lerp(SNOWSTORM_HAZE, snowstorm)
	var density := lerpf(_biome.haze.a, 0.68, snowstorm)
	haze = haze.lerp(Vector2(19.0, 40.0), sandstorm)
	density = lerpf(density, 0.94, sandstorm)
	RenderingServer.global_shader_parameter_set(&"landscape_haze", Vector4(fog.r, fog.g, fog.b, density))
	RenderingServer.global_shader_parameter_set(&"landscape_haze_distances", haze)

	# Paysages ouverts, rues et sous-bois partagent la courbe du trafic.
	# La brume de l’aube et celle de la baleine avancent aussi sur la chaussée.
	var proximity := smoothstep(0.5, 1.0, _biome.depth)
	proximity = maxf(proximity, maxf(_sky.predawn, 0.60 * _biome.crossing)) * (1.0 - snowstorm)
	# À l’avant-jour, le voile monte jusqu’aux cimes dès 20 m en terrain découvert.
	# La forêt conserve sa visibilité habituelle, même avant le lever du soleil.
	var clear_distance := lerpf(34.0, 20.0, _sky.predawn * (1.0 - _biome.forest))
	environment.fog_depth_begin = lerpf(haze.x, clear_distance, proximity)
	environment.fog_depth_end = lerpf(haze.x + lerpf(1.15, 3.35, snowstorm) * haze.y, 132.0, proximity)
	environment.fog_depth_curve = lerpf(0.34, 0.5, proximity)
	environment.fog_density = lerpf(lerpf(_biome.haze.a, 0.14, _biome.depth), 0.68, snowstorm)
	# Maintenir une percée jusqu’aux deux bus même lorsque J2 roule à l’avant.
	if sandstorm > 0.0:
		var margin := 9.0 if player_count == 2 else 0.0
		environment.fog_depth_begin = lerpf(environment.fog_depth_begin, 19.0 + margin, sandstorm)
		environment.fog_depth_end = lerpf(environment.fog_depth_end, 66.0 + margin, sandstorm)
		environment.fog_depth_curve = lerpf(environment.fog_depth_curve, 0.94, sandstorm)
		environment.fog_density = lerpf(environment.fog_density, 0.97, sandstorm)
	environment.fog_depth_begin = lerpf(environment.fog_depth_begin, 46.0, interior)
	environment.fog_depth_end = lerpf(environment.fog_depth_end, 186.0, interior)
	environment.fog_depth_curve = lerpf(environment.fog_depth_curve, 0.92, interior)
	environment.fog_density = lerpf(environment.fog_density, 0.93, interior)
	RenderingServer.global_shader_parameter_set(&"course_haze", Vector4(environment.fog_depth_begin,
		environment.fog_depth_end, environment.fog_depth_curve, environment.fog_density))


func _apply_sun(showroom: bool, flash: float) -> void:
	var direct := _sky.direct
	direct = direct.lerp(_biome.sun_color, 0.83 * _sky.sunbreak)
	direct = direct.lerp(Color("#c8dfff"), 0.68 * _sky.moonbreak)
	direct = direct.lerp(_sky.twilight_color, maxf(0.82 * _sky.twilight, 0.74 * _sky.golden))
	# La lune réchauffe les reliefs qui émergent des ombres bleues.
	direct = direct.lerp(Color("#e1dfff"), aurora)
	direct = direct.lerp(_sky.overcast, 0.64 * storm).lerp(Color("#e0eaff"), flash)
	sun.light_color = direct.lerp(_sky.snow_cloud, 0.70 * snowstorm)
	sun.light_color = sun.light_color.lerp(Color("#ffb67e"), _sky.copper).lerp(Color("#7bcfdb"), _biome.crossing)
	sun.light_color = sun.light_color.lerp(Color("#ffb299"), _sky.predawn).lerp(Color("#ffc699"), _sky.winter)
	var direct_energy := lerpf(0.42, 0.14, night) * (1.0 - 0.68 * storm) * (1.0 - 0.62 * snowstorm)
	var openings := 1.30 * _biome.sun_gain * _sky.sunbreak + 0.55 * _sky.moonbreak
	openings *= 1.0 + lerpf(0.42, 0.57, night) * _sky.clarity
	direct_energy += openings + 1.10 * _sky.twilight + 1.65 * _sky.last_sun
	direct_energy += 0.25 * _sky.golden * (1.0 - _sky.twilight)
	sun.light_energy = direct_energy * lerpf(1.0, 0.62, _sky.night_depth) + 0.29 * flash
	sun.light_energy *= 1.0 - 0.88 * _sky.predawn - 0.68 * _biome.crossing - 0.46 * _sky.rain_city
	sun.light_energy += 0.12 * _sky.copper + 1.04 * aurora
	if _linear_light and not showroom:
		# La lumière diffuse reste froide. Les faces au soleil portent la couleur
		# des champs et du sable, même lorsque les nuages couvrent la route.
		var gain := (0.12 * _biome.fields + 0.21 * _biome.desert + 0.23 * _biome.village
			+ 0.25 * _biome.beach + 0.20 * _biome.forest)
		sun.light_energy *= 1.0 + _sky.clear_day * gain
		sun.light_energy *= 1.0 + 0.56 * _sky.twilight + 0.20 * _sky.winter + 0.90 * _sky.copper
		environment.ambient_light_energy *= 1.0 - 0.12 * _sky.winter - 0.12 * _sky.rain_city - 0.11 * _biome.crossing
		# La réverbération dans les ombres garde les accessoires et le dos du bus lisibles.
		var bounce := _biome.forest + _biome.beach + _biome.fields + _biome.mesa
		environment.ambient_light_energy += 0.035 * bounce * _sky.clear_day
	sun.light_color = sun.light_color.lerp(Color("#ffa551"), sandstorm)
	sun.light_energy = lerpf(sun.light_energy, 0.88, sandstorm)
	sun.light_energy *= 1.0 - 0.95 * interior
	environment.ambient_light_color = environment.ambient_light_color.lerp(Color("#918aca"), interior)
	environment.ambient_light_energy = lerpf(environment.ambient_light_energy, 0.46 * AMBIENT_ENERGY_SCALE, interior)


func _apply_shadows(phase: float, cloud_time: float) -> void:
	var shadow_opacity := 0.32 + 0.27 * _sky.sunbreak + 0.17 * _sky.moonbreak + 0.14 * _sky.clear_light + 0.26 * _sky.twilight
	shadow_opacity += (0.32 * _sky.sunbreak + 0.19 * _sky.moonbreak) * _sky.clarity
	var shadow_depth := _sky.clear_light * lerpf(0.58, 0.32, night)
	var cast_shadow_opacity := lerpf(lerpf(shadow_opacity, 1.0, shadow_depth), 1.0, _sky.last_sun)
	sun.shadow_opacity = minf(1.0, cast_shadow_opacity + SUNBREAK_SHADOW_BOOST * _sky.sunbreak)
	# La cascade proche permet un biais faible pour préserver les ombres au sol.
	sun.shadow_normal_bias = lerpf(1.2, 1.8, _sky.last_sun)
	sun.global_basis = _sky.light_basis
	var source := _sky.cloud_direction
	var light := Vector4(source.x, source.y, source.z, _sky.cloud_light)
	var weather := Vector4(0.67 * cloud_time, -0.29 * cloud_time, _sky.cloud_cover, night)
	RenderingServer.global_shader_parameter_set(&"cloud_light_source", light)
	RenderingServer.global_shader_parameter_set(&"cloud_light_weather", weather)
	cloud_shadows.set_strength(_sky.cloud_light * _cloud_shadow_fade(phase) * (1.0 - interior), _sky.light_basis.z)


func _sample_sandstorm(run: Run, showroom: bool, reduced: bool) -> void:
	# Un seul front pour la route commune, même si les deux pilotes invoquent le fennec.
	var strength := 0.0
	if not showroom and not run.alien_transport_active():
		for player in run.contact_drivers():
			if player.epics.has("ultra_fennec"):
				var effect: Dictionary = player.epics.ultra_fennec
				var onset := smoothstep(0.0, 0.52, effect.age)
				strength = maxf(strength, onset * smoothstep(0.0, 0.78, effect.duration - effect.age))
	if strength == 0.0 and sandstorm == 0.0:
		return
	sandstorm = strength
	var clock := 0.0 if reduced else run.time
	sky_paint.set_shader_parameter(&"sandstorm", strength)
	sky_paint.set_shader_parameter(&"sand_time", clock)
	sky_paint.set_shader_parameter(&"sand_sun_height", 0.026 if reduced else 0.075)
	# Les peintures de route et des paysages redéfinissent FOG. Intégrer le
	# volume jusqu’à la profondeur du décor sur les deux moteurs de rendu.
	if not _sand_bank:
		_sand_bank = make_sand_bank()
		add_child(_sand_bank)
	_sand_bank.visible = strength > 0.0
	_sand_bank.position = Vector3(Run.Road.road_x(run.road_z), 0.0, 0.0)
	_sand_bank.material_override.set_shader_parameter(&"strength", strength)
	_sand_bank.material_override.set_shader_parameter(&"flow", Vector2(clock, 0.0 if reduced else run.road_z))
	_sand_bank.material_override.set_shader_parameter(&"road", Vector2(Run.Road.road_slope(run.road_z), run.road_half_width))


static func make_sand_bank() -> MeshInstance3D:
	var volume := MeshInstance3D.new()
	var bank := BoxMesh.new()
	bank.size = Vector3(182, 146, 198)
	volume.mesh = bank
	volume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var air := ShaderMaterial.new()
	air.shader = preload("res://view/epic_dust.gdshader")
	air.set_shader_parameter(&"dust", preload("res://view/cloud_noise.tres"))
	air.render_priority = -20
	volume.material_override = air
	return volume


static func _forest_rays(phase: float, elevation: float) -> float:
	# Le soleil repasse à la même hauteur en fin de journée.
	if phase >= Run.LIGHT_NOON_PHASE:
		return 0.0
	return smoothstep(10.0, 16.0, elevation) * (1.0 - smoothstep(32.0, 40.0, elevation))

static func _gap_projection(sunward: Vector3, forest: float, copper: float) -> Vector4:
	var strength := forest + copper
	if strength <= 0.0:
		return Vector4.ZERO
	# En forêt, la pente suit le disque dès 10°. La mésa garde son inclinaison limitée.
	var canopy := forest / strength
	var rise := lerpf(maxf(sunward.y, 0.46), sunward.y, canopy)
	return Vector4(sunward.x / rise, sunward.z / rise, canopy, strength)

# Une percée par clairière. Les trois ellipses se relaient hors champ sans suivre la caméra.
const GAP_NAMES := [&"light_gap_a", &"light_gap_b", &"light_gap_c"]
static func _place_gaps(run: Run, sunward: Vector3, forest: float, copper: float) -> void:
	var projection := _gap_projection(sunward, forest, copper)
	RenderingServer.global_shader_parameter_set(&"gap_projection", projection)
	if projection.w <= 0.0:
		return
	const SPACING := 72.0
	var first := floori(run.road_z / SPACING - 0.9)
	for i in GAP_NAMES.size():
		var block := first + i
		var center := (block + 0.52) * SPACING
		var offset := sin(2.42 * block) * (3.5 + 9.0 * copper)
		var ahead := center - run.road_z
		var weight := smoothstep(-27.0, -11.0, ahead) * (1.0 - smoothstep(91.0, 116.0, ahead))
		# La lumière se fond aux bornes, mais chaque trouée reste dans son paysage.
		if weight > 0.0:
			match Terrain.biome_at(center, run):
				"forest": weight *= projection.z
				"mesa": weight *= 1.0 - projection.z
				_: weight = 0.0
		var radius := 5.65 + 1.2 * cos(4.3 * block) + 6.0 * copper
		var gap := Vector4(Run.Road.road_x(center) + offset, -ahead, radius, weight)
		RenderingServer.global_shader_parameter_set(GAP_NAMES[i], gap)

static func _cloud_shadow_fade(phase: float) -> float:
	var seconds := phase * Run.LIGHT_CYCLE_SECONDS / Run.LIGHT_PHASES
	var morning_end: float = Run.LIGHT_PERIOD_STARTS[1]
	var evening_start: float = Run.LIGHT_PERIOD_STARTS[2]
	var evening_middle := lerpf(evening_start, Run.LIGHT_PERIOD_STARTS[3], 0.5)
	var solar := smoothstep(morning_end * 0.5, morning_end, seconds)
	solar *= 1.0 - smoothstep(evening_start, evening_middle, seconds)
	# Attendre que la direction de la lumière soit passée du soleil à la lune.
	var lunar := smoothstep(SkyLight.FULL_NIGHT_START_PHASE, SkyLight.FULL_NIGHT_START_PHASE + MOON_SHADOW_FADE_PHASE, phase)
	lunar *= 1.0 - smoothstep(SkyLight.FULL_NIGHT_END_PHASE - MOON_SHADOW_FADE_PHASE, SkyLight.FULL_NIGHT_END_PHASE, phase)
	return solar + lunar

func _set_reflected_sky_parameter(parameter: StringName, value: Variant) -> void:
	sky_paint.set_shader_parameter(parameter, value)
	if water_paint:
		water_paint.set_shader_parameter(parameter, value)

func _sample_panoramas(phase: float, visibility: float) -> float:
	if visibility <= 0.0:
		_set_reflected_sky_parameter(&"panorama_weights", Vector4.ZERO)
		return _biome.cloud_cover

	var snow := smoothstep(0.06, 0.94, snowstorm)
	var rain := smoothstep(0.12, 0.86, storm) * (1.0 - snow)
	var clear := 1.0 - snow - rain
	if rain > 0.0:
		_bind_panorama(2, SkyProfile.STORM, _cycle)
	if snow > 0.0:
		# Une même tempête de neige garde sa variante pendant tout le combat.
		_bind_panorama(3, SkyProfile.SNOWSTORM, 0)
	var transition := _bind_period_panoramas(phase) if clear > 0.0 else 0.0
	var weights := Vector4(clear * (1.0 - transition), clear * transition, rain, snow)
	_set_reflected_sky_parameter(&"panorama_weights", weights * visibility)
	# Les ombres suivent le fondu des peintures, avec davantage de trouées
	# au-dessus des dunes qu’en forêt, même sous le même ciel.
	return lerpf(_biome.cloud_cover, weights.dot(_panorama_covers), 0.72 * visibility)

func _bind_period_panoramas(phase: float) -> float:
	var seconds := phase * Run.LIGHT_CYCLE_SECONDS / Run.LIGHT_PHASES
	var entry := Run.LIGHT_PERIOD_STARTS.bsearch(seconds, false) - 1
	var count := Run.LIGHT_PERIOD_STARTS.size()
	var start: float = Run.LIGHT_PERIOD_STARTS[entry]
	var following := (entry + 1) % count
	var end: float = Run.LIGHT_CYCLE_SECONDS if following == 0 else Run.LIGHT_PERIOD_STARTS[following]
	var fade_in: float = SKY_FADE_HALF_SECONDS[entry]
	var fade_out: float = SKY_FADE_HALF_SECONDS[following]
	if seconds < start + fade_in and (entry != 0 or _cycle > 0):
		_bind_panorama(0, posmod(entry - 1, count), _cycle - int(entry == 0))
		_bind_panorama(1, entry, _cycle)
		return smoothstep(start - fade_in, start + fade_in, seconds)
	_bind_panorama(0, entry, _cycle)
	if seconds > end - fade_out:
		_bind_panorama(1, following, _cycle + int(following == 0))
		return smoothstep(end - fade_out, end + fade_out, seconds)
	return 0.0

func _bind_panorama(layer: int, profile: int, cycle: int) -> void:
	var key := Vector2i(profile, cycle)
	if _panorama_keys[layer] == key:
		return
	_panorama_keys[layer] = key
	var panorama := _choose_panorama(_course_seed, profile, cycle)
	_set_reflected_sky_parameter(SKY_SAMPLERS[layer], panorama)
	if layer < 2:
		var parameter := &"panorama_night" if layer == 0 else &"panorama_next_night"
		_set_reflected_sky_parameter(parameter, profile == SkyProfile.NIGHT)
	var setting: Vector2 = SKY_PANORAMAS[profile][panorama]
	_panorama_covers[layer] = setting.x
	var yaw := float(hash([_course_seed, profile, cycle]) % 1001) / 1000.0
	_panorama_yaws[layer] = setting.y + lerpf(-0.15, 0.15, yaw)
	_set_reflected_sky_parameter(&"panorama_yaws", _panorama_yaws)

static func _choose_panorama(seed: int, profile: int, cycle: int) -> Texture2D:
	# Un ordre mélangé par course donne une variante stable, sans répétition sur deux cycles de suite.
	var order: Array = SKY_PANORAMAS[profile].keys()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, profile])
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var variant: Texture2D = order[i]
		order[i] = order[j]
		order[j] = variant
	return order[posmod(cycle, order.size())]

static func _alien_shadow(run: Run) -> float:
	var boss := run.boss
	if boss == null or boss.id != "alien":
		return 0.0
	return smoothstep(0.0, 0.55, boss.entrance_progress) * (1.0 - smoothstep(0.55, 1.0, boss.exit_progress))

static func _snowstorm_intensity(run: Run) -> float:
	var boss := run.boss
	if boss == null or boss.id != "snowplow" or run.finished:
		return 0.0
	var arrival := smoothstep(0.12, 0.90, boss.entrance_progress)
	var departure := boss.exit_progress
	if run.phase == "stopping":
		departure = run.stop_progress
	elif run.phase == "crashing":
		departure = run.crash_progress
	return arrival * (1.0 - smoothstep(0.10, 0.90, departure))

func _choose_storm(course_seed: int, cycle: int) -> void:
	_course_seed = course_seed
	_cycle = cycle
	_rng.seed = hash([course_seed, cycle])
	_stormy = _rng.randi_range(1, 6) == 1
	if _stormy:
		var duration := _rng.randf_range(1.3, 1.65)
		_storm_start = _rng.randf_range(0.03, Run.LIGHT_PHASES - duration - 0.03)
		_storm_end = _storm_start + duration
		_strike_seed = _rng.randi()
		_strike_slot = -1

func _sample_lightning(time: float, reduced_motion: bool) -> float:
	var flash := 0.0
	var bolt := 0.0
	if storm > 0.35 and not reduced_motion:
		var slot := floori(time / STRIKE_INTERVAL)
		if slot != _strike_slot:
			_strike_slot = slot
			_rng.seed = hash([_strike_seed, slot])
			_strike_time = slot * STRIKE_INTERVAL + _rng.randf_range(0.6, 3.3)
			_bolt_azimuth = _rng.randf_range(-0.49, 0.49)
		var age := time - _strike_time
		var onset := smoothstep(0.0, 0.055, age) * smoothstep(0.35, 0.85, storm)
		bolt = onset * (1.0 - smoothstep(0.08, 0.29, age))
		flash = onset * (1.0 - smoothstep(0.08, 0.52, age))
	sky_paint.set_shader_parameter("bolt_azimuth", _bolt_azimuth)
	sky_paint.set_shader_parameter("bolt", bolt)
	sky_paint.set_shader_parameter("flash", flash)
	return flash
