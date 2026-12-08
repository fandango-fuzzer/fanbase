# AIFF and AIFF-C (big-endian IFF): the FORM, the common chunk (channels,
# frames, sample size, and the sample rate as an 80-bit extended float), the
# sound data chunk, and among them markers, an instrument (MIDI notes, gain,
# sustain and release loops between markers), comments (on markers or not),
# name, author, copyright and annotation text, and application data. AIFF
# has signed PCM of 8, 16, 24 or 32 bits; AIFF-C adds its version chunk and
# a compression type and name: NONE, sowt and twos, in24 and in32, fl32 and
# fl64, alaw and ulaw, and raw (unsigned 8-bit). One or two channels at the
# usual rates.
#
# Fandango draws the sound as a draft (<aiff_draft>), and aiff_file() writes
# it: every chunk size is that of its data (and a chunk of an odd size is
# padded), the number of frames is that of the sound data, markers are
# within the sound, loops and comments name markers that are there, the text
# of a comment is of an even length (a space is added to odd text, as SoX
# does), and the sample rate is the extended float of the rate.
#
# aiff_file() also makes what only aiff-boundary draws: IMA ADPCM (ima4),
# sample sizes that are not whole bytes (1 to 31 bits), 3 to 8 channels,
# rates that are not whole numbers, a sound data chunk with an offset and a
# block size, the sound data before the common chunk, unknown chunks, an ID3
# chunk, MIDI and AES chunks, no sound (no frames, no sound data chunk),
# comments of odd length with a pad byte after them, and fl32 and fl64 in
# capitals.
#
# TODO:
# * The compressions of codecs (MACE, GSM, QDesign, Qualcomm) are left out:
#   their sound would have to be encoded.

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


def chunk(kind, data):
    return kind + struct.pack('>I', len(data)) + data + (b'\x00' if len(data) % 2 else b'')


def pstring(text):
    """A Pascal string, padded to an even length."""
    out = bytes([len(text)]) + text
    return out + (b'\x00' if len(out) % 2 else b'')


def syncsafe(n):
    return bytes([(n >> 21) & 0x7f, (n >> 14) & 0x7f, (n >> 7) & 0x7f, n & 0x7f])


def extended(rate):
    """The 80-bit IEEE 754 extended float of a positive rate."""
    exponent = math.frexp(rate)[1] - 1
    mantissa = int(rate * 2 ** (63 - exponent)) & ((1 << 64) - 1)
    return struct.pack('>HQ', 16383 + exponent, mantissa)


# Compression type: (sample size in the common chunk, bytes per sample, how a sample is written), and its name
COMPRESSIONS = {b'NONE': (0, 0, 'int', b'not compressed'), b'sowt': (16, 2, 'le', b''), b'twos': (16, 2, 'int', b''),
                b'in24': (24, 3, 'int', b'24-bit integer'), b'in32': (32, 4, 'int', b'32-bit integer'),
                b'fl32': (32, 4, 'f', b'32-bit floating point'), b'FL32': (32, 4, 'f', b'Float 32'),
                b'fl64': (64, 8, 'd', b'64-bit floating point'), b'FL64': (64, 8, 'd', b'Float 64'),
                b'alaw': (16, 1, 'raw', b'ALaw 2:1'), b'ulaw': (16, 1, 'raw', b'\xb5Law 2:1'),
                b'raw ': (8, 1, 'raw', b''), b'ima4': (16, 0, 'ima', b'IMA 4:1')}

RATES = {b'8': 8000, b'11': 11025, b'22': 22050, b'32': 32000, b'44': 44100, b'48': 48000, b'96': 96000,
         b'f1': 22254.545454545455, b'f2': 7418.181818181818, b'f3': 44100.0 * 1.0001}


def sound(compression, bits, channels, frames, seed):
    """The sound data, and the number of frames it holds."""
    kind = COMPRESSIONS[compression][2]
    if kind == 'ima':
        # packets of 64 samples: a 2-byte header (predictor, step index up to 88), 32 bytes of codes
        packets = (frames + 63) // 64
        raw = _stream(seed, packets * channels * 34)
        out = b''
        for i in range(packets * channels):
            head = (int.from_bytes(raw[34 * i:34 * i + 2], 'big') & 0xff80) | (raw[34 * i + 2] % 89)
            out += struct.pack('>H', head) + raw[34 * i + 2:34 * i + 34]
        return out, packets * 64
    n = frames * channels
    if kind in ('f', 'd'):
        raw = _stream(seed, n)
        values = [math.sin(i / (2 + raw[i] % 31)) * raw[(i * 7) % n] / 255.0 for i in range(n)]
        return struct.pack('>' + kind * n, *values), frames
    size = COMPRESSIONS[compression][1] or (bits + 7) // 8
    raw = bytearray(_stream(seed, n * size))
    if kind == 'int' and bits % 8:
        # a sample of fewer bits than its bytes is left-justified: the bits below it are zero
        mask = (0xff << (8 - bits % 8)) & 0xff
        for i in range(size - 1, len(raw), size):
            raw[i] &= mask
    return bytes(raw), frames


