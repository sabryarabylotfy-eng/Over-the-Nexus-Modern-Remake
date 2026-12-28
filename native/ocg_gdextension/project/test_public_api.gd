extends SceneTree
## Production API gate: raw shared OCG buffers and unrestricted responses must
## not be callable from GDScript. The separate integration-test build opts in
## to those methods only for the private native proof harness.

func _init() -> void:
    var duel := OCGDuel.new()
    var forbidden := ["process", "respond", "query_location"]
    var allowed := ["open", "add_deck", "start", "script_misses", "missing_cards", "last_error"]
    var failures := 0
    for method_name in forbidden:
        if duel.has_method(method_name):
            push_error("Production OCGDuel unexpectedly exposes raw method: " + method_name)
            failures += 1
        else:
            print("PASS: production API does not expose " + method_name)

    # Exact allowlist: catches future raw methods even if they use a new name.
    for method_info in ClassDB.class_get_method_list("OCGDuel", true):
        var method_name: String = method_info.name
        if not allowed.has(method_name):
            push_error("Production OCGDuel exposes an unapproved method: " + method_name)
            failures += 1
    for method_name in allowed:
        if not duel.has_method(method_name):
            push_error("Production OCGDuel is missing an approved method: " + method_name)
            failures += 1
    if failures == 0:
        print("PASS: production GDScript surface blocks raw OCG APIs")
        quit(0)
    else:
        quit(1)
