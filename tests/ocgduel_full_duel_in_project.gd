extends SceneTree

## Drives a real duel through the seat surface only.
##
## There is no `process()` and no `respond()`: each seat is read with
## `seat_view(seat)` and answered with `seat_answer(seat, prompt_id, bytes)`.
## A prompt the host did not hand out cannot be answered, an answer cannot be
## replayed, and a card query is relative to the seat that asked for it.
##
## Ported from native/ocg_gdextension/project/test_duel.gd so the full duel runs
## against the main game project. It needs the built extension and the ignored
## res://ocg/ data staged (see .github/workflows/gdextension.yml).
##
## Run: godot --headless --path . --script res://tests/ocgduel_full_duel_in_project.gd -- --seed=11

const DECK := [46986414,46986414,46986414,46986414,46986414, 55144522,55144522,55144522, 83764718,83764718, 26202165,26202165,26202165, 54652250,54652250, 89631139,89631139,89631139,89631139,89631139, 46986414,46986414,46986414,46986414,46986414, 55144522,55144522, 26202165,26202165,26202165, 54652250,54652250,54652250, 89631139,89631139,89631139, 46986414,46986414,46986414, 55144522,55144522,55144522]

const SEAT_OK := 0
const SEAT_BAD_TOKEN := 1
const SEAT_NO_PROMPT := 2
const SEAT_STALE_PROMPT := 3
const SEAT_ALREADY_ANSWERED := 4
const SEAT_BAD_ARGUMENT := 5

const AI_QUERY_FLAGS := 0x1 | 0x2 | 0x10 | 0x40 | 0x80 | 0x100 | 0x200 | 0x4000 | 0x20000 | 0x80000 | 0x100000

# The driver always takes the first legal action, so a card that hands the same
# monster back every turn could summon for ever. Same limit as the C host driver.
const IDLE_STREAK_LIMIT := 200

var failures := 0

func fail(code: int, message: String) -> void:
	push_error(message)
	failures += 1
	quit(code)

func u32(b: PackedByteArray, o: int) -> int:
	return b.decode_u32(o)

func i32v(v: int) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(4)
	b.encode_s32(0, v)
	return b

func seed_from_args() -> int:
	var seed_value := 11
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			seed_value = int(arg.substr(7))
	return seed_value

# ---- card query framing checks (unchanged from the pre-cutover test) --------

func query_has_field(data: PackedByteArray, wanted: int) -> bool:
	if data.size() < 4 or data.decode_u32(0) != data.size() - 4:
		return false
	var offset := 4
	while offset < data.size():
		if offset + 2 > data.size():
			return false
		var field_length := data.decode_u16(offset)
		if field_length == 0:
			offset += 2
			continue
		var found_end := false
		while offset + 6 <= data.size():
			field_length = data.decode_u16(offset)
			if field_length < 4 or offset + 2 + field_length > data.size():
				return false
			var field := data.decode_u32(offset + 2)
			if field == wanted:
				return true
			offset += 2 + field_length
			if field == 0x80000000:
				found_end = true
				break
		if not found_end:
			return false
	return false

func query_entry_count(data: PackedByteArray) -> int:
	if data.size() < 4 or data.decode_u32(0) != data.size() - 4:
		return -1
	var offset := 4
	var count := 0
	while offset < data.size():
		if offset + 2 > data.size():
			return -1
		var field_length := data.decode_u16(offset)
		if field_length == 0:
			offset += 2
			count += 1
			continue
		var found_end := false
		while offset + 6 <= data.size():
			field_length = data.decode_u16(offset)
			if field_length < 4 or offset + 2 + field_length > data.size():
				return -1
			var field := data.decode_u32(offset + 2)
			offset += 2 + field_length
			if field == 0x80000000:
				found_end = true
				break
		if not found_end:
			return -1
		count += 1
	return count

