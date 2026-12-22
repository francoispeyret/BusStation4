extends WorldEnvironment
## Le ciel, la météo et leurs animations suivent l'horloge de course.
const Run := preload("res://arcade/run.gd")
const CloudShadows := preload("res://view/cloud_shadows.gd")
const SunsetRays := preload("res://view/sunset_rays.gd")
const Terrain := preload("res://view/biomes/terrain.gd")
const STRIKE_INTERVAL := 7.0
const BIOME_BLEND := 0.06 # Fraction de tour de chaque côté d’une borne.
const AMBIENT_ENERGY_SCALE := 0.75
const DAYLIGHT_AMBIENT_SCALE := 0.55
const SUNBREAK_SHADOW_BOOST := 0.08
const SNOWSTORM_HAZE := Vector2(26.0, 52.0)
const SUN_BASE_HEIGHT := 18.0
const SUN_ARC_HEIGHT := 25.0
const SUN_HORIZON_ANGLE := acos(-SUN_BASE_HEIGHT / SUN_ARC_HEIGHT)
const SUN_HORIZON_EASING_ANGLE := 0.55
# Demi-durée du fondu, selon le panorama qui arrive.
const SKY_FADE_HALF_SECONDS := [14.0, 8.0, 8.0, 14.0]
# Les quatre premières entrées suivent Run.LIGHT_PERIOD_STARTS.
enum SkyProfile { MORNING, DAY, EVENING, NIGHT, STORM, SNOWSTORM }
const SKY_PANORAMAS := [
	[preload("res://assets/skies/aube-corail.png"), preload("res://assets/skies/brume-de-miel.png")],
	[preload("res://assets/skies/eclaircies-turquoise.png"), preload("res://assets/skies/cumulus-ivoire.png")],
	[preload("res://assets/skies/front-lavande.png"), preload("res://assets/skies/braise-cuivree.png")],
	[preload("res://assets/skies/nuit-de-saphir.png"), preload("res://assets/skies/nuit-amethyste.png")],
	[preload("res://assets/skies/orage-ardoise.png"), preload("res://assets/skies/orage-pourpre.png")],
	[preload("res://assets/skies/voile-opalin.png"), preload("res://assets/skies/tempete-polaire.png")],
]
const SKY_SAMPLERS := [&"panorama", &"panorama_next", &"panorama_rain", &"panorama_snow"]
const ALIEN_PANORAMA := preload("res://assets/skies/orage-ardoise.png")

# L'alpha de la teinte indique l'opacité maximale du voile lointain.
enum Atmosphere { HORIZON, ZENITH, CLOUD_SHADOW, CLOUD_LIGHT, TINT, CLOUD_COVER, SUN_GAIN, SUN_COLOR, HAZE_RANGE, SCATTER, DEPTH }
const ATMOSPHERES: Dictionary[String, Array] = {
	"hills": [Color("#89d7d1"), Color("#168ca4"), Color("#17587d"), Color("#9ad9d3"), Color(0.83, 0.92, 1.00, 0.09), 0.62, 0.60, Color("#fff0c9"), 1.14, 0.65, 0.48],
	"village": [Color("#f4ac9f"), Color("#9f547f"), Color("#684277"), Color("#ffcec0"), Color(0.96, 0.79, 0.86, 0.07), 0.48, 0.60, Color("#ffe1b3"), 1.03, 0.54, 1.00],
	"forest": [Color("#78c7b3"), Color("#126879"), Color("#1b5068"), Color("#8cccb4"), Color(0.63, 0.85, 0.84, 0.14), 0.75, 0.65, Color("#ffebb0"), 0.80, 1.00, 1.00],
	"mesa": [Color("#ffaf83"), Color("#574672"), Color("#583768"), Color("#f8a78d"), Color(0.93, 0.69, 0.82, 0.11), 0.66, 0.60, Color("#ffc28b"), 1.16, 0.80, 0.46],
	"desert": [Color("#ffc89a"), Color("#93637e"), Color("#8a566c"), Color("#ffd5a1"), Color(1.00, 0.82, 0.76, 0.09), 0.26, 0.48, Color("#ffdfa1"), 1.32, 0.56, 0.32],
	"beach": [Color("#b2e3cc"), Color("#158da6"), Color("#247492"), Color("#e0edd1"), Color(0.66, 0.90, 0.93, 0.10), 0.36, 0.54, Color("#fff2d6"), 0.93, 0.72, 0.40],
	"bridge": [Color("#91c6d6"), Color("#286a95"), Color("#2d527d"), Color("#b3dce0"), Color(0.66, 0.80, 1.00, 0.10), 0.57, 0.55, Color("#f3eddb"), 0.85, 0.85, 0.38],
	"city": [Color("#d2a4c1"), Color("#524b87"), Color("#413963"), Color("#cfa8c9"), Color(0.83, 0.73, 1.00, 0.08), 0.48, 0.54, Color("#ffe5c7"), 0.92, 0.47, 0.76],
	"snow": [Color("#b8e3dc"), Color("#126f9b"), Color("#305986"), Color("#cee9e4"), Color(0.71, 0.86, 1.00, 0.12), 0.73, 0.34, Color("#fff8e6"), 1.19, 0.64, 0.44],
}