def aiff_file(draft):
    seed = bytes(_find(draft, '<seed>'))
    channels = int(bytes(_find(draft, '<channels>')))
    rate = RATES[bytes(_find(draft, '<rate>'))]
    aifc = _find(draft, '<aifc>')
    if aifc is not None:
        compression = bytes(_find(aifc, '<compression>'))[:4]
        bits = COMPRESSIONS[compression][0]
        if compression == b'NONE':
            bits = int(bytes(_find(aifc, '<bits>')))
    else:
        compression = b'NONE'
        bits = int(bytes(_find(draft, '<bits>')))
    count = _find(draft, '<frames>')
    frames = 0 if count is None else 1 + int.from_bytes(bytes(count), 'big') % 4096
    data, frames = sound(compression, bits, channels, frames, seed) if frames else (b'', 0)
    r = _stream(seed + b'meta', 256)
    common = struct.pack('>hIh', channels, frames, bits) + extended(rate)
    if aifc is not None:
        common += compression + pstring(COMPRESSIONS[compression][3])
    offset = _find(draft, '<ssnd_offset>')
    skip = 0 if offset is None else 1 + bytes(offset)[0] % 64
    block = 0 if offset is None else 4096
    ssnd = chunk(b'SSND', struct.pack('>II', skip, block) + bytes(skip) + data)
    # markers, at places within the sound, numbered from 1
    marker_nodes = _all(draft, '<marker>')
    markers = b''
    for i, m in enumerate(marker_nodes):
        place = int.from_bytes(bytes(m)[:3], 'big') % (frames + 1)
        markers += struct.pack('>hI', i + 1, place) + pstring(bytes(m)[3:])
    ids = len(marker_nodes)
    extra = b''
    for c in _all(draft, '<chunk>'):
        kind, body = bytes(c)[:1], bytes(c)[1:]
        if kind == b'M':
            if ids > 0:  # one marker chunk, where the first M is
                extra += chunk(b'MARK', struct.pack('>H', ids) + markers)
                ids = -ids
        elif kind == b'I':
            n = max(ids, -ids)
            loop = lambda k: struct.pack('>hhh', k % 3 if n else 0, (1 + k % n) if n else 0, (1 + (k + 1) % n) if n else 0)
            extra += chunk(b'INST', bytes([60 + body[0] % 40, (body[1] % 101) - 50 & 0xff, body[2] % 60, 60 + body[3] % 68,
                                           1 + body[4] % 63, 64 + body[5] % 64]) + struct.pack('>h', body[6] % 25 - 12)
                           + loop(body[7]) + loop(body[8]))
        elif kind == b'C':
            n = max(ids, -ids)
            texts = body.split(b'|')[:-1]
            comments = b''
            odd = _find(draft, '<odd_comments>') is not None
            for k, text in enumerate(texts):
                if len(text) % 2 and not odd:
                    # text of an even length, as SoX writes it: readers differ on a pad byte after odd text
                    text += b' '
                comments += struct.pack('>IhH', 0xd0000000 + k * 3600, (1 + k % n) if n and k % 2 else 0, len(text))
                comments += text + (b'\x00' if len(text) % 2 else b'')
            extra += chunk(b'COMT', struct.pack('>H', len(texts)) + comments)
        elif kind == b'T':
            extra += chunk([b'NAME', b'AUTH', b'(c) ', b'ANNO'][body[0] % 4], body[1:])
        elif kind == b'A':
            extra += chunk(b'APPL', b'pdos' + pstring(b'Fandango') + body)
        elif kind == b'X':
            extra += chunk(bytes(b if 0x41 <= b <= 0x5a else 0x41 + b % 26 for b in body[:4]), body[4:])
        elif kind == b'D':
            # an ID3v2.4 tag with a title
            title = b'\x03' + (body or b'Fandango')
            frame = b'TIT2' + syncsafe(len(title)) + b'\x00\x00' + title
            extra += chunk(b'ID3 ', b'ID3\x04\x00\x00' + syncsafe(len(frame)) + frame)
        elif kind == b'S':
            extra += chunk(b'MIDI', b'\xf0\x7e\x7f\x09\x01\xf7')
        elif kind == b'E':
            extra += chunk(b'AESD', bytes(24))
    if ids > 0:
        extra = chunk(b'MARK', struct.pack('>H', ids) + markers) + extra
    body = b''
    if aifc is not None:
        body += chunk(b'FVER', struct.pack('>I', 0xa2805140))
    sound_chunk = b'' if count is None else ssnd
    if _find(draft, '<sound_first>') is not None:
        body += sound_chunk + chunk(b'COMM', common) + extra
    else:
        body += chunk(b'COMM', common) + extra + sound_chunk
    form = (b'AIFC' if aifc is not None else b'AIFF') + body
    return b'FORM' + struct.pack('>I', len(form)) + form


<start> ::= <aiff>
<aiff> ::= <aiff_file> := aiff_file(<aiff_draft>)
<aiff_file> ::= rb'(?s).+'

# The draft: what aiff_file() writes
<aiff_draft> ::= <kind> <channels> <rate> <chunk>{0,4} <marker>{0,4} <frames> <seed>
# AIFF (signed PCM of whole bytes), or AIFF-C and its compression type
<kind> ::= b'F' <bits> | <aifc>
<aifc> ::= b'C' <compression>
<compression> ::= b'NONE' <bits> | b'sowt' | b'twos' | b'in24' | b'in32' | b'fl32' | b'fl64' | b'alaw' | b'ulaw' | b'raw '
<bits> ::= b'8' | b'16' | b'24' | b'32'
<channels> ::= b'1' | b'2'
<rate> ::= b'8' | b'11' | b'22' | b'32' | b'44' | b'48' | b'96'
# Markers (M), an instrument (I), comments (C), text (T), application data (A)
<chunk> ::= b'M' | b'I' <byte>{9} | b'C' <comment>{1,3} | b'T' <byte> rb'[\x20-\x7e]{0,60}' | b'A' <byte>{0,16}
<comment> ::= rb'[\x20-\x7b\x7d\x7e]{0,60}' b'|'
# A marker: its place (3 bytes) and its name
<marker> ::= <byte>{3} rb'[\x20-\x7e]{0,20}'
<frames> ::= <byte>{2}
<seed> ::= <byte>{1,8}
<byte> ::= rb'[\x00-\xff]'
