extends SceneTree
## Nothing in the lit band may carry an albedo above 0.85.
##
## This exists because the town went to paper twice in one day. The shop's glass
## at 0.62-0.86 and the cream at 0.910 both landed on 255 once the cel lit band
## was applied, and a wall that clips has no shade side to speak of. The ceiling
## is the rule; these are the numbers that taught it:
##
##   glass  0.30-0.51
##   cream  0.82
##
## The check reads the albedo the cel material actually carries, not the colour
## constant, so a material that bypasses the palette still has to answer.

const CEILING := 0.85
const EPSILON := 0.005

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _expect(condition: bool, what: String) -> void:
	if condition:
		print("PASS: " + what)
	else:
		failures += 1
		push_error("FAIL: " + what)

func _run() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(scene)
	for i in range(6):
		await process_frame

	var checked := 0
	var over: Array[String] = []
	for mesh in get_root().find_children("*", "MeshInstance3D", true, false):
		var material: Variant = (mesh as MeshInstance3D).material_override
		if not (material is ShaderMaterial):
			continue
		var shader_material := material as ShaderMaterial
		if shader_material.shader == null:
			continue
		if not shader_material.shader.resource_path.ends_with("cel.gdshader"):
			continue
		checked += 1
		var albedo: Variant = shader_material.get_shader_parameter("albedo")
		if not (albedo is Color):
			continue
		var colour := albedo as Color
		var highest := maxf(colour.r, maxf(colour.g, colour.b))
		if highest > CEILING + EPSILON:
			over.append("%s %.3f" % [String(mesh.name), highest])

	_expect(checked > 100, "the town's cel surfaces were found (%d)" % checked)
	var detail := "none" if over.is_empty() else ", ".join(over)
	_expect(over.is_empty(), "no cel albedo is above %.2f (%s)" % [CEILING, detail])

	if failures == 0:
		print("PALETTE CEILING TESTS PASSED")
	else:
		push_error("PALETTE CEILING TESTS FAILED: %d" % failures)
	quit(0 if failures == 0 else 1)
