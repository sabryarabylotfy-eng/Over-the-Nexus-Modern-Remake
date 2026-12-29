extends Node
## Applies the cel material to every shaded surface in the scene, keeping each
## material's own colour. Unshaded materials (the ink hulls, contact patches,
## glows) and transparent ones are left exactly as they are.

const CEL := preload("res://shaders/cel.gdshader")

func _ready() -> void:
	# The town's dressing builds its meshes in its own _ready, so this runs after
	# a frame rather than in the same one.
	await get_tree().process_frame
	# From the scene root, not from this node: this script only owns itself.
	apply_to(get_parent() if get_parent() != null else self)

func apply_to(node: Node) -> void:
	var swapped := 0
	for mesh in node.find_children("*", "MeshInstance3D", true, false):
		var source: Variant = (mesh as MeshInstance3D).material_override
		if source is StandardMaterial3D:
			var std := source as StandardMaterial3D
			if std.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED \
					and std.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED \
					and not std.emission_enabled:
				var cel := ShaderMaterial.new()
				cel.shader = CEL
				cel.set_shader_parameter("albedo", std.albedo_color)
				mesh.material_override = cel
				swapped += 1
	print("CEL swapped=%d" % swapped)
