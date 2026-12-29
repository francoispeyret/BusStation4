extends RefCounted
## Chaque chaîne se lit de l’entrée à la sortie, de gauche à droite dans une rangée.
## - passage, + bonus sur le passage, ^ tremplin, = radar (ces deux derniers seuls
## sur la chaussée, accotements possibles). J et H réservent un saut et un ballon.
## S propose un ressort disponible. R contrôle une seule voie entre les obstacles.
## Une rangée sans passage est un barrage fixe, accotements compris.
## Les points sont des cases de réserve.
## X obstacle variable, F objet du paysage, A animal local ou carton.
## V croisement, v dépassement. La case désigne le point de rencontre visé.
## Sur les bords, les minuscules de SHOULDER occupent uniquement l’accotement.

const PATH := "-+^=JHSR"
const SUPPLIES := {"J": "jump", "H": "balloon"}
const SUPPLY_WARNING_METRES := 55.0
const SUPPLY_LEAD_METRES := 52.0
const CONVOY_RANK := 8
const CONVOY_BREAK := 3
const HISTORY := 8
const FIXED := {
	"#": "barrier", "o": "cone", "~": "oil", "*": "rockfall", "p": "pothole",
	"c": "delivery_box", "P": "broken_car", "B": "broken_bus",
}
const SHOULDER := {"s": "cone", "b": "barrier", "d": "delivery_box", "r": "rockfall", "w": "oil"}
const CONE_OFFSET := 4.6
const MIN_TURN_METRES := 26.0
const MIN_BREAK_METRES := 44.0
const JUMP_TARGET_METRES := 10.0
const SHORT_JUMP := {"solo": "+#X b^r", "coop": "+#+#X b^.-r"}

