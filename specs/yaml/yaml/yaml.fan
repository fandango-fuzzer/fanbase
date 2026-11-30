# YAML streams of one to three documents: block mappings and sequences
# (nested, with a sequence inside a mapping at the key's indentation or
# further in) and flow mappings and sequences; scalars plain, single-quoted
# (with '' for an apostrophe), double-quoted (with every escape YAML 1.1 and
# 1.2 share: \0 \a \b \t \n \v \f \r \e \" \/ \\ \N \_ \L \P \x \u \U),
# literal and folded (with the strip and keep chomping indicators); strings,
# integers (decimal, octal, hex), floats (.inf, .nan, exponents), booleans,
# nulls (~, null, nothing) and timestamps; anchors and aliases; the standard
# tags (!!str, !!int, !!float, !!bool, !!null, !!seq, !!map, !!binary,
# !!timestamp) on values of their type; comments on lines of their own and
# after values; a %YAML directive, document start and end markers.
#
# Fandango draws the stream as a draft (<yaml_draft>), and yaml_file()
# writes it: a plain scalar holds no indicator that would end it or make it
# something else, every key of a mapping is a key of its own (it ends in a
# number), an alias names an anchor already defined in its document, an
# empty collection is written in flow style, and a block scalar is written
# only where a block may stand.
#
# yaml_file() also makes what only yaml-boundary draws: merge keys, sets,
# ordered maps and pairs, verbatim and non-specific tags, explicit keys,
# deep nesting, plain and double-quoted scalars over several lines, block
# scalars with an indentation indicator, values at the edges, a byte-order
# mark, and long anchor names.
#
# TODO:
# * Documents that YAML calls invalid (a key twice, an alias before its
#   anchor, tabs in indentation), and tags without a constructor in the
#   standard schemas, are left out: readers differ on them by design.

import base64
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


def _child(node, name):
    """The child of `node` called `name` (not a deeper one), or None."""
    for c in _kids(node):
        if str(c.symbol) == name:
            return c
    return None


def _stream(seed, n):
    out = b''
    while len(out) < n:
        out += hashlib.sha256(seed + len(out).to_bytes(4, 'little')).digest()
    return out[:n]


class Doc:
    """What one document has defined so far: the anchors of nodes already
    complete (an alias to an open one would make a recursive structure), and
    a number for keys."""

    def __init__(self, names):
        self.anchors = []
        self.names = names

    def number(self):
        self.names[0] += 1
        return self.names[0]


# --- scalars

_INDICATORS = set('-?:,[]{}#&*!|>\'"%@`')
# In flow context a plain scalar also stops at ? and : for some readers (YAML 1.1)
_FLOW = set(',[]{}?:')

_DQ_ESCAPES = {'\0': '\\0', '\a': '\\a', '\b': '\\b', '\t': '\\t', '\n': '\\n', '\v': '\\v', '\f': '\\f',
               '\r': '\\r', '\x1b': '\\e', '"': '\\"', '\\': '\\\\', '\x85': '\\N', '\xa0': '\\_',
               ' ': '\\L', ' ': '\\P'}


def _text(raw):
    t = raw.decode('latin-1')
    return ''.join(chr(0x4e00 + ord(c)) if ord(c) >= 0xf0 else c for c in t)


def double(t, r):
    out = []
    for i, c in enumerate(t):
        if c in _DQ_ESCAPES:
            out.append(_DQ_ESCAPES[c])
        elif ord(c) < 0x20 or ord(c) == 0x7f or 0x80 <= ord(c) < 0xa0:
            out.append('\\x%02X' % ord(c))
        elif ord(c) > 0x7e and r[i % len(r)] % 3 == 0:
            out.append('\\U%08X' % ord(c) if r[i % len(r)] % 2 else '\\u%04X' % ord(c))
        elif c == '/' and r[i % len(r)] % 2:
            out.append('\\/')
        else:
            out.append(c)
    return '"' + ''.join(out) + '"'


