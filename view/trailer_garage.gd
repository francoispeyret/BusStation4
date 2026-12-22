extends Control
## Le même atelier qu’en carrière, dans le SubViewport sans entrées du film.

const Edit := preload("res://view/trailer_shots.gd")
const ENGINE := 1
const HOVER := 34
const OPEN := 102

var reduced_motion := false
# Profil de démonstration en mémoire, indépendant des sauvegardes.
var talent_points := 2
var talent_ranks := {"speed": 2, "rocket": 1}

var _workshop := preload("res://ui/workshop.tscn").instantiate()
var _frame := -1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_DISABLED
	_workshop.profile = self
	_workshop.reduced_motion = reduced_motion
	add_child(_workshop)


func render(frame: int) -> void:
	if frame <= _frame:
		return
	if not reduced_motion:
		_workshop._garage.animate(float(frame) / Edit.FPS)
	if frame < OPEN:
		if frame >= HOVER:
			_workshop._highlight(ENGINE)
	else:
		if _frame < OPEN:
			_workshop._open_tree(ENGINE)
			if _workshop._travel:
				_workshop._travel.pause()
		# L’horloge du film pilote aussi le zoom, même si on saute des images.
		if _workshop._travel and _workshop._travel.is_valid():
			_workshop._travel.custom_step(float(frame - maxi(_frame, OPEN - 1)) / Edit.FPS)
	_frame = frame
