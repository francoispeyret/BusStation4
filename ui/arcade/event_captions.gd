extends RefCounted
## Libellés de course, indépendants du son et de la file des notifications.

const Run := preload("res://arcade/run.gd")
const Biomes := preload("res://view/biomes/terrain.gd")
const SpellShortcuts := preload("res://ui/spell_shortcuts.gd")

const MESSAGES := {
	"blockade_jump": "Éboulis · Prépare ton saut !",
	"blockade_balloon": "Barrage mortel · Prends le ballon, décolle juste avant !",
	"cone": "Cône renversé", "barrier": "Barrière · −¼ cœur",
	"pothole": "Nid-de-poule · −¼ cœur", "oil": "Flaque d’eau",
	"oil_spill": "Flaque d’huile",
	"boost": "Turbo", "repair": "Réparation", "jump": "Saut de tremplin",
	"rocket": "Fusée en réserve",
	"spell_rocket": "Fusée · Protection 400 m + 2 s, sauf contre les bus et camions",
	"car_hit": "Accrochage · −½ cœur", "bus_hit": "Choc avec un bus · −1 cœur",
	"truck_hit": "Choc avec un camion · −1 cœur",
	"bus_crash": "Choc frontal !", "stop_arrived": "À quai · Pleine santé",
	"coach_revived": "Retour en course · Pleine santé",
	"ticket": "Ticket de ligne", "shield": "Bouclier activé", "shield_used": "Bouclier brisé · Choc absorbé",
	"rockfall": "Éboulis · −½ cœur",
	"road_hazard_hit": "Obstacle percuté",
	"hypnosis": "Hypnose · Commandes inversées", "stop_sign": "STOP · Arrêt en 2 s",
	"spring": "Ressort prêt", "spring_jump": "Saut avec ressort !",
	"super_spring": "SUPER ressort · 3 sauts renforcés",
	"super_shield": "SUPER shield · 3 chocs protégés",
	"shield_block": "Bouclier doré · Choc absorbé",
	"cancel_hypnosis": "Hypnose dissipée", "cancel_shock_absorber": "Amortisseur désactivé",
	"cancel_spring": "Ressort désactivé", "cancel_shield": "Bouclier désactivé",
	"warp": "Warp · 100 m en avant !",
	"jump_stored": "Saut en réserve", "double_jump": "Double saut en réserve",
	"spell_jump": "Saut libre !", "spell_double_jump": "Double saut · Rappuie en vol !",
	"double_jump_again": "Deuxième impulsion !",
	"magnet": "Aimant en réserve", "super_magnet": "SUPER aimant en réserve",
	"spell_magnet": "Aimant · Bonus aspirés pendant %d s" % roundi(Run.MAGNET_SECONDS),
	"spell_super_magnet": "SUPER aimant · Voie dégagée pendant %d s" % roundi(Run.MAGNET_SECONDS),
	"shock_absorber": "Amortisseur activé",
	"snowflake": "Flocon en réserve",
	"alien": "OVNI en réserve", "balloon": "Ballon en réserve",
	"spell_snowflake": "Chasse-neige · 2 voies sur %d m" % roundi(Run.SNOWPLOW_METRES),
	"spell_alien": "👽 Soucoupe en approche", "spell_balloon": "Ballon · Le bus s’envole",
	"ghost": "Fantôme activé", "bumper": "Bouclier bonus · Pare-choc +1 cœur",
	"bumper_used": "Pare-choc détruit",
	"boss_player_hit": "Hot-dog · −¼ cœur",
	"spider_laser_hit": "Laser · −¼ cœur",
	"spider_blast_hit": "Décharge laser · −½ cœur",
	"snowplow_bank_hit": "Tas de neige · −¼ cœur",
	"surfer_ball_player_hit": "Ballon · −¼ cœur",
	"surfer_ball": "Ballon de plage en réserve",
	"spell_surfer_ball": "Ballon renvoyé",
	"gwen_eagle": "Aigle en réserve",
	"gwen_saw": "Scie circulaire en réserve",
	"spell_gwen_eagle": "Aigle lancé · Tête chercheuse",
	"spell_gwen_saw": "Scie circulaire lancée",
	"bike": "Vélo en réserve", "super_bike": "SUPER vélo en réserve",
	"spell_bike": "Vélo · Impact à %d m sur 2 voies" % roundi(Run.AttackSpell.BIKE_METRES),
	"spell_super_bike": "SUPER vélo · Percée de %d m" % roundi(Run.AttackSpell.SUPER_BIKE_METRES),
	"super_saw": "SUPER scie en réserve", "spell_super_saw": "Deux scies en ricochet !",
	"super_eagle": "SUPER aigle en réserve", "spell_super_eagle": "SUPER aigle · Jusqu’à 3 cibles",
	"mega_eagle": "MÉGA aigle en réserve", "spell_mega_eagle": "MÉGA aigle · Jusqu’à 5 cibles",
	"hen": "Poule en réserve", "spell_hen": "Poule · Attrape l’œuf de Pâques !",
	"super_hen": "SUPER poule en réserve", "spell_super_hen": "SUPER poule · 3 œufs à ramasser !",
	"spell_mega_hen": "MÉGA poule · 20 œufs en 10 s !",
	"spell_ultra_eagle": "ULTRA aigle · 3 chasseurs, 15 cibles",
	"spell_ultra_ram": "ULTRA moutmout · Charge en zigzag !",
	"spell_ultra_moth": "ULTRA sphynx · Trafic hypnotisé",
	"spell_ultra_butterfly": "ULTRA papillon · Les obstacles fondent !",
	"spell_ultra_turtle": "ULTRA tortue · Invincibilité et soins",
	"spell_ultra_cat": "ULTRA chat · Rafale de balles !",
	"spell_ultra_rabbit": "ULTRA lapin · Sauts illimités !",
	"spell_ultra_fennec": "ULTRA fennec · Tempête de sable",
	"spell_ultra_whale": "ULTRA baleine · Vague de 150 m",
	"spell_giga_eagle": "GIGA aigle · Pluie de foudre !",
	"gwen_saw_hit": "Scie circulaire · −½ cœur",
	"gwen_saw_blocked": "Le bras a dévié la scie",
	"michu_jet_hit": "Jet d’eau · −¼ cœur",
	"michu_blast_hit": "Explosion · −½ cœur",
	"michu_stop_hit": "Panneau STOP · −¼ cœur",
	"michu_baton_hit": "Matraque · −¼ cœur",
	"michu_at_limit": "Ralentis pour passer sous la limite",
	"boss_defeated": "Boss vaincu !",
}
const AIRSTYLE_EFFECTS := {
	"spring": "Ressort", "super_spring": "SUPER ressort", "warp": "Warp",
	"shield": "Bouclier", "super_shield": "SUPER bouclier", "bumper": "Pare-choc",
}
const AIRSTYLE_RARITIES := {"C": "Commun", "U": "Peu commun", "R": "Rare"}
const DAMAGE_EVENTS := ["barrier", "pothole", "rockfall", "car_hit", "bus_hit", "truck_hit",
	"boss_player_hit", "spider_laser_hit", "spider_blast_hit", "snowplow_bank_hit", "surfer_ball_player_hit",
	"gwen_saw_hit", "road_hazard_hit",
	"michu_jet_hit", "michu_blast_hit", "michu_stop_hit", "michu_baton_hit"]
