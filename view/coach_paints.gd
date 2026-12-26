extends RefCounted
## Chaque rangée contient six teintes d’une même finition.
## L’ordre fixe les indices enregistrés dans le profil, de 0 à 29.
# Rugosité, métal, intensité de la réflexion spéculaire.
const FINISHES := {
	"Émail": Vector3(0.61, 0.02, 0.32),
	"Laqué": Vector3(0.22, 0.08, 0.62),
	"Satiné": Vector3(0.48, 0.05, 0.46),
	"Mat": Vector3(0.95, 0.0, 0.16),
	"Métallisé": Vector3(0.34, 0.51, 0.69),
}
const TINTS := {
	"alpin": [
		["f42f32", "Rouge Alpin"], ["ff7825", "Clémentine"], ["ffbf12", "Bouton d’or"], ["70b93c", "Prairie"], ["01babc", "Lac d’Annecy"], ["2184e3", "Bleu glacier"],
		["de1557", "Framboise"], ["961432", "Griotte"], ["692978", "Aubergine"], ["3945c4", "Gentiane"], ["097353", "Sapin"], ["222334", "Réglisse"],
		["ff9981", "Sorbet pêche"], ["ffafd3", "Dragée"], ["b899ed", "Lavande"], ["8ad8fa", "Ciel"], ["78e2bb", "Menthe"], ["ffe395", "Vanille"],
		["c66547", "Terre cuite"], ["78463e", "Cacao"], ["daab72", "Sable"], ["9b9e57", "Lichen"], ["456b64", "Pin cembro"], ["566584", "Ardoise"],
		["da754c", "Cuivre"], ["e8bf72", "Champagne"], ["50b4b1", "Opale"], ["2461a4", "Saphir"], ["838c9c", "Titane"], ["fcfbf2", "Neige"],
	],
	"lagon": [
		["10d3b7", "Lagon"], ["00a5d6", "Alizé"], ["2576dc", "Atoll"], ["06cd7e", "Palmier"], ["ffbe32", "Ananas"], ["ff6653", "Corail"],
		["ed395d", "Hibiscus"], ["d23482", "Pitaya"], ["8746b7", "Orchidée"], ["3d37a0", "Outremer"], ["095577", "Abysses"], ["007e77", "Récif"],
		["adfce3", "Écume"], ["a8ddff", "Embruns"], ["ffd8a1", "Plage"], ["ffac90", "Papaye"], ["f798b7", "Flamant"], ["ffffe2", "Coco"],
		["1f4048", "Mangrove"], ["499977", "Aloès"], ["91a64a", "Kiwi"], ["c1a477", "Raphia"], ["a96949", "Teck"], ["533437", "Cacao"],
		["45babc", "Nacre"], ["5c8ac9", "Plongée"], ["8477b2", "Perle grise"], ["fc9655", "Ti-punch"], ["efcc76", "Sable d’or"], ["cfeae9", "Sel marin"],
	],
	"ecolier": [
		["ffbf1e", "Autobus"], ["ff7a19", "Goûter"], ["f23138", "Pomme"], ["7db922", "Préau"], ["1d9dcc", "Piscine"], ["6452ce", "Cartable"],
		["d72450", "Carmin"], ["aa2538", "Bon point"], ["8a3383", "Raisin"], ["22338b", "Encrier"], ["075d45", "Tableau"], ["23253c", "Fusain"],
		["ffe680", "Craie"], ["ffaf6f", "Abricot"], ["ffaaca", "Gomme"], ["c9a5ef", "Mauve"], ["94daff", "Buvard"], ["94e8b3", "Pastel"],
		["ba533b", "Brique"], ["864a33", "Pupitre"], ["d4a36a", "Crayon"], ["eae2cc", "Cahier"], ["78968c", "Tilleul"], ["4c5972", "Ardoise"],
		["f6ae45", "Médaille"], ["c58860", "Cloche"], ["df7580", "Compas"], ["438e96", "Agrafe"], ["70769b", "Plume"], ["ccd4e3", "Règle"],
	],
	"nocturne": [
		["6722ab", "Nuit express"], ["2834be", "Cosmos"], ["0a91c4", "Étoile"], ["008e79", "Boréale"], ["e03da0", "Nébuleuse"], ["ff9a39", "Crépuscule"],
		["151037", "Minuit"], ["102858", "Équinoxe"], ["2b1050", "Éclipse"], ["731568", "Pulsar"], ["b4204d", "Antarès"], ["b04cd8", "Astrale"],
		["7fb1ff", "Véga"], ["a0eae8", "Comète"], ["dfd9ff", "Lune"], ["c09afe", "Galaxie"], ["fb9fca", "Aurore"], ["ffd386", "Lever du jour"],
		["302339", "Ombre"], ["554a72", "Brume"], ["315271", "Cap Nord"], ["386264", "Boréal"], ["76456a", "Myrtille"], ["a46d94", "Bruyère"],
		["421595", "Améthyste"], ["5654e0", "Magnétique"], ["178592", "Zénith"], ["c877dc", "Supernova"], ["dee6fc", "Voie lactée"], ["dfae63", "Orion"],
	],
	"imperiale": [
		["0948a9", "Impériale"], ["057fc5", "Oxford"], ["cc1230", "Londres"], ["ee5838", "Pavillon"], ["ffc352", "Royale"], ["00704e", "Hyde Park"],
		["951629", "Grenadier"], ["601a36", "Velours"], ["43147b", "Sceptre"], ["162e58", "Amiral"], ["044b3c", "Club"], ["191b28", "Taxi noir"],
		["fff4da", "Biscuit"], ["fed08f", "Tea time"], ["ffa8a4", "Rose thé"], ["b9b1ee", "Iris"], ["9ac8ef", "Tamise"], ["9ad5b0", "Jardin"],
		["883e32", "Faubourg"], ["bd7955", "Camden"], ["706844", "Kaki royal"], ["47715a", "Chêne"], ["4e5878", "Uniforme"], ["9696ad", "Brouillard"],
		["dea83d", "Couronne"], ["bb694c", "Penny"], ["a4405b", "Rubis"], ["555b9e", "Régence"], ["5594ab", "Prince"], ["d5e0e9", "Argenterie"],
	],
	"belvedere": [
		["11cab8", "Balcon"], ["0078bc", "Fjord"], ["31a943", "Colline"], ["ffcf39", "Fanion"], ["ff6232", "Parasols"], ["df3b73", "Roseraie"],
		["0d7b76", "Escapade"], ["1c3974", "Panorama"], ["612787", "Vignoble"], ["9c193e", "Promenade"], ["f23c25", "Balnéaire"], ["164531", "Grand parc"],
		["afe0ff", "Ciel libre"], ["9beecd", "Belvédère"], ["e7f8a6", "Verger"], ["ffe6a9", "Vacances"], ["ffa888", "Melon"], ["ffbade", "Aquarelle"],
		["7995ad", "Gris sommital"], ["ab8966", "Carte postale"], ["bb6646", "Poterie"], ["ae9c49", "Restanque"], ["668954", "Nature"], ["2f535f", "Belvédère sud"],
		["2da596", "Rivage"], ["2e5e9d", "Horizon"], ["7379bb", "Mirador"], ["c37697", "Rosée"], ["e9b65a", "Corniche"], ["eff6e7", "Altitude"],
	],
	"lilas": [
		["d0015b", "Des Lilas"], ["ef574f", "Capucine"], ["efaa2d", "Mimosa"], ["57b774", "Feuillage"], ["7d52d6", "Violette"], ["a549c9", "Glycine"],
		["751641", "Grenat"], ["ad1944", "Pivoine"], ["542251", "Prune"], ["413579", "Héliotrope"], ["0e7359", "Jardin"], ["135174", "Paon"],
		["fcc1d9", "Pétale"], ["d7a2f6", "Lilas"], ["9bb7ff", "Jacinthe"], ["a8e0cd", "Muguet"], ["fff0c5", "Magnolia"], ["ffa17c", "Saumon"],
		["553c45", "Acajou"], ["9f5d5a", "Bois de rose"], ["db938c", "Hortensia"], ["91995f", "Sauge"], ["61776a", "Laurier"], ["675674", "Iris fané"],
		["c3804a", "Carillon"], ["f6ce83", "Laiton"], ["c84b6f", "Brocart"], ["7958a1", "Améthyste"], ["37857e", "Vert-de-gris"], ["ebe0de", "Soie"],
	],
	"bivouac": [
		["076a45", "Bivouac"], ["36ab73", "Fougère"], ["99ba32", "Clairière"], ["ffd040", "Balise"], ["ff721f", "Feu de bois"], ["1977b2", "Torrent"],
		["173927", "Sapinière"], ["125958", "Canopée"], ["2b3c61", "Veillée"], ["562d67", "Myrtille"], ["9e2433", "Airelle"], ["d64623", "Braise"],
		["9bcce4", "Lac du soir"], ["98d7a5", "Pousse"], ["c9dd82", "Tente"], ["f7e5b4", "Toile"], ["f6b37b", "Aube"], ["ce8da7", "Bruyère"],
		["394437", "Chasse"], ["5a7344", "Mousse"], ["798373", "Lichen"], ["8a623f", "Écorce"], ["b7824f", "Pin sec"], ["8c4940", "Canyon"],
		["446059", "Piolet"], ["578b73", "Randonnée"], ["bca95d", "Lanterne"], ["d1693c", "Thermos"], ["596988", "Orage"], ["d6e5ec", "Givre"],
	],
	"solaire": [
		["ffce1d", "Soleil"], ["ff8a0d", "Zeste"], ["fa4a32", "Éruption"], ["bcd81a", "Volt"], ["00c9ac", "Énergie"], ["0091e0", "Ion"],
		["f42964", "Plasma"], ["9421a1", "Ultraviolet"], ["2a35cd", "Silicium"], ["132959", "Panneau"], ["066679", "Dynamo"], ["038443", "Chlorophylle"],
		["fff396", "Midi"], ["ffce90", "Matin"], ["ffb0ac", "Fraise"], ["ddaaff", "Halo"], ["aeecff", "Azur"], ["85ffc1", "Turquoise"],
		["ad782d", "Safran"], ["cc6248", "Argile"], ["b07888", "Couchant"], ["7d8fba", "Stratus"], ["4a747e", "Capteur"], ["365265", "Graphite"],
		["ffb528", "Hélios"], ["ff713e", "Cuivre vif"], ["88c359", "Ampère"], ["39b6d6", "Courant"], ["6970c8", "Photon"], ["edeff9", "Miroir"],
	],
	"mistral": [
		["ff4d3e", "Vermillon"], ["ff8731", "Calisson"], ["ffc51d", "Citron"], ["46b666", "Basilic"], ["00add4", "Calanque"], ["1d63cf", "Riviera"],
		["c31c36", "Croisette"], ["86234c", "Figue"], ["593295", "Iris bleu"], ["122869", "Marine"], ["075f72", "Cassis"], ["09826f", "Pinède"],
		["ffbaa0", "Pêche"], ["ffcfd7", "Amandier"], ["ffe89b", "Soufre"], ["c0e0a4", "Anis"], ["99d2f3", "Brise"], ["b99be7", "Lavande"],
		["be5b40", "Tuiles"], ["c89558", "Ocre"], ["999744", "Olive"], ["55765c", "Cyprès"], ["45586f", "Galet"], ["85768f", "Alpilles"],
		["dd8749", "Corniche"], ["eecf8e", "Rosé"], ["69a899", "Écume"], ["3177ac", "Régate"], ["a091c6", "Provence"], ["f8f3e5", "Voile"],
	],
	"bloc": [
		["ff9224", "Chantier"], ["ffc623", "Grue"], ["ed4b20", "Balisage"], ["b3362e", "Tuile"], ["329273", "Benne"], ["3d70d2", "Plan"],
		["bb1b24", "Alerte"], ["753334", "Oxydé"], ["302943", "Fonte"], ["13375d", "Bleu de travail"], ["05686e", "Atelier"], ["247037", "Dépôt"],
		["edc584", "Grès"], ["eda681", "Brique rose"], ["e98181", "Pigment"], ["d2c1f3", "Quartz"], ["acd2ea", "Harnais"], ["abe1bd", "Verre"],
		["48414a", "Bitume"], ["767278", "Ciment"], ["aaafae", "Béton"], ["d3c7b1", "Plâtre"], ["876546", "Terre"], ["827a3e", "Kaki"],
		["bb602b", "Rouille"], ["daa02d", "Piston"], ["947c5e", "Bronze"], ["52766d", "Patine"], ["4a6486", "Tôle"], ["faf1d8", "Calcaire"],
	],
	"mue": [
		["086472", "Pétrole"], ["0bbf9e", "Patine"], ["55c655", "Oxydation"], ["e3b721", "Charnière"], ["ff773d", "Vapeur vive"], ["da3d42", "Pistons"],
		["082c40", "Sous-marin"], ["204ab5", "Transmission"], ["484188", "Métamorphose"], ["73245c", "Sève"], ["9c3234", "Forge"], ["0d533d", "Carapace"],
		["80f2c9", "Chrysalide"], ["99ddee", "Vapeur"], ["a6b0f2", "Soierie"], ["daa8f7", "Orchidée"], ["ffb788", "Ailes"], ["fff1ae", "Miel"],
		["386052", "Genévrier"], ["677653", "Chenille"], ["b19c68", "Cocon"], ["ac7354", "Rouille"], ["6e483d", "Courroie"], ["434c5d", "Mécanique"],
		["3e9683", "Malachite"], ["29769d", "Articulation"], ["855ca6", "Iridescence"], ["d66745", "Chaudière"], ["efbb54", "Engrenage"], ["bbd4cc", "Étain"],
	],
	"dragon": [
		["16bf91", "Jade"], ["52ba23", "Écailles"], ["ecc625", "Trésor"], ["ff6c14", "Lave"], ["e5212b", "Fournaise"], ["157bd5", "Torrent"],
		["0a433a", "Basilic"], ["184626", "Reptile"], ["75152c", "Grenat"], ["522282", "Maléfice"], ["192357", "Abîme"], ["210f24", "Obsidienne"],
		["9bf49b", "Potion"], ["79efdd", "Souffle"], ["a0cbfd", "Nuage"], ["d8a1f2", "Mana"], ["ff9ca7", "Aile rose"], ["ffd78a", "Corne"],
		["627136", "Marécage"], ["988145", "Parchemin"], ["b45531", "Magma"], ["78414c", "Donjon"], ["554771", "Fumée"], ["3c495a", "Cendre"],
		["25826e", "Émeraude"], ["9361c2", "Dragonnet"], ["c43a43", "Sang de feu"], ["c68540", "Épée"], ["ffc543", "Or ancien"], ["e5e4d4", "Mithril"],
	],
	"licorne": [
		["ff92c0", "Licorne"], ["f051bc", "Paillettes"], ["ac61ff", "Magie"], ["4ea1ff", "Pégase"], ["36ddbd", "Sucre vert"], ["ffc838", "Soleil doux"],
		["f12485", "Malice"], ["b22edb", "Sortilège"], ["6532bc", "Enchantée"], ["2545a6", "Rêve bleu"], ["107da2", "Sirène"], ["ea4755", "Friandise"],
		["ffe4f2", "Sucre filé"], ["ffc0f1", "Guimauve"], ["e4c4ff", "Parme"], ["a8dafa", "Nuage"], ["b6f6cf", "Pistache"], ["fff1a7", "Crème"],
		["db7c96", "Confetti"], ["a779ab", "Poudre"], ["7670b0", "Songe"], ["5597b5", "Ciel doux"], ["859f75", "Prairie"], ["e5a078", "Biscuit"],
		["a974e2", "Diadème"], ["8089f7", "Fée"], ["4ac5d8", "Fontaine"], ["f87e59", "Baguette"], ["ebc782", "Corne d’or"], ["fffaf9", "Perle"],
	],
	"neon": [
		["7426a3", "Disco"], ["e521e1", "Laser"], ["ff3070", "Funk"], ["ff841a", "Fluo"], ["b8ed29", "Groove"], ["1aefcf", "Rave"],
		["260d49", "Dancefloor"], ["090a2b", "Vinyle"], ["1830db", "Club"], ["106cad", "Minuit bleu"], ["a20e6a", "Électro"], ["cd282f", "Boule rouge"],
		["fdb7fc", "Glamour"], ["c99aff", "Confettis"], ["8ebaff", "Spots"], ["8bffda", "Synthé"], ["fff991", "Twist"], ["ffa881", "Roller"],
		["513356", "Studio"], ["393552", "Enceinte"], ["295579", "Radio"], ["347d74", "Groove vert"], ["b14870", "Piste rose"], ["7e498f", "Tempo"],
		["2ebeea", "BPM"], ["5662fb", "Platine"], ["a059e3", "Stroboscope"], ["ef4da1", "Pop"], ["f9cb52", "Projecteur"], ["e0e4fc", "Facettes"],
	],
	"dragster": [
		["ff711b", "Nitro"], ["ed0e2e", "Course"], ["ffbf11", "Podium"], ["98df15", "Starter"], ["178eeb", "Octane"], ["a331e3", "Supercar"],
		["ac0c26", "Grand Prix"], ["e52b66", "Brûleur"], ["521a69", "Cylindre"], ["0d2f85", "Sprint"], ["046143", "Racing"], ["191828", "Slick"],
		["ffc364", "Turbo"], ["ff987e", "Paddock"], ["ffb5c3", "Grille"], ["bda6ff", "Éclair"], ["9ddaff", "Vitesse"], ["9fface", "Piston vert"],
		["cd4c1b", "Dérapage"], ["785645", "Moteur"], ["687442", "Rallye"], ["5a799b", "Stand"], ["51505e", "Pneus"], ["32333d", "Carbone"],
		["e16825", "Échappement"], ["dbad4f", "Victoire"], ["bf3351", "Foudre"], ["008d98", "Injection"], ["5962a9", "Vortex"], ["f6f1ec", "Chrome"],
	],
	"militaire": [
		["79982e", "Commando"], ["418745", "Jungle"], ["0e6857", "Delta"], ["23567f", "Escorte"], ["d69c2a", "Sirocco"], ["d04422", "Balise"],
		["1d3824", "Opération"], ["163b42", "Vedette"], ["182843", "Nuit noire"], ["433555", "Légion"], ["6e2339", "Insigne"], ["342c29", "Charbon"],
		["afca87", "Piste"], ["98c8ba", "Rivière"], ["9ebfdf", "Air"], ["ddd8c6", "Silex"], ["ffe2a0", "Dunes"], ["dfa482", "Savane"],
		["515b2c", "Olive"], ["353d30", "Maquis"], ["827c4c", "Toile"], ["a9925d", "Désert"], ["6a493d", "Terre brûlée"], ["606674", "Brouillard"],
		["c09250", "Galon"], ["837049", "Bronze"], ["5c8271", "Blindage"], ["44607c", "Flotte"], ["989eac", "Cendré"], ["edf3ef", "Banquise"],
	],
	"crs": [
		["1c3f88", "Patrouille"], ["1074d9", "Gyro bleu"], ["04b2cf", "Secours"], ["136a61", "Montagne"], ["ffb121", "Balise"], ["ea3648", "Priorité"],
		["092353", "Escorte"], ["221a52", "Veille"], ["2141bc", "Signal"], ["740f3c", "Fanion"], ["b8202e", "Stop"], ["171e29", "Intervention"],
		["93bdf5", "Matin"], ["9be4ff", "Littoral"], ["beecca", "Sauvetage"], ["fff6df", "Ivoire"], ["ffcb86", "Sécurité"], ["faa0aa", "Relais"],
		["485873", "Asphalte"], ["31444e", "Fourgon"], ["727989", "Barrage"], ["a8b1c7", "Fumée"], ["566a5c", "Brigade"], ["ac8c68", "Sable"],
		["345597", "Écusson"], ["467ea5", "Autoroute"], ["318a99", "Océan"], ["9a96d7", "Reflet"], ["daa457", "Médaille"], ["e3eaf1", "Bouclier"],
	],
	"pompier": [
		["f52a20", "Caserne"], ["ff6e16", "Brasier"], ["ffca12", "Alarme"], ["93be16", "Renfort"], ["009895", "Citerne"], ["1276e9", "Secours"],
		["b20f23", "Échelle"], ["811329", "Fourgon"], ["cd1c56", "Urgence"], ["462167", "Nuit de garde"], ["132e56", "Quart"], ["1f222f", "Suie"],
		["ffac81", "Lueur"], ["ffe294", "Flamme"], ["ffa7bd", "Alerte rose"], ["c5bafa", "Étincelle"], ["8ee2fd", "Lance"], ["a2f2ca", "Mousse"],
		["c95530", "Brique feu"], ["885042", "Cuve"], ["bb935e", "Flexible"], ["4b785d", "Forêt"], ["526581", "Fumée"], ["544647", "Braise"],
		["d53121", "Sirène"], ["f68a39", "Cuivre"], ["f1bb48", "Casque"], ["4999ad", "Borne"], ["8f98ab", "Échelle grise"], ["f8f7e9", "Anti-feu"],
	],
}


static func paint(id: String, index: int) -> Dictionary:
	var swatch: Array = TINTS[id][index]
	var finish: String = FINISHES.keys()[floori(index / 6.)]
	return {"name": swatch[1], "color": Color(swatch[0]), "finish": finish}