func query_card_count(data: PackedByteArray) -> int:
	if data.size() < 4 or data.decode_u32(0) != data.size() - 4:
		return -1
	var offset := 4
	var count := 0
	while offset < data.size():
		if offset + 2 > data.size():
			return -1
		var field_length := data.decode_u16(offset)
		if field_length == 0:
			offset += 2
			continue
		var found_end := false
		while offset + 6 <= data.size():
			field_length = data.decode_u16(offset)
			if field_length < 4 or offset + 2 + field_length > data.size():
				return -1
			var field := data.decode_u32(offset + 2)
			offset += 2 + field_length
			if field == 0x80000000:
				found_end = true
				break
		if not found_end:
			return -1
		count += 1
	return count

func query_visibility_is_consistent(data: PackedByteArray) -> bool:
	if data.size() < 4 or data.decode_u32(0) != data.size() - 4:
		return false
	var offset := 4
	while offset < data.size():
		if offset + 2 > data.size():
			return false
		var field_length := data.decode_u16(offset)
		if field_length == 0:
			offset += 2
			continue
		var has_code := false
		var has_position := false
		var has_public_flag := false
		var has_private_field := false
		var is_public := false
		var found_end := false
		var seen_fields := {}
		while offset + 6 <= data.size():
			field_length = data.decode_u16(offset)
			if field_length < 4 or offset + 2 + field_length > data.size():
				return false
			var field := data.decode_u32(offset + 2)
			if seen_fields.has(field):
				return false
			seen_fields[field] = true
			if field == 1:
				if field_length != 8:
					return false
				has_code = true
			elif field == 2:
				if field_length != 8:
					return false
				has_position = true
			elif field == 0x100000:
				if field_length != 5:
					return false
				has_public_flag = true
				is_public = data.decode_u8(offset + 6) != 0
			elif field != 0x80000000:
				has_private_field = true
			offset += 2 + field_length
			if field == 0x80000000:
				if field_length != 4:
					return false
				found_end = true
				break
		if not found_end or not has_position or not has_public_flag:
			return false
		if is_public != has_code:
			return false
		# Hidden opponent records must retain only position, public state,
		# and QUERY_END; no type/stats/race/scales/link metadata may leak.
		if not is_public and has_private_field:
			return false
	return true

func query_has_facedown_hidden_card(data: PackedByteArray) -> bool:
	if data.size() < 4 or data.decode_u32(0) != data.size() - 4:
		return false
	var offset := 4
	while offset < data.size():
		if offset + 2 > data.size():
			return false
		var field_length := data.decode_u16(offset)
		if field_length == 0:
			offset += 2
			continue
		var has_code := false
		var has_position := false
		var position := 0
		var has_public_flag := false
		var is_public := true
		var found_end := false
		while offset + 6 <= data.size():
			field_length = data.decode_u16(offset)
			if field_length < 4 or offset + 2 + field_length > data.size():
				return false
			var field := data.decode_u32(offset + 2)
			if field == 1:
				if field_length != 8:
					return false
				has_code = true
			elif field == 2:
				if field_length != 8:
					return false
				has_position = true
				position = u32(data, offset + 6)
			elif field == 0x100000:
				if field_length != 5:
					return false
				has_public_flag = true
				is_public = data.decode_u8(offset + 6) != 0
			offset += 2 + field_length
			if field == 0x80000000:
				if field_length != 4:
					return false
				found_end = true
				break
		if not found_end or not has_position or not has_public_flag:
			return false
		if not is_public and not has_code and (position & 0x0a) != 0:
			return true
	return false

# ---- answer policy, ported from the C host driver --------------------------

var idle_to_bp := 0
var idle_to_ep := 0
var idle_first := 0xff
var battle_to_m2 := 0
var battle_to_ep := 0
var battle_first := 0xff
var idle_streak := 0
var opponent_mzone_facedown_card_seen := false

func idle_retry_choice() -> int:
	if idle_first != 0xff:
		return idle_first
	if idle_to_ep:
		return 7
	if idle_to_bp:
		return 6
	return 0

