# TOML 1.0 documents: key/value pairs at the top and in tables; bare, quoted
# (basic and literal) and dotted keys; strings of all four kinds (basic,
# literal, multi-line basic with line-ending backslashes, multi-line
# literal) with every escape of basic strings; integers in decimal, hex,
# octal and binary, with a sign and underscores; floats with fractions,
# exponents and underscores, inf and nan with or without a sign; booleans;
# offset and local date-times (T or space, fractions of seconds, Z or an
# offset), local dates and local times; arrays of mixed values, nested, on
# several lines with comments and a trailing comma; inline tables; tables,
# dotted table names, and arrays of tables; comments at the end of lines
# and on lines of their own.
#
# Fandango draws the document as a draft (<toml_draft>), and toml_file()
# writes it: every key it writes ends in a number of its own (a bare key
# k3, a quoted "text k4", a dotted d5.k6), so that no key is defined twice
# and no dotted key or table clashes with another, and every date is one
# the calendar has.
#
# toml_file() also makes what only toml-boundary draws: values, keys,
# table headers and dates at the edges, deep nesting, a super-table after
# its sub-table, sub-tables of arrays of tables, CRLF line ends and tabs.
#
# TODO:
# * Documents that TOML calls invalid (a key defined twice, a table
#   defined twice, an inline table extended later) are left out, and so is
#   what only TOML 1.1 allows.

import datetime
import hashlib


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


def _stream(seed, n):
    out = b''
    while len(out) < n:
        out += hashlib.sha256(seed + len(out).to_bytes(4, 'little')).digest()
    return out[:n]


class Names:
    """Numbers for keys, one after the other, so that none is used twice
    (and whether the empty key, which cannot have one, is taken)."""

    def __init__(self):
        self.n = 0
        self.empty_used = False

    def next(self):
        self.n += 1
        return self.n


def _text(raw):
    """Text from the draft: bytes as Latin-1 characters, some of them
    above U+00FF where the draft says so."""
    t = raw.decode('latin-1')
    return ''.join(chr(0x4e00 + ord(c)) if ord(c) >= 0xf0 else c for c in t)


_ESCAPES = {'\b': '\\b', '\t': '\\t', '\n': '\\n', '\f': '\\f', '\r': '\\r', '"': '\\"', '\\': '\\\\'}


def basic(t, seed):
    """A basic string: the escapes TOML has, \\u and \\U for some characters,
    and every control character escaped."""
    out = []
    for i, c in enumerate(t):
        if c in _ESCAPES:
            out.append(_ESCAPES[c])
        elif ord(c) < 0x20 or ord(c) == 0x7f:
            out.append('\\u%04X' % ord(c))
        elif ord(c) > 0x7e and seed[i % len(seed)] % 3 == 0:
            out.append('\\U%08X' % ord(c) if seed[i % len(seed)] % 2 else '\\u%04X' % ord(c))
        else:
            out.append(c)
    return '"' + ''.join(out) + '"'


def literal(t):
    """A literal string: as it is, without apostrophes or control characters."""
    return "'" + ''.join(c for c in t if c != "'" and (c == '\t' or (ord(c) >= 0x20 and ord(c) != 0x7f))) + "'"


def ml_basic(t, seed):
    lines = [basic(t[i:i + 16], seed)[1:-1] for i in range(0, max(1, len(t)), 16)]
    # a line-ending backslash joins two lines and eats the white space after it
    return '"""\n' + ' \\\n    '.join(lines) + '\n"""'


def ml_literal(t):
    return "'''\n" + literal(t)[1:-1].replace("''", "' '") + "\n'''"


def string(node, seed):
    kind = bytes(node)[:1]
    if kind == b'E':
        return STRING_EDGES[bytes(node)[1] % len(STRING_EDGES)]
    t = _text(bytes(_find(node, '<str_text>')))
    if kind == b'b':
        return basic(t, seed)
    if kind == b'l':
        return literal(t)
    if kind == b'm':
        return ml_basic(t, seed)
    return ml_literal(t)


