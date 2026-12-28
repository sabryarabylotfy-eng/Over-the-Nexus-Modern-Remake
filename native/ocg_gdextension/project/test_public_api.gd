extends SceneTree
## Production API gate: raw shared OCG buffers and unrestricted responses must
## not be callable from GDScript. The separate integration-test build opts in
## to those methods only for the private native proof harness.

func _init() -> void:
    var duel := OCGDuel.new()
    var forbidden := ["process", "respond", "query_location"]
    var failures := 0
    for method_name in forbidden:
        if duel.has_method(method_name):
            push_error("Production OCGDuel unexpectedly exposes raw method: " + method_name)
            failures += 1
        else:
            print("PASS: production API does not expose " + method_name)
    if failures == 0:
        print("PASS: production GDScript surface blocks raw OCG APIs")
        quit(0)
    else:
        quit(1)