const CATALOG := [
	# 01–05 · Repères
	{"name": "Allée centrale", "rank": 1, "solo": "s+d o-c c+o -cs c-o d+s", "coop": "s+.+d o-c-o c+o+c -.c.- c-o-c d+.+s"},
	{"name": "Bord de piste", "rank": 1, "solo": "s+o +cs o+d dc- s.+ d.^", "coop": "s+o+s +.c+d o+.+d dc-o- s.-.+ d.-.^"},
	{"name": "Îlot", "rank": 1, "solo": "d+s +co -A. +co o+s", "coop": "d+.+s +.c.+ -.A.- +.c.+ o+.+s"},
	{"name": "Deux balises", "rank": 1, "solo": "o+o s^s c-o .+. -co", "coop": "o+o+o s^.-s c-.-o .+.+. +co+."},
	{"name": "Ligne blanche", "rank": 2, "solo": "d+s s=s X.- o.+ P-# +.c", "coop": "d+.+s s=.-s X.-.- o.+.+ P-#-# +.c.+"},
	# 06–10 · Diagonales
	{"name": "Écharpe", "rank": 2, "solo": "o.+ .^. .X- .+* +.F -oc d+o", "coop": "o+..- .^.-. .-X.- .+.-* +.F.+ -.o.- d+o+o"},
	{"name": "Marche après marche", "rank": 2, "solo": "+.X o+. .o+ s^. F.- c+o -cp", "coop": "+.-.X o+.-. .o+.+ s^.-. F.-.- c+o+o -cp-."},
	{"name": "Cascade", "rank": 2, "solo": "o.- .o+ .-o +.F -c. o+d", "coop": "o.-.- .o-.+ .-o-. +.+o. -.-.o o+o+d"},
	{"name": "Rampe oblique", "rank": 3, "solo": "^.s +~. #-. .X+ F.- o+P -.c", "coop": "^.-.s +~-.. #-.-. .X+.+ F.-.- o+#+P -.-.c"},
	{"name": "Échelle", "rank": 3, "solo": "s.^ X.- o+# -X. +.* #-p P+. s-V", "coop": "s.-.^ X.-.- o+#+# -X.-. +.+.* #-p-# P+.+. s-.-V"},
	# 11–15 · Murs
	{"name": "Chas de l’aiguille", "rank": 2, "solo": "o+o #-# c+X #-. .^s", "coop": "o+o+o #-#-# c+o+X #-.-. .-.^s"},
	{"name": "Porte latérale", "rank": 2, "solo": "o-v +o. +## -.X +.F o+# .^s", "coop": "o-.-v +.o-. +#+## -.-.X +.+.F o+#+# .^.-s"},
	{"name": "Double verrou", "rank": 3, "solo": "#-# .+. ^.s X-# .=. #+P -X# +.c", "coop": "#-#-# .+.+. ^..-s X-#-# .-.=. #+#+P -#-X# +.+.c"},
	{"name": "Porte coulissante", "rank": 4, "solo": "+o. -## #+# ^.b .-X ##+ P-# +## -c.", "coop": "+.o-. -##-# #+#+# ^..-b .-.-X ##+#+ P-#-# +#+## -c-.s"},
	{"name": "Trois serrures", "rank": 4, "solo": "+## #-# ##+ ..^ F.- p+# -#B +.o", "coop": "+#-## #-#-# ##-#+ ..-.^ F.-.- p+#+# -#-#B +.+.o"},
	# 16–20 · Entonnoirs
	{"name": "Convergence", "rank": 1, "solo": "+.c .+o o-o c+c -od d+o", "coop": "+.c.+ .+.+o o-o-o c+c+c -.o.- d+o+o"},
	{"name": "Éventail", "rank": 2, "solo": "s+d #-# X+. ..+ co- .+X", "coop": "s+.+d #-#-# X+.+. +...+ -co.- .+.+X"},
	{"name": "Sablier", "rank": 3, "solo": "-.X o+o .X- ..+ #-# +~c .^s -.F", "coop": "-.X.- o+o+o -.X.- +...+ #-#-# +.~.+ .^.-s -.F.-"},
	{"name": "Col étroit", "rank": 3, "solo": "X.- .+~ #-# -.X +p. F+# s^s", "coop": "X.-.- .+~+. #-#-# -.X.- +.p.+ F+#+# s^.-s"},
	{"name": "Nœud papillon", "rank": 4, "solo": "+X. #+# .X- o+o +.X .^. -p# B+# ~#+", "coop": "+.X.+ #+#+# -.X.- o+o+o +.X.+ .^.-. -#p#- B+#+# -#~#+"},
	# 21–25 · Slaloms
	{"name": "Contretemps", "rank": 2, "solo": "X.+ .-o .X+ .^. P.- o+c", "coop": "X.+.- .-.-o .X+.- .^.-. P.-.- o+c+c"},
	{"name": "Virage en S", "rank": 3, "solo": "X.+ o-# +.X #+. #p- P+o ^.s -c.", "coop": "X.-.+ o-.-# +.-.X #+.-. #p-#- P+o+o ^..-s -c-.s"},
	{"name": "Crochet", "rank": 3, "solo": ".+. Xo- o+. ..^ .-X +#F c-o .+s", "coop": ".+.+. Xo-#- o+.+. ..^.- .-.-X +#F#+ c-o-o .+.+s"},
	{"name": "Chicane serrée", "rank": 4, "solo": "X+# -#o #+# o#- #+X -p# .+P ##- .^.", "coop": "X+#+# -#o-# #+#+# #-o#- #+#+X -#p-# .+#+P ##-#- .^.-."},
	{"name": "Lacet double", "rank": 5, "solo": "##+ ~R# S## b^r ##- P-# +p* -X# oS# r.^", "coop": "##+#+ ~R#-# S#+## b^.-r ##-#- P-#-# +#+p* -#-X# oS#+# r.-.^"},
	# 26–30 · Bifurcations
	{"name": "Fourche", "rank": 1, "solo": "s^s +co -.o +Ao c-o d+s", "coop": "s^.-s +.c.+ -..o- +.A.+ c-o-o d+.+s"},
	{"name": "Quais jumeaux", "rank": 2, "solo": "-o. +#. -X. +p. -P. ^.s", "coop": "-.o.- +.#.+ -.X.- +.p.+ -.P.- ^..-s"},
	{"name": "Détour", "rank": 2, "solo": ".=. +X. -~. .+. c-P ^.s", "coop": ".=.-. +.X.+ -.~.- .+.+. c-.-P ^..-s"},
	{"name": "Aiguillage", "rank": 3, "solo": "+o. .^. -#X .+. X#- P+o -pF d+s V+c", "coop": "+o..+ .^.-. -#X#- .+.+. X#--# P+o+o -#p#- d+.+s V+c+c"},
	{"name": "Deux arches", "rank": 3, "solo": "-#o +.X o+o .#- X+B -~. ^.s", "coop": "-###- +.X.+ o+o+o #-#-# X+#+B -.~.- ^..-s"},
	# 31–35 · Tremplins
	{"name": "Piste d’envol", "rank": 1, "solo": "c.+ s.^ o.- c+o -cd d+s", "coop": "c.+.+ s.-.^ o.-.- c+o+o -.c.- d+.+s"},
	{"name": "Saut de puce", "rank": 1, "solo": "s^s c-o .+c +co -A. s+o", "coop": "s^.-s c-.-o .+.+c +.c.+ -.A.- s+o+o"},
	{"name": "Appel du large", "rank": 2, "solo": "o+. ..^ X.- .+. -co +.P", "coop": "o+.+. ^...- -.X.- .+.+. -co.- +.P.+"},
	{"name": "Double détente", "rank": 3, "solo": "^.s -.* .+. .^. #-X .o+ F.-", "coop": "^.-.s -.-.* .+.+. .-.^. #-#-X .o+.+ F.-.-"},
	{"name": "Sortie de tunnel", "rank": 4, "solo": "s=. o-# ##+ ..^ F.- P+* -p# +.c", "coop": "s-.=. o-#-# ##+#+ ..-.^ F.-.- P+#+* -#p-# +.c.+"},
	# 36–40 · Contrôles
	{"name": "Portique", "rank": 2, "solo": "X.- s.= o.+ P-c o+. -.F", "coop": "X.-.- s.=.- o.+.+ P-c-o o+.+. -.F.-"},
	{"name": "Ralentisseur", "rank": 2, "solo": "o+o .=. -X. ^.. +.P c-~", "coop": "o+o+o .=.-. -.X.- -...^ +.P.+ c-~-o"},
	{"name": "Déviation", "rank": 2, "solo": "=.. -.* o+X .^. c-~ +.d -oV", "coop": "=.-.. -.-.* o+o+X .^.-. c-~-o +.+.d -o-.V"},
	{"name": "Contrôle en sortie", "rank": 3, "solo": "X+. ^.s .-~ +## =.. -Fc P+o ##-", "coop": "X+.+. ^...- .-~-# +#+## =.-.. -#-Fc P+o+o ##-#-"},
	{"name": "Radar en épingle", "rank": 4, "solo": "o+# ##- ..= #+# -## +.X p+B ##- .^.", "coop": "o+#+# ##-#- ..-.= #+#+# -#-## +.+.X p+#+B ##-#- .^.-."},
	# 41–45 · Flaques et rochers
	{"name": "Gué", "rank": 1, "solo": "~.+ c.- d.^ o+~ -cd s+o", "coop": "~.+.+ c.-.- d.^.- o+~+~ -.c.- s+o+o"},
	{"name": "Pas japonais", "rank": 2, "solo": "v.+ .o- X.+ ~-. +.* .^. ~-c .+*", "coop": "v.+.+ .o-.- X.+.+ ~-.-. +.+.* .-.^. ~-c-o .+.+*"},
	{"name": "Rive sèche", "rank": 2, "solo": "s+. -~~ +.X ^.. -ow d+*", "coop": "s+.+. -~-~~ +.+.X ^.-.. -o-.w d+o+*"},
	{"name": "Torrent", "rank": 3, "solo": "~+* X~- ~+~ ^.. -.X +p* ~-# o~+", "coop": "~+*+~ X~-~- ~+~+~ ^...- -.X.- +.p.+ ~-#-# o~+#+"},
	{"name": "Pierrier", "rank": 4, "solo": "-.v +c. -** o+* X*- #+X +.. -p* B+* ~*-", "coop": "-.-.v +.c+. -*-** o+*+* X*-*- #+*+X +.+.. -p-** B+*+* ~*-*-"},
	# 46–50 · Enchaînements
	{"name": "Épingle", "rank": 3, "solo": ".^. o+# -#X o+~ .X- B.+ p-#", "coop": ".^.-. o+#+# -#X-# o+~+~ .X-.- B.+.+ p-#-#"},
	{"name": "Ciseaux", "rank": 4, "solo": "X#- #+# -~X #+# .^. F-# ##+ P-~", "coop": "-#X#- #+#+# -#~#- #+#+# .-.^. F-#-# ##+#+ P-~-#"},
	{"name": "Grand huit", "rank": 5, "solo": "-## X+# ##R #+~ S#o ^.. -FP o-* ##+ p-#", "coop": "-#-## X+#+# ##-#R #+#+~ S#-oo ^.-.. -#-FP o-*-* ##+#+ p-#-#"},
	{"name": "Passage en force", "rank": 5, "solo": ".=. *+# -## -X# #+# ##- B~+ #-p S#P ^.b", "coop": ".=.-. *+#+# #--## -#-X# #+#+# ##-#- B#+~+ #-p-# S#+#P ^.-.b"},
	{"name": "Bouquet final", "rank": 5, "solo": "+.* b^r X#- #R~ S## r^b #-B p#- F+# -cP", "coop": "+.+.* b^.-r X#-#- #R#-~ S#-## r^.-b #-#-B p#-#- F+#+# -c-#P"},
	# 51–55 · Livraisons
	{"name": "Cartons gigognes", "rank": 1, "solo": "c+c o-c +cc -.d c+o cc-", "coop": "c+c+c o-c-o +c+cc -c-.d c+o+c cc-c-"},
	{"name": "Le facteur", "rank": 1, "solo": "d-o c+. dc- c+o -cd +co d+s", "coop": "d-o-o c+.+. dc-c- c+o+c -c-.d +c+co d+.+s"},
	{"name": "File de canards", "rank": 1, "solo": "s+c A.- cA+ .-A +.c -od", "coop": "s+c+c A.-.- cA+.+ .-A-. +.+.c -o-.d"},
	{"name": "Quai encombré", "rank": 2, "solo": "v+c .-P c+# -cc +.X .^. o-# c.+", "coop": "v+c+c .-.-P c+#+# -c-c. +.X+. .^.-. o-#-# c.+.+"},
	{"name": "Colis express", "rank": 3, "solo": "o+v -c. +c# .^. c-F Pc+ #-c +.d", "coop": "o+c+v -c-.. +c+c# .^.-. c-F-c Pc+c+ #-c-# +.+.d"},
	# 56–60 · Bas-côtés
	{"name": "Ruban de cônes", "rank": 1, "solo": "s+s dc- s+o -cd s^s c-o d+d", "coop": "s+.+s dc-.- s+o+o -.c-d s^.-s c-o-c d+.+d"},
	{"name": "Chantier mobile", "rank": 2, "solo": "b+o b-. b^s c-b .+b -ob +cV", "coop": "b+o+o b-.-. b^.-s c-.-b .+.+b -o-.b +c+.V"},
	{"name": "Corniche", "rank": 3, "solo": "r+X r#- w.+ F-b +pr -~r s^r", "coop": "r+X+. r#-#- w.+.+ F-#-b +p+.r -~-#r s^.-r"},
	{"name": "Vannes latérales", "rank": 4, "solo": "v+w .-b r#+ P-w +#r b^r -~b b+P w-. r+V", "coop": "v+~+w .-#-b r#+#+ P-~-w +#+#r b^.-r -~-#b b+#+P w-#-. r+#+V"},
	{"name": "La chaussée rétrécit", "rank": 5, "solo": "r+b bR# ##+ P-r S#b b^r w-B ##- r+~ -#b", "coop": "r+#+b bR#-# ##+#+ P-#-r S#+#b b^.-r w-#-B ##-#- r+~+~ -#-#b"},
	# 61–65 · Véhicules en panne
	{"name": "Feux de détresse", "rank": 2, "solo": "s+P o-P +.P -cd c+o P.-", "coop": "s+.+P o-.-P +.c+P -.c-d c+o+o P.-.-"},
	{"name": "Garage en épi", "rank": 3, "solo": "P.+ .^. .P- P+c -oP c+. PP- .+s", "coop": "P.+.+ .^.-. .P-.- .+P.+ -.oP- c+.+. PP-.- .+.+s"},
	{"name": "Bus de remplacement", "rank": 3, "solo": "v+o .-B c+B -oP +.p F-# ##+ s^d", "coop": "v+o+o .-.-B c+o+B -o-#P +.p+. F-#-# ##+#+ s^.-d"},
	{"name": "Accordéon", "rank": 4, "solo": "B-# Pp+ .^. .P- o+B -PP +.F p-# ##+", "coop": "B-#-# Pp+#+ ..^-. .-P.- o+#+B -PP#- +.F.+ p-#-# ##+#+"},
	{"name": "Dépôt de nuit", "rank": 5, "solo": "P+B -PP +#B P-# BPS b^r -PP .=. P+o cB-", "coop": "P+#+B -#-PP +#+#P P-#-# BP+#S b^.-r -PP#- .=.-. P+o+o cB-#-"},
	# 66–70 · À contresens
	{"name": "Phare au loin", "rank": 2, "solo": "P.+ o-. +.X .^s -cd s+. -oV", "coop": "P.+.+ o-.-. +.X.+ .^.-s -.c-d s+.+. -o-.V"},
	{"name": "Dernière seconde", "rank": 2, "solo": "+Fo -c# .+. X.- .o+ V.-", "coop": "+.+Fo -c-#. .+.+. X.-.- .o+.+ V.-.-"},
	{"name": "Sortie de virage", "rank": 3, "solo": "o+B ##- P+# .^. -X. +p# F-. -cV", "coop": "o+#+B ##-#- P+#+# .^.-. -X-.. +p+#. F-#-. -c-.V"},
	{"name": "L’appel de phares", "rank": 4, "solo": "v+o .-F p#+ .^. #X- P+# -#B c+. ~-d +oV", "coop": "v+o+o .-F-. p#+#+ .^.-. #X-#- P+#+# -#-#B c+.+. ~-.-d +o+.V"},
	{"name": "Ligne de crête", "rank": 5, "solo": "-#F P+# ##R X~+ #-# +BP S#* r^b .c- VP+", "coop": "-#-#F P+#+# ##-#R X~+#+ #-#-# +B+#P S#+#* r^.-b .c-.- VP+#+"},
	# 71–75 · Dépassements
	{"name": "File lente", "rank": 2, "solo": "v.+ .o- P+. -co +.X o-.", "coop": "v.+.+ .o-.- P+.+. -co.- +.X.+ o-.-."},
	{"name": "Dépassement éclair", "rank": 3, "solo": "c+v o-. +#P ^.b -cB X+# .p-", "coop": "c+o+v o-.-. +#+#P ^.-.b -c-#B X+#+# .p-#-"},
	{"name": "Remontée de file", "rank": 3, "solo": "v+~ .-P B#+ .^. .X- F+o -pp +#d", "coop": "v+~+~ .-.-P B#+#+ ..^-. .-X.- F+o+o -#-pp +#+#d"},
	{"name": "Pile ou face", "rank": 4, "solo": "-ov c+. #B- P+# -~X #+P ##- .+d -cV", "coop": "-o-.v c+.+. #B-#- P+#+# -#-~X #+#+P ##-#- .+.+d -c-.V"},
	{"name": "Double sens", "rank": 5, "solo": "v+P X~S b^r Pp- #+B -*# +PF #R. +cd -~V", "coop": "v+#+P X~+#S b.-^r Pp-#- #+#+B -*-## +P+#F #R#-# +c+.d -~-.V"},
	# 76–80 · Grandes traversées
	{"name": "Le parcours du renard", "rank": 4, "solo": "A.+ .A- c+A -FX +p# .^b o-~ P#+ A-o", "coop": "A.+.+ .A-.- c+A+A -#FX- +p.+# .^.-b o-~-# P#+#+ .A-.-"},
	{"name": "Les deux douanes", "rank": 4, "solo": "s=. P-# +FX .^s -#p o+~ ##- ..= F+# -cB", "coop": "s=.-. P-#-# +#F+X .^.-s -#p#- o+~+~ ##-#- ..-.= F+#+# -c-#B"},
	{"name": "Grand carrousel", "rank": 5, "solo": "+Pv -o. P+# ##R #~S b^r F-# +pB -X# c+*", "coop": "+P+.v -o-.. P+#+# ##-#R #~+#S b^.-r F-#-# +p+#B -X-## c+*+*"},
	{"name": "Col de minuit", "rank": 5, "solo": "r+B #pR P+# -Xr +BF b-# ##S r^b -c. +#V", "coop": "r+#+B #p-#R P+#+# -X-#r +B+F# b-#-# ##+#S r^.-b -c-.. +#+.V"},
	{"name": "La dernière navette", "rank": 5, "solo": "v+o .-P SB# -#F .^s p-# ##R B~+ #-d -pV", "coop": "v+o+o .-.-P SB+## -#-#F .^.-s p-#-# ##-#R B~+#+ #-#-d -p-.V"},
	# 81–86 · Circulation dense. Le troisième véhicule dispose d'une zone d'élan.
	{"name": "Le chasse-croisé", "rank": 5, "solo": "v+# -X# P+# #.R V+# So. ^.. -PB X+# #-V", "coop": "v+#+# -X-## P+#+# #.-#R V+#+# So-.. ^.-.. -P-BB X+#+# #-#-V"},
	{"name": "À la file", "rank": 5, "solo": "vR# #X+ P-# +.. #+v ##S b^r -P# #+X -#V", "coop": "vR#-# #X+#+ P-#-# +.-.. #+#+v ##-#S b^.-r -P-## #+#+X -#-#V"},
	{"name": "Navette express", "rank": 5, "solo": "v#+ X-# +P# .=. #-X +## PS# ..^ ##- P+V", "coop": "v#+#+ X-#-# +P+## .-.=. #-X-# +#+## PS#-# ..-.^ ##-#- P+#+V"},
	{"name": "Les deux convois", "rank": 5, "solo": "#Sv ^.r #-X PR# #+V .o- X+# -P# #+B V-#", "coop": "#S#+v ^..-r #-#-X PR#-# #+#+V .o-.- X+#+# -P-## #+#+B V-#-#"},
	{"name": "Sortie d’usine", "rank": 5, "solo": "vS# ..^ XP- #+* -o. v+# ##- X+P #R. V+#", "coop": "vS#-# ..-.^ XP-#- #+#+* -o-.. v+#+# ##-#- X+P+# #R#-# V+#+#"},
	{"name": "Défilé", "rank": 5, "solo": "v+# #PR X+# -B# #SP b^r ##- X+# -## V+#", "coop": "v+#+# #P-#R X+#+# -B-## #S#+P b^.-r ##-#- X+#+# -#-## V+#+#"},
	# 87–92 · Sacrifices. Les rangées sans passage restent fixes jusqu'aux deux accotements.
	{"name": "La moindre casse", "rank": 6, "solo": "vS# ^.b #-X B#P #R# r.^ ##- X+# +#V", "coop": "vS#+# ^..-b #-#-X B#P#B #R#-# r.-.^ ##-#- X+#+# +#+#V"},
	{"name": "Pneu ou carrosserie", "rank": 6, "solo": "#Rv X#+ PpB S#P b^r #-X ##+ P+V", "coop": "#R#+v X#+#+ PpBpP S#-#P b^.-r #-#-X ##+#+ P+#+V"},
	{"name": "Le prix du virage", "rank": 6, "solo": "v+# +X# #*B +#P #R# Bp* ##+ #SV b^r", "coop": "v+#+# +X+## #*B*# +#+#P #-#R# Bp*pB ##+#+ #S#+V b^.-r"},
	{"name": "Tôle froissée", "rank": 6, "solo": "vS# ^.b -## X+# P*# ##+ PR# #+V r^b", "coop": "vS#+# ^.-.b -#-## X+#+# #*P*# ##+#+ PR#+# #+#+V r^.-b"},
	{"name": "Entre deux feux", "rank": 6, "solo": "v#+ #-X +B# pP* ##R X#+ B#* S#V b^r", "coop": "v#+#+ #-#-X +B+## pP*Pp ##-#R X#+#+ B#*#B S#+#V b^.-r"},
	{"name": "Le passage à niveau", "rank": 6, "solo": "vS# b.^ P-# r=b #+X *#B #-P b.^ X#- #+V", "coop": "vS#+# b.-.^ P-#-# r=.-b #+#+X *#B#* #-#-P b.-.^ X#-#- #+#+V"},
	# 93–96 · Saut à déclencher soi-même. Dès l’alerte, laisser le toit libre pour J ou H.
	{"name": "Sans élan", "rank": 7, "solo": "v+# ##R PS# .J. B*B #+P +X# b^r #-# +#V", "coop": "v+#+# ##-#R PS#-# .J.J. B*B*B #+#+P +X+## b^.-r #-#-# +#+#V"},
	{"name": "La carrière", "rank": 7, "solo": "vR# SX# J.. **B +#P +#X B#P +#V r^b", "coop": "vR#-# SX-## J.J.. ***BB +#+#P +#+#X B#P#B +#+#V r^.-b"},
	{"name": "À pic", "rank": 7, "solo": "#+v P#+ #RX ##S ..J BB* ##+ #+P V+# b^r", "coop": "#+#+v P#+#+ #R#-X ##-#S ..J.J BB*B* ##+#+ #+#+P V+#+# b^.-r"},
	{"name": "Faille", "rank": 7, "solo": "vR# +P# #+X p*B #S# .J. *** #+B #+V b^r", "coop": "vR#+# +P+## #+#+X p*B*p #-#S# .J.J. ***** #+#+B #+#+V b^.-r"},
	# 97–100 · Convois bloqués. Trois cœurs de dégâts sur toute la largeur sans protection.
	{"name": "Le grand barrage", "rank": 8, "solo": "v+# #PR X#S .H. BBB BBB BBB #+P +#V b^r", "coop": "v+#+# #P-#R X#-#S .H.H. BBBBB BBBBB BBBBB #+#+P +#+#V b^.-r"},
	{"name": "La coulée", "rank": 8, "solo": "vR# S#P H.. *** BBB *** BBB +#X +#V b^r", "coop": "vR#-# S#-#P H.H.. ***** BBBBB ***** BBBBB +#+#X +#+#V b^.-r"},
	{"name": "Pont coupé", "rank": 8, "solo": "#Rv P#S ..H BBB *** BBB *** ##+ V+# b.^", "coop": "#R#-v P#-#S ..H.H BBBBB ***** BBBBB ***** ##+#+ V+#+# b.-.^"},
	{"name": "Terminus", "rank": 8, "solo": "v+# #RP S#B .H. *** BBB BBB *** V+# r^b", "coop": "v+#+# #R#-P S#-#B .H.H. ***** BBBBB BBBBB ***** V+#+# r^.-b"},
]


