# MessagePack: one value, of any of its types, nested in arrays and maps:
# nil, false and true; integers in every form (positive and negative fixint,
# uint 8 to 64, int 8 to 64), in the smallest form that holds them or a
# wider one; floats of 32 and 64 bits (any bit pattern: NaN and infinities
# too); strings (fixstr, str 8, 16 and 32) of UTF-8 text; binary (bin 8, 16
# and 32); arrays and maps (fix, 16 and 32), whose keys are strings or
# integers, none twice in a map; extension types 0 to 127 in every fixext
# and ext form; and timestamps (extension type -1) of 32, 64 and 96 bits.
#
# Fandango draws the value as a draft (<mp_value>), and msgpack_file()
# encodes it: the lengths and counts are the ones of what follows, and a
# form that cannot hold its value is widened to one that can.
#
# msgpack_file() also makes what only msgpack-boundary draws: integers,
# floats, strings, binaries, arrays and maps at the edges of their forms,
# keys of other types, reserved extension types, timestamps at the edges of
# their range, and arrays nested deep.
#
# TODO:
# * More than one value in a file, and arrays or maps as keys, are left
#   out: readers differ on them by design.

import struct


def _kids(node):
    return [c for c in node.children if c.is_non_terminal]


def _find(node, name):
    """The first symbol called `name` under `node` (or `node` itself), or None."""
    if str(node.symbol) == name:
        return node
    for c in _kids(node):
        found = _find(c, name)
        if found is not None:
            return found
    return None


# Integers at the edges of the forms
INT_EDGES = [0, 1, 127, 128, 255, 256, 65535, 65536, 2 ** 32 - 1, 2 ** 32, 2 ** 63 - 1, 2 ** 63, 2 ** 64 - 1,
             -1, -32, -33, -128, -129, -32768, -32769, -2 ** 31, -2 ** 31 - 1, -2 ** 63]

# Each integer form: its marker, its size, and the values it holds
INT_FORMS = {b'pfix': (None, 0, 0, 127), b'nfix': (None, 0, -32, -1),
             b'u8': (0xcc, 1, 0, 2 ** 8 - 1), b'u16': (0xcd, 2, 0, 2 ** 16 - 1), b'u32': (0xce, 4, 0, 2 ** 32 - 1),
             b'u64': (0xcf, 8, 0, 2 ** 64 - 1), b'i8': (0xd0, 1, -2 ** 7, 2 ** 7 - 1), b'i16': (0xd1, 2, -2 ** 15, 2 ** 15 - 1),
             b'i32': (0xd2, 4, -2 ** 31, 2 ** 31 - 1), b'i64': (0xd3, 8, -2 ** 63, 2 ** 63 - 1)}
_ORDER = [b'pfix', b'nfix', b'u8', b'i8', b'u16', b'i16', b'u32', b'i32', b'u64', b'i64']


def enc_int(v, form):
    """v in `form`, or in the smallest form that holds it if `form` cannot."""
    marker, size, lo, hi = INT_FORMS[form]
    if not lo <= v <= hi:
        form = next(f for f in _ORDER if INT_FORMS[f][2] <= v <= INT_FORMS[f][3])
        marker, size, lo, hi = INT_FORMS[form]
    if form == b'pfix':
        return bytes([v])
    if form == b'nfix':
        return bytes([v & 0xff])
    return bytes([marker]) + v.to_bytes(size, 'big', signed=v < 0 or form[:1] == b'i')


def int_value(node):
    edge = _find(node, '<int_edge>')
    if edge is not None:
        return INT_EDGES[bytes(edge)[0] % len(INT_EDGES)]
    raw = bytes(_find(node, '<int_bytes>'))
    form = bytes(_find(node, '<int_form>'))
    marker, size, lo, hi = INT_FORMS[form]
    return lo + int.from_bytes(raw, 'big') % (hi - lo + 1)


# Floats at the edges: NaN, the infinities, -0, the smallest and the largest
FLOAT32_EDGES = [float('nan'), float('inf'), float('-inf'), -0.0, 1.401298464324817e-45, 3.4028234663852886e38]
FLOAT64_EDGES = [float('nan'), float('inf'), float('-inf'), -0.0, 5e-324, 1.7976931348623157e308]


def _sized(markers, n):
    """The header of a string, binary, array or map of n: the smallest of
    `markers` (fix marker or None, 8-bit, 16-bit, 32-bit) that holds n."""
    fix, m8, m16, m32 = markers
    if fix is not None and n <= (31 if fix == 0xa0 else 15):
        return bytes([fix | n])
    if m8 is not None and n <= 0xff:
        return bytes([m8, n])
    if n <= 0xffff:
        return bytes([m16]) + n.to_bytes(2, 'big')
    return bytes([m32]) + n.to_bytes(4, 'big')


