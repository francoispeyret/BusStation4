extends SceneTree
## Recettes de synthèse hors ligne et empaquetage des bruitages traités.
## Lancer bake.py depuis la racine du projet après l’import Godot.

const Chimes := preload("res://audio/arcade_chimes.gd")
const Gwen := preload("res://audio/gwen_sounds.gd")
const Michu := preload("res://audio/michu_sounds.gd")
const Spider := preload("res://arcade/bosses/spider.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[0] not in ["source", "pack"]:
		quit(ERR_INVALID_PARAMETER)
		return
	var samples := Chimes.build()
	samples.merge(Gwen.build())
	samples.merge(Michu.build())
	samples["alien_flight"] = Chimes.alien_flight()
	samples["spider_sweep"] = Chimes.spider_sweep()
	samples["spider_charge"] = Chimes.spider_charge(Spider.CHARGE_SECONDS)
	# Le jeu remplace déjà le choc générique par l’explosion du taxi.
	samples.erase("boss_hit")
	for key in ["michu_grenade_started", "michu_baton_started"]:
		samples.erase(key)
	for key: String in samples:
		var wav: AudioStreamWAV = samples[key]
		var path := args[1].path_join(key)
		if args[0] == "source":
			if wav.save_to_wav(path + ".wav") != OK:
				quit(ERR_FILE_CANT_WRITE)
				return
		else:
			var pcm := FileAccess.get_file_as_bytes(path + ".pcm")
			if pcm.size() != wav.data.size() * 2:
				printerr("Nombre d’échantillons incorrect pour ", key)
				quit(ERR_INVALID_DATA)
				return
			# Les trois contacts de la route partagent initialement la même source.
			var stereo := wav.duplicate() as AudioStreamWAV
			stereo.stereo = true
			stereo.data = pcm
			samples[key] = stereo
	if args[0] == "source":
		quit()
		return
	samples["michu_grenade_started"] = samples["michu_boss_started"]
	samples["michu_baton_started"] = samples["michu_boss_started"]
	var bank := Resource.new()
	bank.set_meta(&"samples", samples)
	print(samples.size(), " bruitages de jeu en stéréo")
	quit(ResourceSaver.save(bank, "res://audio/stereo.res", ResourceSaver.FLAG_COMPRESS))