def single(t):
    # printable characters only: a single-quoted scalar has no escapes
    t = ''.join(c for c in t if 0x20 <= ord(c) < 0x7f or ord(c) >= 0xa0)
    return "'" + t.replace("'", "''") + "'"


def plain_ok(t, flow):
    """Whether t can be written as a plain scalar (and read back as a string)."""
    if not t or t != t.strip() or t[0] in _INDICATORS or any(ord(c) < 0x20 or 0x7f <= ord(c) < 0xa0 for c in t):
        return False
    if ': ' in t or ' #' in t or t.endswith(':') or (flow and any(c in _FLOW for c in t)):
        return False
    lower = t.lower()
    if lower in ('true', 'false', 'yes', 'no', 'on', 'off', 'y', 'n', 'null', '~') or t[0].isdigit() or t[0] in '+.':
        return False
    return True


def block_scalar(t, style, chomp, indent):
    """A literal (|) or folded (>) scalar, its lines indented by `indent` (at
    least 1, so that no line of it reads as a document marker); its first
    line starts with a character, so that its indentation needs no indicator."""
    indent = max(indent, 1)
    lines = [''.join(c for c in line if c == '\t' or 0x20 <= ord(c) < 0x7f or ord(c) >= 0xa0).rstrip()
             for line in t.split('\n')] or ['']
    lines = [lines[0].lstrip(' \t') or 'x'] + lines[1:]
    head = style + {'c': '', 's': '-', 'k': '+'}[chomp]
    return head + '\n' + ''.join((' ' * indent + l if l else '') + '\n' for l in lines) + ('\n' if chomp == 'k' else '')


