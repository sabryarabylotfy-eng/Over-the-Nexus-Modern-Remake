extends RefCounted
class_name OCGDuelSession
## Narrow session boundary between OCGDuel.process() and the game.
## It frames each fresh process batch and exposes only verified idle/battle prompts.
## It deliberately does not encode responses or invent actions.

const Stream = preload("res://scripts/ocg_message_stream.gd")
const Decoder = preload("res://scripts/ocg_prompt_decoder.gd")

var _stream = Stream.new()
var _decoder = Decoder.new()

func poll(duel: Object) -> Dictionary:
	if duel == null or not duel.has_method("process"):
		return _failure("A valid OCGDuel-like object with process() is required.")
	var batch: Variant = duel.call("process")
	if typeof(batch) != TYPE_PACKED_BYTE_ARRAY:
		return _failure("OCGDuel.process() did not return PackedByteArray.")
	return ingest_batch(batch)

func ingest_batch(batch: PackedByteArray) -> Dictionary:
	var frames: Array[Dictionary] = _stream.feed(batch)
	if not _stream.last_error.is_empty():
		return _failure(_stream.last_error)

	var events: Array[Dictionary] = []
	for frame in frames:
		var message_type := int(frame.get("type", -1))
		if message_type == 10 or message_type == 11:
			var decoded: Dictionary = _decoder.decode(frame)
			if not bool(decoded.get("ok", false)):
				return _failure("Invalid OCG prompt type %d: %s" % [message_type, str(decoded.get("error", "unknown decoder error"))])
			events.append({
				"kind": "prompt",
				"prompt": decoded.prompt,
				"raw": frame.get("raw", PackedByteArray())
			})
		else:
			# Other OCG messages are preserved as opaque events. They are not
			# classified as prompts or converted into player actions here.
			events.append({
				"kind": "raw_message",
				"type": message_type,
				"body": frame.get("body", PackedByteArray()),
				"raw": frame.get("raw", PackedByteArray())
			})
	return {"ok": true, "events": events, "pending_bytes": _stream.pending_byte_count(), "error": ""}

func reset() -> void:
	_stream.reset()

func pending_byte_count() -> int:
	return _stream.pending_byte_count()

func _failure(reason: String) -> Dictionary:
	return {"ok": false, "events": [], "pending_bytes": _stream.pending_byte_count(), "error": reason}
