extends SceneTree
## Contrat commun au butin, aux séries de figures et au dossier du Hangar.

const Run := preload("res://arcade/run.gd")
const Coop := preload("res://arcade/coop_run.gd")
const Session := preload("res://arcade/coop_session.gd")
const Snapshot := preload("res://arcade/run_snapshot.gd")
const Store := preload("res://ui/cabinet_store.gd")
const Catalogue := preload("res://ui/hangar/power_catalogue.gd")
const BOSSES := ["nyc_taxi", "snowplow", "alien"]
const RARE := ["snowflake", "alien", "rocket"]
const ULTRAS := ["ultra_ram", "ultra_rabbit", "ultra_fennec"]
const EXCLUDED := [
	"warp", "surfer_ball", "hen", "super_hen", "mega_hen", "easter_egg", "mega_egg",
	"super_eagle", "mega_eagle", "ultra_eagle", "giga_eagle", "super_shield", "super_magnet",
	"super_saw", "ultra_cat", "ultra_whale", "ultra_moth", "ultra_butterfly", "ultra_turtle",
]
const Book := preload("res://ui/hangar/power_book.gd")
var failed := false


func _initialize() -> void:
	_test.call_deferred()


func _test() -> void:
	_catalogue()
	_hangar()
	_progress()
	_airstyle()
	_replay()
	await _coop_collections()
	if not failed:
		print("Démo · 18 pouvoirs vérifiés sur la route, en AIRSTYLE, au Hangar, en coop et à la reprise.")
	quit(1 if failed else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		printerr(message)


func _catalogue() -> void:
	var run := Run.new()
	run.start(23)
	run.objects.clear()
	_check(Catalogue.group(2) == RARE and Catalogue.group(3) == ULTRAS, "Catalogue rare et ULTRA")
	var cards := []
	for tier in Catalogue.TIERS.size():
		for kind in Catalogue.group(tier):
			_check(not cards.has(kind) and Catalogue.CARDS.has(kind), "Fiche absente ou répétée · " + kind)
			_check(Run.PowerUnlocks.known(kind) == (not Catalogue.requirement(kind).is_empty()), "Condition · " + kind)
			_check((kind in Run.LOOT_WEIGHTS) == (kind not in ULTRAS), "Butin · " + kind)
			cards.append(kind)
	_check(cards.size() == 18 and Catalogue.CARDS.size() == cards.size(), "18 fiches dans le dossier")
	for kind: String in EXCLUDED:
		_check(not run._road_loot_unlocked(kind) and not Run.PowerUnlocks.valid_list([kind]), "Profil · " + kind)
		_check(not run.store_spell(kind) and not run.spawns.add_object(0.0, 100.0, kind), "File ou route · " + kind)
		_check(not run.bonuses.collect(kind), "Effet immédiat retiré · " + kind)
		_check(kind not in cards and kind not in Run.LOOT_WEIGHTS, "Tirage indésirable · " + kind)
	for kind: String in ["rocket", "balloon", "jump", "gwen_eagle", "gwen_saw", "super_bike", "super_spring"]:
		_check(run.spawns.roll_loot(100.0, [kind]) == kind, "Tour 1 · " + kind)


func _hangar() -> void:
	var book := Book.new()
	root.add_child(book)
	book.open([], true)
	for tier in Catalogue.TIERS.size():
		book.choose(tier)
		var kinds := Catalogue.group(tier)
		for index in book.slots.size():
			var slot: BaseButton = book.slots[index]
			_check(slot.visible == (index < kinds.size()), "Visibilité des fiches · " + Catalogue.TITLES[tier])
			if index < kinds.size():
				_check(slot.accessibility_name == Catalogue.CARDS[kinds[index]][0], "Titre accessible · " + kinds[index])
	book.select(0)
	_check(book.detail.is_empty() and book.hint.visible, "Explication du verrou ULTRA")
	book.open(["ultra_ram", "ultra_rabbit", "ultra_fennec"], true)
	book.select(1)
	_check(book.detail == "ultra_rabbit", "Fiche ULTRA lapin après déblocage")
	book.free()


func _progress() -> void:
	var run := Run.new()
	run.start(42)
	run.objects.clear()
	for i in BOSSES.size():
		var marker := (i + 1) * 3
		var id: String = BOSSES[i]
		var boss: Run.BossEncounter = Run.BOSS_SCHEDULE[marker].new()
		_check(boss.id == id, "Ordre des boss · " + id)
		run.powers.defeat(id)
		run.powers.defeat(id)
		for kind: String in Run.PowerUnlocks.AFTER_BOSS[id].kinds:
			_check(not run._road_loot_unlocked(kind, marker) and run._road_loot_unlocked(kind, marker + 1),
				"Premier tour après la victoire · " + kind)
		if i < 2:
			_check(not ULTRAS.any(run.powers.earned(150).has), "Trois victoires distinctes obligatoires")
	_check(not ULTRAS.any(run.powers.earned(99).has), "Aucun ULTRA à 99 %")
	_check(ULTRAS.all(run.powers.earned(100).has), "Seuil inclusif à 100 %")
	_check(ULTRAS.all(run.powers.earned(101).has), "Déblocage maintenu au-dessus de 100 %")
	for kind: String in ULTRAS:
		_check(not run.store_spell(kind), "Le cadeau attend le prochain départ · " + kind)
		_check(not run.spawns.add_object(0.0, 100.0, kind), "Aucun ULTRA posé sur la route · " + kind)
	var temp := DirAccess.create_temp("bs4-demo-powers-")
	var path := temp.get_current_dir()
	var store := Store.new(path)
	_check(store.unlock_powers(run.powers.earned(100)), "Enregistrement des pouvoirs")
	var unlocked := Store.new(path).unlocked_powers
	_check(unlocked.size() == 8 and ULTRAS.all(unlocked.has), "Gains du profil relu")
	run.start(42, false, 0.0, Run.LIGHT_NOON_SECONDS, {}, {}, unlocked)
	run.objects.clear()
	for kind: String in RARE:
		_check(run.spawns.roll_loot(100.0, [kind]) == kind, "Rare accessible au rejeu · " + kind)
	_check(run.powers.victories.is_empty(), "Les victoires ne passent pas d’une course à l’autre")


func _airstyle() -> void:
	var run := Run.new()
	# Cette graine atteint immédiatement le tirage épique à 5 %.
	run.start(15)
	run.jumps.grant_airstyle(4)
	_check(run.airstyle_reward == "rocket" and run.airstyle_rarity == "R", "Repli sur le rare au tirage à 5 %")
	for i in 500:
		run.spells.clear()
		run.impacts.clear()
		run.jumps.grant_airstyle(3 + i % 7)
		_check(run.airstyle_reward not in EXCLUDED and run.airstyle_reward not in ULTRAS, "Fuite AIRSTYLE")
	var powers := Run.PowerUnlocks.new()
	for id in BOSSES:
		powers.defeat(id)
	run.start(15, false, 0.0, Run.LIGHT_NOON_SECONDS, {}, {}, powers.earned(100))
	var seen := {}
	for i in 200:
		run.spells.clear()
		run.impacts.clear()
		run.jumps.grant_airstyle(6 + i % 4)
		_check(run.airstyle_reward in ULTRAS and run.release_spell(), "Invocation débloquée · " + run.airstyle_reward)
		seen[run.airstyle_reward] = true
	_check(seen.has_all(ULTRAS), "Les trois ULTRA peuvent être tirés")


func _replay() -> void:
	var powers := Run.PowerUnlocks.new()
	for id in BOSSES:
		powers.defeat(id)
	var race := Coop.new()
	race.start(42, false, powers.earned(100))
	for player in race.players:
		_check(player.spell_queue == ["ultra_ram"] and player.release_spell(), "Moutmout au départ en coop")
	race = Snapshot.decode_coop(Snapshot.encode_coop(race))
	_check(race != null, "Reprise coop avec les deux Moutmout")
	if race != null:
		for player in race.players:
			_check("ultra_ram" in player.epics, "Invocation conservée après la reprise")
	var run := Run.new()
	run.start(42)
	run.spell_queue.append("ultra_ram")
	_check(not run.release_spell() and Snapshot.decode(Snapshot.encode(run)) == null,
		"Refuser le lancement et la reprise d’une invocation verrouillée")


func _coop_collections() -> void:
	var temp := DirAccess.create_temp("bs4-demo-coop-collections-")
	var game := preload("res://arcade.tscn").instantiate()
	game.storage_dir = temp.get_current_dir()
	game.startup_store = Store.new(game.storage_dir)
	root.add_child(game)
	var session: Session = game.coop.session
	var race := Coop.new()
	race.start(42)
	session.restore_local(Session.KEYBOARD, ["alpin", "lagon"], ["alpin", "lagon"], race)
	var driver := race.camera_run()
	for id in BOSSES:
		driver.powers.defeat(id)
	for difficulty in [80, 100, 100]:
		driver.route._difficulty_percent = difficulty
		driver.finale_difficulty = difficulty
		session.race_finished.emit()
		var saved := Store.new(game.storage_dir)
		var expected := 1 if difficulty == 80 else 2
		_check(saved.completed_quests.has("all_rare") and saved.completed_quests.has("all_epic") == (difficulty == 100)
			and saved.completed_quests.size() == expected and saved.values.talent_points == expected,
			"Collections créditées une seule fois dès les résultats coop à %d %%" % difficulty)
	game.queue_free()
	await preload("support/audio_cleanup.gd").drain(self)
