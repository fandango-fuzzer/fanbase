# Creative Voice files (.voc): the 26-byte header (version 1.10 or 1.20,
# with its check value) and the blocks after it: the sound as one block of
# the old kind (type 1: 8-bit unsigned PCM, mono, or stereo through an
# extended block, type 8) or of the new kind (type 9: 8-bit unsigned or
# 16-bit signed PCM, A-law or mu-law, one or two channels), continued in 1
# to 3 blocks of type 2, with silence (type 3), text (type 5) or a marker
# (type 4) between them; text before and after it; and the terminator
# (type 0).
#
# Fandango draws the sound as a draft (<voc_draft>), and voc_file() writes
# it: every block size is that of its data, the data are whole frames split
# across the blocks, the time constant of an old block is the one of its rate
# (and an extended block's that of its rate and channels), a file with a
# block of the new kind says version 1.20, and the check value is what the
# version asks for.
#
# voc_file() also makes what only voc-boundary draws: Creative's ADPCM (4,
# 3 and 2 bits from 8, and 4 bits from 16, type 9 codec 0x200), repeated
# sound (types 6 and 7, a count or for ever), the slowest and fastest rates
# an old block can give, silence after the sound, text of 255 characters,
# and no terminator (a file may end without one).
#
# TODO:
# * A file whose sound changes from one block to another (rate, codec or
#   channels) is left out: readers differ on it by design.

import hashlib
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


def _all(node, name):
    if str(node.symbol) == name:
        return [node]
    found = []
    for c in _kids(node):
        found += _all(c, name)
    return found


def _stream(seed, n):
    out = b''
    while len(out) < n:
        out += hashlib.sha256(seed + len(out).to_bytes(4, 'little')).digest()
    return out[:n]


def block(kind, data):
    return bytes([kind]) + len(data).to_bytes(3, 'little') + data


RATES = {b'8': 8000, b'11': 11025, b'22': 22050, b'44': 44100, b'4k': 3906, b'1m': 1000000}

# New-kind codecs: code, bits per sample; old-kind codecs: code, bits
NEW = {b'u8': (0, 8), b's16': (4, 16), b'alaw': (6, 8), b'ulaw': (7, 8), b'ct4': (0x200, 4)}
OLD = {b'u8': (0, 8), b'sb4': (1, 4), b'sb3': (2, 3), b'sb2': (3, 2)}


def extras(nodes):
    out = b''
    for e in nodes:
        k, body = bytes(e)[:1], bytes(e)[1:]
        if k == b'T':
            out += block(5, body + b'\x00')
        elif k == b'M':
            out += block(4, body)
        elif k == b'S':
            out += block(3, body[:2] + bytes([body[2] if len(body) > 2 else 0x83]))
        elif k == b'Z':
            out += block(3, b'')
    return out


def voc_file(draft):
    seed = bytes(_find(draft, '<seed>'))
    frames = 1 + int.from_bytes(bytes(_find(draft, '<frames>')), 'big') % 4096
    rate = RATES[bytes(_find(draft, '<rate>'))]
    new = _find(draft, '<new_sound>')
    old = _find(draft, '<old_sound>')
    channels = 1
    if new is not None:
        codec, bits = NEW[bytes(_find(new, '<new_codec>'))]
        channels = int(bytes(_find(new, '<channels>')))
        version = 0x0114
    else:
        chosen = _find(old, '<old_codec>')
        if chosen is None:
            chosen = _find(old, '<stereo_codec>')
        codec, bits = OLD[bytes(chosen)]
        if bytes(old)[:1] == b'O':
            channels = 2
        version = 0x010a if bytes(_find(draft, '<version>')) == b'10' else 0x0114
    frame_bits = bits * channels
    size = (frames * frame_bits + 7) // 8
    data = _stream(seed, size)
    if codec in (1, 2, 3):
        # Creative's ADPCM from 8 bits starts with a reference byte, an 8-bit sample
        data = bytes([0x80]) + data
    # split the data into whole frames across the first block and its continuations
    pieces = int(bytes(_find(draft, '<split>')))
    unit = max(1, frame_bits // 8) if frame_bits % 8 == 0 else 1
    cuts = sorted({(len(data) * i // pieces) // unit * unit for i in range(1, pieces)} - {0, len(data)})
    parts = [data[a:b] for a, b in zip([0] + cuts, cuts + [len(data)])]
    middle = _all(draft, '<between>')
    out = extras(_kids(_find(draft, '<before>')))
    if new is not None:
        out += block(9, struct.pack('<IBBH', rate, bits, channels, codec) + bytes(4) + parts[0])
    else:
        divisor = max(0, min(255, 256 - round(1000000 / (rate * channels))))
        if channels == 2:
            constant = 65536 - round(256000000 / (2 * rate))
            out += block(8, struct.pack('<HBB', constant, codec, 1))
        out += block(1, bytes([divisor, codec]) + parts[0])
    for i, part in enumerate(parts[1:]):
        if i < len(middle):
            out += extras([middle[i]])
        out += block(2, part)
    out += extras(_kids(_find(draft, '<after>')))
    repeat = _find(draft, '<repeat>')
    if repeat is not None:
        count = int.from_bytes(bytes(repeat)[1:3], 'little')
        out = block(6, struct.pack('<H', count)) + out + block(7, b'')
    if bytes(_find(draft, '<ending>')) == b'z':
        out += b'\x00'
    head = b'Creative Voice File\x1a' + struct.pack('<HHH', 26, version, (~version + 0x1234) & 0xffff)
    return head + out


<start> ::= <voc>
<voc> ::= <voc_file> := voc_file(<voc_draft>)
<voc_file> ::= rb'(?s).+'

# The draft: what voc_file() writes
<voc_draft> ::= <version> <sound> <rate> <before> <split> <between>{0,2} <after> <ending> <frames> <seed>
<version> ::= b'10' | b'20'
# The old kind (type 1), mono (o) or stereo (O), or the new kind (type 9)
<sound> ::= <old_sound> | <new_sound> | <new_sound>
<old_sound> ::= b'o' <old_codec> | b'O' <stereo_codec>
<old_codec> ::= b'u8'
<stereo_codec> ::= b'u8'
<new_sound> ::= b'n' <new_codec> <channels>
<new_codec> ::= b'u8' | b's16' | b'alaw' | b'ulaw'
<channels> ::= b'1' | b'2'
<rate> ::= b'8' | b'11' | b'22' | b'44'
# Text before and after the sound; silence, text or a marker (a place in the
# sound) between the blocks of it
<before> ::= <text>{0,3}
<after> ::= <text>{0,2}
<between> ::= <text> | <marker> | <silence> | <silence>
<text> ::= <extra>
<extra> ::= b'T' rb'[\x20-\x7e]{0,40}'
<marker> ::= b'M' <byte>{2}
# Silence: its length, and the time constant of its rate
<silence> ::= b'S' <byte>{2}
# The sound in one block, or continued in up to 3 more
<split> ::= rb'[1-4]'
# The terminator (z)
<ending> ::= b'z'
<frames> ::= <byte>{2}
<seed> ::= <byte>{1,8}
<byte> ::= rb'[\x00-\xff]'