# Un poids par motif du rang, du plus facile au plus technique.
static func weights(percent: int) -> Array:
	if percent < 10:
		return [4, 5, 1, 0, 0, 0, 0, 0]
	if percent < 20:
		return [2, 4, 4, 0, 0, 0, 0, 0]
	if percent < 35:
		return [1, 3, 5, 4, 0, 0, 0, 0]
	if percent < 60:
		return [1, 2, 4, 6, 4, 0, 0, 0]
	if percent < 100:
		return [0, 1, 2, 6, 10, 9, 0, 0]
	if percent < 150:
		return [0, 0, 1, 4, 14, 20, 30, 0]
	if percent < 200:
		return [0, 0, 1, 4, 14, 22, 42, 28]
	return [0, 0, 0, 2, 20, 50, 80, 100]


static func pick(rng: RandomNumberGenerator, percent: int, recent: PackedInt32Array, opening := false) -> int:
	var by_rank := [1, 0, 0, 0, 0, 0, 0, 0] if opening else weights(percent)
	# Espacer les convois mortels, même si le tirage change de variante ou de sens.
	if by_rank[CONVOY_RANK - 1] > 0:
		for index in recent.slice(-CONVOY_BREAK):
			if CATALOG[index].rank == CONVOY_RANK:
				by_rank[CONVOY_RANK - 1] = 0
				break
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
		mirror_rows(result)
	return result


