extends RefCounted
## Chaque fiche est indexée par l’identifiant du sort utilisé en course.
const Rules := preload("res://arcade/run/rules.gd")
const Unlocks := preload("res://arcade/power_unlocks.gd")
const TIERS := ["C", "U", "R", "EPIC"]
const TITLES := ["Commun", "Peu commun", "Rare", "Épique"]
const BOSS := {
	"nyc_taxi": "le taxi", "snowplow": "le chasse-neige", "alien": "l’Alien",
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
	"jump": ["Saut", "Décolle depuis la route ou prolonge ton saut après un tremplin.",
		{"Impulsion": "1"}],
	"balloon": ["Ballon rouge", "Envole-toi au-dessus du trafic.",
		{"Durée du vol": "4 s"}],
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
	"snowflake": ["Flocon", "Lance un chasse-neige droit devant toi pour dégager la route.",
		{"Portée": "80 m", "Largeur": "2 voies"}],
	"alien": ["OVNI", "Rejoins la fin du tour en soucoupe volante, hors combat.",
		{"Destination": "Fin du tour"}],
	"rocket": ["Fusée", "Propulse les deux bus. Après la poussée, la protection se prolonge sauf contre les bus et les camions.",
		{"Distance": "400 m", "Protection après poussée": "2 s"}],
	"ultra_ram": ["ULTRA moutmout", "Un troupeau traverse la route en diagonale et balaie deux voies.",
		{"Durée": "4 s", "Largeur": "2 voies"}],
	"ultra_rabbit": ["ULTRA lapin", "Rebondis même en vol. Appuie sur Frein et Lancer un sort pour sauter sans utiliser le pouvoir en réserve.",
		{"Durée": "10 s", "Ressort": "Inclus"}],
	"ultra_fennec": ["ULTRA fennec", "Un cyclone de sable emporte les obstacles et les véhicules à proximité du bus.",
		{"Durée": "5 s", "Largeur": "2,5 voies", "Portée": "10 m"}],
}


static func group(tier: int) -> Array:
	return Rules.AIRSTYLE_REWARDS[TIERS[tier]]


static func requirement(kind: String) -> String:
	for id: String in Unlocks.AFTER_BOSS:
		if kind in Unlocks.AFTER_BOSS[id].kinds:
			return "Bats %s pour débloquer ce pouvoir." % BOSS[id]
	if kind in Rules.ULTRA_SPELLS:
		return "Bats les %d boss en une course et termine à %d %% de difficulté ou plus." % [
			Unlocks.Career.BOSSES.size(), Unlocks.ULTRA_DIFFICULTY]
	return ""