def header(form, markers, n):
    """The header in the drafted form, widened if it cannot hold n."""
    fix, m8, m16, m32 = markers
    if form == b'fix' and fix is not None and n <= (31 if fix == 0xa0 else 15):
        return bytes([fix | n])
    if form == b'8' and m8 is not None and n <= 0xff:
        return bytes([m8, n])
    if form == b'16' and n <= 0xffff:
        return bytes([m16]) + n.to_bytes(2, 'big')
    if form == b'32':
        return bytes([m32]) + n.to_bytes(4, 'big')
    return _sized(markers, n)


STR = (0xa0, 0xd9, 0xda, 0xdb)
BIN = (None, 0xc4, 0xc5, 0xc6)
ARRAY = (0x90, None, 0xdc, 0xdd)
MAP = (0x80, None, 0xde, 0xdf)

# Strings at the edges: empty, 31 and 32 bytes, 255 and 256, a NUL, every
# UTF-8 length, 70,000 bytes
STR_EDGES = [b'', b'x' * 31, b'y' * 32, b'z' * 255, b'w' * 256, b'a\x00b', b'\xc3\xa9\xe2\x82\xac\xf0\x9f\x98\x80', b'q' * 70000]


def text_of(node):
    edge = _find(node, '<str_edge>')
    if edge is not None:
        return STR_EDGES[bytes(edge)[0] % len(STR_EDGES)]
    return bytes(_find(node, '<text>')).decode('latin-1').encode('utf-8')


def timestamp(node):
    """Extension type -1: 32 bits of seconds, 64 bits (nanoseconds and 34 bits
    of seconds), or 96 bits (nanoseconds and 64 bits of signed seconds)."""
    t = bytes(node)
    size = t[:1]
    r = bytes(_find(node, '<ts_bytes>'))
    edge = _find(node, '<ts_edge>') is not None
    if size == b'4':
        secs = 2 ** 32 - 1 if edge else int.from_bytes(r[:4], 'big')
        return bytes([0xd6, 0xff]) + secs.to_bytes(4, 'big')
    if size == b'8':
        nsec = 999999999 if edge else int.from_bytes(r[:4], 'big') % 1000000000
        secs = 2 ** 34 - 1 if edge else int.from_bytes(r[4:9], 'big') % 2 ** 34
        return bytes([0xd7, 0xff]) + ((nsec << 34) | secs).to_bytes(8, 'big')
    nsec = int.from_bytes(r[:4], 'big') % 1000000000
    # from the year 1 to 9999, or (at the edges) the first and last seconds of that range
    secs = -62135596800 + int.from_bytes(r[4:12], 'big') % 315537897600
    if edge:
        secs = -62135596800 if r[0] % 2 else 253402300799
    return bytes([0xc7, 12, 0xff]) + nsec.to_bytes(4, 'big') + secs.to_bytes(8, 'big', signed=True)


def ext(node):
    t = bytes(_find(node, '<ext_type>'))[0]
    if _find(node, '<reserved>') is not None:
        t = -2 - t % 127
    data = bytes(_find(node, '<ext_data>'))
    form = bytes(_find(node, '<ext_form>'))
    sizes = {b'f1': (0xd4, 1), b'f2': (0xd5, 2), b'f4': (0xd6, 4), b'f8': (0xd7, 8), b'f16': (0xd8, 16)}
    tb = (t % 256).to_bytes(1, 'big')
    if form in sizes:
        marker, n = sizes[form]
        return bytes([marker]) + tb + (data + bytes(n))[:n]
    n = len(data)
    if form == b'e8' and n <= 0xff:
        return bytes([0xc7, n]) + tb + data
    if form in (b'e8', b'e16') and n <= 0xffff:
        return bytes([0xc8]) + n.to_bytes(2, 'big') + tb + data
    return bytes([0xc9]) + n.to_bytes(4, 'big') + tb + data