static func mirror_rows(layout: PackedStringArray) -> void:
	for i in layout.size():
		layout[i] = layout[i].reverse()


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
		var spacing := maxf(MIN_TURN_METRES, gap * 1.35) if turn else maxf(14.0, gap * 0.90)
		if "J" in layout[i - 1] or "H" in layout[i - 1]:
			spacing = SUPPLY_LEAD_METRES # Temps de choisir et d'armer un sort avant le barrage.
		elif "V" in layout[i - 1] or "v" in layout[i]:
			spacing = maxf(spacing, MIN_BREAK_METRES) # Élan du véhicule à l'intérieur du motif.
		elif "^" in layout[i - 1]:
			spacing = maxf(spacing, JUMP_TARGET_METRES + MIN_TURN_METRES)
		elif "v" in layout[i - 1] or "V" in layout[i]:
			# Les cônes de la rangée voisine doivent rester à plus de 10 m du rendez-vous.
			spacing = maxf(spacing, 16.0)
		metres.append(metres[i - 1] + spacing)
	return metres


# Laisser le tracé de référence au sol, même avec un amortisseur ou à petite vitesse.
# Le saut permet de conserver une autre voie en franchissant un obstacle bas.
static func jump_lane(row: String, previous: String, rng: RandomNumberGenerator) -> int:
	var choices := PackedInt32Array()
	for approach in path(previous):
		if row[approach] not in PATH:
			return approach
		for i in [approach - 1, approach + 1]:
			if i >= 0 and i < row.length() and row[i] not in PATH and i not in choices:
				choices.append(i)
	return choices[rng.randi_range(0, choices.size() - 1)]


