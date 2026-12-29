extends RefCounted
## Chaque fiche est indexée par l’identifiant du sort utilisé en course.
const Rules := preload("res://arcade/run/rules.gd")
const Unlocks := preload("res://arcade/power_unlocks.gd")
const TIERS := ["C", "U", "R", "EPIC"]
const TITLES := ["Commun", "Peu commun", "Rare", "Épique"]
const BOSS := {
	"nyc_taxi": "le taxi", "snowplow": "le chasse-neige", "alien": "l’Alien",
	"jackie_tuning": "le gang de Jackie", "surfer": "Brice", "gwen": "Gwen",
}
const CARDS := {
	"spring": ["Ressort", "Décolle plus haut et plus longtemps.",
		{"Vitesse de référence": "70 km/h", "Hauteur": "6,7 m", "Durée": "2,45 s"}],
	"shield": ["Bouclier", "Le bouclier encaisse le prochain choc à ta place.",
		{"Choc absorbé": "1"}],
	"bumper": ["Pare-choc", "Ajoute un cœur de protection à ta barre de vie.",
		{"Cœur bonus": "1"}],
	"gwen_eagle": ["Aigle", "Poursuit une cible sur la route.",
		{"Cible": "1"}],
	"bike": ["Vélo", "Projette un vélo sur la route devant toi.",
		{"Portée": "50 m", "Largeur": "2 voies"}],
	"surfer_ball": ["Ballon de plage", "Détruit les obstacles et les voitures en rebondissant.",
		{"Rebonds": "3", "Largeur": "1 voie"}],
	"jump": ["Saut", "Décolle depuis la route ou prolonge ton saut après un tremplin.",
		{"Impulsion": "1"}],
	"balloon": ["Ballon rouge", "Envole-toi au-dessus du trafic.",
		{"Durée du vol": "4 s"}],
	"warp": ["Warp", "Avance sur la même voie. En coop, les deux bus se téléportent ensemble.",
		{"Distance": "100 m", "Points de distance": "0"}],
	"super_spring": ["SUPER ressort", "Enchaîne trois sauts renforcés. Relance en vol pour atteindre neuf mètres de haut.",
		{"Sauts": "3", "Hauteur en relance": "9 m"}],
	"double_jump": ["Double saut", "Saute deux fois. Relance en vol ou garde la seconde impulsion pour plus tard.",
		{"Impulsions": "2"}],
	"gwen_saw": ["Scie", "La lame rebondit sur les bords de la chaussée.",
		{"Lame": "1"}],
	"magnet": ["Aimant", "Attire les bonus autour de ton bus. En coop, les pilotes les reçoivent à tour de rôle.",
		{"Durée": "3 s", "Diamètre": "5 voies"}],
	"super_bike": ["SUPER vélo", "Le vélo balaie une voie en épargnant les bonus et les pare-chocs.",
		{"Distance": "100 m", "Largeur": "1 voie"}],
	"super_eagle": ["SUPER aigle", "L’aigle bleu poursuit et détruit jusqu’à trois cibles à la suite.",
		{"Cibles maximum": "3"}],
	"hen": ["Poule", "L’œuf de Pâques détruit l’obstacle le plus proche du point visé. Roule sur l’œuf pour gagner un pouvoir.",
		{"Portée": "30 m", "Pouvoir rare": "95 %", "Pouvoir épique": "5 %"}],
	"super_shield": ["SUPER bouclier", "Le bouclier doré absorbe les trois prochains chocs à ta place.",
		{"Chocs absorbés": "3"}],
	"snowflake": ["Flocon", "Lance un chasse-neige droit devant toi pour dégager la route.",
		{"Portée": "80 m", "Largeur": "2 voies"}],
	"alien": ["OVNI", "Rejoins la fin du tour en soucoupe volante, hors combat.",
		{"Destination": "Fin du tour"}],
	"super_magnet": ["SUPER aimant", "Attire les bonus et dégage les obstacles et les véhicules autour du bus.",
		{"Durée": "3 s", "Diamètre": "5 voies"}],
	"super_saw": ["SUPER scie", "Projette deux scies en diagonale, une de chaque côté du bus.",
		{"Lames": "2", "Angle": "45°"}],
	"rocket": ["Fusée", "Propulse les deux bus. Après la poussée, la protection se prolonge sauf contre les bus et les camions.",
		{"Distance": "400 m", "Protection après poussée": "2 s"}],
	"mega_eagle": ["MÉGA aigle", "L’aigle de feu poursuit jusqu’à cinq cibles à la suite.",
		{"Cibles maximum": "5"}],
	"super_hen": ["SUPER poule", "Trois œufs de Pâques détruisent les obstacles près du point visé à 30 m. Chaque œuf ramassé donne un pouvoir.",
		{"Œufs": "3", "Pouvoir rare": "95 %", "Pouvoir épique": "5 %"}],
	"mega_hen": ["MÉGA poule", "La poule survole la route et lance ses œufs au hasard à 30 m. Ils détruisent les obstacles touchés. Ramasse-les pour gagner des pouvoirs.",
		{"Œufs": "20 en 10 s", "Pouvoir rare": "75 %", "Pouvoir épique": "25 %"}],
	"ultra_eagle": ["ULTRA aigle", "Trois aigles se répartissent les cibles sur la route. Chacun peut en détruire cinq.",
		{"Aigles": "3", "Cibles par aigle": "5"}],
	"ultra_ram": ["ULTRA moutmout", "Un troupeau traverse la route en diagonale et balaie deux voies.",
		{"Durée": "4 s", "Largeur": "2 voies"}],
	"ultra_moth": ["ULTRA sphynx", "Le papillon de nuit émet des ondes qui repoussent les véhicules en circulation.",
		{"Durée": "10 s", "Puissance": "5"}],
	"ultra_butterfly": ["ULTRA papillon", "Les paillettes du papillon de jour font fondre les obstacles dans la chaussée.",
		{"Durée": "10 s", "Puissance": "5"}],
	"ultra_turtle": ["ULTRA tortue", "Une carapace protège les deux bus et rend de la vie à chaque pilote.",
		{"Durée": "6 s", "Soins": "¼ de cœur par 0,5 s"}],
	"ultra_cat": ["ULTRA chat", "Le chat lance des balles sur les obstacles et les véhicules depuis le bord de la route.",
		{"Durée": "6 s", "Puissance": "5"}],
	"ultra_rabbit": ["ULTRA lapin", "Rebondis même en vol. Appuie sur Frein et Lancer un sort pour sauter sans utiliser le pouvoir en réserve.",
		{"Durée": "10 s", "Ressort": "Inclus"}],
	"ultra_fennec": ["ULTRA fennec", "Un cyclone de sable emporte les obstacles et les véhicules à proximité du bus.",
		{"Durée": "5 s", "Largeur": "2,5 voies", "Portée": "10 m"}],
	"ultra_whale": ["ULTRA baleine", "La baleine remplace les obstacles par des flaques et laisse les bonus et les tremplins en place.",
		{"Distance": "150 m", "Puissance": "5"}],
	"giga_eagle": ["GIGA aigle", "Un griffon géant porte un nain qui abat son marteau et foudroie les ennemis.",
		{"Durée": "5 s", "Puissance": "10"}],
}


static func group(tier: int) -> Array:
	return Rules.AIRSTYLE_REWARDS[TIERS[tier]]


static func requirement(kind: String) -> String:
	for id: String in Unlocks.AFTER_BOSS:
		if kind in Unlocks.AFTER_BOSS[id].kinds:
			return "Bats %s pour débloquer ce pouvoir." % BOSS[id]
	for threshold: int in Unlocks.AFTER_FINISH:
		if kind in Unlocks.AFTER_FINISH[threshold]:
			return "Bats les %d boss dans une même course et termine avec une difficulté de plus de %d %%." % [
				Unlocks.Career.BOSSES.size(), threshold]
	return ""