const HEART_LOSS := ["", "−¼ cœur", "−½ cœur", "−¾ cœur", "−1 cœur"]


static func airstyle(state: Run) -> String:
	var reward := state.airstyle_reward
	var title: String = SpellShortcuts.TITLES.get(reward, AIRSTYLE_EFFECTS.get(reward, reward))
	var message := "AIRSTYLE ×%d · %s" % [state.airstyle_figures, title]
	if state.airstyle_rarity in AIRSTYLE_RARITIES:
		message += " · " + AIRSTYLE_RARITIES[state.airstyle_rarity]
	return message + " · En attente" if state.airstyle_pending.has(reward) else message


static func describe(state: Run, kind: String, points: int, unlocked := PackedStringArray()) -> String:
	var caption := _label(state, kind)
	if not unlocked.is_empty():
		caption += " · " + " · ".join(unlocked)
	if points != 0 and not caption.is_empty():
		caption += " · %s%d pts" % ["+" if points > 0 else "−", absi(points)]
	return caption


static func _label(state: Run, kind: String) -> String:
	var caption: String = MESSAGES.get(kind, "")
	if kind in Run.EPIC_SPELLS:
		caption = SpellShortcuts.TITLES[kind] + " en réserve"
	elif kind == "car_hit" and (state.rocket_remaining > 0.0 or state.rocket_grace > 0.0):
		caption = "Accrochage · Cœurs protégés"
	elif kind in DAMAGE_EVENTS and state.last_damage_to_bumper > 0.0:
		caption = caption.get_slice(" · ", 0) + " · Pare-choc touché"
		var damage := roundi(state.last_damage_to_hearts * 4.0)
		if damage > 0:
			caption += " · " + HEART_LOSS[damage]
	elif kind == "road_hazard_hit":
		caption += " · " + HEART_LOSS[roundi(state.last_damage_to_hearts * 4.0)]
	elif kind == "michu_announced":
		caption = "%d infractions · Contrôle au tour %d" % [Run.MICHU_INFRACTIONS, state.michu_lap]
	elif kind == "lap":
		caption = "%s · %s" % [Biomes.NAMES[state.biome], state.period]
		if state.endless and state.lap % Run.Toll.LAP_INTERVAL == 0:
			caption = "Péage · Choisis ta difficulté"
		elif state.lap == Run.Toll.LAP_INTERVAL:
			caption = "Péage · 100 % à droite en finale"
		elif state.lap == Run.ALIEN_BOSS_LAP:
			caption = "Dernier duel · %d %%" % state.difficulty_percent
	elif kind == "stop_departed":
		var passengers := state.passengers.aboard.size()
		caption = "1 voyageur à bord" if passengers == 1 else "%d voyageurs à bord" % passengers
	elif kind == "jump" and state.can_spin:
		caption = "Grand saut !"
	return caption