# Varier une case du dessin sans déplacer les passages ni les rencontres prévues.
static func vary(row: String, rng: RandomNumberGenerator, gentle: bool) -> String:
	if path(row).is_empty():
		return row # Ni trou dans le barrage, ni substitution des dégâts choisis.
	var candidates := PackedInt32Array()
	for i in row.length():
		if row[i] in ("oc" if gentle else "#o*p~PBXF"):
			candidates.append(i)
	if candidates.is_empty() or "A" in row or "V" in row or "v" in row:
		return row
	var index := candidates[rng.randi_range(0, candidates.size() - 1)]
	var roll := rng.randi_range(0, 99)
	if gentle:
		if candidates.size() > 1 and roll < 60:
			row[index] = "."
	elif roll < 16:
		row[index] = "A"
	elif roll < 45 and candidates.size() > 1:
		row[index] = "." if roll < 36 else "c"
	elif roll < 72 and row[index] in "#o":
		row[index] = "F"
	return row


# Les cases 0 et -1 de la liste d’obstacles sont les accotements. Préférer
# le côté opposé au passage. Si les deux côtés sont occupés, un cône reste
# franchissable sur l’itinéraire de référence.
static func flank_bumper(obstacles: PackedStringArray, row: String, slot: int,
		rng: RandomNumberGenerator, gentle: bool) -> void:
	var with_shoulders := "." + row + "."
	var roll := rng.randi_range(0, 99)
	var count := 0 if roll < 45 else (1 if roll < 90 else 2)
	var side := 1 if rng.randi() % 2 else -1
	if with_shoulders[slot + side] in PATH:
		side = -side
	for i in 2:
		var neighbour := slot + side
		if i >= count or with_shoulders[neighbour] in "SR":
			obstacles[neighbour] = ""
		elif gentle or with_shoulders[neighbour] in PATH:
			obstacles[neighbour] = "cone"
		else:
			obstacles[neighbour] = "barrier" if rng.randi() % 2 else "oil"
		side = -side


# Aux difficultés extrêmes, allonger les obstacles dans leur propre voie plutôt
# que de rapprocher encore deux changements de direction. Un tirage par motif.
static func cone_rows(rng: RandomNumberGenerator, percent: int) -> int:
	if percent <= 60:
		return 0
	return mini(2, floori((percent - 60) / 70.0 + rng.randf()))