def scalar_text(node, flow, indent, doc, r):
    """The text of a scalar: its value, in the drafted style where that style can hold it."""
    kind = bytes(_find(node, '<scalar_kind>'))[:1]
    style = bytes(_find(node, '<scalar_style>'))
    raw = bytes(_find(node, '<scalar_bytes>'))
    if kind == b's':
        t = _text(raw)
        if style == b'p' and plain_ok(t, flow):
            return t
        if style == b'w' and not flow and plain_ok(t, False) and ' ' in t:
            # a plain scalar over two lines: the line break folds into a space
            cut = t.index(' ')
            return t[:cut] + '\n' + ' ' * max(indent, 1) + t[cut + 1:].lstrip() if t[cut + 1:].strip() else t
        if style == b'e' and not flow:
            # a double-quoted scalar over two lines, the break escaped
            q = double(t, raw or b'\x01')
            return q[:len(q) // 2] + '\\\n' + ' ' * max(indent, 1) + q[len(q) // 2:] if len(q) > 4 and q[len(q) // 2 - 1] != '\\' else q
        if style == b'i' and not flow and indent >= 2:
            # a literal scalar whose first line starts with spaces: its
            # indentation is given by an indicator
            body = block_scalar('x' + t, '|', 'c', indent)
            return '|2' + body[1:].replace('\n' + ' ' * indent + 'x', '\n' + ' ' * indent + '  ', 1)
        if style == b'q':
            return single(t)
        if style in (b'l', b'f') and not flow:
            return block_scalar(t, '|' if style == b'l' else '>', 'csk'[raw[0] % 3] if raw else 'c', indent)
        return double(t, raw or b'\x01')
    n = int.from_bytes(_stream(raw, 8), 'big')
    if kind == b'E':
        return EDGE_SCALARS[raw[0] % len(EDGE_SCALARS)] if raw else '0'
    if kind == b'i':
        v = n % (2 ** 63) >> (n % 60)
        return [str(v), '-' + str(v), '0o%o' % v, '0x%x' % v][n % 4]
    if kind == b'f':
        return ['.inf', '-.inf', '.nan', '1.5e+3', '-0.25', '3.14159', '1.0e-10', '0.0', '-1.0E+2'][n % 9]
    if kind == b'b':
        return ['true', 'false', 'True', 'FALSE'][n % 4]
    if kind == b'n':
        return ['~', 'null', 'Null', ''][n % 4] if not flow else ['~', 'null'][n % 2]
    day = datetime.date(1970, 1, 1) + datetime.timedelta(days=n % 40000)
    t = datetime.time(n % 24, (n >> 5) % 60, (n >> 11) % 60)
    return [day.isoformat(), day.isoformat() + 'T' + t.isoformat() + 'Z', day.isoformat() + ' ' + t.isoformat() + '.5 -05:00'][n % 3]


_TAGS = {b's': '!!str', b'i': '!!int', b'f': '!!float', b'b': '!!bool', b'n': '!!null', b't': '!!timestamp'}


# --- nodes

def props(node, doc, kind, is_map):
    """The anchor and tag of a node, as text before it (or nothing), and the
    anchor's name (made usable by close() once the node is complete)."""
    out = []
    name = None
    if _child(node, '<anchor>') is not None:
        name = ('anchor_' + 'x' * 40 if bytes(_child(node, '<anchor>')) == b'&&' else 'a') + str(doc.number())
        out.append('&' + name)
    if _child(node, '<tag>') is not None:
        if kind == 'map':
            out.append('!!map')
        elif kind == 'seq':
            out.append('!!seq')
        else:
            out.append(_TAGS.get(kind, '!!str'))
    return ' '.join(out), name


def close(doc, name):
    if name is not None:
        doc.anchors.append(name)


# Integers, floats and timestamps at the edges, as YAML 1.1 and 1.2 write them
EDGE_SCALARS = ['1180591620717411303424', '-9223372036854775809', '0b1010_0111', '0x_0A_74_AE', '190:20:30', '1_000',
                '1_000.5', '-.INF', '.NaN', '+12e03', '6.8523015e+5', '2001-12-14t21:59:43.10-05:00', '2002-12-14',
                '2001-12-15 2:59:43.10', '0.', '-0']


def special(v, doc, flow):
    """The text of a special value: a merge, a set, an ordered map, pairs,
    a verbatim or non-specific tag, deep nesting, or a value at the edges."""
    kind = bytes(v)[1:2]
    r = bytes(v)[2:] or b'\x00'
    n = str(doc.number())
    if kind == b'm':
        return '{base_' + n + ': &b' + n + ' {x: 1, y: 2}, derived_' + n + ': {<<: *b' + n + ', z: 3}}'
    if kind == b's':
        return '!!set {? a_' + n + ', ? b_' + n + '}'
    if kind == b'o':
        return '!!omap [{a_' + n + ': 1}, {b_' + n + ': 2}]'
    if kind == b'p':
        return '!!pairs [{a: 1}, {a: 2}]'
    if kind == b'v':
        return '!<tag:yaml.org,2002:str> ' + double(_text(r), r)
    if kind == b'n':
        return '! ' + double(_text(r), r)
    if kind == b'd':
        depth = 50 + r[0] % 101
        return '[' * depth + ']' * depth
    return EDGE_SCALARS[r[0] % len(EDGE_SCALARS)]


def deep_block(v, doc, indent):
    """Block mappings nested 20 to 40 deep, on the lines that follow."""
    depth = 20 + (bytes(v)[2:3] or b'\x00')[0] % 21
    out = '\n'
    for k in range(depth):
        out += ' ' * (indent + 2 * k) + 'level_' + str(doc.number()) + ':' + ('\n' if k + 1 < depth else ' leaf\n')
    return out


def node_kind(node):
    v = _kids(_find(node, '<y_value>'))[0]
    name = str(v.symbol)
    if name == '<y_special>':
        return 'special', v
    if name == '<y_scalar>':
        kind = bytes(_find(v, '<scalar_kind>'))[:1]
        return ('bin' if kind == b'x' else kind), v
    if name == '<y_map>':
        return 'map', v
    if name == '<y_seq>':
        return 'seq', v
    return 'alias', v


def flow_text(node, doc):
    """A node in flow context, on one line."""
    kind, v = node_kind(node)
    if kind == 'alias' and doc.anchors:
        return '*' + doc.anchors[bytes(v)[1] % len(doc.anchors)]
    if kind == 'alias':
        return 'null'
    if kind == 'special':
        return 'null' if bytes(v)[1:2] == b'D' else special(v, doc, True)
    if kind == 'bin':
        return '!!binary ' + base64.b64encode(bytes(_find(v, '<scalar_bytes>'))).decode()
    p, name = props(node, doc, kind, kind == 'map')
    p = (p + ' ') if p else ''
    if kind in ('map', 'seq'):
        text = p + flow_text_body(kind, v, doc)
    else:
        text = p + scalar_text(v, True, 0, doc, b'')
    close(doc, name)
    return text


def key_text(pair, doc, flow):
    """A key of its own: text and a number, plain where it can be, else quoted."""
    raw = bytes(_find(_child(pair, '<y_key>'), '<key_text>'))
    t = _text(raw).strip() + '_' + str(doc.number())
    if plain_ok(t, flow) and t[0].isalpha():
        return t
    return double(t, raw or b'\x01')


def block_text(node, doc, indent):
    """A node after a key's colon or a dash: on the same line (scalars, flow
    collections, empty ones) or on the lines that follow, indented."""
    kind, v = node_kind(node)
    if kind == 'alias':
        return ' *' + doc.anchors[bytes(v)[1] % len(doc.anchors)] + '\n' if doc.anchors else ' null\n'
    if kind == 'special':
        if bytes(v)[1:2] == b'D':
            return deep_block(v, doc, indent)
        return ' ' + special(v, doc, False) + '\n'
    if kind == 'bin':
        data = base64.b64encode(bytes(_find(v, '<scalar_bytes>'))).decode()
        pad = ' ' * max(indent, 1)
        return ' !!binary |\n' + ''.join(pad + data[i:i + 40] + '\n' for i in range(0, max(1, len(data)), 40))
    style = bytes(_find(v, '<coll_style>'))[:1] if kind in ('map', 'seq') else b''
    items = _kids(_find(v, '<y_pairs>' if kind == 'map' else '<y_items>')) if kind in ('map', 'seq') else []
    p, name = props(node, doc, kind, kind == 'map')
    if kind in ('map', 'seq') and (style == b'f' or not items):
        # flow style, or an empty collection (block style cannot be empty)
        out = ' ' + (p + ' ' if p else '') + flow_text_body(kind, v, doc) + '\n'
    elif kind in ('map', 'seq'):
        out = (' ' + p if p else '') + '\n' + block_body(kind, items, doc, indent)
    else:
        text = scalar_text(v, False, indent, doc, b'')
        out = ' ' + (p + ' ' if p else '') + text + ('' if text[:1] in ('|', '>') else '\n')
    close(doc, name)
    return out


def flow_text_body(kind, v, doc):
    if kind == 'map':
        return '{' + ', '.join(key_text(pr, doc, True) + ': ' + flow_text(_child(pr, '<y_node>'), doc) for pr in _kids(_find(v, '<y_pairs>'))) + '}'
    return '[' + ', '.join(flow_text(c, doc) for c in _kids(_find(v, '<y_items>'))) + ']'


def block_body(kind, items, doc, indent):
    """The lines of a block mapping or sequence, at `indent`."""
    pad = ' ' * indent
    out = ''
    for k, it in enumerate(items):
        if kind == 'map':
            child = _child(it, '<y_node>')
            ckind, cv = node_kind(child)
            # a sequence under a key may stand at the key's own indentation
            same = ckind == 'seq' and bytes(_find(cv, '<coll_style>'))[:1] == b'c'
            if _child(it, '<explicit>') is not None:
                # an explicit key: ? on one line, : on the next
                out += pad + '? ' + key_text(it, doc, False) + '\n' + pad + ':' + block_text(child, doc, indent + 2)
            else:
                out += pad + key_text(it, doc, False) + ':' + block_text(child, doc, indent if same else indent + 2)
        else:
            out += pad + '-' + block_text(it, doc, indent + 2)
        comment = _child(_child(it, '<y_node>') if kind == 'map' else it, '<y_comment>')
        if comment is not None:
            out += pad + '# ' + bytes(comment).decode('latin-1') + '\n'
    return out


def document(d, names, first):
    doc = Doc(names)
    out = ''
    if _find(d, '<y_directive>') is not None:
        out += '%YAML 1.1\n'
    if out or not first or _find(d, '<y_start>') is not None:
        out += '---'
        body = block_text(_find(d, '<y_node>'), doc, 0)
    else:
        body = block_text(_find(d, '<y_node>'), doc, 0)
        # the document's root without a marker before it
        body = body[1:] if body.startswith(' ') else body.lstrip('\n')
    out += body
    if _find(d, '<y_end>') is not None:
        out += '...\n'
    return out


def yaml_file(draft):
    names = [0]
    docs = _kids(_find(draft, '<y_docs>'))
    out = ''
    for k, d in enumerate(docs):
        # a directive may only follow the end marker of the document before it
        if k > 0 and _find(d, '<y_directive>') is not None and not out.endswith('...\n'):
            out += '...\n'
        out += document(d, names, k == 0)
    if _find(draft, '<y_head_comment>') is not None:
        out = '# ' + bytes(_find(draft, '<y_head_comment>')).decode('latin-1') + '\n' + out
    if _find(draft, '<bom>') is not None:
        out = '\ufeff' + out
    return out.encode('utf-8')


<start> ::= <yaml>
<yaml> ::= <yaml_file> := yaml_file(<yaml_draft>)
<yaml_file> ::= rb'(?s).+'

# The draft: what yaml_file() writes
<yaml_draft> ::= <y_head_comment>? <y_docs>
<y_head_comment> ::= rb'[\x20-\x7e]{0,40}'
<y_docs> ::= <y_doc> | <y_doc> <y_doc> | <y_doc> <y_doc> <y_doc>
<y_doc> ::= <y_directive>? <y_start>? <y_node> <y_end>?
<y_directive> ::= b'%'
<y_start> ::= b'-'
<y_end> ::= b'.'
<y_node> ::= <anchor>? <tag>? <y_value> <y_comment>?
<anchor> ::= b'&'
<tag> ::= b'!'
<y_comment> ::= rb'[\x20-\x7e]{0,30}'
<y_value> ::= <y_scalar> | <y_map> | <y_seq> | <y_alias>
# String, integer, float, boolean, null, timestamp, binary (base64, !!binary)
<y_scalar> ::= <scalar_kind> <scalar_style> <scalar_bytes>
<scalar_kind> ::= b's' | b'i' | b'f' | b'b' | b'n' | b't' | b'x'
# Plain, single-quoted, double-quoted, literal, folded
<scalar_style> ::= b'p' | b'q' | b'd' | b'l' | b'f'
<scalar_bytes> ::= rb'[\x20-\x7e]{0,30}' | rb'[\x00-\xff]{0,16}' | rb'[a-z \n]{0,60}'
# Block (b), block with a sequence at the key's indentation (c), flow (f)
<y_map> ::= <coll_style> <y_pairs>
<y_pairs> ::= <y_pair>{0,4}
<y_pair> ::= <y_key> <y_node>
<y_key> ::= <key_text>
<key_text> ::= rb'[A-Za-z][A-Za-z0-9_ -]{0,14}' | rb'[\x20-\xff]{1,10}'
<y_seq> ::= <coll_style> <y_items>
<y_items> ::= <y_node>{0,4}
<coll_style> ::= b'b' | b'c' | b'f'
<y_alias> ::= b'*' rb'[\x00-\xff]'