const GLASS_ENERGY := [0.08, 0.18, 0.43]
const FULL_NIGHT_START_PHASE := 3.20
const FULL_NIGHT_END_PHASE := 3.66
const MOON_SHADOW_FADE_PHASE := 0.12
const KEY_TIMES := [0.0, 1.30, 2.40, 2.82, 3.0, FULL_NIGHT_START_PHASE, FULL_NIGHT_END_PHASE, 3.83]
# Horizon, zénith, teinte ambiante et du voile, lumière directe et intensité nocturne.
const PALETTES := [
	[Color("#f5b38a"), Color("#2c8ca4"), Color("#b6b8dc"), Color("#ffd29c"), 0.0],
	[Color("#ade2d6"), Color("#148cae"), Color("#c3d5ed"), Color("#fff2d6"), 0.0],
	[Color("#f8c392"), Color("#537fa3"), Color("#c2b9dc"), Color("#ffc18e"), 0.0],
	[Color("#fd946e"), Color("#74518c"), Color("#b79bc7"), Color("#ffad7d"), 0.08],
	[Color("#b47ea5"), Color("#3d406e"), Color("#9ba4cb"), Color("#dea8bc"), 0.56],
	[Color("#3b4e6d"), Color("#121934"), Color("#55638d"), Color("#9baee8"), 1.0],
	[Color("#4d577c"), Color("#1b2647"), Color("#626f98"), Color("#a6b5e3"), 1.0],
	[Color("#c99caf"), Color("#495e89"), Color("#aca9cc"), Color("#f3bcae"), 0.52],
]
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
	sun.directional_shadow_max_distance = 115
	# Une carte continue garde les longues ombres liées au sol sur toute la chaussée.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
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
	paint.emission_energy_multiplier = GLASS_ENERGY[layer] * (1.0 + (0.95 if layer == 0 else -0.54) * lamp_level) * opacity * reveal

func align_ground_horizon(camera: Camera3D) -> void:
	_set_reflected_sky_parameter(&"ground_horizon", Terrain.ground_horizon(camera))