def encode(value):
    """The bytes of one value of the draft (<mp_value> or <mp_key>)."""
    v = _kids(value)[0]
    kind = str(v.symbol)
    if kind == '<mp_nil>':
        return b'\xc0'
    if kind == '<mp_bool>':
        return b'\xc3' if bytes(v) == b'T' else b'\xc2'
    if kind == '<mp_int>':
        return enc_int(int_value(v), bytes(_find(v, '<int_form>')))
    if kind == '<mp_float>':
        edge = _find(v, '<float_edge>')
        wide = bytes(v)[:3] == b'f64'
        if edge is not None:
            k = bytes(edge)[0] % 6
            if wide:
                return b'\xcb' + struct.pack('>d', FLOAT64_EDGES[k])
            return b'\xca' + struct.pack('>f', FLOAT32_EDGES[k])
        raw = bytes(_find(v, '<float_bytes>'))
        return (b'\xcb' + raw[:8]) if wide else (b'\xca' + raw[:4])
    if kind == '<mp_str>':
        data = text_of(v)
        return header(bytes(_find(v, '<str_form>')), STR, len(data)) + data
    if kind == '<mp_bin>':
        edge = _find(v, '<bin_edge>')
        if edge is not None:
            # 0 to 255 zero bytes, or 256
            n = bytes(edge)[0]
            data = bytes(256 if n == 1 else n)
        else:
            data = bytes(_find(v, '<bin_data>'))
        return header(bytes(_find(v, '<bin_form>')), BIN, len(data)) + data
    if kind == '<mp_array>':
        items = [encode(c) for c in _kids(_find(v, '<mp_items>'))]
        return header(bytes(_find(v, '<coll_form>')), ARRAY, len(items)) + b''.join(items)
    if kind == '<mp_map>':
        seen, pairs = set(), []
        for p in _kids(_find(v, '<mp_pairs>')):
            k = encode(_kids(p)[0])
            # a key once: the first of equal keys stays
            if k in seen:
                continue
            seen.add(k)
            pairs.append(k + encode(_kids(p)[1]))
        return header(bytes(_find(v, '<coll_form>')), MAP, len(pairs)) + b''.join(pairs)
    if kind == '<mp_ext>':
        return ext(v)
    if kind == '<mp_deep>':
        # arrays of one item, nested 50 to 250 deep, around a nil
        depth = 50 + bytes(v)[1] % 201
        return b'\x91' * depth + b'\xc0'
    return timestamp(v)


def msgpack_file(value):
    return encode(value)


<start> ::= <msgpack>
<msgpack> ::= <msgpack_file> := msgpack_file(<mp_value>)
<msgpack_file> ::= rb'(?s).+'

# The draft: what msgpack_file() encodes
<mp_value> ::= <mp_nil> | <mp_bool> | <mp_int> | <mp_float> | <mp_str> | <mp_bin> \
             | <mp_array> | <mp_map> | <mp_ext> | <mp_time>
<mp_nil> ::= b'N'
<mp_bool> ::= b'T' | b'F'
<mp_int> ::= <int_form> <int_bytes>
<int_form> ::= b'pfix' | b'nfix' | b'u8' | b'u16' | b'u32' | b'u64' | b'i8' | b'i16' | b'i32' | b'i64'
<int_bytes> ::= rb'[\x00-\xff]{8}'
# 32 or 64 bits, of any bit pattern
<mp_float> ::= b'f32' <float_bytes> | b'f64' <float_bytes>
<float_bytes> ::= rb'[\x00-\xff]{8}'
# The form drafted (fix, 8, 16 or 32 bits), widened if it cannot hold the length
<mp_str> ::= <str_form> <text>
<str_form> ::= b'fix' | b'8' | b'16' | b'32'
<text> ::= rb'[\x20-\x7e]{0,40}' | rb'[\x20-\xff]{0,12}'
<mp_bin> ::= <bin_form> <bin_data>
<bin_form> ::= b'8' | b'16' | b'32'
<bin_data> ::= rb'[\x00-\xff]{0,40}'
<mp_array> ::= <coll_form> <mp_items>
<mp_items> ::= <mp_value>{0,4}
<mp_map> ::= <coll_form> <mp_pairs>
<mp_pairs> ::= <mp_pair>{0,3}
<mp_pair> ::= <mp_key> <mp_value>
<mp_key> ::= <mp_str> | <mp_int>
<coll_form> ::= b'fix' | b'16' | b'32'
# fixext 1, 2, 4, 8, 16, and ext 8, 16, 32
<mp_ext> ::= <ext_form> <ext_type> <ext_data>
<ext_form> ::= b'f1' | b'f2' | b'f4' | b'f8' | b'f16' | b'e8' | b'e16' | b'e32'
<ext_type> ::= rb'[\x00-\x7f]'
<ext_data> ::= rb'[\x00-\xff]{0,24}'
# 32, 64 or 96 bits
<mp_time> ::= b'4' <ts_bytes> | b'8' <ts_bytes> | b'12' <ts_bytes>
<ts_bytes> ::= rb'[\x00-\xff]{12}'
