extends RefCounted
## Rend la main à l’affiche après une tranche de calcul, quel que soit le
## nombre de modèles traités. L’entrée directe sans SceneTree reste synchrone.

var _tree: SceneTree
var _slice_usec: int
var _deadline: int


func _init(tree: SceneTree) -> void:
	_tree = tree
	# À 30 images/s, exploiter la durée de l’image avant de céder la main.
	_slice_usec = 24000 if Engine.max_fps == 30 else 12000
	_deadline = Time.get_ticks_usec() + _slice_usec


func checkpoint() -> void:
	if _tree and Time.get_ticks_usec() >= _deadline:
		await _tree.process_frame
		_deadline = Time.get_ticks_usec() + _slice_usec