func sample(run: Run, reduced_motion := false, showroom := false) -> void:
	var phase := run.lighting_phase()
	var clear_night := run.is_clear_night()
	var cycle := run.lighting_cycle()
	var progress := Run.Road.progress_at(run.course_z())
	var marker := 1 + floori(progress)
	var distance_in_section := fmod(progress, 1.0)
	# Fondre la lumière sur la distance parcourue. L'horloge et la météo du
	# trajet continuent derrière la nuit polaire, même à la jonction de deux cycles.
	aurora = 0.0
	if not showroom and run.giant_for_lap(marker).get("id") == "rabbit":
		var ahead := Run.Giants.center_metres(marker) - progress * Run.Road.LAP_METRES
		aurora = (1.0 - smoothstep(225.0, 425.0, ahead)) * smoothstep(-290.0, -80.0, ahead)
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
	var flash := _sample_lightning(weather_time, reduced_motion)
	var cloud_time := 0.0 if reduced_motion else weather_time
	sky_paint.set_shader_parameter("storm", storm)
	sky_paint.set_shader_parameter("snowstorm", snowstorm)
	sky_paint.set_shader_parameter("cloud_time", cloud_time)
	sky_paint.set_shader_parameter("show_clouds", not clear_night)

	if clear_night:
		phase = Run.CLEAR_NIGHT_PHASE
	var i := KEY_TIMES.bsearch(phase, false) - 1
	var j := (i + 1) % PALETTES.size()
	var a: Array = PALETTES[i]
	var b: Array = PALETTES[j]
	var t := smoothstep(KEY_TIMES[i], Run.LIGHT_PHASES if j == 0 else KEY_TIMES[j], phase)
	var natural_night := lerpf(lerpf(a[4], b[4], t), 1.0, aurora)
	night = lerpf(natural_night, 1.0, 0.78 * alien_shadow)
	var orbit := TAU * phase / Run.LIGHT_PHASES
	var sun_orbit := _ease_sun_orbit(orbit)
	var sun_arc := cos(sun_orbit - TAU * Run.LIGHT_NOON_PHASE / Run.LIGHT_PHASES)
	# Rehausse l’arc jusqu’à 90° à midi tout en gardant les hauteurs à l’aube et au crépuscule.
	var sun_height := SUN_BASE_HEIGHT + SUN_ARC_HEIGHT * sun_arc + 47.0 * pow(maxf(0.0, sun_arc), 4.0)
	# Prolonge la descente sous le niveau du sol pour franchir aussi l’horizon courbe vu en hauteur.
	var below_ground := maxf(0.0, -sun_height)
	sun_height -= 0.085 * below_ground * below_ground * below_ground
	var sun_azimuth := 16.0 + 38.0 * cos(sun_orbit - TAU * 0.16 / Run.LIGHT_PHASES)
	var lunar_orbit := orbit - TAU * 3.40 / Run.LIGHT_PHASES
	var moon_height := 19.0 if clear_night else 14.0 + 15.0 * cos(lunar_orbit)
	var moon_azimuth := -15.0 if clear_night else -14.0 + 25.0 * sin(lunar_orbit)
	moon_height = lerpf(moon_height, 15.5, aurora)
	moon_azimuth = lerpf(moon_azimuth, 61.0, aurora)
	var sun_direction := _direction(sun_height, sun_azimuth)
	sky_paint.set_shader_parameter("sun_direction", sun_direction)
	sky_paint.set_shader_parameter("moon_direction", _direction(moon_height, moon_azimuth))
	_set_reflected_sky_parameter(&"night", night)
	var from_biome := run.biome_for_lap(marker)
	var to_biome := from_biome
	var current := ATMOSPHERES[from_biome]
	var previous := current
	var following := current
	var transition := 0.0
	if marker > 1 and distance_in_section < BIOME_BLEND:
		from_biome = run.biome_for_lap(marker - 1)
		previous = ATMOSPHERES[from_biome]
		transition = smoothstep(-BIOME_BLEND, BIOME_BLEND, distance_in_section)
	elif distance_in_section > 1.0 - BIOME_BLEND:
		to_biome = run.biome_for_lap(marker + 1)
		following = ATMOSPHERES[to_biome]
		transition = smoothstep(-BIOME_BLEND, BIOME_BLEND, distance_in_section - 1.0)
	var local_horizon: Color = previous[Atmosphere.HORIZON].lerp(following[Atmosphere.HORIZON], transition)
	var local_zenith: Color = previous[Atmosphere.ZENITH].lerp(following[Atmosphere.ZENITH], transition)
	var local_cloud_shadow: Color = previous[Atmosphere.CLOUD_SHADOW].lerp(following[Atmosphere.CLOUD_SHADOW], transition)
	var local_cloud_light: Color = previous[Atmosphere.CLOUD_LIGHT].lerp(following[Atmosphere.CLOUD_LIGHT], transition)
	var cloud_cover := lerpf(previous[Atmosphere.CLOUD_COVER], following[Atmosphere.CLOUD_COVER], transition)
	var sun_gain := lerpf(previous[Atmosphere.SUN_GAIN], following[Atmosphere.SUN_GAIN], transition)
	var local_sun: Color = previous[Atmosphere.SUN_COLOR].lerp(following[Atmosphere.SUN_COLOR], transition)
	var haze_range := lerpf(previous[Atmosphere.HAZE_RANGE], following[Atmosphere.HAZE_RANGE], transition)
	var scatter := lerpf(previous[Atmosphere.SCATTER], following[Atmosphere.SCATTER], transition)
	var daylight := (1.0 - night) * (1.0 - alien_shadow)
	var clear_sky := (1.0 - smoothstep(0.16, 0.72, storm)) * (1.0 - snowstorm) * (1.0 - sandstorm)
	var clear_light := clear_sky * (1.0 - alien_shadow)
	var low_sun := smoothstep(-0.055, 0.045, sun_direction.y) * (1.0 - smoothstep(0.13, 0.44, sun_direction.y))
	var twilight := 0.0 if clear_night else low_sun * clear_light * lerpf(1.0, 0.72, night) * (1.0 - aurora)
	# L'heure dorée commence avant que le disque touche l'horizon, aussi bien le matin que le soir.
	var golden := clear_light * daylight * smoothstep(0.0, 0.09, sun_direction.y) * (1.0 - smoothstep(0.27, 0.61, sun_direction.y))
	var sunset := 0.0 if showroom or clear_night else clear_light * smoothstep(2.61, 2.72, phase) * (1.0 - aurora)
	var last_sun := sunset * (1.0 - smoothstep(2.81, 2.92, phase))
	# Garder le disque lumineux pendant qu’il passe derrière la géométrie, même si la nuit commence.
	var setting_sun := sunset * (1.0 - smoothstep(3.13, 3.24, phase))
	var night_depth := smoothstep(0.60, 1.0, natural_night) * (1.0 - alien_shadow) * (1.0 - setting_sun)
	# Adoucir la baisse de lumière dans l'arène de l'Araignée et par mauvais temps.
	night_depth *= 0.60 if clear_night else lerpf(1.0, 0.65, maxf(storm, snowstorm))
	night_depth *= 1.0 - 0.38 * aurora
	# Les familles de lumière suivent le même fondu que le ciel des deux tronçons.
	var land := _land_weights(from_biome).lerp(_land_weights(to_biome), transition)
	var coast := _coast_weights(from_biome).lerp(_coast_weights(to_biome), transition)
	var forest := land.x
	var mesa := land.y
	var desert := land.z
	var village := land.w
	var snow := coast.z * (1.0 - snowstorm)
	var rain_city := coast.w * storm
	var copper := mesa * storm * daylight
	var crossing := 0.0
	if not showroom and run.giant_for_lap(marker).get("id") == "whale":
		var ahead := Run.Giants.center_metres(marker) - progress * Run.Road.LAP_METRES
		crossing = (1.0 - smoothstep(150.0, 400.0, ahead)) * smoothstep(-210.0, -30.0, ahead)
	var predawn := smoothstep(3.54, 3.78, phase) * (1.0 - smoothstep(3.81, 4.0, phase))
	predawn *= clear_light * (1.0 - aurora) * (1.0 - crossing)
	var first_light := 1.0 - smoothstep(0.06, 0.57, phase) + smoothstep(3.82, 4.0, phase)
	var winter := snow * maxf(aurora, clear_light * first_light)
	var clear_day := daylight * clear_sky
	var fields := lerpf(float(from_biome == "hills"), float(to_biome == "hills"), transition)
	RenderingServer.global_shader_parameter_set(&"field_light", clear_day * (fields + 0.68 * village + 0.57 * desert + 0.42 * coast.x))
	RenderingServer.global_shader_parameter_set(&"land_light", Vector4(forest * clear_day, mesa, desert, village))
	RenderingServer.global_shader_parameter_set(&"sea_light", Vector4(coast.x, coast.y, crossing, snow))
	RenderingServer.global_shader_parameter_set(&"sky_light_mix", Vector4(predawn, winter, copper, rain_city))
	var shafts_enabled := cloud_shafts_enabled and not (showroom or clear_night or reduced_motion)
	var morning_rays := _forest_rays(phase, sun_height) if shafts_enabled else 0.0
	_place_gaps(run, sun_direction, forest * clear_day * morning_rays, copper)
	var sky_exposure := lerpf(1.0, 0.60, night_depth)
	_set_reflected_sky_parameter(&"sky_exposure", sky_exposure)
	var dawn := 1.0 - smoothstep(1.0, 2.40, phase) + smoothstep(FULL_NIGHT_START_PHASE, FULL_NIGHT_END_PHASE, phase)
	var twilight_color := Color("#ff9d59").lerp(Color("#ffd998"), dawn).lerp(local_sun, 0.16)
	var warm_air := maxf(twilight, 0.72 * golden)
	lamp_level = maxf(smoothstep(0.03, 0.86, night), maxf(0.52 * storm, 0.54 * snowstorm))
	lamp_level = maxf(lamp_level, 0.41 * twilight)
	lamp_level = maxf(lamp_level, maxf(0.94 * predawn, 0.88 * crossing))
	lamp_level = maxf(lamp_level, maxf(0.91 * rain_city, 0.79 * village * warm_air))
	lamp_level = maxf(lamp_level, 0.88 * sandstorm)
	RenderingServer.global_shader_parameter_set(&"fixture_light", lamp_level)
	sky_paint.set_shader_parameter(&"twilight", warm_air)
	sky_paint.set_shader_parameter(&"twilight_color", twilight_color)
	sky_paint.set_shader_parameter(&"setting_sun", setting_sun)
	var shafts := scatter * clear_day * smoothstep(0.06, 0.27, sun_direction.y)
	shafts *= lerpf(1.0, morning_rays, forest)
	shafts = (shafts + 0.7 * copper) * (1.0 - crossing)
	if not shafts_enabled:
		shafts = 0.0
	sunset_rays.sample(sun_direction, setting_sun * (1.0 - crossing) * (1.0 - forest), reduced_motion, shafts,
		local_sun.lerp(twilight_color, warm_air))
	if water_paint:
		water_paint.set_shader_parameter(&"solar_glint", Vector4(sun_direction.x, sun_direction.y, sun_direction.z, warm_air))
	_sample_panoramas(phase, 0.0 if clear_night else 1.0 - alien_shadow - aurora)
	var sunbreak := daylight * smoothstep(0.06, 0.22, sun_direction.y) * clear_sky
	var moonbreak := 0.0 if clear_night else natural_night * (1.0 - alien_shadow) * clear_sky
	var cloud_light := (sunbreak + 0.88 * moonbreak) * (1.0 - aurora)
	var evening := smoothstep(2.40, 2.82, phase) * (1.0 - smoothstep(3.66, Run.LIGHT_PHASES, phase))
	var horizon_weight := lerpf(0.83, 0.47, evening)
	var horizon: Color = a[0].lerp(b[0], t).lerp(local_horizon, horizon_weight * daylight).lerp(Color("#293653"), alien_shadow)
	var zenith: Color = a[1].lerp(b[1], t).lerp(local_zenith, 0.79 * daylight).lerp(Color("#0b142e"), alien_shadow)
	horizon = horizon.lerp(Color("#344cb1"), aurora)
	zenith = zenith.lerp(Color("#081253"), aurora)
	horizon = horizon.lerp(Color("#ed8297"), predawn).lerp(Color("#58c3c0"), crossing)
	horizon = horizon.lerp(Color("#ffbc96"), winter)
	zenith = zenith.lerp(Color("#243367"), predawn).lerp(Color("#082c46"), crossing)
	_set_reflected_sky_parameter(&"horizon", horizon)
	_set_reflected_sky_parameter(&"zenith", zenith)
	sky_paint.set_shader_parameter("cloud_shadow", local_cloud_shadow)
	sky_paint.set_shader_parameter("cloud_light", local_cloud_light)
	sky_paint.set_shader_parameter("cloud_cover", cloud_cover)
	_set_reflected_sky_parameter(&"alien_shadow", alien_shadow)
	var ambient: Color = a[2].lerp(b[2], t).lerp(Color("#99a2bc"), alien_shadow)
	ambient = ambient.lerp(Color("#839dff"), aurora)
	var direct: Color = a[3].lerp(b[3], t).lerp(Color("#a0aff0"), alien_shadow)
	var overcast := Color("#8396a8").lerp(Color("#485873"), night)
	var atmosphere: Color = previous[Atmosphere.TINT].lerp(following[Atmosphere.TINT], transition)
	var tint := Color(atmosphere, 1.0)
	var snow_cloud := Color("#a5bacd").lerp(Color("#7286a4"), night)
	var glass_sky := zenith.lerp(overcast, storm).lerp(snow_cloud, snowstorm)
	var glass_edge := horizon.lerp(overcast, 0.72 * storm).lerp(snow_cloud, snowstorm)
	glass_sky = glass_sky.lerp(Color("#823838"), sandstorm)
	glass_edge = glass_edge.lerp(Color("#ffad50"), sandstorm)
	glass_colors[0] = glass_sky
	glass_colors[1] = glass_edge.lerp(glass_sky, 0.40)
	glass_colors[2] = glass_edge.lightened(0.17)
	var fill := ambient.lerp(overcast, 0.73 * storm).lerp(Color("#d8e5ff"), 0.30 * flash)
	fill = fill.lerp(Color("#93abd7"), 0.26 * sunbreak)
	fill = fill.lerp(Color("#6576a2"), 0.32 * moonbreak)
	fill = fill.lerp(snow_cloud, 0.72 * snowstorm)
	fill = fill.lerp(Color("#8093c4"), 0.61 * daylight * clear_sky)
	fill = fill.lerp(Color("#468a98"), 0.60 * forest).lerp(Color("#975e94"), 0.69 * mesa)
	fill = fill.lerp(Color("#9ca6c8"), desert).lerp(Color("#8c86d1"), 0.81 * snow)
	fill = fill.lerp(Color("#557aa4"), rain_city).lerp(Color("#4b94a6"), crossing)
	fill = fill.lerp(Color("#526aa3"), predawn)
	environment.ambient_light_color = fill * Color.WHITE.lerp(tint, 0.42)
	var fill_reduction := clear_light * lerpf(0.22, 0.12, night)
	var ambient_energy := 0.68 - 0.15 * sunbreak - 0.08 * moonbreak - fill_reduction - 0.05 * twilight - 0.14 * last_sun
	var ambient_scale := AMBIENT_ENERGY_SCALE * lerpf(1.0, DAYLIGHT_AMBIENT_SCALE, daylight)
	environment.ambient_light_energy = ambient_scale * ambient_energy * lerpf(1.0, 0.58, night_depth * (1.0 - flash))
	environment.ambient_light_energy *= 1.0 - 0.45 * rain_city - 0.34 * copper
	environment.ambient_light_energy += 0.038 * daylight * clear_sky + 0.14 * winter
	environment.ambient_light_color = environment.ambient_light_color.lerp(Color("#85546c"), sandstorm)
	environment.ambient_light_energy = lerpf(environment.ambient_light_energy, 0.40, sandstorm)
	var air := horizon.lerp(ambient, 0.22).lerp(overcast, 0.86 * storm).lerp(Color("#c1cfe3"), 0.28 * flash)
	air = air.lerp(twilight_color, 0.36 * warm_air)
	var fog_light := (air * Color.WHITE.lerp(tint, 0.50)).lerp(snow_cloud, snowstorm)
	fog_light = fog_light.lerp(Color("#a2dada"), forest * daylight)
	fog_light = fog_light.lerp(Color("#ffdeaa"), desert * daylight)
	fog_light = fog_light.lerp(Color("#37617b"), rain_city).lerp(Color("#fb9060"), copper)
	fog_light = fog_light.lerp(Color("#7169a4"), predawn).lerp(Color("#5ccbc4"), crossing)
	fog_light = fog_light.lerp(Color("#ffbfaf"), winter)
	# Le voile du paysage et le brouillard natif partagent la même couleur linéaire.
	var fog := fog_light.srgb_to_linear().lerp(Color.BLACK, (1.0 - sky_exposure) * (1.0 - flash))
	fog = fog.lerp(Color("#b14c2b").srgb_to_linear(), sandstorm)
	environment.fog_light_color = fog.linear_to_srgb()
	var haze := Vector2(_clear_haze.x, _clear_haze.y * lerpf(1.0, haze_range, daylight)).lerp(SNOWSTORM_HAZE, snowstorm)
	var density := lerpf(atmosphere.a, 0.68, snowstorm)
	haze = haze.lerp(Vector2(19.0, 40.0), sandstorm)
	density = lerpf(density, 0.94, sandstorm)
	var depth := lerpf(previous[Atmosphere.DEPTH], following[Atmosphere.DEPTH], transition)
	RenderingServer.global_shader_parameter_set(&"landscape_haze", Vector4(fog.r, fog.g, fog.b, density))
	RenderingServer.global_shader_parameter_set(&"landscape_haze_distances", haze)

	# Paysages ouverts, rues et sous-bois partagent la courbe du trafic.
	# La brume de l’aube et celle de la baleine avancent aussi sur la chaussée.
	var proximity := smoothstep(0.5, 1.0, depth)
	proximity = maxf(proximity, maxf(predawn, 0.60 * crossing)) * (1.0 - snowstorm)
	# À l’avant-jour, le voile monte jusqu’aux cimes dès 20 m en terrain découvert.
	# La forêt conserve sa visibilité habituelle, même avant le lever du soleil.
	var clear_distance := lerpf(34.0, 20.0, predawn * (1.0 - forest))
	environment.fog_depth_begin = lerpf(haze.x, clear_distance, proximity)
	environment.fog_depth_end = lerpf(haze.x + lerpf(1.15, 3.35, snowstorm) * haze.y, 132.0, proximity)
	environment.fog_depth_curve = lerpf(0.34, 0.5, proximity)
	environment.fog_density = lerpf(lerpf(atmosphere.a, 0.14, depth), 0.68, snowstorm)
	# Maintenir une percée jusqu’aux deux bus même lorsque J2 roule à l’avant.
	if sandstorm > 0.0:
		var margin := 9.0 if run.player_count == 2 else 0.0
		environment.fog_depth_begin = lerpf(environment.fog_depth_begin, 19.0 + margin, sandstorm)
		environment.fog_depth_end = lerpf(environment.fog_depth_end, 66.0 + margin, sandstorm)
		environment.fog_depth_curve = lerpf(environment.fog_depth_curve, 0.94, sandstorm)
		environment.fog_density = lerpf(environment.fog_density, 0.97, sandstorm)
	RenderingServer.global_shader_parameter_set(&"course_haze", Vector4(environment.fog_depth_begin,
		environment.fog_depth_end, environment.fog_depth_curve, environment.fog_density))

	direct = direct.lerp(local_sun, 0.83 * sunbreak)
	direct = direct.lerp(Color("#c8dfff"), 0.68 * moonbreak)
	direct = direct.lerp(twilight_color, maxf(0.82 * twilight, 0.74 * golden))
	# La lune réchauffe les reliefs qui émergent des ombres bleues.
	direct = direct.lerp(Color("#e1dfff"), aurora)
	sun.light_color = direct.lerp(overcast, 0.64 * storm).lerp(Color("#e0eaff"), flash).lerp(snow_cloud, 0.70 * snowstorm)
	sun.light_color = sun.light_color.lerp(Color("#ffb67e"), copper).lerp(Color("#7bcfdb"), crossing)
	sun.light_color = sun.light_color.lerp(Color("#ffb299"), predawn).lerp(Color("#ffc699"), winter)
	var direct_energy := lerpf(0.42, 0.14, night) * (1.0 - 0.68 * storm) * (1.0 - 0.62 * snowstorm)
	direct_energy += 1.30 * sun_gain * sunbreak + 0.55 * moonbreak + 1.10 * twilight + 1.65 * last_sun
	direct_energy += 0.25 * golden * (1.0 - twilight)
	sun.light_energy = direct_energy * lerpf(1.0, 0.62, night_depth) + 0.29 * flash
	sun.light_energy *= 1.0 - 0.88 * predawn - 0.68 * crossing - 0.46 * rain_city
	sun.light_energy += 0.12 * copper + 1.04 * aurora
	if _linear_light and not showroom:
		# La lumière diffuse reste froide. Les faces au soleil portent la couleur
		# des champs et du sable, même lorsque les nuages couvrent la route.
		sun.light_energy *= 1.0 + clear_day * (0.12 * fields + 0.21 * desert + 0.23 * village + 0.25 * coast.x + 0.20 * forest)
		sun.light_energy *= 1.0 + 0.56 * twilight + 0.20 * winter + 0.90 * copper
		environment.ambient_light_energy *= 1.0 - 0.12 * winter - 0.12 * rain_city - 0.11 * crossing
		# La réverbération dans les ombres garde les accessoires et le dos du bus lisibles.
		environment.ambient_light_energy += 0.035 * (forest + coast.x + fields + mesa) * clear_day
	sun.light_color = sun.light_color.lerp(Color("#ffa551"), sandstorm)
	sun.light_energy = lerpf(sun.light_energy, 0.88, sandstorm)
	var shadow_opacity := 0.32 + 0.27 * sunbreak + 0.17 * moonbreak + 0.14 * clear_light + 0.26 * twilight
	var shadow_depth := clear_light * lerpf(0.58, 0.32, night)
	var cast_shadow_opacity := lerpf(lerpf(shadow_opacity, 1.0, shadow_depth), 1.0, last_sun)
	sun.shadow_opacity = minf(1.0, cast_shadow_opacity + SUNBREAK_SHADOW_BOOST * sunbreak)
	# La carte plus fine permet un biais plus faible pour préserver les ombres au sol.
	sun.shadow_normal_bias = lerpf(1.2, 1.8, last_sun)
	var light_height := lerpf(maxf(10.0, sun_height), maxf(10.0, moon_height), night)
	var light_azimuth := lerpf(sun_azimuth, moon_azimuth, night)
	var cloud_direction := _direction(light_height, light_azimuth)
	# Éclaire le relief de biais sans accélérer le déplacement des ombres de nuages.
	var grazing_height := lerpf(light_height, maxf(3.5, sun_height), twilight)
	# Un angle légèrement relevé garde des ombres longues et assez de lumière sur la chaussée.
	grazing_height = lerpf(grazing_height, maxf(6.0, sun_height), last_sun)
	var grazing_azimuth := lerpf(light_azimuth, sun_azimuth, maxf(twilight, last_sun))
	var direction := _direction(grazing_height, grazing_azimuth)
	# L’azimut garde un axe horizontal stable même quand la lumière est verticale.
	var right := _direction(0.0, grazing_azimuth - 90.0)
	sun.global_basis = Basis(right, direction.cross(right), direction)
	RenderingServer.global_shader_parameter_set(&"cloud_light_source", Vector4(cloud_direction.x, cloud_direction.y, cloud_direction.z, cloud_light))
	RenderingServer.global_shader_parameter_set(&"cloud_light_weather", Vector4(0.67 * cloud_time, -0.29 * cloud_time, cloud_cover, night))
	cloud_shadows.set_strength(cloud_light * _cloud_shadow_fade(phase), direction)

