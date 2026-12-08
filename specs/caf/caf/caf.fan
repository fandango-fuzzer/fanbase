# Core Audio Format files (Apple, big-endian): the file header and the
# chunks: the audio description (rate as a 64-bit float, format, flags,
# bytes and frames per packet, channels, bits), the audio data (with its
# edit count), a packet table and a magic cookie where the format needs
# them, a channel layout, information strings, strings, and free space. Formats: linear PCM (signed integers
# of 16, 24 and 32 bits and floats of 32 and 64 bits, big- or
# little-endian), A-law, mu-law, IMA ADPCM (ima4), and Apple Lossless (ALAC,
# 16 and 24 bits); one or two channels at the usual rates.
#
# Fandango draws the sound as a draft (<caf_draft>), and caf_file() writes
# it: the description says what the data is (bytes and frames per packet,
# flags), every chunk size is that of its data, an ALAC sound has its
# magic cookie (the ALAC configuration) and a packet table whose packet
# sizes (variable-length integers), packet count and valid frames agree
# with the packets, and the remainder frames are those of the last packet.
# Its packets are ALAC frames written uncompressed (the escape every ALAC
# decoder reads), the last of them partial; IMA ADPCM is in packets of 64
# frames with step indexes that are valid.
#
# caf_file() also makes what only caf-boundary draws: 8-bit PCM, ALAC of 20
# and 32 bits, 3 to 8 channels with a channel layout of descriptions,
# priming frames, markers, regions, an instrument, MIDI, overview, peak,
# edit-comment and unknown chunks, chunks after the audio data, an edit
# count, and rates that are not whole.
#
# TODO:
# * AAC, Opus, MP3 and the other compressed formats are left out: their
#   packets would have to be encoded.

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


def chunk(kind, data, size=None):
    return kind + struct.pack('>q', len(data) if size is None else size) + data