def _underscored(digits, every):
    if every == 0 or len(digits) <= every:
        return digits
    first = len(digits) % every or every
    parts = [digits[:first]] + [digits[i:i + every] for i in range(first, len(digits), every)]
    return '_'.join(parts)


# Values at the edges, as TOML text
INT_EDGES = ['9223372036854775807', '-9223372036854775808', '+0', '-0', '0x7fffffffffffffff', '0xDEAD_beef',
             '0o777777777777777777777', '0b' + '1' * 63, '1_2_3_4', '0']
FLOAT_EDGES = ['1e308', '5e-324', '1.7976931348623157e+308', '0.0', '-0e0', '3.141592653589793238462643383279',
               '1_000.000_001', '9_007_199_254_740_993.0', '6.626e-34', '-inf']
STRING_EDGES = ['"\\U0010FFFF \\U0001F600 \\u00E9 \\u0000 \\b\\t\\n\\f\\r\\" \\\\"', '""', "''",
                '"""\nab""""', '"""\nab"""""', "'''\nab'''''", "'''\nit''s'''", '"""\n  \\\n\n  joined"""',
                '"' + 'x' * 10000 + '"', "'C:\\Users\\nodejs\\templates'"]
DATE_EDGES = ['2000-02-29T00:00:00Z', '2024-02-29 12:00:00-00:00', '0001-01-01', '9999-12-31T23:59:59.999999999+23:59',
              '1979-05-27t07:32:00z', '00:00:00', '23:59:59.123456789', '1987-07-05T17:45:00.5-23:59', '1979-05-27T07:32:00']


def integer(node):
    kind = bytes(node)[:1]
    if kind == b'E':
        return INT_EDGES[bytes(node)[1] % len(INT_EDGES)]
    r = bytes(_find(node, '<int_bytes>'))
    v = int.from_bytes(r, 'big') % (2 ** 63)
    if kind == b'd':
        v = v >> (r[0] % 63)
        sign = ['', '+', '-'][r[1] % 3]
        if v == 0 and sign == '-':
            sign = ''
        return sign + _underscored(str(v), r[2] % 4)
    if kind == b'x':
        return '0x' + _underscored('%x' % (v >> (r[0] % 60)), r[2] % 5)
    if kind == b'o':
        return '0o' + _underscored('%o' % (v >> (r[0] % 60)), r[2] % 4)
    return '0b' + _underscored('{:b}'.format(v >> (r[0] % 60)), r[2] % 9)


def flt(node):
    kind = bytes(node)[:1]
    if kind == b'E':
        return FLOAT_EDGES[bytes(node)[1] % len(FLOAT_EDGES)]
    r = bytes(_find(node, '<float_bytes>'))
    if kind == b's':
        return ['inf', '+inf', '-inf', 'nan', '+nan', '-nan', '-0.0', '+0.0'][r[0] % 8]
    sign = ['', '+', '-'][r[1] % 3]
    whole = _underscored(str(int.from_bytes(r[2:5], 'big') >> (r[5] % 24)), r[6] % 4)
    frac = str(int.from_bytes(r[7:9], 'big'))
    exp = ['', 'e' + str(r[9] % 40), 'E-' + str(r[9] % 300), 'e+' + str(r[9] % 30)][r[10] % 4]
    if kind == b'e':
        return sign + whole + (exp or 'e6')
    return sign + whole + '.' + frac + exp


def date_time(node):
    kind = bytes(node)[:1]
    if kind == b'E':
        return DATE_EDGES[bytes(node)[1] % len(DATE_EDGES)]
    r = bytes(_find(node, '<dt_bytes>'))
    day = datetime.date(1, 1, 1) + datetime.timedelta(days=int.from_bytes(r[:3], 'big') % 3652058)
    t = datetime.time(r[3] % 24, r[4] % 60, r[5] % 60)
    frac = ['', '.' + str(r[6] % 10), '.' + '%06d' % (int.from_bytes(r[7:10], 'big') % 1000000)][r[10] % 3]
    sep = 'T' if r[11] % 2 else ' '
    offset = ['Z', 'z', '+00:00', '-07:00', '+05:30', '+14:00', '-12:00'][r[12] % 7]
    if kind == b'o':
        return day.isoformat() + sep + t.isoformat() + frac + offset
    if kind == b'l':
        return day.isoformat() + sep + t.isoformat() + frac
    if kind == b'd':
        return day.isoformat()
    return t.isoformat() + frac


