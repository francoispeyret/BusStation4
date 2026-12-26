extends RefCounted
## Mesures prises sur les GLB de tools/mesh_bake/flotte, dans le repère du véhicule.
## x = distance du flanc, y = hauteur, z = vers l’avant, w = demi-largeur du motif.
## Deux mesures quand les portes interrompent la tôle du côté droit.
const PANELS := {
	"lagon": [Vector4(1.088, .98, 0, .66)],
	"ecolier": [Vector4(1.158, .75, -.225, .78)],
	"nocturne": [Vector4(1.208, .974, .55, 1.12)],
	"imperiale": [Vector4(1.182, .878, 0, .899)],
	"belvedere": [Vector4(1.198, .88, 0, 1.02), Vector4(1.198, .881, -.46, .78)],
	"lilas": [Vector4(1.128, .804, 0, .766)],
	"bivouac": [Vector4(1.189, 1.053, .468, .783)],
	"solaire": [Vector4(1.109, 1.012, 0, .802)],
	"mistral": [Vector4(1.17, .947, .01, .947)],
	"bloc": [Vector4(1.195, .81, 0, .733), Vector4(1.196, .81, -.432, .394)],
	"mue-trailer": [Vector4(1.155, 1.295, -1.975, .653)],
	"dragon": [Vector4(1.159, .856, .025, .788)],
	"licorne": [Vector4(1.149, .971, .05, .987)],
	"neon": [Vector4(1.161, .969, .03, 1.047)],
	"dragster": [Vector4(1.114, 1.027, -.237, .75)],
	"militaire": [Vector4(1.18, .99, 0, .997)],
	"crs": [Vector4(1.14, .768, 0, .697)],
	"pompier": [Vector4(1.171, .747, .025, .653)],
}
# Couleurs du constructeur sur la surface, avant les coups de pinceau.
# Les valeurs conservent les ombres d’origine sur les passages de roue et les bas de caisse.
const SHADES := {
	"lagon": {"10d3b7": 1., "00788a": .73, "00566a": .58, "05536a": .5},
	"ecolier": {"ffbf1e": 1., "ff7515": .83, "ffda57": 1., "ffcf42": 1., "f6a215": .91,
		"ffc634": .97, "ffd438": 1., "ffc21f": 1., "ffc62c": 1.,
		"ffc326": 1., "ffcf3b": 1., "ffb518": .96, "d57e0e": .7, "ea5c0e": .68},
	"nocturne": {"6722ab": 1., "391961": .67, "c961d8": 1., "cc5edc": 1., "c254d2": .93,
		"9440b1": .75, "1d1545": .48, "251a4f": .57, "25194b": .53},
	"imperiale": {"0948a9": .84, "093282": .65, "00a8cc": 1.},
	"belvedere": {"11cab8": 1., "35dfcb": 1., "008c90": .74, "066975": .57},
	"lilas": {"d0015b": 1., "781440": .68, "a90f51": .8, "731142": .66, "610f41": .56,
		"741137": .69, "8b1645": .81, "600e33": .62, "8b1540": .77},
	"bivouac": {"076a45": .91, "378960": 1., "23664a": .79, "064e36": .63, "93d596": 1.,
		"74be82": .9},
	"solaire": {"ffce1d": 1., "ffba08": .91, "ffe14a": 1., "ff7921": .76},
	"mistral": {"ff4d3e": 1., "fa453e": .96, "e93535": .88, "ff7761": 1., "be253e": .71,
		"92162e": .62, "77142b": .5, "ff6753": 1.},
	"dragon": {"16bf91": 1., "079577": .78, "31d6a3": 1., "46ddaa": 1., "064d50": .55,
		"51dc9c": .9, "87f2be": 1.},
	"licorne": {"ff92c0": 1., "d94f8c": .72, "ff9ec7": .94, "ffc0d9": 1., "ef71a2": .82,
		"e2a2fb": 1., "df9bfd": 1., "d38cf4": .9, "bc6ee2": .83, "8442c7": .66, "a353da": .78},
	"neon": {"7426a3": .93, "3f1662": .65, "170b30": .74, "4b1976": .86,
		"8c35bf": .97, "ae51d9": 1., "531f70": .63},
	"dragster": {"ff711b": 1., "e4082d": .74, "eb4012": .89, "ff5415": .97, "860e26": .49,
		"ff2643": .84, "c70725": .62},
	"militaire": {"79982e": .9, "647e2a": .75, "154934": .48, "9bae37": 1., "879d34": .92,
		"266042": .63, "216142": .61, "5e8a31": .77, "566a21": .58, "0c372a": .37},
	"crs": {"1c3f88": .95, "376bbb": 1., "0f2653": .57, "18387a": .78, "264f9b": .93, "2c58a6": 1.},
	"pompier": {"f52a20": 1., "e6241a": .95, "b21124": .68, "910e20": .54, "d61b18": .81,
		"ff4831": 1., "c51817": .69},
}


