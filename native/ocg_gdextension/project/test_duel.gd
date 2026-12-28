extends SceneTree

const DECK := [46986414,46986414,46986414,46986414,46986414, 55144522,55144522,55144522, 83764718,83764718, 26202165,26202165,26202165, 54652250,54652250, 89631139,89631139,89631139,89631139,89631139, 46986414,46986414,46986414,46986414,46986414, 55144522,55144522, 26202165,26202165,26202165, 54652250,54652250,54652250, 89631139,89631139,89631139, 46986414,46986414,46986414, 55144522,55144522,55144522]

func u32(b: PackedByteArray, o: int) -> int:
    return b.decode_u32(o)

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
        var has_public_flag := false
        var is_public := false
        var found_end := false
        while offset + 6 <= data.size():
            field_length = data.decode_u16(offset)
            if field_length < 4 or offset + 2 + field_length > data.size():
                return false
            var field := data.decode_u32(offset + 2)
            if field == 1:
                if field_length < 8:
                    return false
                has_code = true
            elif field == 0x100000:
                if field_length < 5:
                    return false
                has_public_flag = true
                is_public = data.decode_u8(offset + 6) != 0
            offset += 2 + field_length
            if field == 0x80000000:
                found_end = true
                break
        if not found_end or not has_public_flag:
            return false
        if is_public != has_code:
            return false
    return true

func i32v(v: int) -> PackedByteArray:
    var b := PackedByteArray()
    b.resize(4)
    b.encode_s32(0, v)
    return b

