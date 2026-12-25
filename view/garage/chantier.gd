extends Node3D
const G = preload("res://view/garage/geometry.gd")
const K = Color("22243b")
const DARK = Color("172e43")
const STEEL = Color("33617b")
const RIM = Color("5395a2")
const METAL = Color("8da5b3")
const GOLD = Color("ffba1f")
const SUN = Color("ffdf47")
const AMBER = Color("d8741b")
const HOT = Color("ff5721")
const WHITE = Color("fff3db")
const RED = Color("c13b34")
const ORANGE = Color("eb6250")
const OAK = Color("d28b53")
const PINE = Color("e8ae63")
var g = G.new()
var e = G.new()
var rng = RandomNumberGenerator.new()


func _ready():
	rng.seed = 4924
	build_sky()
	workshop()
	crane()
	barricade()
	supplies()
	mesh_it(g, false)
	mesh_it(e, true)
	var env = WorldEnvironment.new()
	var world = Environment.new()
	world.background_mode = Environment.BG_COLOR
	world.background_color = Color("ffd399")
	world.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.ambient_light_color = Color("adc1ff")
	world.ambient_light_energy = 0.48
	world.ssao_enabled = true
	world.ssao_radius = 0.61
	world.ssao_intensity = 3.0
	env.environment = world
	add_child(env)
	var l = DirectionalLight3D.new()
	l.rotation_degrees = Vector3(-32, 53, 0)
	l.light_color = Color("ffe2aa")
	l.light_energy = 1.76
	l.shadow_enabled = true
	l.directional_shadow_max_distance = 36
	l.shadow_normal_bias = 0.35
	l.shadow_bias = 0.025
	add_child(l)


func mesh_it(b, glow):
	var m = MeshInstance3D.new()
	m.mesh = b.finish()
	var mat = StandardMaterial3D.new()
	mat.vertex_color_is_srgb = true
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.76
	if glow:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.material_override = mat
	add_child(m)


func build_sky():
	var gradient = [[-5, "ffe995"], [2, "ffdc90"], [4, "ffb18e"], [7, "dc96b2"], [11, "6386c9"], [17, "365daa"]]
	for i in range(gradient.size()-1):
		var a = gradient[i]
		var b = gradient[i+1]
		var p = e._vertices.size()
		e.quad(Vector3(-26, a[0], -27), Vector3(26, a[0], -27), Vector3(26, b[0], -27), Vector3(-26, b[0], -27), Color(a[1]))
		e._colors[p+2]=Color(b[1])
		e._colors[p+3]=Color(b[1])
	e.cylinder(Vector3(4.5, 4.0, -24), Vector3(4.5, 4.0, -23.9), 1.15, Color("fff5cb"), 32)
	for i in 12:
		var x = rng.randf_range(-18, 17)
		var y = rng.randf_range(3.88, 8.2)
		var w = rng.randf_range(1.0, 6.0)
		e.tri(Vector3(x-w, y, -22), Vector3(x+w, y+0.18, -22), Vector3(x, y+0.38, -22), Color("ffdaa2"))
	for j in 3:
		for i in 13:
			var x = -18+3.0*i
			var y = rng.randf_range(2.30, 5.75)-1.22*j
			var z = -21+j*4.0
			var top = Vector3(x, y, z)
			var lo = Vector3(x-6, -1, z+0.5)
			var mid = Vector3(x+1, -1, z+2)
			var right = Vector3(x+6, -1, z+0.5)
			e.tri(lo, mid, top, [Color("dd8c8d"), Color("aa7897"), Color("635a83")][j])
			e.tri(mid, right, top, [Color("ffb480"), Color("d08990"), Color("85688b")][j])
	for i in 57:
		var x = rng.randf_range(-12, 12)
		var z = rng.randf_range(-11, -9)
		var h = rng.randf_range(0.7, 2.3)
		e.cylinder(Vector3(x, -0.2, z), Vector3(x, h, z), h*0.24, Color("315265") if i%2 else Color("374968"), 6, 0)


