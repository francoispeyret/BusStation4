extends RefCounted
## Une seule file au quai, y compris lorsque deux bus partagent le trajet.

# Les sauvegardes mémorisent ces indices, y compris au milieu d’un embarquement.
enum Profile { CITY, COAST, SUN, LINA, KENJI, MAYA, OMAR, INES, NOAH, AMA, LUCIA, RAVI, SAKURA, JADE, STELLA }
const GROUP_MAX := 3
const STAY_MAX := 2
const DOOR_SECONDS := 0.225
const WALK_SECONDS := 0.90

var aboard: Array[int] = []
var leaving: Array[int] = []
var entering: Array[int] = []
var marker := 0
var door_open := 0.0
# La partie entière compte les passages terminés, la fraction anime le suivant.
var alighted := 0.0
var boarded := 0.0


func waiting(seed_value: int, lap: int, count: int) -> Array[int]:
	# Reconstruire un tronçon pendant la desserte doit restituer la même file.
	if marker == lap:
		return entering
	var available: Array[int] = []
	for profile in Profile.size():
		if profile not in aboard:
			available.append(profile)
	var draw := RandomNumberGenerator.new()
	draw.seed = hash(Vector2i(seed_value ^ 0x4075ac91, lap))
	var group: Array[int] = []
	for i in count:
		group.append(available.pop_at(draw.randi_range(0, available.size() - 1)))
	return group


func arrive(seed_value: int, lap: int, count: int) -> float:
	entering = waiting(seed_value, lap, count)
	marker = lap
	# Les plus anciens sortent d'abord. Au plus deux restent pour la suite,
	# ce qui borne le nombre à bord même si trois personnes montent à chaque quai.
	leaving.clear()
	if not aboard.is_empty():
		var minimum := maxi(1, aboard.size() - STAY_MAX)
		var maximum := mini(GROUP_MAX, aboard.size())
		var draw := hash(Vector2i(seed_value ^ 0x60b320ad, lap))
		leaving = aboard.slice(0, minimum + draw % (maximum - minimum + 1))
	door_open = 0.0
	alighted = 0.0
	boarded = 0.0
	return _duration()


func _duration() -> float:
	return 2.0 * DOOR_SECONDS + WALK_SECONDS * (leaving.size() + entering.size())


func advance(progress: float) -> void:
	var duration := _duration()
	var time := progress * duration
	door_open = smoothstep(0.0, DOOR_SECONDS, minf(time, duration - time))
	var moved := clampf((time - DOOR_SECONDS) / WALK_SECONDS, 0.0, leaving.size() + entering.size())
	var exits := minf(moved, leaving.size())
	var entries := maxf(0.0, moved - leaving.size())
	for i in range(floori(alighted), floori(exits)):
		aboard.pop_front()
	for i in range(floori(boarded), floori(entries)):
		aboard.append(entering[i])
	alighted = exits
	boarded = entries