def value(node, names, seed, depth=0):
    v = _kids(node)[0]
    kind = str(v.symbol)
    if kind == '<string>':
        return string(v, seed)
    if kind == '<integer>':
        return integer(v)
    if kind == '<float>':
        return flt(v)
    if kind == '<boolean>':
        return 'true' if bytes(v) == b't' else 'false'
    if kind == '<date_time>':
        return date_time(v)
    if kind == '<deep>':
        # arrays, or inline tables, nested 10 to 60 deep
        d = 10 + bytes(v)[1] % 51
        if bytes(v)[2] % 2:
            return '[' * d + ']' * d
        return '{ a = ' * d + '1' + ' }' * d
    if kind == '<array>':
        items = [value(c, names, seed, depth + 1) for c in _kids(_find(v, '<items>'))]
        if bytes(v)[:1] == b'm' and items:
            # on several lines, with a comment and a trailing comma
            return '[\n' + ''.join('  ' + i + ',  # item\n' for i in items) + ']'
        return '[' + ', '.join(items) + ']'
    # an inline table
    pairs = [key(_kids(p)[0], names) + ' = ' + value(_kids(p)[1], names, seed, depth + 1) for p in _kids(_find(v, '<inline_pairs>'))]
    return '{' + (' ' + ', '.join(pairs) + ' ' if pairs else '') + '}'


def key(node, names):
    """A key of its own: bare, quoted (basic or literal) or dotted."""
    k = _kids(node)[0]
    n = names.next()
    kind = str(k.symbol)
    if kind == '<bare_key>':
        return bytes(k).decode() + '_k' + str(n)
    if kind == '<key_edge>':
        e = bytes(k)[1] % 5
        if e == 0 and not names.empty_used:
            names.empty_used = True
            return '""'
        if e == 1:
            return str(1000000 + n)
        if e == 2:
            return 'a_d' + str(n) + ' . b_d' + str(n) + ' .\tk' + str(n)
        if e == 3:
            return 'a_d' + str(n) + '."b.c d' + str(n) + '".k' + str(n)
        return '-' + str(n)
    if kind == '<quoted_key>':
        t = _text(bytes(_find(k, '<str_text>'))) + ' k' + str(n)
        return basic(t, b'\x01') if bytes(k)[:1] == b'"' else literal(t)
    parts = [bytes(p).decode() for p in _kids(k) if str(p.symbol) == '<bare_key>']
    return '.'.join(p + '_d' + str(n) for p in parts) + '.k' + str(n)


def pair(p, names, seed, loose=False):
    line = key(_kids(p)[0], names) + ('\t=\t' if loose else ' = ') + value(_kids(p)[1], names, seed)
    if _find(p, '<comment>') is not None:
        line += '  # ' + bytes(_find(p, '<comment>')).decode('latin-1').replace('\n', ' ').replace('\r', ' ')
    return line + '\n'


