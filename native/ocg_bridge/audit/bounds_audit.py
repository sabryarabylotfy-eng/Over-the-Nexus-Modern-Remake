"""Mechanical bounds audit for every store in ocg_audience.c.

For each memset / wr_u32 / single-byte store the script reports the branch it
lives in, the length that branch asserts, the store offset, size, offset+size,
and the verdict. Lengths are parsed from the source (the validator for
redaction frames, the guard for strict-view payloads, the loop stride for
entries); nothing is typed in by hand. Anything unresolved prints UNRESOLVED.
"""
import re, sys

SRC = sys.argv[1] if len(sys.argv) > 1 else "ocg_audience.c"
src = open(SRC).read().splitlines()

def block_of(start):
    depth, seen = 0, False
    for i in range(start, len(src)):
        depth += src[i].count("{") - src[i].count("}")
        if "{" in src[i]:
            seen = True
        if seen and depth == 0 and i > start:
            return start, i
    return start, len(src) - 1

# ---- validator: per-type shape ---------------------------------------------
val = next(i for i, l in enumerate(src) if "static int addressed_payload_ok" in l)
v_first, v_last = block_of(val)
shapes, cur = {}, None
for i in range(v_first, v_last + 1):
    m = re.search(r"case (\d+):", src[i])
    if m:
        cur = int(m.group(1))
    if cur is None:
        continue
    m = re.search(r"\(\s*\(uint64_t\)\s*frame_len\s*!=\s*(\d+)u\s*\+\s*\(uint64_t\)\s*(\w+)\s*\*\s*(\d+)u\s*\)", src[i])
    if m:
        shapes.setdefault(cur, ("counted", (int(m.group(1)), int(m.group(3))), i + 1))
        continue
    m = re.search(r"\(uint64_t\)\s*frame_len\s*==\s*(\d+)u\s*\+\s*\(uint64_t\)\s*(?:\w+\[\d+\]|\w+)\s*\*\s*(\d+)u", src[i])
    if m:
        shapes.setdefault(cur, ("counted", (int(m.group(1)), int(m.group(2))), i + 1))
        continue
    m = re.search(r"frame_len\s*(?:==|!=)\s*(\d+)u", src[i])
    if m:
        shapes.setdefault(cur, ("fixed", int(m.group(1)), i + 1))
        continue
    m = re.search(r"(\d+)u\s*\+\s*\(uint64_t\)count\s*\*\s*(\d+)u\s*!=\s*frame_len", src[i])
    if m:
        shapes.setdefault(cur, ("counted", (int(m.group(1)), int(m.group(2))), i + 1))
        continue
    m = re.search(r"frame_len\s*!=\s*(\d+)u\s*\+\s*\(uint64_t\)\w+\s*\*\s*(\d+)u", src[i])
    if m:
        shapes.setdefault(cur, ("counted", (int(m.group(1)), int(m.group(2))), i + 1))

# ---- redaction branches ----------------------------------------------------
red = next(i for i, l in enumerate(src) if "static void redact_addressed_candidates" in l)
r_first, r_last = block_of(red)
branches = []
starts = [(i, int(re.search(r"type == (\d+)u", src[i]).group(1)))
          for i in range(r_first, r_last + 1) if re.search(r"type == (\d+)u\) \{", src[i])]

def stride_for(b_first, b_last, store_line):
    """Entry stride for a store: literal in the index expression, the
    entry_sizes table under its group guard, or the enclosing loop increment."""
    table = None
    for j in range(b_first, b_last + 1):
        m = re.search(r"entry_sizes\[6\] = \{([^}]*)\}", src[j])
        if m:
            table = [int(x.strip().rstrip("u")) for x in m.group(1).split(",") if x.strip()]
    for j in range(store_line, b_first - 1, -1):
        m = re.search(r"entry = \w+ \+ \w+ \+ i \* (\d+)u", src[j])
        if m:
            return int(m.group(1)), "index expression line %d" % (j + 1)
        m = re.search(r"entry = \w+ \+ \w+ \+ i \* entry_sizes\[group\]", src[j])
        if m and table:
            for k in range(store_line, b_first - 1, -1):
                g = re.search(r"group == (\d+)u", src[k])
                if g:
                    gid = int(g.group(1))
                    if re.match(r"\s*else", src[store_line]):
                        others = [table[x] for x in range(len(table)) if x != gid]
                        return min(others), "entry_sizes, else of group %d guard line %d" % (gid, k + 1)
                    return table[gid], "entry_sizes[%d] under guard line %d" % (gid, k + 1)
            return None, "entry_sizes table, no group guard"
        m = re.search(r"(?:for \(.*|,)\s*(?:off|entry) \+= (\d+)u", src[j])
        if m:
            return int(m.group(1)), "loop increment line %d" % (j + 1)
    return None, "no stride found"

for k, (i, t) in enumerate(starts):
    b_first = i
    b_last = starts[k + 1][0] - 1 if k + 1 < len(starts) else r_last
    branches.append((t, b_first, b_last, None))

def where_of(line0):
    for t, f, l, s in branches:
        if f <= line0 <= l:
            return "redact t=%d" % t, t, s
    for pat, name in (("ocg_duel_filter_batch", "filter"), ("ocg_duel_view_batch", "strict view")):
        f = next((i for i, l in enumerate(src) if pat in l), None)
        if f is not None and f <= line0 <= block_of(f)[1]:
            return name, None, None
    return "other", None, None

