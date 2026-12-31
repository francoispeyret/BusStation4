extends RefCounted
## Feuille de montage du teaser de lancement. Un temps à 90 BPM dure 40 images.
## « start » et « end » sont en mètres (distance au géant pour les plans giant).
## Caméra initiale et finale : azimut, rayon, hauteur, hauteur visée, champ,
## roulis, visée avant, visée latérale, inclinaison. Angles en degrés.
## Courbes : [temps normalisé, valeur, pente facultative].

const FPS := 60
const FRAMES := 3262
const SHOTS := [
	# Le premier arrêt, puis les trois notes de la levée.
	{"at": 0, "id": "abribus", "mode": "village", "biome": "village", "bus": "alpin", "start": 886, "end": 910, "light": 6},
	{"at": 163, "id": "salut", "mode": "village", "biome": "village", "bus": "alpin", "start": 910, "end": 936, "light": 8},
	{"at": 323, "id": "arrivee", "mode": "village", "biome": "village", "bus": "alpin", "start": 936, "end": 961.835341, "light": 10},
	{"at": 483, "id": "embarquement", "mode": "village", "biome": "village", "bus": "alpin", "start": 961.835341, "end": 961.835341, "light": 12},
	{"at": 633, "id": "phares", "biome": "village", "start": 961.835341, "end": 966, "light": 14,
		"lane": [[0, -1.85], [1, -1.57]], "tempo": [[0, 961.835341, 0], [1, 966, 10]],
		"camera": [[149, 4.5, 0.73, 0.92, 40, -5, 2.0, 0.57, 0], [177, 5.25, 0.90, 1.4, 45, 0, 1.6, 0, 0]]},

	# Entrée de la basse. Deux prises de jeu continues, une par phrase.
	{"at": 683, "id": "slalom", "mode": "play", "bus": "alpin", "biome": "village"},
	{"at": 1003, "id": "airstyle", "mode": "play", "bus": "dragster", "biome": "snow"},

	# Roue du Dragster sur le break, puis départ de la fusée.
	{"at": 1283, "id": "turbo", "bus": "dragster", "biome": "desert", "start": 315, "end": 345, "light": 104,
		"camera": [[224, 11, 3.2, 1.65, 47, 2, 0, 0, 0], [266, 10, 2.4, 1.57, 48, 3, 0, 0, 0]]},
	{"at": 1322, "id": "roue", "bus": "dragster", "biome": "desert", "start": 345, "end": 350, "light": 105,
		"camera": [[251, 4, 1.02, 0.91, 40, 4, 2.1, 0, 0], [239, 3.8, 0.46, 0.51, 35, -1, 2.05, 0, 0]],
		"tempo": [[0, 345, 12], [1, 350, 2]]},
	{"at": 1362, "id": "boost", "bus": "dragster", "biome": "desert", "start": 350, "end": 519, "light": 105,
		"ease": 0.67, "rocket": true,
		"camera": [[310, 11, 2.1, 2.4, 66, 6, 0, 0, 0], [364, 16, 6.1, 1.51, 67, -5, 0, 0, 10]],
		"props": [["cone", -1, 389], ["barrier", 1, 441]],
		"vehicles": [["car", 1, 59, 12], ["work_van", -1, 123, 14], ["car", 1, 182, -8]]},
	{"at": 1522, "id": "fennec", "mode": "giant", "bus": "dragster", "start": 75, "end": 8, "light": 165,
		"ramp": 0.35, "f0": 1, "f1": 0.68, "roll0": 3, "roll1": -3, "pitch1": 3, "yaw1": 6},
	{"at": 1603, "id": "stag", "mode": "giant", "start": 66, "end": 8, "light": 28, "ramp": 0.4, "f0": 1.03,
		"f1": 0.78, "roll0": 4, "roll1": -3, "pitch1": 4, "yaw1": 8},
	{"at": 1682, "id": "taxi", "mode": "boss"},
	{"at": 1802, "id": "spider", "mode": "boss"},
	{"at": 1897, "id": "pilote", "biome": "mesa", "start": 659, "end": 686, "light": 193},

	# Dernière course, combats et saut en raccord sur le pont.
	{"at": 1963, "id": "pointe", "mode": "play", "bus": "neon", "biome": "city"},
	{"at": 2123, "id": "alien", "mode": "boss"},
	{"at": 2203, "id": "michu", "mode": "boss"},
	{"at": 2283, "id": "flamme", "biome": "city", "start": 230, "end": 265, "light": 215, "rocket": true,
		"camera": [[-36, 8.55, 3.42, 3.02, 52, 5, -3.3, 0, 0], [-17, 11, 3.36, 2.96, 50, -4, -1.45, 0, 0]]},
	{"at": 2322, "id": "fusee", "biome": "city", "start": 265, "end": 339, "light": 215, "rocket": true,
		"camera": [[-13, 12, 3, 2.6, 55, -4, 0, 0, 0], [7, 15, 7, 1.58, 64, 5, 0, 0, 12]],
		"vehicles": [["bus", 1, 41, 12], ["car", -1, 74, -12]]},
	{"at": 2378, "id": "ocean", "biome": "bridge", "start": 344, "end": 417, "light": 181, "rocket": true,
		"camera": [[26, 12, 14, 1.5, 61, 8, 0, 0, 11], [-2, 14, 6, 1.5, 57, -4, 0, 0, 8]],
		"vehicles": [["car", -1, 34, 11], ["bus", 1, 50, 13]]},
	{"at": 2443, "id": "decollage", "biome": "bridge", "start": 417, "end": 467, "light": 182, "rocket": true,
		"camera": [[-2, 14, 6, 1.5, 57, -4, 0, 0, 8], [-9, 12, 3.6, 2.2, 57, 4, 0, 0, 3]], "jump": [463, 551, 6, ""],
		"props": [["ramp", 0, 463]]},
	{"at": 2483, "id": "envol", "biome": "bridge", "start": 467, "end": 493, "light": 182.56, "rate": 0.48,
		"lift": 0.86, "rocket": true,
		"camera": [[-52, 8.2, 1.28, 1.6, 67, 4, 0, 0, 0], [-114, 8.4, -0.92, 1.8, 68, -6, 0, 0, 0]],
		"jump": [463, 551, 6, ""],
		"tempo": [[0, 467, 44], [1, 493, 18]]},

	# Le dernier coup de basse laisse place à la baleine. Reprise au piano.
	{"at": 2572, "id": "whale", "mode": "giant", "start": 134, "end": -28, "light": 182, "clock": 0.43,
		"tempo": [[0, 134, -315], [0.205, 84, -136], [0.485, 62, -38], [0.69, 52, -63], [0.855, 17, -322], [1, -28, -255]],
		"motion": [[0, 4.7, 11], [0.205, 7.1, 3], [0.485, 7.68, 1], [0.69, 8.05, 2], [1, 10.3, 9]]},
	{"at": 2952, "id": "logo"},
]