def toml_file(draft):
    names = Names()
    seed = bytes(_find(draft, '<seed>'))
    loose = _find(draft, '<loose>') is not None
    out = ''
    if _find(draft, '<head_comment>') is not None:
        out += '# ' + bytes(_find(draft, '<head_comment>')).decode('latin-1') + '\n\n'
    for p in _kids(_find(draft, '<top>')):
        out += pair(p, names, seed, loose)
    for t in _kids(_find(draft, '<tables>')):
        segments = [bytes(s).decode() + '_t' + str(names.next()) for s in _kids(_find(t, '<table_name>'))]
        name = '.'.join(segments)
        kind = bytes(t)[:2]
        if kind == b'[[':
            for e in _kids(_find(t, '<aot_entries>')):
                out += '\n[[' + name + ']]\n'
                for p in _kids(e):
                    out += pair(p, names, seed, loose)
            if _find(t, '<aot_sub>') is not None:
                # a sub-table of the last element of the array
                out += '\n[' + name + '.sub_t' + str(names.next()) + ']\n'
                for p in _kids(_find(t, '<aot_sub>')):
                    out += pair(p, names, seed, loose)
        elif kind == b'[ ':
            # white space and a quoted part in the header
            out += '\n[ ' + ' . '.join(segments) + ' . "q ' + str(names.next()) + '" ]\n'
            for p in _kids(_find(t, '<table_pairs>')):
                out += pair(p, names, seed, loose)
        elif kind == b'[S':
            # a sub-table first, then its super-table
            sub = 'sub_t' + str(names.next())
            out += '\n[' + name + '.' + sub + ']\n'
            for p in _kids(_find(t, '<table_pairs>')):
                out += pair(p, names, seed, loose)
            out += '\n[' + name + ']\nafter_k' + str(names.next()) + ' = 1\n'
        else:
            out += '\n[' + name + ']\n'
            for p in _kids(_find(t, '<table_pairs>')):
                out += pair(p, names, seed, loose)
    if _find(draft, '<crlf>') is not None:
        out = out.replace('\n', '\r\n')
    return out.encode('utf-8')


<start> ::= <toml>
<toml> ::= <toml_file> := toml_file(<toml_draft>)
<toml_file> ::= rb'(?s).+'

# The draft: what toml_file() writes
<toml_draft> ::= <head_comment>? <top> <tables> <seed>
<head_comment> ::= rb'[\x20-\x7e]{0,40}'
<top> ::= <pair>{0,5}
<tables> ::= <table>{0,3}
<table> ::= b'[' <table_name> <table_pairs> | b'[[' <table_name> <aot_entries>
<table_name> ::= <bare_key> | <bare_key> <bare_key>
<table_pairs> ::= <pair>{0,4}
<aot_entries> ::= <aot_entry>{1,3}
<aot_entry> ::= <pair>{0,3}
<pair> ::= <key> <value> <comment>?
<comment> ::= rb'[\x20-\x7e]{0,30}'
<key> ::= <bare_key> | <quoted_key> | <dotted_key>
<bare_key> ::= rb'[A-Za-z0-9_-]{1,12}'
<quoted_key> ::= b'"' <str_text> | b"'" <str_text>
<dotted_key> ::= <bare_key> <bare_key> | <bare_key> <bare_key> <bare_key>
<value> ::= <string> | <integer> | <float> | <boolean> | <date_time> | <array> | <inline_table>
# Basic, literal, multi-line basic, multi-line literal
<string> ::= b'b' <str_text> | b'l' <str_text> | b'm' <str_text> | b'M' <str_text>
<str_text> ::= rb'[\x20-\x7e]{0,30}' | rb'[\x00-\xff]{0,16}'
# Decimal, hex, octal, binary
<integer> ::= b'd' <int_bytes> | b'x' <int_bytes> | b'o' <int_bytes> | b'b' <int_bytes>
<int_bytes> ::= rb'[\x00-\xff]{8}'
# With a fraction, with an exponent only, or special (inf, nan, signed zero)
<float> ::= b'f' <float_bytes> | b'e' <float_bytes> | b's' <float_bytes>
<float_bytes> ::= rb'[\x00-\xff]{11}'
<boolean> ::= b't' | b'f'
# Offset date-time, local date-time, local date, local time
<date_time> ::= b'o' <dt_bytes> | b'l' <dt_bytes> | b'd' <dt_bytes> | b't' <dt_bytes>
<dt_bytes> ::= rb'[\x00-\xff]{13}'
# On one line, or on several (m)
<array> ::= b'a' <items> | b'm' <items>
<items> ::= <value>{0,4}
<inline_table> ::= b'{' <inline_pairs>
<inline_pairs> ::= <inline_pair>{0,3}
<inline_pair> ::= <key> <value>
<seed> ::= rb'[\x00-\xff]{1,8}'
