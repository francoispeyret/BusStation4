extends RefCounted
## Chaque groupe travaille dans l’arbre de la suite qui collecte ses échecs.

var _tree: SceneTree
var _verify: Callable


func _init(tree: SceneTree, verify: Callable) -> void:
	_tree = tree
	_verify = verify


func _check(condition: bool, message: String) -> void:
	_verify.call(condition, message)
