extends SceneTree

const Pickups := preload("road_bonuses/pickups.gd")
const CoopPickups := preload("road_bonuses/coop_pickups.gd")
const CoopContacts := preload("road_bonuses/coop_contacts.gd")
const Flight := preload("road_bonuses/flight.gd")
const Protections := preload("road_bonuses/protections.gd")
const SceneChecks := preload("road_bonuses/scene.gd")

var _failed := false


func _initialize() -> void:
	_test.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		printerr(message)


func _test() -> void:
	var pickups := Pickups.new(self, _check)
	pickups.check_pickups()
	CoopPickups.new(self, _check).check_pickups()
	CoopContacts.new(self, _check).check_contacts()
	pickups.check_loot()
	Flight.new(self, _check).check_flight()
	Protections.new(self, _check).check_protections()
	SceneChecks.new(self, _check).check_scene()
	await process_frame
	if not _failed:
		print("Bonus de route vérifiés en solo et en coop : ramassages, recharges, tremplins, radars, effets et HUD.")
	quit(1 if _failed else 0)
