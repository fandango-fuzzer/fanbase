# ASN.1 values in DER (X.690): one value, nested in SEQUENCEs, SETs and
# tags: BOOLEAN, INTEGER (of 1 to 20 bytes), BIT STRING, OCTET STRING,
# NULL, OBJECT IDENTIFIER (arcs under 0, 1 and 2, of any size), ENUMERATED,
# the strings UTF8String, PrintableString, IA5String, NumericString,
# VisibleString, BMPString, UniversalString and TeletexString (each of the
# characters its type allows), UTCTime and GeneralizedTime (with fractions
# of a second), SEQUENCE, SET, and context-specific and application tags,
# explicit and implicit.
#
# Fandango draws the value as a draft (<der_value>), and der_file() encodes
# it as DER asks: lengths in their shortest form, integers in their fewest
# bytes, TRUE as 0xFF, the unused bits of a BIT STRING zero, the elements
# of a SET in the order of their encodings, times in UTC with Z and no
# trailing zero in a fraction, and every date one the calendar has.
#
# der_file() also makes what only der-boundary draws: BER (indefinite and
# long lengths, constructed strings, TRUE as 0x01, unsorted SETs, times
# with offsets), tag numbers of several bytes, REAL, and values at the
# edges.
#
# TODO:
# * Schemas are not modelled: the values have no meaning beyond their
#   types.

import datetime
import hashlib


def _kids(node):
    return [c for c in node.children if c.is_non_terminal]


def _find(node, name):
    if str(node.symbol) == name:
        return node
    for c in _kids(node):
        found = _find(c, name)
        if found is not None:
            return found
    return None


def _stream(seed, n):
    out = b''
    while len(out) < n:
        out += hashlib.sha256(seed + len(out).to_bytes(4, 'little')).digest()
    return out[:n]