func _init() -> void:
    var duel := OCGDuel.new()
    var ok := duel.open(11, ProjectSettings.globalize_path("res://scripts"), ProjectSettings.globalize_path("res://cards.bin"))
    if not ok:
        print("open failed: ", duel.last_error())
        quit(1)
        return
    var deck := PackedInt32Array(DECK)
    if not duel.add_deck(0, deck):
        print("player 0 deck rejected: ", duel.last_error())
        quit(1)
        return
    if not duel.add_deck(1, deck):
        print("player 1 deck rejected: ", duel.last_error())
        quit(1)
        return
    duel.start()

    # Deck order and identities are private even to the owning viewer.
    # Face-up/public cards remain identifiable in supported locations.
    const AI_QUERY_FLAGS := 0x1 | 0x2 | 0x10 | 0x40 | 0x80 | 0x100 | 0x200 | 0x4000 | 0x20000 | 0x80000 | 0x100000
    var own_deck_query := duel.query_location(0, 0, 1, AI_QUERY_FLAGS)
    var opponent_deck_query := duel.query_location(0, 1, 1, AI_QUERY_FLAGS)
    if own_deck_query.is_empty() or opponent_deck_query.is_empty():
        push_error("OCG_DuelQueryLocation did not return viewer-relative deck snapshots")
        quit(4)
        return
    if query_has_field(own_deck_query, 1):
        push_error("Owning viewer deck query leaked a private card code")
        quit(4)
        return
    if query_has_field(opponent_deck_query, 1):
        push_error("Opponent's hidden deck query leaked a card code")
        quit(4)
        return
    if not query_has_field(opponent_deck_query, 0x100000):
        push_error("Opponent's hidden deck query must retain public-state metadata")
        quit(4)
        return

    if query_entry_count(own_deck_query) != DECK.size():
        push_error("Own deck query must preserve every deck slot and a valid length prefix")
        quit(4)
        return
    if query_entry_count(opponent_deck_query) != DECK.size():
        push_error("Sanitized opponent deck query must preserve slot count")
        quit(4)
        return
    if query_has_field(own_deck_query, 1):
        push_error("A later query must not restore private codes in the copied own-deck result")
        quit(4)
        return

    var empty_monster_zone := duel.query_location(0, 1, 4, AI_QUERY_FLAGS)
    if empty_monster_zone.is_empty() or query_entry_count(empty_monster_zone) < 0:
        push_error("Empty monster-zone query must return a valid length-prefixed slot list")
        quit(4)
        return

    var invalid_viewer_query := duel.query_location(-1, 1, 1, AI_QUERY_FLAGS)
    if not invalid_viewer_query.is_empty() or duel.last_error().is_empty():
        push_error("Invalid viewer seat must be rejected")
        quit(4)
        return
    var invalid_target_query := duel.query_location(0, 2, 1, AI_QUERY_FLAGS)
    if not invalid_target_query.is_empty() or duel.last_error().is_empty():
        push_error("Invalid target seat must be rejected")
        quit(4)
        return
    var invalid_flags_query := duel.query_location(0, 1, 1, 0)
    if not invalid_flags_query.is_empty() or duel.last_error().is_empty():
        push_error("Empty query flags must be rejected")
        quit(4)
        return

    var invalid_overlay_query := duel.query_location(0, 1, 0x80, AI_QUERY_FLAGS)
    if not invalid_overlay_query.is_empty() or duel.last_error().is_empty():
        push_error("Unsupported overlay location must be rejected with an error")
        quit(4)
        return
    var invalid_combined_query := duel.query_location(0, 1, 0x0c, AI_QUERY_FLAGS)
    if not invalid_combined_query.is_empty() or duel.last_error().is_empty():
        push_error("Combined on-field location must be rejected with an error")
        quit(4)
        return
    var valid_after_invalid := duel.query_location(0, 0, 1, AI_QUERY_FLAGS)
    if valid_after_invalid.is_empty() or not duel.last_error().is_empty():
        push_error("A valid query after an invalid query must clear the stale error")
        quit(4)
        return

    var msgs := 0
    var acts := 0
    var summons := 0
    var attacks := 0
    var ended := false
    var force_ep := false
    var last_prompt := 0
    var winner := -1
    var reason := -1
    var hand_redaction_tested := false
    var opponent_mzone_card_seen := false

    for step in range(200000):
        if ended:
            break
        var buf: PackedByteArray = duel.process()
        if buf.size() == 0:
            var process_error := duel.last_error()
            if not process_error.is_empty():
                push_error("duel process failed: " + process_error)
                quit(3)
                return
            continue
        var off := 0
        while off + 4 <= buf.size():
            var ml := u32(buf, off)
            off += 4
            if ml == 0 or off + ml > buf.size():
                break
            var t := buf[off]
            msgs += 1
            if t == 5:
                ended = true
                winner = buf[off + 1]
                reason = buf[off + 2]
            elif t == 1:
                force_ep = true
                if last_prompt == 11:
                    duel.respond(i32v(7))
                elif last_prompt == 10:
                    duel.respond(i32v(3))
                elif last_prompt == 16:
                    duel.respond(i32v(-1))
                elif last_prompt == 15 or last_prompt == 20:
                    var r0 := PackedByteArray(); r0.resize(8); r0.encode_s32(0,0); r0.encode_s32(4,0); duel.respond(r0)
            elif t == 11:
                last_prompt = t
                var opponent_mzone_query := duel.query_location(0, 1, 4, AI_QUERY_FLAGS)
                var opponent_szone_query := duel.query_location(0, 1, 8, AI_QUERY_FLAGS)
                if query_card_count(opponent_mzone_query) < 0 or query_card_count(opponent_szone_query) < 0:
                    push_error("Opponent field query returned malformed framing during idle prompt")
                    quit(6)
                    return
                if not query_visibility_is_consistent(opponent_mzone_query) or not query_visibility_is_consistent(opponent_szone_query):
                    push_error("Opponent field query exposed a hidden card identity or omitted a public card identity")
                    quit(6)
                    return
                if query_card_count(opponent_mzone_query) > 0:
                    opponent_mzone_card_seen = true
                var o := 2
                var cnt := [0,0,0,0,0]
                for k in range(5):
                    cnt[k] = u32(buf, off + o)
                    o += 4 + cnt[k] * (7 if k == 2 else 10)
                var act := u32(buf, off + o)
                o += 4 + act * 19
                var to_bp := buf[off + o] if off + o < buf.size() else 0
                var v := 7
                if force_ep:
                    v = 7
                    force_ep = false
                elif act > 0:
                    v = 5
                    acts += 1
                elif cnt[0] > 0:
                    v = 0
                    summons += 1
                elif cnt[4] > 0:
                    v = 4
                elif cnt[2] > 0:
                    v = 3
                elif to_bp == 1:
                    v = 6
                duel.respond(i32v(v))
            elif t == 10:
                last_prompt = t
                var opponent_battle_mzone_query := duel.query_location(0, 1, 4, AI_QUERY_FLAGS)
                if query_card_count(opponent_battle_mzone_query) < 0 or not query_visibility_is_consistent(opponent_battle_mzone_query):
                    push_error("Opponent monster-zone query failed visibility checks during battle prompt")
                    quit(6)
                    return
                if query_card_count(opponent_battle_mzone_query) > 0:
                    opponent_mzone_card_seen = true
                var o2 := 2
                var act2 := u32(buf, off + o2)
                o2 += 4 + act2 * 19
                var atk := u32(buf, off + o2) if off + o2 < buf.size() else 0
                var v2 := 3
                if force_ep:
                    v2 = 3
                    force_ep = false
                elif act2 > 0:
                    v2 = 5
                elif atk > 0:
                    v2 = 1
                    attacks += 1
                duel.respond(i32v(v2))
            elif t == 15 or t == 20:
                last_prompt = t
                var mn := u32(buf, off + 3)
                var mx := u32(buf, off + 7)
                var cntc := u32(buf, off + 11)
                var k2 := mn if mn > 0 else (1 if mx > 0 else 0)
                if k2 > cntc:
                    k2 = cntc
                var r := PackedByteArray()
                r.resize(8 + 4 * k2)
                r.encode_s32(0, 0)
                r.encode_s32(4, k2)
                for i in range(k2):
                    r.encode_s32(8 + 4 * i, i)
                duel.respond(r)
            elif t == 16:
                last_prompt = t
                var forced := buf[off + 3]
                var c := u32(buf, off + 12)
                duel.respond(i32v(0 if (forced == 1 and c > 0) else -1))
            elif t == 18:
                var pl := buf[off + 1]
                var cntp := buf[off + 2]
                var flag := u32(buf, off + 3)
                var r2 := PackedByteArray()
                for k3 in range(cntp):
                    var found := false
                    for sq in range(8):
                        var bit := (1 << sq) << 8
                        if (flag & bit) == 0:
                            r2.append(pl); r2.append(8); r2.append(sq)
                            flag |= bit
                            found = true
                            break
                    if not found:
                        for sq2 in range(7):
                            var bit2 := 1 << sq2
                            if (flag & bit2) == 0:
                                r2.append(pl); r2.append(4); r2.append(sq2)
                                flag |= bit2
                                break
                duel.respond(r2)
            elif t == 19:
                var positions := buf[off + 6]
                var v3 := 1
                if positions & 1:
                    v3 = 1
                elif positions & 4:
                    v3 = 4
                elif positions & 8:
                    v3 = 8
                else:
                    v3 = 2
                duel.respond(i32v(v3))
            elif t == 13 or t == 12:
                duel.respond(i32v(0))
            elif t == 14:
                var r3 := PackedByteArray(); r3.append(0); duel.respond(r3)
            elif t == 23:
                var nmust := u32(buf, off + 15)
                var o3 := 19 + nmust * 14
                var nsel := u32(buf, off + o3)
                var k4 := 1 if nsel > 0 else 0
                var r4 := PackedByteArray(); r4.resize(8 + 4 * k4)
                r4.encode_s32(0, 0); r4.encode_s32(4, k4)
                if k4 == 1:
                    r4.encode_s32(8, 0)
                duel.respond(r4)
            elif t == 25:
                var c4 := u32(buf, off + 2)
                var r5 := PackedByteArray(); r5.resize(4 * c4)
                for i2 in range(c4):
                    r5.encode_s32(4 * i2, i2)
                duel.respond(r5)
            elif t == 22:
                var r6 := PackedByteArray(); r6.resize(16)
                r6.encode_s32(0,0); r6.encode_s32(4,1); r6.encode_s32(8,0); r6.encode_s32(12,0)
                duel.respond(r6)
            elif t == 140 or t == 141:
                var r7 := PackedByteArray(); r7.resize(8)
                r7.encode_s32(0,1); r7.encode_s32(4,1)
                duel.respond(r7)
            elif t == 142 or t == 143:
                duel.respond(i32v(0))
            off += ml
            if t == 90 and not hand_redaction_tested:
                var own_hand_query := duel.query_location(0, 0, 2, AI_QUERY_FLAGS)
                var opponent_hand_query := duel.query_location(0, 1, 2, AI_QUERY_FLAGS)
                if query_entry_count(own_hand_query) > 0 and query_entry_count(opponent_hand_query) > 0:
                    if not query_has_field(own_hand_query, 1) or query_has_field(opponent_hand_query, 1):
                        push_error("AI must see its own hand but never opponent hidden-hand card codes")
                        quit(5)
                        return
                    hand_redaction_tested = true

    if not hand_redaction_tested:
        push_error("The real duel never exercised viewer-relative hidden-hand redaction")
        quit(5)
        return
    if not opponent_mzone_card_seen:
        push_error("The real duel never exercised opponent monster-zone visibility")
        quit(6)
        return
    print("messages=%d activations=%d summons=%d attacks=%d script_misses=%d" % [msgs, acts, summons, attacks, duel.script_misses()])
    if ended:
        print("WIN player=%d reason=%d" % [winner, reason])
    else:
        print("no winner")
    quit(0 if ended else 2)