func workshop():
	g.box(Vector3(0, -0.17, -2), Vector3(15, 0.32, 16), Color("9b8991"))
	for i in range(-4, 5): g.box(Vector3(1.8*i, -0.009, -1), Vector3(0.012, 0.003, 13), Color("5a5160"))
	for i in range(-4, 4): g.box(Vector3(0, -0.009, 1.8*i), Vector3(15, 0.003, 0.012), Color("5a5160"))
	for sign_x in [-1, 1]:
		g.box(Vector3(1.68*sign_x, -0.005, -0.3), Vector3(0.09, 0.01, 11), GOLD)
		for i in 8: g.box(Vector3(1.85*sign_x, -0.005, 4-i*1.24), Vector3(0.05, 0.01, 0.57), WHITE)
		var x = 5.1*sign_x
		g.box(Vector3(x, 0.6, -4), Vector3(0.16, 1.32, 10), STEEL)
		for i in 64: g.box(Vector3(x-sign_x*0.08, 0.56, 0.8-i*0.15), Vector3(0.07, 1.15, 0.055), RIM)
		for y in [1.22, 3.98]: g.box(Vector3(x, y, -4), Vector3(0.28, 0.18, 10), STEEL)
		for j in 3:
			var z = 0.75-3.45*(j+1)
			g.beam(Vector3(x, 1.24, z), Vector3(x, 3.99, z+3.45), 0.08, 0.09, STEEL)
			g.beam(Vector3(x, 3.99, z), Vector3(x, 1.24, z+3.45), 0.08, 0.09, STEEL)
	for j in 4:
		var z = 0.75-3.45*j
		for sign_x in [-1, 1]:
			var x = 4.75*sign_x
			g.box(Vector3(x, 2.40, z), Vector3(0.14, 4.8, 0.33), STEEL)
			for k in [-1, 1]: g.box(Vector3(x, 2.4, z+0.17*k), Vector3(0.38, 4.8, 0.07), RIM if k==1 else STEEL)
			g.box(Vector3(x, 0.1, z), Vector3(0.62, 0.2, 0.68), DARK, Basis.IDENTITY, 0.04)
			g.box(Vector3(x, 0.60, z), Vector3(0.43, 0.89, 0.47), GOLD)
			g.beam(Vector3(x, 2.99, z), Vector3(x-sign_x*1.32, 4.13, z), 0.18, 0.23, STEEL)
		for y in [4.13, 4.89]: g.box(Vector3(0, y, z), Vector3(9.8, 0.17, 0.33), STEEL)
		for i in 16: g.beam(Vector3(-4.8+i*0.6, 4.13+0.76*(i%2), z), Vector3(-4.8+(i+1)*0.6, 4.89-0.76*(i%2), z), 0.08, 0.08, RIM)
		for x in [-2.7, 0, 2.7]:
			g.box(Vector3(x, 3.98, z), Vector3(1.86, 0.14, 0.32), DARK)
			e.box(Vector3(x, 3.89, z), Vector3(1.72, 0.048, 0.29), Color("fff5c3"))
	for x in [-3.6, -1.7, 1.7, 3.6]:
		g.box(Vector3(x, 4.84, -4.1), Vector3(0.20, 0.26, 10.6), DARK)
	g.box(Vector3(0, 0.22, -7.95), Vector3(10, 0.48, 0.3), STEEL)



func stripe(x, y, z, w, h, n, bg, fg):
	g.box(Vector3(x, y, z), Vector3(w, h, 0.12), bg, Basis.IDENTITY, 0.017)
	var slant = h*0.68
	var spacing = (w-slant)/(n+0.5)
	var a = Vector3(x-0.5*w+spacing*0.24, y-h*0.47, z+0.063)
	for i in n:
		var offset = Vector3(slant, h*0.94, 0)
		var thick = Vector3(spacing*0.5, 0, 0)
		g.quad(a, a+thick, a+thick+offset, a+offset, fg)
		a.x+=spacing