func battle_retry_choice() -> int:
	if battle_to_ep:
		return 3
	if battle_to_m2:
		return 2
	return battle_first if battle_first != 0xff else 3

func answer_bytes(prompt: PackedByteArray, is_retry: bool, seat: int) -> PackedByteArray:
	var t := prompt[0]
	var ml := prompt.size()
	if t == 10:
		var o := 2
		var act := u32(prompt, o)
		o += 4 + act * 19
		var atk := u32(prompt, o) if o + 4 <= ml else 0
		o += 4 + atk * 8
		var to_m2 := prompt[o] if o < ml else 0
		var to_ep := prompt[o + 1] if o + 1 < ml else 0
		battle_to_m2 = to_m2
		battle_to_ep = to_ep
		if battle_first == 0xff:
			battle_first = 1 if atk > 0 else (2 if to_m2 else 3)
		var v := 3
		if is_retry:
			v = battle_retry_choice()
		elif act > 0:
			v = 5
		elif atk > 0:
			v = 1
		elif to_m2:
			v = 2
		return i32v(v)
	if t == 11:
		var o2 := 2
		var cnt := [0, 0, 0, 0, 0]
		for k in range(5):
			cnt[k] = u32(prompt, o2)
			o2 += 4 + cnt[k] * (7 if k == 2 else 10)
		var act2 := u32(prompt, o2) if o2 + 4 <= ml else 0
		o2 += 4 + act2 * 19
		var to_bp := prompt[o2] if o2 < ml else 0
		var to_ep2 := prompt[o2 + 1] if o2 + 1 < ml else 0
		idle_to_bp = to_bp
		idle_to_ep = to_ep2
		var prefer_hidden_mset: bool = (seat == 1) and (int(cnt[3]) > 0) and (not opponent_mzone_facedown_card_seen)
		if idle_first == 0xff:
			if prefer_hidden_mset:
				idle_first = 3
			elif act2 > 0:
				idle_first = 5
			elif cnt[0] > 0:
				idle_first = 0
			elif cnt[1] > 0:
				idle_first = 1
			elif cnt[2] > 0:
				idle_first = 2
			elif cnt[3] > 0:
				idle_first = 3
			elif cnt[4] > 0:
				idle_first = 4
			else:
				idle_first = 6 if to_bp else 7
		var v2 := 7
		if is_retry:
			v2 = idle_retry_choice()
		elif prefer_hidden_mset:
			# MSG_SELECT_IDLECMD response packs command type in the low 16
			# bits and card index in the high 16 bits. Select MSET (type 3),
			# index 0, to create a real hidden opponent MZONE test case.
			v2 = 3
			idle_first = 3
		elif act2 > 0:
			v2 = 5
		elif cnt[0] > 0:
			idle_streak += 1
			v2 = 6 if idle_streak > IDLE_STREAK_LIMIT else 0
		elif cnt[1] > 0:
			v2 = 1
		elif cnt[2] > 0:
			v2 = 2
		elif cnt[3] > 0:
			v2 = 3
		elif cnt[4] > 0:
			v2 = 4
		elif to_bp:
			v2 = 6
		else:
			v2 = 7
		if v2 == 6 or v2 == 7:
			idle_streak = 0
		return i32v(v2)
	if t == 16:
		var forced := prompt[3]
		var c := u32(prompt, 12)
		return i32v(0 if (forced != 0 and c > 0) else -1)
	if t == 15 or t == 20:
		var mn := u32(prompt, 3)
		var mx := u32(prompt, 7)
		var cntc := u32(prompt, 11)
		var k2 := mn if mn > 0 else (1 if mx > 0 else 0)
		if k2 > cntc:
			k2 = cntc
		var r := PackedByteArray()
		r.resize(8 + 4 * k2)
		r.encode_s32(0, 0)
		r.encode_s32(4, k2)
		for i in range(k2):
			r.encode_s32(8 + 4 * i, i)
		return r
	if t == 26:
		var r2 := PackedByteArray()
		r2.resize(8)
		r2.encode_s32(0, -1 if (prompt[2] != 0 or prompt[3] != 0) else 1)
		r2.encode_s32(4, 0)
		return r2
	if t == 21 or t == 25:
		var c2 := u32(prompt, 2)
		if c2 > 64:
			c2 = 64
		var r3 := PackedByteArray()
		r3.resize(c2)
		for i2 in range(c2):
			r3[i2] = i2
		return r3
	if t == 18 or t == 24:
		var pl := prompt[1]
		var cntp := prompt[2]
		var flag := u32(prompt, 3)
		var r4 := PackedByteArray()
		for k3 in range(cntp):
			if k3 >= 10:
				break
			var found := false
			for sq in range(8):
				var bit := (1 << sq) << 8
				if (flag & bit) == 0:
					r4.append(pl)
					r4.append(8)
					r4.append(sq)
					flag |= bit
					found = true
					break
			if not found:
				for sq2 in range(7):
					var bit2 := 1 << sq2
					if (flag & bit2) == 0:
						r4.append(pl)
						r4.append(4)
						r4.append(sq2)
						flag |= bit2
						break
		return r4
	if t == 19:
		var positions := prompt[6]
		var v3 := 2
		if positions & 0x1:
			v3 = 1
		elif positions & 0x4:
			v3 = 4
		elif positions & 0x8:
			v3 = 8
		return i32v(v3)
	if t == 12 or t == 13:
		return i32v(0)
	if t == 14:
		var r5 := PackedByteArray()
		r5.append(0)
		return r5
	if t == 23:
		var nmust := u32(prompt, 15)
		var o3 := 19 + nmust * 14
		var nsel := u32(prompt, o3) if o3 + 4 <= ml else 0
		var k4 := 1 if nsel > 0 else 0
		var r6 := PackedByteArray()
		r6.resize(8 + 4 * k4)
		r6.encode_s32(0, 0)
		r6.encode_s32(4, k4)
		if k4 == 1:
			r6.encode_s32(8, 0)
		return r6
	if t == 22:
		var r7 := PackedByteArray()
		r7.resize(16)
		r7.encode_s32(0, 0)
		r7.encode_s32(4, 1)
		r7.encode_s32(8, 0)
		r7.encode_s32(12, 0)
		return r7
	if t == 140 or t == 141:
		var r8 := PackedByteArray()
		r8.resize(8)
		r8.encode_s32(0, 1)
		r8.encode_s32(4, 1)
		return r8
	if t == 142 or t == 143:
		return i32v(0)
	return PackedByteArray()