static func shade(id: String, color: Color, enamel: bool) -> float:
	# Les pans chanfreinés du Bloc et les écailles de La Mue sont en dégradé.
	match id:
		"bloc":
			if color.h >= .032 and color.h <= .156 and color.s > .62 and color.v > .61:
				return minf(1., color.v * (.81 + color.h * 1.5))
		"mue":
			if enamel and color.h > .42 and color.h < .57 and color.s > .46:
				return clampf(.45 + color.v * .9, .51, 1.)
		_:
			return SHADES[id].get(color.to_html(false), 0.)
	return 0.


static func graphic(key: String, p: Vector3, ink: String, light: bool) -> bool:
	# Barycentre du triangle dans le repère du bus. Les liserés, vitrages, phares
	# et organes mobiles restent sur leur propre matériau et à leur propre pivot.
	var x := absf(p.x)
	var y := p.y
	var z := -p.z
	match key:
		"lagon":
			return x > 1.087 and x < 1.108 and y > .83 and y < 1.41 and absf(z) < 1.55
		"nocturne":
			return x > 1.207 and y > .74 and y < 1.497 and (ink.begins_with("ff") or ink == "f5a637")
		"imperiale":
			# Sous le bandeau des fenêtres, garder les bordures des passages de roue.
			if ink in ["07142d", "0d1c39"]:
				return x > 1.2 and absf(z) < .42 and y < 1.13
			return x > 1.171 and y > .65 and y < 1.391 and absf(z) < 1.42
		"belvedere", "belvedere-door_front", "belvedere-door_back":
			return x > 1.19 and x < 1.206 and y > .75 and y < 1.295 and ink in ["f13a29", "ff5839", "ffcf43", "fff1cb"]
		"lilas":
			return x > 1.114 and y > .602 and y < 1.067 and absf(z) < 1.075 and ink != "d0015b"
		"bivouac":
			return x > 1.181 and y < 1.44 and y > .76 and absf(z) < 1.19 and ink in ["ffb426", "076a45"]
		"solaire":
			return x > 1.103 and y > .6 and y < 1.41 and (absf(z) < .405 or ink in ["00ac9e", "09cfbc"])
		"mistral":
			return (x > 1.11 and absf(z + .085) < .24 and y > .85 and y < 1.32 and ink not in ["ff4d3e", "fa453e"]) \
				or (x > 1.153 and absf(z) < 1.78 and y > .922 and y < 1.29 and x < 1.206 and ink in ["47576c", "fffeee", "d4e5e9", "8aa7bb", "92162e", "be253e"])
		"bloc":
			return x > 1.18 and absf(z + .433) < .298 and ink == "fff0bc"
		"mue-trailer":
			return (x > 1.151 or (x > 1.128 and ink == "063e53")) and y > 1.1 and y < 1.523 \
				and z > -2.94 and z < -1.
		"dragon":
			return x > 1.15 and y > 1.04 and y < 1.43 and absf(z) < 1.056 and ink != "16bf91"
		"licorne":
			return x > 1.089 and x < 1.299 and y > .62 and y < 1.465 and absf(z) < 2.12 and ink in [
				"ff407c", "ff9e22", "ffe659", "36e0ce", "9550e8", "fffaf0", "fff0e4"]
		"neon":
			return light and x > 1.15 and y > .86 and y < 1.51
		"dragster":
			return x > 1.093 and x < 1.14 and absf(z - .142) < .394 and y > .86 and y < 1.65 and ink in ["211b2b", "fff1cd"]
		"militaire":
			return x > 1.173 and absf(z) < .71 and y > .632 and y < 1.361
	return false