func _sample_sandstorm(run: Run, showroom: bool, reduced: bool) -> void:
	# Un seul front pour la route commune, même si les deux pilotes invoquent le fennec.
	var strength := 0.0
	if not showroom and not run.alien_transport_active():
		for player in run.contact_drivers():
			var effect: Dictionary = player.epic
			if effect.get("kind") == "ultra_fennec":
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
		_sand_bank = MeshInstance3D.new()
		var bank := BoxMesh.new()
		bank.size = Vector3(182, 146, 198)
		_sand_bank.mesh = bank
		_sand_bank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var air := ShaderMaterial.new()
		air.shader = preload("res://view/epic_dust.gdshader")
		air.set_shader_parameter(&"dust", preload("res://view/cloud_noise.tres"))
		air.render_priority = -20
		_sand_bank.material_override = air
		add_child(_sand_bank)
	_sand_bank.visible = strength > 0.0
	_sand_bank.position = Vector3(Run.Road.road_x(run.road_z), 0.0, 0.0)
	_sand_bank.material_override.set_shader_parameter(&"strength", strength)
	_sand_bank.material_override.set_shader_parameter(&"flow", Vector2(clock, 0.0 if reduced else run.road_z))
	_sand_bank.material_override.set_shader_parameter(&"road", Vector2(Run.Road.road_slope(run.road_z), run.road_half_width))