def length(n, extra=0):
    """A length: short form under 128, else the long form in the fewest bytes
    (or, in BER where asked, `extra` bytes more)."""
    if n < 128 and not extra:
        return bytes([n])
    k = max(1, (n.bit_length() + 7) // 8) + extra
    return bytes([0x80 | k]) + n.to_bytes(k, 'big')


def identifier(cls, constructed, number):
    """The identifier octets: class, constructed bit, and the tag number (in
    base 128 after 0x1F when it is 31 or more)."""
    first = (cls << 6) | (0x20 if constructed else 0)
    if number < 31:
        return bytes([first | number])
    return bytes([first | 0x1f]) + base128(number)


def tlv(ident, content, extra=0):
    return ident + length(len(content), extra) + content


def integer_bytes(v):
    """Two's complement in the fewest bytes."""
    n = (v + (v < 0)).bit_length() // 8 + 1
    return v.to_bytes(n, 'big', signed=True)


def base128(n):
    out = [n & 0x7f]
    n >>= 7
    while n:
        out.insert(0, 0x80 | (n & 0x7f))
        n >>= 7
    return bytes(out)


def oid_bytes(r):
    first = r[0] % 3
    second = r[1] % 40 if first < 2 else r[1] % 200
    arcs = [int.from_bytes(r[2 + 3 * k:5 + 3 * k], 'big') >> (r[2 + 3 * k] % 24) for k in range(r[14] % 5)]
    return base128(40 * first + second) + b''.join(base128(a) for a in arcs)


# The characters of each string type
PRINTABLE = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789 '()+,-./:=?"
STRINGS = {b'utf8': 12, b'printable': 19, b'ia5': 22, b'numeric': 18, b'visible': 26, b'bmp': 30, b'universal': 28, b't61': 20}


def string_content(kind, raw):
    if kind == b'printable':
        return bytes(PRINTABLE[b % len(PRINTABLE)] for b in raw)
    if kind == b'numeric':
        return bytes(b'0123456789 '[b % 11] for b in raw)
    if kind == b'ia5':
        return bytes(b % 128 for b in raw)
    if kind == b'visible':
        return bytes(0x20 + b % 95 for b in raw)
    if kind == b't61':
        return raw
    text = raw.decode('latin-1')
    text = ''.join(chr(0x4e00 + ord(c)) if ord(c) >= 0xf0 else c for c in text)
    if kind == b'utf8':
        return text.encode('utf-8')
    if kind == b'bmp':
        return text.encode('utf-16-be')
    return text.encode('utf-32-be')


def time_content(kind, r, ber):
    day = datetime.date(1950, 1, 1) + datetime.timedelta(days=int.from_bytes(r[:3], 'big') % 36500)
    t = (r[3] % 24, r[4] % 60, r[5] % 60)
    if kind == b'utc':
        stamp = day.strftime('%y%m%d') + '%02d%02d%02d' % t
        if ber:
            return (stamp[:-2] if r[6] % 2 else stamp) + ['Z', '+0130', '-0800'][r[7] % 3]
        return stamp + 'Z'
    day = datetime.date(1, 1, 1) + datetime.timedelta(days=int.from_bytes(r[:3], 'big') % 3652058)
    stamp = '%04d%02d%02d' % (day.year, day.month, day.day) + '%02d%02d%02d' % t
    frac = ['', '.' + str(1 + r[8] % 9), '.' + str(r[9] % 9 + 1) + '%02d' % (r[10] % 99 + 1)][r[11] % 3].rstrip('0')
    frac = '' if frac == '.' else frac
    if ber:
        return stamp + frac + ['', 'Z', '+0530'][r[7] % 3]
    return stamp + frac + 'Z'


def encode(node):
    """The encoding of one value of the draft (<der_value>)."""
    v = _kids(node)[0]
    kind = str(v.symbol)
    tag = bytes(v)[:1]
    raw = bytes(_find(v, '<raw>')) if _find(v, '<raw>') is not None else b''
    if kind == '<boolean>':
        # TRUE is 0xFF in DER; in BER any byte but 0 (1)
        return tlv(b'\x01', {b'T': b'\xff', b'F': b'\x00', b'1': b'\x01'}[tag])
    if kind == '<integer>':
        x = int.from_bytes(raw, 'big', signed=True) if raw else 0
        return tlv(b'\x02', integer_bytes(x))
    if kind == '<enumerated>':
        return tlv(b'\x0a', integer_bytes(int.from_bytes(raw, 'big') if raw else 0))
    if kind == '<bit_string>':
        unused = (raw[0] % 8) if len(raw) > 1 else 0
        data = bytearray(raw[1:])
        if data:
            data[-1] &= (0xff << unused) & 0xff
        else:
            unused = 0
        return tlv(b'\x03', bytes([unused]) + bytes(data))
    if kind == '<octet_string>':
        if tag == b'C' and len(raw) > 1:
            # BER: a constructed OCTET STRING of two segments
            half = len(raw) // 2
            return tlv(b'\x24', tlv(b'\x04', raw[:half]) + tlv(b'\x04', raw[half:]))
        return tlv(b'\x04', raw)
    if kind == '<null>':
        return b'\x05\x00'
    if kind == '<oid>':
        return tlv(b'\x06', oid_bytes(_stream(raw, 16)))
    if kind == '<string>':
        sk = bytes(_find(v, '<string_kind>'))
        return tlv(bytes([STRINGS[sk]]), string_content(sk, raw))
    if kind == '<time>':
        tk = bytes(_find(v, '<time_kind>'))
        ber = tk.endswith(b'b')
        return tlv(b'\x17' if tk[:3] == b'utc' else b'\x18', time_content(tk[:3], _stream(raw, 16), ber).encode())
    if kind == '<real>':
        return tlv(b'\x09', real_content(raw))
    if kind == '<deep_nest>':
        # SEQUENCEs nested 50 to 120 deep around a NULL (past the limit of
        # some readers, 100, within that of others, 128)
        out = b'\x05\x00'
        for _ in range(50 + bytes(v)[1] % 71):
            out = tlv(b'\x30', out)
        return out
    if kind == '<sequence>':
        body = b''.join(encode(c) for c in _kids(_find(v, '<elements>')))
        if tag == b'L':
            # BER: the length in more bytes than it needs
            return tlv(b'\x30', body, 1 + bytes(_find(v, '<len_extra>'))[0] % 3)
        if tag == b'I':
            # BER: indefinite length, ended by two zero bytes
            return b'\x30\x80' + body + b'\x00\x00'
        return tlv(b'\x30', body)
    if kind == '<set>':
        parts = [encode(c) for c in _kids(_find(v, '<elements>'))]
        # DER sorts the elements by their encodings; BER (U) need not
        return tlv(b'\x31', b''.join(parts if tag == b'U' else sorted(parts)))
    # a tagged value: context-specific or application, explicit or implicit
    t = bytes(v)
    cls = 2 if t[:1] == b'c' else 1
    big = _find(v, '<big_tag>')
    number = 31 + int.from_bytes(bytes(big), 'big') % 100000 if big is not None else bytes(_find(v, '<tag_number>'))[0]
    inner = encode(_find(v, '<der_value>'))
    if t[1:2] in (b'x', b'b'):
        return tlv(identifier(cls, True, number), inner)
    # implicit: the inner identifier is replaced, its constructed bit kept
    if inner[0] & 0x1f == 0x1f:
        i = 1
        while inner[i] & 0x80:
            i += 1
        rest = inner[i + 1:]
    else:
        rest = inner[1:]
    return identifier(cls, bool(inner[0] & 0x20), number) + rest


# REAL: zero, the special values, base 2 with a normalized mantissa, and a decimal (NR3)
def real_content(raw):
    k = raw[0] % 6 if raw else 0
    if k == 0:
        return b''
    if k == 1:
        return b'\x40'
    if k == 2:
        return b'\x41'
    if k == 3:
        return b'\x42'
    if k == 4:
        m = (int.from_bytes(raw[1:4] or b'\x01', 'big') | 1)
        e = (raw[4] if len(raw) > 4 else 3) - 128
        return bytes([0x80 | (0x40 if raw[1:2] and raw[1] % 2 else 0)]) + integer_bytes(e)[-1:] + m.to_bytes((m.bit_length() + 7) // 8, 'big')
    return b'\x03' + b'123.E-2'


def der_file(value):
    return encode(value)


<start> ::= <der>
<der> ::= <der_file> := der_file(<der_value>)
<der_file> ::= rb'(?s).+'

# The draft: what der_file() encodes
<der_value> ::= <boolean> | <integer> | <bit_string> | <octet_string> | <null> | <oid> | <enumerated> \
              | <string> | <time> | <sequence> | <set> | <tagged>
<boolean> ::= b'T' | b'F'
<integer> ::= b'I' <raw>
<enumerated> ::= b'E' <raw>
<bit_string> ::= b'B' <raw>
<octet_string> ::= b'O' <raw>
<null> ::= b'N'
<oid> ::= b'D' <raw>
<string> ::= <string_kind> <raw>
<string_kind> ::= b'utf8' | b'printable' | b'ia5' | b'numeric' | b'visible' | b'bmp' | b'universal' | b't61'
<time> ::= <time_kind> <raw>
<time_kind> ::= b'utc' | b'gen'
<sequence> ::= b'S' <elements>
<set> ::= b'T' <elements>
<elements> ::= <der_value>{0,4}
# Context-specific (c) or application (a), explicit (x) or implicit (i), tag 0 to 30
<tagged> ::= b'cx' <tag_number> <der_value> | b'ci' <tag_number> <der_value> | b'ax' <tag_number> <der_value>
<tag_number> ::= rb'[\x00-\x1e]'
<raw> ::= rb'[\x00-\xff]{0,20}'
