extends RefCounted
class_name OCGMessageStream
## Incremental decoder for ocg_bridge's length-prefixed OCG message batches.
## Frame format: little-endian uint32 byte length, then type byte + message body.
## This layer only frames messages; message-specific layouts belong in typed decoders.

const MAX_MESSAGE_BYTES := 16 * 1024 * 1024

var _pending := PackedByteArray()
var last_error := ""

func feed(chunk: PackedByteArray) -> Array[Dictionary]:
	last_error = ""
	var decoded: Array[Dictionary] = []
	if chunk.is_empty():
		return decoded
	if _pending.size() + chunk.size() > MAX_MESSAGE_BYTES * 2:
		last_error = "OCG message buffer exceeded the safety limit."
		_pending.clear()
		return decoded
	_pending.append_array(chunk)

	var offset := 0
	while _pending.size() - offset >= 4:
		var message_size := _pending.decode_u32(offset)
		if message_size < 1:
			last_error = "OCG message frame has an invalid zero-length payload."
			_pending.clear()
			return []
		if message_size > MAX_MESSAGE_BYTES:
			last_error = "OCG message frame exceeds the 16 MiB safety limit."
			_pending.clear()
			return []
		if _pending.size() - offset - 4 < message_size:
			break

		var message := _pending.slice(offset + 4, offset + 4 + message_size)
		decoded.append({
			"type": int(message[0]),
			"body": message.slice(1),
			"raw": message
		})
		offset += 4 + message_size

	if offset > 0:
		_pending = _pending.slice(offset)
	return decoded

func pending_byte_count() -> int:
	return _pending.size()

func reset() -> void:
	_pending.clear()
	last_error = ""
