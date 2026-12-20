extends RefCounted
## Chaque chaîne se lit de l’entrée à la sortie, de gauche à droite dans une rangée.
## - passage, + bonus sur le passage, ^ tremplin, = radar (ces deux derniers seuls
## sur la rangée). Un passage par bus. Les points sont des cases de réserve.
## X obstacle variable, # barrière, o cône, ~ eau, * éboulis, s cône sur le bas-côté.

const PATH := "-+^="
const HISTORY := 5
const FIXED := {"#": "barrier", "o": "cone", "~": "oil", "*": "rockfall"}
const CONE_OFFSET := 4.6
const MIN_TURN_METRES := 26.0
const MIN_BREAK_METRES := 44.0

const CATALOG := [
	# 01–05 · Repères
	{"name": "Allée centrale", "rank": 1, "solo": "o-. .+. .-X", "coop": "o-.-. .+.+. .-.-X"},
	{"name": "Bord de piste", "rank": 1, "solo": "s.+ X.- ..^", "coop": "s.-.+ X.-.- ..-.^"},
	{"name": "Îlot", "rank": 1, "solo": "+.. -X. +o.", "coop": ".+.+. .-X-. .+o+."},
	{"name": "Deux balises", "rank": 1, "solo": ".^. o-o .+.", "coop": ".^.-. o-.-o .+.+."},
	{"name": "Ligne blanche", "rank": 1, "solo": ".=. X.- o.+", "coop": ".=.-. X.-.- o.+.+"},
	# 06–10 · Diagonales
	{"name": "Écharpe", "rank": 2, "solo": "o.+ .X- .+*", "coop": "o+..- .-X.- .+.-*"},
	{"name": "Marche après marche", "rank": 2, "solo": "+.X o+. .o+", "coop": "+.-.X o+.-. .o+.+"},
	{"name": "Cascade", "rank": 2, "solo": "o.- .o+ .-o +..", "coop": "o.-.- .o-.+ .-o-. +.+o. -.-.o"},
	{"name": "Rampe oblique", "rank": 3, "solo": "^.. +~. #-. .X+", "coop": "^.-.. +~-.. #-.-. .X+.+"},
	{"name": "Échelle", "rank": 3, "solo": "X.- o+# -X. +.*", "coop": "X.-.- o+#+# -X.-. +.+.*"},
	# 11–15 · Murs
	{"name": "Chas de l’aiguille", "rank": 1, "solo": ".+. #-# .^.", "coop": ".+.+. #-#-# .-.^."},
	{"name": "Porte latérale", "rank": 2, "solo": ".-o +## -.X", "coop": ".-.-o +#+## -.-.X"},
	{"name": "Double verrou", "rank": 2, "solo": "#-# .+. X-# .=.", "coop": "#-#-# .+.+. X-#-# .-.=."},
	{"name": "Porte coulissante", "rank": 3, "solo": "+o. -## #+# .-X", "coop": "+.o-. -##-# #+#+# .-.-X"},
	{"name": "Trois serrures", "rank": 4, "solo": "+## #-# ##+ ..^", "coop": "+#-## #-#-# ##-#+ ..-.^"},
	# 16–20 · Entonnoirs
	{"name": "Convergence", "rank": 1, "solo": "+.X .+o o-o", "coop": "+.X.+ .+.+o o-o-o"},
	{"name": "Éventail", "rank": 2, "solo": "#-# X+. ..+", "coop": "#-#-# X+.+. +...+"},
	{"name": "Sablier", "rank": 2, "solo": "-.X o+o .X- ..+", "coop": "-.X.- o+o+o -.X.- +...+"},
	{"name": "Col étroit", "rank": 3, "solo": "X.- .+~ #-# -.X", "coop": "X.-.- .+~+. #-#-# -.X.-"},
	{"name": "Nœud papillon", "rank": 4, "solo": "+X. #+# .X- o+o +.X", "coop": "+.X.+ #+#+# -.X.- o+o+o +.X.+"},
	# 21–25 · Slaloms
	{"name": "Contretemps", "rank": 2, "solo": "X.+ .-o .X+ .^.", "coop": "X.+.- .-.-o .X+.- .^.-."},
	{"name": "Virage en S", "rank": 3, "solo": "X.+ o-# +.X #+.", "coop": "X.-.+ o-.-# +.-.X #+.-."},
	{"name": "Crochet", "rank": 2, "solo": ".+. Xo- o+. .-X", "coop": ".+.+. Xo-#- o+.+. .-.-X"},
	{"name": "Chicane serrée", "rank": 4, "solo": "X+# -#o #+# o#- #+X", "coop": "X+#+# -#o-# #+#+# #-o#- #+#+X"},
	{"name": "Lacet double", "rank": 4, "solo": "##+ ~-# +## #-~ ##+", "coop": "##+#+ ~-#-# +#+## #-#-~ ##+#+"},
	# 26–30 · Bifurcations
	{"name": "Fourche", "rank": 1, "solo": ".^. +X. -.o", "coop": ".^.-. +.X.+ -..o-"},
	{"name": "Quais jumeaux", "rank": 1, "solo": "-o. +#. -X. ^..", "coop": "-.o.- +.#.+ -.X.- ^...-"},
	{"name": "Détour", "rank": 2, "solo": ".=. +X. -~. .+.", "coop": ".=.-. +.X.+ -.~.- .+.+."},
	{"name": "Aiguillage", "rank": 3, "solo": "o+. -#X .+. X#-", "coop": "o+.+. -#X#- .+.+. X#--#"},
	{"name": "Deux arches", "rank": 3, "solo": "-#o +.X o+o .#-", "coop": "-###- +.X.+ o+o+o #-#-#"},
	# 31–35 · Tremplins
	{"name": "Piste d’envol", "rank": 1, "solo": "X.+ ..^ X.-", "coop": "X.+.+ ..-.^ X.-.-"},
	{"name": "Saut de puce", "rank": 1, "solo": ".^. X-o .+.", "coop": ".^.-. X-.-o .+.+."},
	{"name": "Appel du large", "rank": 2, "solo": "o+. ..^ X.- .+.", "coop": "o+.+. ^...- -.X.- .+.+."},
	{"name": "Double détente", "rank": 3, "solo": "^.. -.* .+. .^. #-X", "coop": "^.-.. -.-.* .+.+. .-.^. #-#-X"},
	{"name": "Sortie de tunnel", "rank": 3, "solo": ".=. o-# ##+ ..^", "coop": ".-.=. o-#-# ##+#+ ..-.^"},
	# 36–40 · Contrôles
	{"name": "Portique", "rank": 1, "solo": "X.- ..= ..+", "coop": "X.-.- ..=.- ..+.+"},
	{"name": "Ralentisseur", "rank": 2, "solo": "o+o .=. -X. ^..", "coop": "o+o+o .=.-. -.X.- -...^"},
	{"name": "Déviation", "rank": 2, "solo": "=.. -.* o+X .^.", "coop": "=.-.. -.-.* o+o+X .^.-."},
	{"name": "Contrôle en sortie", "rank": 3, "solo": "X.+ .-~ +## =..", "coop": "X.+.+ .-~-# +#+## =.-.."},
	{"name": "Radar en épingle", "rank": 4, "solo": "o+# ##- ..= #+# -##", "coop": "o+#+# ##-#- ..-.= #+#+# -#-##"},
	# 41–45 · Flaques et rochers
	{"name": "Gué", "rank": 1, "solo": "~.+ ~.- ..^", "coop": "~.+.+ ~.-.- ..^.-"},
	{"name": "Pas japonais", "rank": 2, "solo": "X.+ ~-. +.* .^.", "coop": "X.+.+ ~-.-. +.+.* .-.^."},
	{"name": "Rive sèche", "rank": 2, "solo": "s+. -~~ +.X ^..", "coop": "s+.+. -~-~~ +.+.X ^.-.."},
	{"name": "Torrent", "rank": 3, "solo": "~+* X~- ~+~ -.X", "coop": "~+*+~ X~-~- ~+~+~ -.X.-"},
	{"name": "Pierrier", "rank": 4, "solo": "-** o+* X*- #+X +..", "coop": "-*-** o+*+* X*-*- #+*+X +.+.."},
	# 46–50 · Enchaînements
	{"name": "Épingle", "rank": 3, "solo": ".^. o+# -#X o+~ .X-", "coop": ".^.-. o+#+# -#X-# o+~+~ .X-.-"},
	{"name": "Ciseaux", "rank": 4, "solo": "X#- #+# -~X #+# .^.", "coop": "-#X#- #+#+# -#~#- #+#+# .-.^."},
	{"name": "Grand huit", "rank": 4, "solo": "-## X+# ##- #+~ -#o ^..", "coop": "-#-## X+#+# ##-#- #+#+~ -#-oo ^.-.."},
	{"name": "Passage en force", "rank": 4, "solo": ".=. *+# -## -X# #+# ##-", "coop": ".=.-. *+#+# #--## -#-X# #+#+# ##-#-"},
	{"name": "Bouquet final", "rank": 4, "solo": "+.* #-# X#+ #-~ -## .^.", "coop": "+.+.* #-#-# X#+#+ #-#-~ -#-## .^.-."},
]


