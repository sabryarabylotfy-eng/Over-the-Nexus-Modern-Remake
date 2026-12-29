extends RefCounted
class_name OCGDuelSession
## Narrow session boundary between the host-bound seat surface and the game.
## The game reads a seat with OCGDuel.seat_view() and answers it with
## OCGDuel.seat_answer(); there is no raw stream to poll and no bare respond().
## It frames each fresh process batch and exposes only verified idle/battle prompts.
## Menu response encoding is limited to verified core contracts and listed legal choices.

const Stream = preload("res://scripts/ocg_message_stream.gd")
const Decoder = preload("res://scripts/ocg_prompt_decoder.gd")

var _stream = Stream.new()
var _decoder = Decoder.new()

func poll_seat(duel: Object, seat: int) -> Dictionary:
	if duel == null or not duel.has_method("seat_view"):
		return _failure("A valid OCGDuel-like object with seat_view() is required.")
	if seat < 0 or seat > 1:
		return _failure("Seat must be 0 or 1.")
	var view: Variant = duel.call("seat_view", seat)
	if typeof(view) != TYPE_DICTIONARY:
		return _failure("OCGDuel.seat_view() did not return a dictionary.")
	if not bool(view.get("ok", false)):
		var refused := _failure(str(view.get("error", "the seat view was refused")))
		# A refused view is a transport-level refusal, not a bad prompt: keep the
		# code and the offending message type so the caller can tell a transient
		# refusal from a state the duel cannot recover from.
		refused["code"] = int(view.get("code", 0))
		refused["refused_type"] = int(view.get("refused_type", 0))
		return refused
	var batch: Variant = view.get("bytes", PackedByteArray())
	if typeof(batch) != TYPE_PACKED_BYTE_ARRAY:
		return _failure("OCGDuel.seat_view() did not carry a byte array.")
	var result: Dictionary = ingest_batch(batch)
	if bool(result.get("ok", false)):
		result["prompt_id"] = int(view.get("prompt_id", 0))
		result["is_retry"] = bool(view.get("is_retry", false))
		result["seat"] = seat
	return result

func answer(duel: Object, seat: int, prompt_id: int, response: PackedByteArray) -> Dictionary:
	if duel == null or not duel.has_method("seat_answer"):
		return _response_failure("A valid OCGDuel-like object with seat_answer() is required.")
	if prompt_id <= 0:
		return _response_failure("An answer needs the prompt id the host handed out.")
	if response.is_empty():
		return _response_failure("An answer needs at least one byte.")
	var code: Variant = duel.call("seat_answer", seat, prompt_id, response)
	if typeof(code) != TYPE_INT:
		return _response_failure("OCGDuel.seat_answer() did not return a result code.")
	if int(code) != 0:
		var reason: Variant = duel.call("last_error") if duel.has_method("last_error") else ""
		return {"ok": false, "response": response, "packed_value": 0, "code": int(code), "error": str(reason)}
	return {"ok": true, "response": response, "packed_value": 0, "code": 0, "error": ""}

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
			# The prompt carries its own message type: the answer shape depends
			# on it, and a prompt without one cannot be answered safely.
			var prompt: Dictionary = decoded.prompt
			prompt["type"] = message_type
			events.append({
				"kind": "prompt",
				"prompt": prompt,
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

func encode_idle_choice(prompt: Dictionary, action_type: int, index: int = 0) -> Dictionary:
	if str(prompt.get("kind", "")) != "idle":
		return _response_failure("An idle prompt is required.")
	if action_type < 0 or action_type > 8:
		return _response_failure("Idle action type must be between 0 and 8.")
	if action_type <= 4:
		var lists: Array = prompt.get("lists", [])
		if lists.size() != 5:
			return _response_failure("Idle prompt does not contain the five verified action lists.")
		return _encode_indexed_choice(action_type, index, lists[action_type])
	if action_type == 5:
		return _encode_indexed_choice(action_type, index, prompt.get("chains", []))
	if index != 0:
		return _response_failure("Phase/end/shuffle choices do not take an entry index.")
	var flag_name := "to_battle" if action_type == 6 else ("to_end" if action_type == 7 else "can_shuffle")
	var flag_value: Variant = prompt.get(flag_name, false)
	if typeof(flag_value) != TYPE_BOOL or not flag_value:
		return _response_failure("The requested idle action is not offered by this prompt.")
	return _encode_command(action_type, 0)

## MSG_SELECT_OPTION answers with a four-byte index. The core reads
## returns.at<int32_t>(0) (playerop.cpp), so a one-byte answer leaves the rest of
## the int32 zero and the engine takes option 0 whatever was sent. Proven on a
## real prompt: index 1 sent as one byte resolved option 0 every time.
func encode_option_choice(index: int) -> Dictionary:
	if index < 0:
		return _response_failure("The option index must not be negative.")
	var response := PackedByteArray()
	response.resize(4)
	response.encode_s32(0, index)
	return {"ok": true, "response": response, "packed_value": index, "error": ""}

func encode_battle_choice(prompt: Dictionary, action_type: int, index: int = 0) -> Dictionary:
	if str(prompt.get("kind", "")) != "battle":
		return _response_failure("A battle prompt is required.")
	if action_type < 0 or action_type > 3:
		return _response_failure("Battle action type must be between 0 and 3.")
	if action_type == 0:
		return _encode_indexed_choice(action_type, index, prompt.get("chains", []))
	if action_type == 1:
		return _encode_indexed_choice(action_type, index, prompt.get("attacks", []))
	if index != 0:
		return _response_failure("Main 2/end-phase choices do not take an entry index.")
	var flag_name := "to_main2" if action_type == 2 else "to_end"
	var flag_value: Variant = prompt.get(flag_name, false)
	if typeof(flag_value) != TYPE_BOOL or not flag_value:
		return _response_failure("The requested battle action is not offered by this prompt.")
	return _encode_command(action_type, 0)

func _encode_indexed_choice(action_type: int, index: int, entries: Variant) -> Dictionary:
	if typeof(entries) != TYPE_ARRAY:
		return _response_failure("Prompt action entries are malformed.")
	if index < 0 or index >= entries.size():
		return _response_failure("The selected action index is outside the prompt's legal entries.")
	return _encode_command(action_type, index)

func _encode_command(action_type: int, index: int) -> Dictionary:
	# The pinned core reads returns.at<int32_t>(0): low 16 bits are the
	# command type and high 16 bits are the selected entry index.
	if index < 0 or index > 0x7fff:
		return _response_failure("The selected action index cannot be represented safely.")
	var packed_value := action_type | (index << 16)
	var response := PackedByteArray()
	response.resize(4)
	response.encode_s32(0, packed_value)
	return {"ok": true, "response": response, "packed_value": packed_value, "error": ""}

func _response_failure(reason: String) -> Dictionary:
	return {"ok": false, "response": PackedByteArray(), "packed_value": 0, "error": reason}

func reset() -> void:
	_stream.reset()

func pending_byte_count() -> int:
	return _stream.pending_byte_count()

func _failure(reason: String) -> Dictionary:
	return {"ok": false, "events": [], "pending_bytes": _stream.pending_byte_count(), "error": reason}