func beam_red(pos, len_x):
	for y in [-0.11, 0.11]: g.box(pos+Vector3(0, y, 0), Vector3(len_x, 0.045, 0.28), ORANGE, Basis.IDENTITY, 0.006)
	g.box(pos, Vector3(len_x, 0.20, 0.05), RED)


func crane():
	var x = 3.12
	g.box(Vector3(0, 3.8, -1.7), Vector3(10, 0.26, 0.19), AMBER)
	for y in [3.65, 3.93]: g.box(Vector3(0, y, -1.7), Vector3(10, 0.07, 0.43), GOLD)
	g.box(Vector3(x, 3.68, -1.53), Vector3(1.02, 0.56, 0.54), GOLD, Basis.IDENTITY, 0.06)
	for k in [-1, 1]:
		g.cylinder(Vector3(x+k*0.31, 3.74, -1.31), Vector3(x+k*0.31, 3.74, -1.22), 0.14, K)
		g.cylinder(Vector3(x+k*0.31, 3.74, -1.24), Vector3(x+k*0.31, 3.74, -1.19), 0.065, METAL)
		g.cylinder(Vector3(x+k*0.22, 3.55, -1.6), Vector3(x+k*0.15, 2.52, -1.6), 0.032, K)
	g.box(Vector3(x, 2.49, -1.60), Vector3(0.61, 0.48, 0.43), AMBER, Basis.IDENTITY, 0.075)
	stripe(x, 2.49, -1.35, 0.58, 0.28, 3, GOLD, K)
	var hook = [Vector3(0, 2.32, 0), Vector3(0, 2.19, 0), Vector3(-0.15, 2.07, 0), Vector3(-0.14, 1.96, 0), Vector3(-0.08, 1.87, 0), Vector3(0.06, 1.87, 0), Vector3(0.14, 1.94, 0), Vector3(0.14, 2.04, 0)]
	for i in range(hook.size()-1):
		g.cylinder(Vector3(x, 0, -1.6)+hook[i], Vector3(x, 0, -1.6)+hook[i+1], 0.057, DARK, 8)
	for k in [-1, 1]:
		for w in [-1, 1]: g.cylinder(Vector3(x, 1.90, -1.59), Vector3(x+k*0.95, 1.35, -1.59+0.18*w), 0.025, K)
		g.box(Vector3(x+k*0.95, 1.23, -1.59), Vector3(0.09, 0.31, 0.376), K)
	beam_red(Vector3(x, 1.24, -1.59), 2.87)


func cone(x, z, s = 1.0):
	var frame = Transform3D(Basis(Vector3.UP, 0.28).scaled(Vector3(s, s, s)), Vector3(x, 0, z))
	g.frame = frame
	g.box(Vector3(0, 0.05, 0), Vector3(0.64, 0.1, 0.64), K, Basis.IDENTITY, 0.035)
	g.box(Vector3(0, 0.105, 0), Vector3(0.55, 0.04, 0.55), HOT, Basis.IDENTITY, 0.016)
	var heights = [0.1, 0.32, 0.44, 0.55, 0.66, 0.86]
	for i in 5:
		var a = heights[i]
		var b = heights[i+1]
		g.cylinder(Vector3(0, a, 0), Vector3(0, b, 0), 0.261-a*0.23, HOT if i%2==0 else WHITE, 10, 0.261-b*0.23)
	g.cylinder(Vector3(0, 0.86, 0), Vector3(0, 0.864, 0), 0.042, AMBER)
	g.frame = Transform3D.IDENTITY


