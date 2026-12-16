# Sun and NeXT audio (.au, .snd), big-endian: the 24-byte header (magic,
# data offset, data size, encoding, sample rate, channels), an annotation,
# and the samples: mu-law and A-law, linear PCM of 8, 16, 24 and 32 bits,
# and floats of 32 and 64 bits, in one or two channels at the usual rates
# (8,000 to 96,000 Hz); the data size given, or left unknown (0xFFFFFFFF) as
# the writer of a stream leaves it; an annotation of NULs, or of text that a
# NUL ends.
#
# Fandango draws the sound as a draft (<au_draft>), and au_file() writes it:
# the annotation is at least 4 bytes, as Sun's header asks, and the data
# offset past it a multiple of 8; the data size is that of the samples,
# which are whole frames; floats are finite numbers between -1 and 1.
#
# au_file() also makes what only au-boundary draws: the ADPCM encodings
# (G.721, G.722, and G.723 of 3 and 5 bits), 3 to 32 channels, rates of 1 to
# 384,000 Hz, an annotation of up to 2,048 bytes of any value, no
# annotation, and a data offset that is not a multiple of 8.
#
# TODO:
# * The encodings of DSP programs, emphasized and compressed linear PCM
#   (8 to 22, and 28 to 30) are left out: no reader reads them.

import hashlib
import math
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


def _stream(seed, n):
    out = b''
    while len(out) < n:
        out += hashlib.sha256(seed + len(out).to_bytes(4, 'little')).digest()
    return out[:n]


# Encoding code, bytes per sample (or bits, for ADPCM), and how a float sample is packed
ENCODINGS = {b'u': (1, 1, ''), b'a': (27, 1, ''), b'8': (2, 1, ''), b'16': (3, 2, ''), b'24': (4, 3, ''),
             b'32': (5, 4, ''), b'f': (6, 4, 'f'), b'd': (7, 8, 'd'),
             b'g721': (23, -4, ''), b'g722': (24, -8, ''), b'g723_3': (25, -3, ''), b'g723_5': (26, -5, '')}

RATES = {b'8': 8000, b'11': 11025, b'16': 16000, b'22': 22050, b'32': 32000, b'44': 44100, b'48': 48000,
         b'96': 96000, b'1': 1, b'2k': 2000, b'192': 192000, b'384': 384000}


def samples(kind, frames, channels, seed):
    code, size, pack = ENCODINGS[kind]
    if size < 0:
        # ADPCM: any code is one the decoder takes
        return _stream(seed, (frames * channels * -size + 7) // 8)
    raw = _stream(seed, frames * channels * 8)
    if not pack:
        return raw[:frames * channels * size]
    n = frames * channels
    values = [math.sin(i / (3 + raw[i] % 29)) * (raw[i + 1] / 255.0) for i in range(n)]
    return struct.pack('>' + pack * n, *values)


def au_file(draft):
    encoding = _find(draft, '<encoding>')
    if encoding is None:
        encoding = _find(draft, '<encoding_adpcm>')
    kind = bytes(encoding)
    code = ENCODINGS[kind][0]
    count = _find(draft, '<channels>')
    channels = 1 if count is None else int(bytes(count))
    rate = RATES[bytes(_find(draft, '<rate>'))]
    seed = bytes(_find(draft, '<seed>'))
    # up to 4096 frames of one or two channels, fewer of more, so that a file stays small for Fandango to read back
    frames = 1 + int.from_bytes(bytes(_find(draft, '<frames>')), 'big') % (4096 // max(1, channels // 2))
    data = samples(kind, frames, channels, seed)
    note = bytes(_find(draft, '<note>'))
    if note == b'-':
        info = bytes(4)
    elif note[:1] == b'T':
        info = note[1:] + b'\x00'
    else:
        info = note[1:]
    if _find(draft, '<unpadded>') is None:
        info += bytes(max(0, 4 - len(info)))
        info += bytes(-(24 + len(info)) % 8)
    elif note == b'-':
        info = b''
    size = len(data) if bytes(_find(draft, '<size>')) == b'k' else 0xffffffff
    return b'.snd' + struct.pack('>IIIII', 24 + len(info), size, code, rate, channels) + info + data


<start> ::= <au>
<au> ::= <au_file> := au_file(<au_draft>)
<au_file> ::= rb'(?s).+'

# The draft: what au_file() writes
<au_draft> ::= <encoding> <channels> <rate> <note> <size> <frames> <seed>
<encoding> ::= b'u' | b'a' | b'8' | b'16' | b'24' | b'32' | b'f' | b'd'
<channels> ::= b'1' | b'2'
<rate> ::= b'8' | b'11' | b'16' | b'22' | b'32' | b'44' | b'48' | b'96'
# An annotation of NULs (-), or text (T) that a NUL ends
<note> ::= b'-' | b'T' rb'[\x20-\x7e]{1,64}'
# The data size given (k), or unknown (u)
<size> ::= b'k' | b'u'
<frames> ::= <byte>{2}
<seed> ::= <byte>{1,8}
<byte> ::= rb'[\x00-\xff]'