class Bits:
    """Bits written most significant first."""
    def __init__(self):
        self.value, self.count = 0, 0

    def put(self, value, n):
        self.value = (self.value << n) | (value & ((1 << n) - 1))
        self.count += n

    def bytes(self):
        pad = -self.count % 8
        return (self.value << pad).to_bytes((self.count + pad) // 8, 'big')


# The elements of an ALAC frame for 1 to 8 channels, as Apple's layouts have them: a single channel (SCE, 0) or a pair
# (CPE, 1), the channels taken in order
ALAC_ELEMENTS = {1: [0], 2: [1], 3: [0, 1], 4: [0, 1, 0], 5: [0, 1, 1], 6: [0, 1, 1, 0], 7: [0, 1, 1, 0, 0],
                 8: [0, 1, 1, 1, 0]}


def alac_frame(samples, channels, depth, partial):
    """One ALAC frame, uncompressed: an element for each single channel or pair, then the end tag. `samples` are
    interleaved."""
    frames = len(samples) // channels
    b = Bits()
    first = 0
    for instance, kind in enumerate(ALAC_ELEMENTS[channels]):
        width = 1 + kind
        b.put(kind, 3)                            # SCE or CPE
        b.put(instance, 4)                        # element instance
        b.put(0, 12)                              # unused
        b.put(1 if partial else 0, 1)             # the frame says its length
        b.put(0, 2)                               # no extra bytes
        b.put(1, 1)                               # not compressed
        if partial:
            b.put(frames, 32)
        for i in range(frames):
            for c in range(first, first + width):
                b.put(samples[i * channels + c], depth)
        first += width
    b.put(7, 3)                                   # END
    return b.bytes()


def vlq(n):
    """A packet table's variable-length integer."""
    out = [n & 0x7f]
    n >>= 7
    while n:
        out.insert(0, 0x80 | (n & 0x7f))
        n >>= 7
    return bytes(out)


RATES = {b'8': 8000.0, b'11': 11025.0, b'22': 22050.0, b'44': 44100.0, b'48': 48000.0, b'96': 96000.0,
         b'f1': 22254.545454545455, b'f2': 44100.0 * 0.999}

# lpcm: bits, float, little-endian
LPCM = {b'i16': (16, 0, 0), b'i24': (24, 0, 0), b'i32': (32, 0, 0), b'f32': (32, 1, 0), b'f64': (64, 1, 0),
        b'i16le': (16, 0, 2), b'i24le': (24, 0, 2), b'i32le': (32, 0, 2), b'f32le': (32, 1, 2), b'f64le': (64, 1, 2),
        b'i8': (8, 0, 0)}

# the layout tags of mono, stereo, and of a layout given by its descriptions
MONO, STEREO, DESCRIPTIONS = (100 << 16) | 1, (101 << 16) | 2, 0


def caf_file(draft):
    seed = bytes(_find(draft, '<seed>'))
    count = _find(draft, '<channels>')
    if count is None:
        count = _find(draft, '<channels_ima>')
    channels = 1 if count is None else int(bytes(count))
    rate = RATES[bytes(_find(draft, '<rate>'))]
    frames = 1 + int.from_bytes(bytes(_find(draft, '<frames>')), 'big') % 6000
    chosen = _find(draft, '<format>')
    if chosen is not None:
        fmt = bytes(chosen)
        if fmt[:4] == b'alac':
            fmt = fmt[:6]  # what follows is the priming of caf-boundary
    elif _find(draft, '<mono32>') is not None:
        fmt = b'alac32'
    else:
        fmt = b'ima4'
    raw = _stream(seed, frames * channels * 8 + 4096)
    cookie, table = None, None
    if fmt[:1] == b'p':
        bits, is_float, little = LPCM[fmt[1:]]
        size = bits // 8
        n = frames * channels
        if is_float:
            values = [math.sin(i / (3 + raw[i] % 17)) * raw[(i * 5) % n] / 255.0 for i in range(n)]
            data = struct.pack(('<' if little else '>') + ('f' if bits == 32 else 'd') * n, *values)
        else:
            data = raw[:n * size]
        desc = struct.pack('>d4sIIIII', rate, b'lpcm', is_float | little, size * channels, 1, channels, bits)
    elif fmt in (b'alaw', b'ulaw'):
        data = raw[:frames * channels]
        desc = struct.pack('>d4sIIIII', rate, fmt, 0, channels, 1, channels, 8)
    elif fmt == b'ima4':
        packets = (frames + 63) // 64
        data = b''
        for i in range(packets * channels):
            head = (int.from_bytes(raw[34 * i:34 * i + 2], 'big') & 0xff80) | (raw[34 * i + 2] % 89)
            data += struct.pack('>H', head) + raw[34 * i + 2:34 * i + 34]
        desc = struct.pack('>d4sIIIII', rate, b'ima4', 0, 34 * channels, 64, channels, 0)
        frames = packets * 64
    else:
        depth = {b'alac16': 16, b'alac20': 20, b'alac24': 24, b'alac32': 32}[fmt]
        per_packet = 1024
        packets = (frames + per_packet - 1) // per_packet
        sizes, data = [], b''
        for p in range(packets):
            n = min(per_packet, frames - p * per_packet)
            samples = [int.from_bytes(raw[(p * per_packet + i) * 4:(p * per_packet + i) * 4 + 4], 'big') >> (32 - depth)
                       for i in range(n * channels)]
            frame = alac_frame(samples, channels, depth, n != per_packet)
            sizes.append(len(frame))
            data += frame
        flags = {16: 1, 20: 2, 24: 3, 32: 4}[depth]
        desc = struct.pack('>d4sIIIII', rate, b'alac', flags, 0, per_packet, channels, 0)
        cookie = struct.pack('>IBBBBBBHIII', per_packet, 0, depth, 40, 10, 14, channels, 255, max(sizes),
                             int(sum(sizes) * 8 * rate / frames), int(rate))
        priming = _find(draft, '<priming>')
        prime = 0 if priming is None else 1 + bytes(priming)[0] % 64
        remainder = packets * per_packet - frames
        table = struct.pack('>qqii', packets, frames - prime, prime, remainder) + b''.join(vlq(s) for s in sizes)
    head = chunk(b'desc', desc)
    if channels > 2 or _find(draft, '<layout>') is not None:
        if channels > 2:
            labels = [1, 2, 3, 4, 5, 6, 7, 8][:channels]
            head += chunk(b'chan', struct.pack('>III', DESCRIPTIONS, 0, channels)
                          + b''.join(struct.pack('>IIfff', label, 0, 0.0, 0.0, 0.0) for label in labels))
        else:
            head += chunk(b'chan', struct.pack('>III', MONO if channels == 1 else STEREO, 0, 0))
    if cookie is not None:
        head += chunk(b'kuki', cookie)
    if table is not None:
        head += chunk(b'pakt', table)
    before, after = b'', b''
    for i, c in enumerate(_all(draft, '<chunk>')):
        kind, body = bytes(c)[:1], bytes(c)[1:]
        if kind == b'I':
            pairs = [p.split(b'=', 1) for p in body.split(b';') if b'=' in p]
            text = b''.join(k + b'\x00' + v + b'\x00' for k, v in pairs)
            made = chunk(b'info', struct.pack('>I', len(pairs)) + text)
        elif kind == b'S':
            words = body.split(b';')
            offsets, text = [], b''
            for w in words:
                offsets.append(len(text))
                text += w + b'\x00'
            made = chunk(b'strg', struct.pack('>I', len(words))
                         + b''.join(struct.pack('>Iq', i + 1, o) for i, o in enumerate(offsets)) + text)
        elif kind == b'F':
            made = chunk(b'free', bytes(body[0] if body else 0))
        elif kind == b'M':
            # markers: a type, a frame (64-bit float), an ID, an SMPTE time, a channel
            count = 1 + body[0] % 4
            made = chunk(b'mark', struct.pack('>II', 0, count) + b''.join(
                struct.pack('>IdI', 0, float(body[1 + k % 8] * frames // 256), k + 1) + bytes(8) + struct.pack('>I', 0)
                for k in range(count)))
        elif kind == b'R':
            made = chunk(b'regn', struct.pack('>II', 0, 1) + struct.pack('>III', 1, 1, 1)
                         + struct.pack('>IdI', 0x72626567, 0.0, 1) + bytes(8) + struct.pack('>I', 0))
        elif kind == b'N':
            # base note, MIDI notes and velocities, gain, and the start, sustain and release regions and an ID
            made = chunk(b'inst', struct.pack('>fBBBBfIIII', 60.0, 0, 127, 1, 127, 0.0, 0, 0, 0, 0))
        elif kind == b'D':
            made = chunk(b'midi', b'MThd\x00\x00\x00\x06\x00\x00\x00\x01\x01\xe0')
        elif kind == b'O':
            made = chunk(b'ovvw', struct.pack('>II', 0, 1024) + body + bytes(-len(body) % 4))
        elif kind == b'P':
            made = chunk(b'peak', struct.pack('>I', 0) + b''.join(struct.pack('>fq', 0.5, 0) for _ in range(channels)))
        elif kind == b'E':
            made = chunk(b'edct', struct.pack('>I', 1) + struct.pack('>q', 0) + body + b'\x00')
        else:
            made = chunk(bytes(0x61 + b % 26 for b in (body + b'xxxx')[:4]), body[4:])
        if _find(c, '<after>') is not None:
            after += made
        else:
            before += made
    edits = _find(draft, '<edit_count>')
    audio = struct.pack('>I', 0 if edits is None else 1 + bytes(edits)[0]) + data
    unknown = _find(draft, '<unknown_size>') is not None and not after
    out = b'caff' + struct.pack('>HH', 1, 0) + head + before
    out += chunk(b'data', audio, -1 if unknown else None) + after
    return out


<start> ::= <caf>
<caf> ::= <caf_file> := caf_file(<caf_draft>)
<caf_file> ::= rb'(?s).+'

# The draft: what caf_file() writes
<caf_draft> ::= <format> <channels> <rate> <layout>? <chunk>{0,3} <frames> <seed>
<format> ::= <pcm> | b'alaw' | b'ulaw' | b'ima4' | <alac> | <alac>
<pcm> ::= b'p' <pcm_kind>
<pcm_kind> ::= b'i16' | b'i24' | b'i32' | b'f32' | b'f64' | b'i16le' | b'i24le' | b'i32le' | b'f32le' | b'f64le'
<alac> ::= b'alac16' | b'alac24'
<channels> ::= b'1' | b'2'
<rate> ::= b'8' | b'11' | b'22' | b'44' | b'48' | b'96'
# A channel layout for one or two channels
<layout> ::= b'L'
# Information strings (I), strings (S), free space (F)
<chunk> ::= b'I' <info> | b'S' rb'[\x20-\x3a\x3c-\x7e]{1,20}' | b'F' <byte>
<info> ::= rb'(title|artist|album|year|genre|comments|copyright|encoding application)=[\x20-\x3a\x3c-\x7e]{0,30};'{1,4}
<frames> ::= <byte>{2}
<seed> ::= <byte>{1,8}
<byte> ::= rb'[\x00-\xff]'
