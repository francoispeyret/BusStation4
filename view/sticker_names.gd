extends RefCounted
## Catalogue produit par tools/fleet/stickers.py.
const NAMES := {
	"lagon": ["Origine", "Cocotiers", "Régate", "Longboards", "Poisson-clown", "Tourteau", "Corail", "Tortue verte", "Dauphin", "Perle"],
	"ecolier": ["Origine", "Crayons", "Origami", "Bibliothèque", "Géométrie", "Récréation", "Chimie", "Au tableau", "Décollage", "Solfège"],
	"nocturne": ["Origine", "Minuit", "Croissant", "Comète", "Chouette", "Saturne", "Grande Ourse", "Observatoire", "Noctule", "Rêverie"],
	"imperiale": ["Origine", "Couronnement", "Tower Bridge", "Big Ben", "Union", "Thé royal", "La garde", "Rose Tudor", "Bruine", "Corgi"],
	"belvedere": ["Origine", "Haute route", "Jumelles", "Téléphérique", "Cascade", "Objectif", "Aigle royal", "Aube", "Refuge", "Boussole"],
	"lilas": ["Origine", "Lilas", "Papillon", "Butinage", "Tulipes", "Art déco", "Carillon", "Chat fleuri", "Réverbères", "Libellule"],
	"bivouac": ["Origine", "Sous la tente", "Feu de camp", "Gourde", "Canoë", "Grizzli", "Lanterne", "Randonnée", "Grand canyon", "Bûcheron"],
	"solaire": ["Origine", "Photopiles", "Hélios", "Éoliennes", "Courant vert", "Jeune pousse", "Pleine charge", "Tournesols", "Satellite", "Planète"],
	"mistral": ["Origine", "Phare", "Goélands", "Voiles latines", "Lavande", "Olivier", "Cerf-volant", "Vieux moulin", "Ancre", "Ballons"],
	"bloc": ["Origine", "Cubes", "Bouteur", "Grue", "Chantier", "Poutrelles", "Bétonnière", "Maçonnerie", "Balises", "Pelleteuse"],
	"mue": ["Origine", "Chenille", "Couleuvre", "Écailles", "Chrysalides", "Paon", "Gecko", "Plumes", "Mille-pattes", "Sphinx"],
	"dragon": ["Origine", "Vouivre", "Brasier", "Fête des lanternes", "Forteresse", "Œuf de lave", "Excalibur", "Torii", "Trésor", "Ailes de feu"],
	"licorne": ["Origine", "Crinière", "Arc pastel", "Confiserie", "Féerie", "Cœur ailé", "Nuage rose", "Cristaux", "Forêt enchantée", "Carrosse"],
	"neon": ["Origine", "Cassette", "Vinyle", "Casque", "Stéréo", "Clavier", "Disco", "Synthwave", "Égaliseur", "Lunettes"],
	"dragster": ["Origine", "Damier", "Numéro 07", "Plein gaz", "Pistons", "Roue ailée", "Turbo", "Voltage", "Champion", "Grand Prix"],
	"militaire": ["Origine", "Camouflage", "Escadrille", "Parachutage", "Ravitaillement", "Radar", "Galons", "Voltige", "Insigne", "Chasseurs alpins"],
	"crs": ["Origine", "Protection", "Gyrophares", "Mégaphone", "Barrage", "Radio", "Brigade canine", "Képi", "Cocarde", "Patrouille"],
	"pompier": ["Origine", "Feu sacré", "Borne", "Grande échelle", "Casque de feu", "Extincteur", "Lance à eau", "Dalmatien", "Bombardier d’eau", "Caserne"],
}