# ---- stores ----------------------------------------------------------------
stores = []
NUM = r"(\d+)u?"
for i, line in enumerate(src):
    for m in re.finditer(r"memset\(\s*(\w+)\s*\+\s*" + NUM + r"\s*,\s*0\s*,\s*" + NUM + r"\s*\)", line):
        stores.append([i, m.group(1), int(m.group(2)), None, int(m.group(3)), "memset"])
    for m in re.finditer(r"wr_u32\(\s*(\w+)\s*\+\s*" + NUM + r"\s*\+\s*i\s*\*\s*" + NUM + r"\s*,", line):
        stores.append([i, m.group(1), int(m.group(2)), int(m.group(3)), 4, "wr_u32 loop"])
    for m in re.finditer(r"wr_u32\(\s*(\w+)\s*\+\s*" + NUM + r"\s*,", line):
        stores.append([i, m.group(1), int(m.group(2)), None, 4, "wr_u32"])
    for m in re.finditer(r"wr_u32\(\s*(out\s*\+\s*write)\s*\+\s*" + NUM + r"\s*\+\s*i\s*\*\s*" + NUM + r"\s*,", line):
        stores.append([i, "out+write", int(m.group(2)), int(m.group(3)), 4, "wr_u32 loop"])
    for m in re.finditer(r"wr_u32\(\s*(out\s*\+\s*write)\s*\+\s*" + NUM + r"\s*,", line):
        stores.append([i, "out+write", int(m.group(2)), None, 4, "wr_u32"])
    for m in re.finditer(r"wr_u32\(\s*entry\s*,", line):
        stores.append([i, "entry", 0, None, 4, "wr_u32"])
    for m in re.finditer(r"\b(\w+)\[(\d+)\]\s*=\s*0", line):
        if m.group(1) in ("entry", "frame", "payload", "swap_payload"):
            stores.append([i, m.group(1), int(m.group(2)), None, 1, "byte"])

rows = []
for i, base, off, stride, size, kind in stores:
    frame_val = None
    where, t, ent_stride = where_of(i)
    eq = None
    if base == "entry":
        b_first, b_last = next(((f, l) for tt, f, l, _ in branches if tt == t), (0, 0))
        limit, note = stride_for(b_first, b_last, i)
    elif base == "frame":
        sh = shapes.get(t)
        if sh and sh[0] == "fixed":
            limit, note = sh[1] + 4, "validator t=%d line %d (+4 prefix)" % (t, sh[2])
        else:
            limit, note = None, "validator shape not fixed"
    else:
        limit, note = None, "no exact-shape guard found"
        for j in range(i, -1, -1):
            m = re.search(r"frame_len\s*!=\s*(\d+)u", src[j])
            if m:
                limit, note = int(m.group(1)), "guard line %d" % (j + 1)
                break
            m = re.search(r"(\d+)u\s*\+\s*\(uint64_t\)count\s*\*\s*(\d+)u\s*!=\s*frame_len", src[j])
            if m:
                eq = (int(m.group(1)), int(m.group(2)))
                note = "count equation line %d" % (j + 1)
                break
            m = re.search(r"frame_len\s*==\s*(\d+)u", src[j])
            if m:
                limit, note = int(m.group(1)), "guard line %d" % (j + 1)
                break
        if eq:
            count = 1000000  # linear in count on both sides; one large count settles it
            limit = eq[0] + count * eq[1]
            note += " count=%d" % count
        if base == "out+write" and limit is not None:
            frame_val = limit  # payload length, for the count below
            limit += 4        # these stores are measured from the frame start, not the payload
            note += " (+4 prefix)"
    if stride:
        cnt = None
        base_val = frame_val if base == "out+write" else limit
        for j in range(i, -1, -1):
            m = re.search(r"(\d+)u\s*\+\s*\(uint64_t\)count\s*\*\s*(\d+)u\s*!=\s*frame_len", src[j])
            if m:
                cnt = (base_val - int(m.group(1))) // int(m.group(2))
                break
        end = off + (cnt - 1) * stride + size if cnt else None
    else:
        end = off + size
    if limit is None or end is None:
        verdict, end_s = "UNRESOLVED", "?"
    elif end > limit:
        verdict, end_s = "OVERFLOW by %d" % (end - limit), str(end)
    elif end == limit:
        verdict, end_s = "exact", str(end)
    else:
        verdict, end_s = "ok (%d spare)" % (limit - end), str(end)
    rows.append((i + 1, where, kind, base, off, size, end_s,
                 limit if limit is not None else "?", note, verdict))

print("validator shapes (type: kind, bytes, source line):")
for t in sorted(shapes):
    print("  t=%-4d %-8s %-12s line %d" % (t, shapes[t][0], shapes[t][1], shapes[t][2]))
print()
hdr = "%-5s %-13s %-13s %-13s %-4s %-4s %-8s %-10s %-40s %s"
print(hdr % ("line", "function", "store", "base", "off", "size", "end", "limit", "length from", "verdict"))
bad = 0
for r in rows:
    print(hdr % r)
    if "OVERFLOW" in r[-1] or "UNRESOLVED" in r[-1]:
        bad += 1
print()
print("stores audited: %d   not clean: %d" % (len(rows), bad))