func _init() -> void:
	var seed_value := seed_from_args()
	if not ClassDB.class_exists("OCGDuel"):
		print("the OCGDuel extension class is not registered in the main project")
		quit(1)
		return
	var duel: Object = ClassDB.instantiate("OCGDuel")
	if not duel.open(seed_value, ProjectSettings.globalize_path("res://ocg/scripts"), ProjectSettings.globalize_path("res://ocg/cards.bin")):
		print("open failed: ", duel.last_error())
		quit(1)
		return
	var deck := PackedInt32Array(DECK)
	if not duel.add_deck(0, deck) or not duel.add_deck(1, deck):
		print("deck rejected: ", duel.last_error())
		quit(1)
		return
	duel.start()

	if not duel.seat_open(seed_value):
		print("seat host refused to open: ", duel.last_error())
		quit(1)
		return
	if duel.seat_token(0) == 0 or duel.seat_token(0) == duel.seat_token(1):
		print("the seat host handed out no distinct tokens")
		quit(1)
		return

	# An answer with no prompt outstanding must be refused, not applied.
	var before_any_prompt: int = duel.seat_answer(0, 1, i32v(0))
	if before_any_prompt != SEAT_NO_PROMPT:
		print("an answer with no prompt was accepted (rc=%d)" % before_any_prompt)
		quit(4)
		return

	# Before the first pump both decks are whole, so this is where the slot count
	# means something: every slot must survive, and only our codes may be in it.
	var full_own_deck: PackedByteArray = duel.seat_query_location(0, 0, 1, AI_QUERY_FLAGS)
	var full_opp_deck: PackedByteArray = duel.seat_query_location(0, 1, 1, AI_QUERY_FLAGS)
	if full_own_deck.is_empty() or full_opp_deck.is_empty():
		print("a seat-relative deck query returned nothing")
		quit(4)
		return
	if query_entry_count(full_own_deck) != DECK.size() or query_entry_count(full_opp_deck) != DECK.size():
		print("a deck query lost slots: own=%d opp=%d expected=%d" % [query_entry_count(full_own_deck), query_entry_count(full_opp_deck), DECK.size()])
		quit(4)
		return
	if not query_has_field(full_own_deck, 1):
		print("our own deck query dropped our card codes")
		quit(4)
		return
	if query_has_field(full_opp_deck, 1) or not query_has_field(full_opp_deck, 0x100000):
		print("the opponent deck query leaked a code or dropped public-state metadata")
		quit(4)
		return

	var ended := false
	var winner := -1
	var turns := 0
	var answered := 0
	var retries := 0
	var replay_refused := false
	var seat0_own := 0
	var seat0_opp := 0
	var hand_redaction_tested := false
	var opponent_mzone_card_seen := false
	var deck_query_tested := false
	var seen_prompt_id := 0

	for step in range(200000):
		if ended:
			break
		var did := false
		for s in range(2):
			if ended:
				break
			var view: Dictionary = duel.seat_view(s)
			if not bool(view.get("ok", false)):
				print("seat %d view refused: %s (code %d, type %d)" % [s, str(view.get("error", "")), int(view.get("code", -1)), int(view.get("refused_type", -1))])
				quit(3)
				return
			var bytes: PackedByteArray = view.get("bytes", PackedByteArray())
			var pid := int(view.get("prompt_id", 0))
			var is_retry := bool(view.get("is_retry", false))
			var prompt := PackedByteArray()
			var off := 0
			while off + 4 <= bytes.size():
				var ml := u32(bytes, off)
				off += 4
				if ml == 0 or off + ml > bytes.size():
					break
				var t := bytes[off]
				if t == 5:
					ended = true
					winner = bytes[off + 1]
				elif t == 40:
					turns += 1
				elif t == 90 and s == 0:
					var owner := bytes[off + 1]
					var cnt := u32(bytes, off + 2)
					var any := false
					for i in range(cnt):
						if off + 6 + i * 8 + 4 <= bytes.size() and u32(bytes, off + 6 + i * 8) != 0:
							any = true
					if owner == 0:
						if any:
							seat0_own += 1
					else:
						if any:
							seat0_opp += 1
					if not hand_redaction_tested:
						var own_hand: PackedByteArray = duel.seat_query_location(0, 0, 2, AI_QUERY_FLAGS)
						var opp_hand: PackedByteArray = duel.seat_query_location(0, 1, 2, AI_QUERY_FLAGS)
						if query_entry_count(own_hand) > 0 and query_entry_count(opp_hand) > 0:
							if not query_has_field(own_hand, 1) or query_has_field(opp_hand, 1):
								print("seat 0 must see its own hand but never the opponent's hidden codes")
								quit(5)
								return
							hand_redaction_tested = true
				if (t >= 10 and t <= 16) or (t >= 18 and t <= 26) or (t >= 140 and t <= 143):
					prompt = bytes.slice(off, off + ml)
				off += ml

			if not deck_query_tested and pid != 0:
				var own_deck: PackedByteArray = duel.seat_query_location(0, 0, 1, AI_QUERY_FLAGS)
				var opp_deck: PackedByteArray = duel.seat_query_location(0, 1, 1, AI_QUERY_FLAGS)
				if own_deck.is_empty() or opp_deck.is_empty():
					print("a seat-relative deck query returned nothing")
					quit(4)
					return
				if not query_has_field(own_deck, 1) or query_has_field(opp_deck, 1):
					print("a seat-relative deck query exposed the opponent's card codes")
					quit(4)
					return
				if not query_has_field(opp_deck, 0x100000):
					print("the sanitized deck query dropped public-state metadata")
					quit(4)
					return
				if query_entry_count(own_deck) != query_entry_count(opp_deck):
					print("the two decks disagree on their remaining slot count")
					quit(4)
					return
				deck_query_tested = true

			if (not opponent_mzone_card_seen or not opponent_mzone_facedown_card_seen) and pid != 0 and (prompt.size() > 0 and (prompt[0] == 10 or prompt[0] == 11)):
				var mzone: PackedByteArray = duel.seat_query_location(0, 1, 4, AI_QUERY_FLAGS)
				var mzone_count := query_card_count(mzone)
				if mzone_count < 0 or not query_visibility_is_consistent(mzone):
					print("the opponent monster-zone query exposed a hidden identity or broke framing")
					quit(6)
					return
				if mzone_count > 0:
					opponent_mzone_card_seen = true
					if query_has_facedown_hidden_card(mzone):
						opponent_mzone_facedown_card_seen = true

			if pid != 0:
				if prompt.is_empty():
					print("the host handed out a prompt id with no prompt frame")
					quit(6)
					return
				var response := answer_bytes(prompt, is_retry, s)
				if response.is_empty():
					print("no policy for prompt type %d" % prompt[0])
					quit(4)
					return
				var rc: int = duel.seat_answer(s, pid, response)
				if rc != SEAT_OK:
					print("answer refused: rc=%d type=%d seat=%d" % [rc, prompt[0], s])
					quit(4)
					return
				answered += 1
				if is_retry:
					retries += 1
				if seen_prompt_id != pid:
					seen_prompt_id = pid
					# The same prompt id must not be answerable twice.
					if not replay_refused:
						var replay: int = duel.seat_answer(s, pid, response)
						if replay != SEAT_ALREADY_ANSWERED:
							print("a replayed answer was not refused (rc=%d)" % replay)
							quit(4)
							return
						replay_refused = true
				did = true
		if not did and not ended and turns == 0 and step > 2000:
			break

	var stale: int = duel.seat_refusals(SEAT_STALE_PROMPT)
	var already: int = duel.seat_refusals(SEAT_ALREADY_ANSWERED)
	var forged: int = duel.seat_refusals(SEAT_BAD_TOKEN)
	print("seat surface: seed=%d turns=%d answered=%d retries=%d refused_stale=%d refused_replay=%d forged=%d" % [seed_value, turns, answered, retries, stale, already, forged])
	print("  seat0 view: own_draws_with_codes=%d opponent_draws_with_codes=%d own_draws_visible=%s opponent_draws_redacted=%s opponent_mzone_populated=%s opponent_mzone_facedown_card_seen=%s" % [seat0_own, seat0_opp, str(seat0_own > 0), str(seat0_opp == 0), str(opponent_mzone_card_seen), str(opponent_mzone_facedown_card_seen)])
	if ended:
		print("WIN player=%d through the seat surface" % winner)
	else:
		print("no winner through the seat surface")

	if not replay_refused:
		print("the duel never exercised replay refusal")
		quit(4)
		return
	if not opponent_mzone_card_seen:
		print("the duel never exercised a populated opponent MZONE; monster-zone privacy coverage is unproven")
		quit(10)
		return
	if not opponent_mzone_facedown_card_seen:
		print("the duel never exercised a hidden opponent MZONE card; facedown identity redaction is unproven")
		quit(11)
		return
	if not deck_query_tested or not hand_redaction_tested:
		print("the duel never exercised the seat-relative card queries")
		quit(5)
		return
	if seat0_opp != 0:
		print("a seat view leaked an opponent draw identity")
		quit(8)
		return
	if seat0_own == 0:
		print("the seat view hid the owner's own draws; the test proves nothing")
		quit(9)
		return
	quit(0 if ended else 2)