func barricade():
	for k in [-1, 1]:
		var x = k*1.35
		var z = 1.6
		g.box(Vector3(x, 0.085, z), Vector3(0.4, 0.17, 0.75), K, Basis.IDENTITY, 0.055)
		g.box(Vector3(x, 0.58, z), Vector3(0.14, 1.08, 0.13), WHITE, Basis.IDENTITY, 0.015)
		for t in [-1, 1]: g.beam(Vector3(x, 0.56, z), Vector3(x, 0.1, z+t*0.32), 0.07, 0.07, STEEL)
		g.box(Vector3(x, 1.13, z), Vector3(0.21, 0.11, 0.24), K, Basis.IDENTITY, 0.028)
		g.cylinder(Vector3(x, 1.16, z), Vector3(x, 1.31, z), 0.089, HOT, 12, 0.079)
		e.cylinder(Vector3(x, 1.2, z), Vector3(x, 1.28, z), 0.094, Color("ffcf45"), 12, 0.087)
		g.cylinder(Vector3(x, 1.31, z), Vector3(x, 1.34, z), 0.079, HOT, 12, 0.051)
	for y in [0.42, 0.89]:
		stripe(0, y, 1.72, 3.26, 0.295, 10, GOLD, K)
		for s in [-1, 1]: g.cylinder(Vector3(s*1.533, y, 1.78), Vector3(s*1.533, y, 1.801), 0.036, WHITE, 6)
	cone(-2.01, 2.04)
	cone(2.18, 2.36, 1.18)
	cone(2.57, 0.46, 0.88)
	cone(-2.1, -1.75, 0.91)


func supplies():
	for x in [-4.3, -2.62]:
		for z in [-2.5, -4]:
			g.cylinder(Vector3(x, 0, z), Vector3(x, 3.99, z), 0.055, ORANGE)
			for y in [0.16, 1.27, 2.81, 3.5]:
				g.cylinder(Vector3(x, y-0.07, z), Vector3(x, y+0.07, z), 0.075, GOLD)
				g.cylinder(Vector3(-4.3, y, z), Vector3(-2.62, y, z), 0.038, RED)
				g.cylinder(Vector3(x, y, -4), Vector3(x, y, -2.5), 0.038, RED)
	for k in [-1, 1]:
		for i in 2:
			var y = [0.16, 1.27, 2.81]
			g.cylinder(Vector3(-3.46+k*0.84, y[i], -2.52), Vector3(-3.46-k*0.84, y[i+1], -2.52), 0.029, METAL)
	for y in [1.32, 2.88]: g.box(Vector3(-3.46, y, -3.18), Vector3(1.94, 0.088, 1.66), OAK)
	for k in [-1, 1]: g.box(Vector3(-3.21+k*0.245, 1.49, -1.68), Vector3(0.09, 3.19, 0.10), GOLD, Basis(Vector3.RIGHT, -0.28))
	for i in 10: g.box(Vector3(-3.21, 0.22+0.296*i, -1.33-0.084*i), Vector3(0.45, 0.054, 0.085), METAL)
	for stack in [Vector3(-3.35, 0, 1.5), Vector3(3.92, 0, 1.25)]:
		for i in 2:
			for j in 3: g.box(stack+Vector3(-0.78+j*0.78, 0.095+i*0.27, 0), Vector3(0.16, 0.18, 1.35), OAK)
			for j in 6: g.box(stack+Vector3(0, 0.21+i*0.27, -0.55+j*0.22), Vector3(1.87, 0.08, 0.189), PINE if j%2==0 else OAK, Basis.IDENTITY, 0.012)
	for i in 3:
		for j in range(4-i):
			var x = -3.84+j*0.344+i*0.172
			var y = 0.683+i*0.294
			g.tube(Vector3(x, y, 0.80), Vector3(x, y, 2.18), 0.17, 0.135, METAL, 12)
	for i in 3:
		for j in 4: beam_red(Vector3(3.96, 0.685+i*0.26, 0.77+j*0.31), 1.85)