static func _land_weights(biome: String) -> Vector4:
	return Vector4(float(biome == "forest"), float(biome == "mesa"), float(biome == "desert"), float(biome == "village"))

static func _coast_weights(biome: String) -> Vector4:
	return Vector4(float(biome == "beach"), float(biome == "bridge"), float(biome == "snow"), float(biome == "city"))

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
	var lunar := smoothstep(FULL_NIGHT_START_PHASE, FULL_NIGHT_START_PHASE + MOON_SHADOW_FADE_PHASE, phase)
	lunar *= 1.0 - smoothstep(FULL_NIGHT_END_PHASE - MOON_SHADOW_FADE_PHASE, FULL_NIGHT_END_PHASE, phase)
	return solar + lunar

func _set_reflected_sky_parameter(parameter: StringName, value: Variant) -> void:
	sky_paint.set_shader_parameter(parameter, value)
	if water_paint:
		water_paint.set_shader_parameter(parameter, value)

func _sample_panoramas(phase: float, visibility: float) -> void:
	if visibility <= 0.0:
		_set_reflected_sky_parameter(&"panorama_weights", Vector4.ZERO)
		return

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

static func _ease_sun_orbit(orbit: float) -> float:
	var from_noon := wrapf(orbit - TAU * Run.LIGHT_NOON_PHASE / Run.LIGHT_PHASES, -PI, PI)
	var from_horizon := absf(from_noon) - SUN_HORIZON_ANGLE
	# Divise la vitesse par deux au passage de l’horizon.
	var easing := 1.0 - smoothstep(0.0, SUN_HORIZON_EASING_ANGLE, absf(from_horizon))
	if from_noon > 0.0 and from_horizon < 0.0:
		# Répartit le ralentissement sur l’après-midi avec un raccord progressif
		# au zénith et à l’horizon.
		var afternoon := from_noon / SUN_HORIZON_ANGLE
		easing = afternoon * afternoon * afternoon * (4.0 - 3.0 * afternoon)
	return orbit - 0.5 * signf(from_noon) * from_horizon * easing

func _bind_panorama(layer: int, profile: int, cycle: int) -> void:
	var key := Vector2i(profile, cycle)
	if _panorama_keys[layer] == key:
		return
	_panorama_keys[layer] = key
	var panorama := _choose_panorama(SKY_PANORAMAS[profile], _course_seed, profile, cycle)
	_set_reflected_sky_parameter(SKY_SAMPLERS[layer], panorama)
	var yaw := float(hash([_course_seed, profile, cycle]) % 1001) / 1000.0
	_panorama_yaws[layer] = lerpf(-0.15, 0.15, yaw)
	_set_reflected_sky_parameter(&"panorama_yaws", _panorama_yaws)

static func _choose_panorama(variants: Array, seed: int, profile: int, cycle: int) -> Texture2D:
	# Un ordre mélangé par course donne une variante stable, sans répétition sur deux cycles de suite.
	if variants.size() == 1:
		return variants[0]
	var order := variants.duplicate()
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

static func _direction(elevation: float, azimuth: float) -> Vector3:
	var e := deg_to_rad(elevation)
	var a := deg_to_rad(azimuth)
	return Vector3(cos(e) * sin(a), sin(e), -cos(e) * cos(a))
