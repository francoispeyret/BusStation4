function track(i, prop, keys) {
  return `tracks/${i}/type = "value"
tracks/${i}/imported = false
tracks/${i}/enabled = true
tracks/${i}/path = NodePath("Paupieres:${prop}")
tracks/${i}/interp = 0
tracks/${i}/loop_wrap = false
tracks/${i}/keys = {
"times": PackedFloat32Array(${keys.map((e) => e[0]).join(', ')}),
"transitions": PackedFloat32Array(${keys.map((e) => 1).join(', ')}),
"update": 1,
"values": [${keys.map((e) => e[1]).join(', ')}]
}
`;
}

module.exports = function animation(placements, frames, total, fps) {
  return `[gd_resource type="AnimationLibrary" load_steps=3 format=3]

[sub_resource type="Animation" id="Animation_initiale"]
resource_name = "RESET"
length = 0.001
${track(0, 'position', placements.slice(0, 1))}${track(1, 'frame', frames.slice(0, 1))}
[sub_resource type="Animation" id="Animation_boucle"]
resource_name = "Clignements"
length = ${total / fps}
loop_mode = 1
step = ${1 / fps}
${track(0, 'position', placements)}${track(1, 'frame', frames)}
[resource]
_data = {
&"Clignements": SubResource("Animation_boucle"),
&"RESET": SubResource("Animation_initiale")
}
`;
};
