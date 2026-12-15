extends Node3D
## Prefabs for the winter village. Each architecture variant uses one
## pre-baked indexed surface, shared by every instance in the world.
const MODELS := [
	[preload("res://village/house0.res"), preload("res://village/house1.res"),
	 preload("res://village/house2.res"), preload("res://village/house3.res")],
	[preload("res://village/barn0.res"), preload("res://village/barn1.res")],
	[preload("res://village/church0.res")],
	[preload("res://village/ruin0.res"), preload("res://village/ruin1.res")]
]
const LABELS := ["Maison","Grange","Église","Ruines"]
static var masonry: ShaderMaterial

func house(kind: int, seed_id: int) -> Node3D:
	if masonry == null:
		masonry = ShaderMaterial.new()
		masonry.shader = preload("res://village/masonry.gdshader")
		masonry.set_shader_parameter("limestone", preload("res://village/limestone.png"))
		masonry.set_shader_parameter("slate", preload("res://village/slate.png"))
		masonry.set_shader_parameter("timber", preload("res://village/timber.png"))
		masonry.set_shader_parameter("plaster", preload("res://village/render.png"))
	var visual := MeshInstance3D.new()
	var variant := posmod(seed_id, MODELS[kind].size())
	visual.mesh = MODELS[kind][variant]
	visual.material_override = masonry
	visual.name = LABELS[kind] + "_" + str(seed_id)
	return visual