# Un poids par motif du rang, du plus facile au plus technique.
static func weights(percent: int) -> Array:
	if percent < 15:
		return [6, 3, 0, 0]
	if percent < 30:
		return [3, 5, 2, 0]
	if percent < 60:
		return [2, 4, 5, 2]
	if percent < 100:
		return [1, 2, 5, 5]
	if percent < 200:
		return [1, 1, 3, 9]
	return [1, 1, 3, 18]


static func pick(rng: RandomNumberGenerator, percent: int, recent: PackedInt32Array) -> int:
	var by_rank := weights(percent)
	var total := 0
	for index in CATALOG.size():
		if index not in recent:
			total += by_rank[CATALOG[index].rank - 1]
	var roll := rng.randi_range(1, total)
	for index in CATALOG.size():
		if index not in recent:
			roll -= by_rank[CATALOG[index].rank - 1]
			if roll <= 0:
				return index
	return 0


static func rows(index: int, coop: bool, mirror: bool) -> PackedStringArray:
	var pattern: Dictionary = CATALOG[index]
	var result: PackedStringArray = (pattern.coop if coop else pattern.solo).split(" ")
	if mirror:
		for i in result.size():
			result[i] = result[i].reverse()
	return result


static func path(row: String) -> PackedInt32Array:
	var openings := PackedInt32Array()
	for i in row.length():
		if row[i] in PATH:
			openings.append(i)
	return openings


# Garder une cadence régulière dans le motif et du temps pour changer de voie,
# y compris si un seul des deux bus doit se décaler.
static func offsets(layout: PackedStringArray, gap: float) -> PackedFloat64Array:
	var metres := PackedFloat64Array([0.0])
	for i in range(1, layout.size()):
		var turn := path(layout[i]) != path(layout[i - 1])
		var spacing := maxf(MIN_TURN_METRES, gap * 1.55) if turn else maxf(14.0, gap * 1.25)
		metres.append(metres[i - 1] + spacing)
	return metres


# Aux difficultés extrêmes, allonger les obstacles dans leur propre voie plutôt
# que de rapprocher encore deux changements de direction. Un tirage par motif.
static func cone_rows(rng: RandomNumberGenerator, percent: int) -> int:
	if percent <= 100:
		return 0
	return mini(2, floori((percent - 100) / 125.0 + rng.randf()))
