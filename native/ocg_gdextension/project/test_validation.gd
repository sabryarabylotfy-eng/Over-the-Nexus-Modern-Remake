extends SceneTree

# Proves the wrapper rejects bad input instead of continuing with it.
# Every case below must fail with a non-empty reason.

var failures := 0

func expect(cond: bool, what: String, reason: String) -> void:
    if cond:
        print("  ok   %s -> %s" % [what, reason])
    else:
        failures += 1
        print("  FAIL %s -> %s" % [what, reason])

func _init() -> void:
    var scripts := ProjectSettings.globalize_path("res://scripts")

    print("missing card file")
    var a := OCGDuel.new()
    var ok := a.open(1, scripts, ProjectSettings.globalize_path("res://nope.bin"))
    expect(not ok and a.last_error() != "", "open", a.last_error())

    print("truncated card file")
    var b := OCGDuel.new()
    var ok2 := b.open(1, scripts, ProjectSettings.globalize_path("res://truncated.bin"))
    expect(not ok2 and b.last_error() != "", "open", b.last_error())

    print("wrong scripts directory")
    var c := OCGDuel.new()
    var ok3 := c.open(1, ProjectSettings.globalize_path("res://nowhere"), ProjectSettings.globalize_path("res://cards.bin"))
    expect(not ok3 and c.last_error() != "", "open", c.last_error())

    print("deck validation")
    var d := OCGDuel.new()
    var ok4 := d.open(1, scripts, ProjectSettings.globalize_path("res://cards.bin"))
    expect(ok4, "open good file", d.last_error())
    expect(not d.add_deck(2, PackedInt32Array([46986414])), "team 2", d.last_error())
    expect(not d.add_deck(0, PackedInt32Array([])), "empty deck", d.last_error())
    var big := PackedInt32Array()
    for i in range(201):
        big.append(46986414)
    expect(not d.add_deck(0, big), "201 cards", d.last_error())
    var bad := PackedInt32Array([46986414, 0])
    expect(not d.add_deck(0, bad), "zero card id", d.last_error())
    expect(d.add_deck(0, PackedInt32Array([46986414])), "valid deck", "accepted")

    print("")
    if failures == 0:
        print("all validation cases passed")
        quit(0)
    else:
        print("%d validation cases FAILED" % failures)
        quit(1)
