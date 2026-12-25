extends "res://arcade/run/rules.gd"
## Chaque contrôleur appartient à une seule course. Le lien inverse est faible
## pour libérer aussi les parties temporaires du garage et du benchmark.

const Run := preload("res://arcade/run.gd")

var _owner: WeakRef


func _init(source: Run) -> void:
	_owner = weakref(source)


## Résoudre le lien une fois par opération, hors des boucles de collision.
func current_run() -> Run:
	return _owner.get_ref()
