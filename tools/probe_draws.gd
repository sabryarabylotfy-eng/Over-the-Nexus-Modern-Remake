extends SceneTree
const Session = preload("res://scripts/ocg_duel_session.gd")
const DECK := [46986414,46986414,46986414,46986414,46986414,55144522,55144522,55144522,83764718,83764718,26202165,26202165,26202165,54652250,54652250,89631139,89631139,89631139,89631139,89631139,46986414,46986414,46986414,46986414,46986414,55144522,55144522,26202165,26202165,26202165,54652250,54652250,54652250,89631139,89631139,89631139,46986414,46986414,46986414,55144522,55144522,55144522]

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var duel: Object = ClassDB.instantiate("OCGDuel")
	print("open=", duel.call("open", 11, ProjectSettings.globalize_path("res://cardscripts"), ProjectSettings.globalize_path("res://cards.bin")))
	var deck := PackedInt32Array(DECK)
	duel.call("add_deck", 0, deck)
	duel.call("add_deck", 1, deck)
	duel.call("start")
	print("seat_open=", duel.call("seat_open", 11))
	var s = Session.new()
	for step in range(6):
		for seat in [0, 1]:
			var r: Dictionary = s.poll_seat(duel, seat)
			var types := []
			for e in r.get("events", []):
				types.append("%s:%s" % [str(e.get("kind", "")), str(e.get("type", ""))])
			print("step %d seat %d ok=%s pid=%d events=%s" % [step, seat, str(r.get("ok")), int(r.get("prompt_id", 0)), str(types)])
			for e in r.get("events", []):
				if int(e.get("type", -1)) == 90:
					var b: PackedByteArray = e.get("body", PackedByteArray())
					print("   DRAW seat %d size=%d bytes=%s" % [seat, b.size(), str(b.slice(0, mini(16, b.size())))])
	quit(0)
