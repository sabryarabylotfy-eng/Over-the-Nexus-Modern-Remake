extends SceneTree
## Throwaway: where the bolt starts relative to the player's monster2 quad.
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var field = load("res://scenes/duel/duel_field.tscn").instantiate()
	field.set("deck_path", "user://tests/no_such_deck.json")
	root.add_child(field)
	await process_frame
	var cells: Dictionary = field.zone_cells()
	var quad: PackedVector2Array = field.zone_quad(cells["player/monster2"])
	print("MONSTER2_QUAD %s" % str(quad))
	print("WIDTH_TOP %.2f WIDTH_BOTTOM %.2f" % [(quad[1] - quad[0]).length(), (quad[2] - quad[3]).length()])
	print("CENTRE %s" % str((quad[0] + quad[1] + quad[2] + quad[3]) / 4.0))
	field.announce_attack("monster2", 0)
	await process_frame
	var effects = field.get("_effects")
	var from: Vector2 = effects.last_event.get("from", Vector2.ZERO)
	var to: Vector2 = effects.last_event.get("to", Vector2.ZERO)
	print("BOLT_FROM %s" % str(from))
	print("BOLT_TO %s" % str(to))
	print("INSIDE_MONSTER2 %s" % str(Geometry2D.is_point_in_polygon(from, quad)))
	var rival_quad: PackedVector2Array = field.zone_quad(cells["rival/monster2"])
	print("RIVAL_MONSTER2_CENTRE %s" % str((rival_quad[0] + rival_quad[1] + rival_quad[2] + rival_quad[3]) / 4.0))
	print("LANDS_IN_RIVAL_ROW %s" % str(Geometry2D.is_point_in_polygon(to, rival_quad)))
	field.free()
	quit(0)
