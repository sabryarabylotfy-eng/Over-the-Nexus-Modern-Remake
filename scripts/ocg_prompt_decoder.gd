extends RefCounted
class_name OCGPromptDecoder
## Decodes only the two menu prompts whose layouts are documented and exercised
## by the pinned native proof harness. Entry payloads remain opaque bytes.

const MAX_ENTRIES := 4096

func decode(message: Dictionary) -> Dictionary:
	var message_type := int(message.get("type", -1))
	var body: PackedByteArray = message.get("body", PackedByteArray())
	if message_type != 10 and message_type != 11:
		return _failure("Unsupported OCG prompt type: %d" % message_type)
	if body.is_empty():
		return _failure("Prompt body is missing its player byte.")

	if int(body[0]) > 1:
		return _failure("Prompt player id must be 0 or 1.")

	var cursor := 1
	var result := {
		"player": int(body[0]),
		"kind": "battle" if message_type == 10 else "idle"
	}

	if message_type == 11:
		var lists: Array = []
		var entry_sizes := [10, 10, 7, 10, 10]
		for entry_size in entry_sizes:
			var parsed := _read_entries(body, cursor, entry_size)
			if not parsed.ok:
				return _failure(parsed.error)
			lists.append(parsed.items)
			cursor = parsed.next
		var chains := _read_entries(body, cursor, 19)
		if not chains.ok:
			return _failure(chains.error)
		cursor = chains.next
		if cursor + 3 != body.size():
			return _failure("Idle prompt has an invalid trailing flag section.")
		if not _flags_are_binary(body, cursor, 3):
			return _failure("Idle prompt flags must be 0 or 1.")
		result["lists"] = lists
		result["chains"] = chains.items
		result["to_battle"] = body[cursor] == 1
		result["to_end"] = body[cursor + 1] == 1
		result["can_shuffle"] = body[cursor + 2] == 1
	else:
		var chains := _read_entries(body, cursor, 19)
		if not chains.ok:
			return _failure(chains.error)
		cursor = chains.next
		var attacks := _read_entries(body, cursor, 8)
		if not attacks.ok:
			return _failure(attacks.error)
		cursor = attacks.next
		if cursor + 2 != body.size():
			return _failure("Battle prompt has an invalid trailing flag section.")
		if not _flags_are_binary(body, cursor, 2):
			return _failure("Battle prompt flags must be 0 or 1.")
		result["chains"] = chains.items
		result["attacks"] = attacks.items
		result["to_main2"] = body[cursor] == 1
		result["to_end"] = body[cursor + 1] == 1

	return {"ok": true, "prompt": result, "error": ""}

func _read_entries(body: PackedByteArray, cursor: int, entry_size: int) -> Dictionary:
	if cursor + 4 > body.size():
		return {"ok": false, "error": "Prompt ended before an entry count."}
	var count := int(body.decode_u32(cursor))
	cursor += 4
	if count > MAX_ENTRIES:
		return {"ok": false, "error": "Prompt entry count exceeds the safety limit."}
	var byte_count := count * entry_size
	if cursor + byte_count > body.size():
		return {"ok": false, "error": "Prompt entry list is truncated."}
	var items: Array[PackedByteArray] = []
	for index in range(count):
		var start := cursor + index * entry_size
		items.append(body.slice(start, start + entry_size))
	return {"ok": true, "items": items, "next": cursor + byte_count}

func _flags_are_binary(body: PackedByteArray, cursor: int, count: int) -> bool:
	for index in range(count):
		if body[cursor + index] > 1:
			return false
	return true

func _failure(reason: String) -> Dictionary:
	return {"ok": false, "prompt": {}, "error": reason}
