# Matroska files (EBML, RFC 8794 and RFC 9559): the EBML header (versions,
# the lengths of IDs and sizes, the DocType "matroska" and its versions) and
# a segment of known size holding a seek head that points at the other
# top-level elements (its positions in 8 bytes, so that its size does not
# depend on them), the segment information (timestamp scale, duration,
# title, date, muxing and writing applications, segment UID), the tracks
# (an audio track of PCM in either byte order, IEEE floats or Apple
# Lossless, with its name, language, flags and default duration, and maybe a
# subtitle track of UTF-8 text), clusters of simple blocks or of block
# groups (with durations), cues that point at the clusters, tags (targets
# and simple tags), chapters (an edition of chapter atoms with titles) and
# void elements; one or two channels at the usual rates.
#
# Fandango draws the file as a draft (<mkv_draft>), and mkv_file() writes
# it: every element size is that of its data and in the fewest bytes, every
# integer but the seek positions in the fewest bytes, seek positions and cue
# cluster positions are
# those of the elements from the start of the segment's data, block
# timestamps are those of their audio relative to their cluster's, and the
# duration is that of the audio; ALAC blocks are ALAC frames written
# uncompressed, and its codec private data is the ALAC configuration.
#
# mkv_file() also makes what only mkv-boundary draws: WebM (DocType "webm",
# Opus audio with its OpusHead, codec delay and seek pre-roll), lacing
# (Xiph, EBML and fixed), sizes left unknown (a live segment and clusters),
# sizes in more bytes than they need, CRC-32 elements, tracks whose blocks
# are compressed with zlib or have their headers stripped, attachments,
# nested chapters, more audio tracks, invisible and discardable blocks, and
# elements of unknown IDs.
#
# TODO:
# * Video tracks are left out: their frames would have to be encoded.

import hashlib
import math
import struct
import zlib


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


# EBML: an element is its ID (with its length marker), its size (a variable-length integer) and its data
def vint(n, length=0):
    """A size in the fewest bytes (or `length` bytes); 8 bytes of ones is an unknown size."""
    if n is None:
        return b'\x01' + b'\xff' * 7 if length == 8 else b'\xff'
    if not length:
        length = 1
        while n >= (1 << (7 * length)) - 1:
            length += 1
    return ((1 << (7 * length)) | n).to_bytes(length, 'big')


def el(ident, data, length=0):
    return ident.to_bytes((ident.bit_length() + 7) // 8, 'big') + vint(len(data), length) + data


def uint(ident, n):
    return el(ident, n.to_bytes(max(1, (n.bit_length() + 7) // 8), 'big'))


def sint(ident, n):
    size = 1
    while not -(1 << (8 * size - 1)) <= n < (1 << (8 * size - 1)):
        size += 1
    return el(ident, n.to_bytes(size, 'big', signed=True))


def flt(ident, x):
    return el(ident, struct.pack('>d', x))


def text(ident, s):
    return el(ident, s)


# The ALAC frame writer of caf (uncompressed frames, an element per channel or pair)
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



RATES = {b'8': 8000, b'16': 16000, b'22': 22050, b'44': 44100, b'48': 48000, b'96': 96000}

# Codec ID, bytes per sample, how a sample is written
PCM = {b'li16': (b'A_PCM/INT/LIT', 2, 'little'), b'li24': (b'A_PCM/INT/LIT', 3, 'little'), b'li32': (b'A_PCM/INT/LIT', 4, 'little'),
       b'bi16': (b'A_PCM/INT/BIG', 2, 'big'), b'bi24': (b'A_PCM/INT/BIG', 3, 'big'), b'f32': (b'A_PCM/FLOAT/IEEE', 4, 'f'),
       b'f64': (b'A_PCM/FLOAT/IEEE', 8, 'd'), b'u8': (b'A_PCM/INT/LIT', 1, 'little')}

# Element IDs
EBML, SEGMENT, SEEKHEAD, SEEK, SEEKID, SEEKPOS = 0x1A45DFA3, 0x18538067, 0x114D9B74, 0x4DBB, 0x53AB, 0x53AC
INFO, TRACKS, CLUSTER, CUES, TAGS, CHAPTERS, ATTACHMENTS = 0x1549A966, 0x1654AE6B, 0x1F43B675, 0x1C53BB6B, 0x1254C367, 0x1043A770, 0x1941A469
VOID, CRC32 = 0xEC, 0xBF


def audio_frames(kind, channels, rate, frames, raw):
    """The frames of the audio: the packets of the blocks, and the samples in each."""
    per = 960 if kind == b'opus' else 1024 if kind[:4] == b'alac' else 256
    out = []
    for start in range(0, frames, per):
        n = min(per, frames - start)
        if kind == b'opus':
            # an Opus packet of silence: CELT, 20 ms, full band
            out.append((bytes([0xf8 | (4 if channels == 2 else 0)]) + b'\xff\xfe', n))
        elif kind[:4] == b'alac':
            depth = int(kind[4:])
            samples = [int.from_bytes(raw[(start * channels + i) * 4:(start * channels + i) * 4 + 4], 'big') >> (32 - depth)
                       for i in range(n * channels)]
            out.append((alac_frame(samples, channels, depth, n != per), n))
        else:
            codec, size, how = PCM[kind]
            if how in ('f', 'd'):
                values = [math.sin((start * channels + i) / (5 + raw[i % 64] % 23)) * 0.5 for i in range(n * channels)]
                out.append((struct.pack('<' + how * len(values), *values), n))
            else:
                off = (start * channels) * size
                out.append((raw[off:off + n * channels * size], n))
    return out


def alac_config(channels, depth, rate, sizes):
    return struct.pack('>IBBBBBBHIII', 1024, 0, depth, 40, 10, 14, channels, 255, max(sizes), 0, rate)


def opus_head(channels):
    return b'OpusHead' + struct.pack('<BBHIhB', 1, channels, 312, 48000, 0, 0)


def lace(frames, kind):
    """The data of a laced block: the frame count less one, the sizes (Xiph 1, fixed 2, EBML 3), and the frames."""
    count = bytes([len(frames) - 1])
    if kind == 2:
        return count + b''.join(frames)
    if kind == 1:
        head = b''
        for f in frames[:-1]:
            head += b'\xff' * (len(f) // 255) + bytes([len(f) % 255])
        return count + head + b''.join(frames)
    head = vint(len(frames[0]))
    previous = len(frames[0])
    for f in frames[1:-1]:
        diff = len(f) - previous
        previous = len(f)
        # a signed difference: a size integer less half its range
        length = 1
        while not -((1 << (7 * length - 1)) - 1) <= diff <= (1 << (7 * length - 1)) - 1:
            length += 1
        head += vint(diff + (1 << (7 * length - 1)) - 1, length)
    return count + head + b''.join(frames)


def track_entry(number, uid, kind, channels, rate, packets, laced, encoding, name, language):
    """A track entry of audio: number, UID, type, lacing, codec (and its private data), default duration, name,
    language, content encoding, and the audio settings."""
    if kind == b'opus':
        codec_id, private = b'A_OPUS', opus_head(channels)
        extra = uint(0x56AA, 6500000) + uint(0x56BB, 80000000)
        bits = 0
        duration = 20000000
    elif kind[:4] == b'alac':
        codec_id, private, extra = b'A_ALAC', alac_config(channels, int(kind[4:]), rate, [len(p[0]) for p in packets]), b''
        bits = int(kind[4:])
        duration = int(1024 * 1e9 / rate)
    else:
        codec_id, private, extra = PCM[kind][0], None, b''
        bits = PCM[kind][1] * 8
        duration = int(256 * 1e9 / rate)
    body = uint(0xD7, number) + uint(0x73C5, uid) + uint(0x83, 2) + uint(0x9C, 1 if laced else 0) + text(0x86, codec_id)
    if private is not None:
        body += el(0x63A2, private)
    body += extra + uint(0x23E383, duration)
    if name is not None:
        body += text(0x536E, name)
    if language is not None:
        body += text(0x22B59C, language)
    if encoding is not None:
        algo, settings = encoding
        compression = uint(0x4254, algo) + (el(0x4255, settings) if settings else b'')
        body += el(0x6D80, el(0x6240, uint(0x5031, 0) + uint(0x5032, 1) + uint(0x5033, 0) + el(0x5034, compression)))
    audio = flt(0xB5, float(rate)) + uint(0x9F, channels) + (uint(0x6264, bits) if bits else b'')
    return el(0xAE, body + el(0xE1, audio))


def block_payload(data, encoding):
    """A frame as the track's content encoding stores it: compressed with zlib, or with its first bytes stripped."""
    if encoding is None:
        return data
    algo, settings = encoding
    if algo == 0:
        return zlib.compress(data)
    return data[len(settings):]


def block(track, rel, frames, lace_kind, grouped, ms, flags_extra):
    """A simple block, or a block in a block group with its duration: one frame, or several laced."""
    flags = 0x80 | flags_extra
    if len(frames) > 1:
        payload = lace(frames, lace_kind)
        flags |= lace_kind << 1
    else:
        payload = frames[0]
    if grouped:
        # a block has no keyframe flag
        head = vint(track) + struct.pack('>h', rel) + bytes([flags & 0x0e])
        return el(0xA0, el(0xA1, head + payload) + uint(0x9B, max(1, int(ms))))
    return el(0xA3, vint(track) + struct.pack('>h', rel) + bytes([flags]) + payload)


def seek_head(positions):
    """The seek head: the ID of each top-level element and its position, in 8 bytes so that the seek head's size does
    not depend on the positions in it."""
    body = b''
    for ident, pos in positions:
        body += el(SEEK, el(SEEKID, ident.to_bytes(4, 'big')) + el(SEEKPOS, pos.to_bytes(8, 'big')))
    return el(SEEKHEAD, body)


def level1(ident, body, with_crc, long_sizes):
    """A top-level element, with a CRC-32 of its data first where asked, and its size in 8 bytes where asked."""
    if with_crc:
        body = el(CRC32, struct.pack('<I', zlib.crc32(body))) + body
    return el(ident, body, long_sizes)


def mkv_file(draft):
    seed = bytes(_find(draft, '<seed>'))
    webm = _find(draft, '<webm>') is not None
    rate = 48000 if webm else RATES[bytes(_find(draft, '<rate>'))]
    channels = int(bytes(_find(draft, '<channels>')))
    kind = b'opus' if webm else bytes(_find(draft, '<codec>'))
    # Opus packets are a few bytes each; the sound of the others is kept small for Fandango to read back
    limit = 16384 if kind == b'opus' else 4096 // max(1, channels // 2)
    frames = 1 + int.from_bytes(bytes(_find(draft, '<frames>')), 'big') % limit
    raw = _stream(seed, frames * channels * 8 + 1024)
    packets = audio_frames(kind, channels, rate, frames, raw)
    count_tracks = 1 + len(_all(draft, '<more_track>'))
    # WebM has no attachments, no content compression and no S_TEXT subtitles
    subtitles = _find(draft, '<subtitles>') is not None and not webm
    lacing = _find(draft, '<lacing>')
    lace_kind = 0 if lacing is None else 1 + bytes(lacing)[1] % 3
    grouped = _find(draft, '<block_groups>') is not None
    unknown = _find(draft, '<unknown_sizes>') is not None
    long_sizes = 8 if _find(draft, '<long_sizes>') is not None else 0
    with_crc = _find(draft, '<crc>') is not None
    odd_blocks = _find(draft, '<odd_blocks>') is not None
    ms_per_sample = 1000.0 / rate
    # the content encoding of the first track: zlib, or (for ALAC, whose frames all start alike) header stripping
    encoding = None
    compressed = _find(draft, '<compressed>')
    if compressed is not None and not webm:
        if bytes(compressed)[1:2] == b'h' and kind[:4] == b'alac':
            encoding = (3, packets[0][0][:1])
        else:
            encoding = (0, b'')
    name = _find(draft, '<track_name>')
    language = _find(draft, '<language>')
    tracks = b''
    for n in range(count_tracks):
        tracks += track_entry(n + 1, int.from_bytes(_stream(seed + bytes([n]), 7), 'big') | 1, kind, channels, rate, packets,
                              lace_kind, encoding if n == 0 else None, None if name is None else bytes(name)[1:],
                              None if language is None else [b'eng', b'deu', b'spa', b'jpn', b'und'][bytes(language)[1] % 5])
    if subtitles:
        tracks += el(0xAE, uint(0xD7, count_tracks + 1) + uint(0x73C5, 77) + uint(0x83, 0x11) + uint(0x9C, 0)
                     + text(0x86, b'S_TEXT/UTF8') + text(0x22B59C, b'eng'))
    # the clusters: a timestamp, the blocks of every audio track, and now and then a line of text
    per_cluster = 1 + raw[100] % 4
    clusters, times = [], []
    time = 0.0
    # with lacing, two packets go in a block (fixed lacing only for two of a size)
    step = 2 if lace_kind else 1
    for start in range(0, len(packets), per_cluster * step):
        times.append(time)
        body = uint(0xE7, int(time))
        rel = 0.0
        group = packets[start:start + per_cluster * step]
        for i in range(0, len(group), step):
            pair = group[i:i + step]
            n = sum(p[1] for p in pair)
            extra = 0
            if odd_blocks:
                # invisible (0x08) or discardable (0x01) now and then
                extra = [0, 0x08, 0x01, 0][(start + i) % 4]
            for t in range(count_tracks):
                frames_here = [block_payload(p[0], encoding if t == 0 else None) for p in pair]
                if t and len(frames_here) > 1:
                    # the other tracks are not laced: their packets in blocks of their own
                    inner = 0.0
                    for p, f in zip(pair, frames_here):
                        body += block(t + 1, int(rel + inner), [f], 0, grouped, p[1] * ms_per_sample, extra)
                        inner += p[1] * ms_per_sample
                    continue
                if len(frames_here) > 1 and lace_kind == 2 and len(frames_here[0]) != len(frames_here[1]):
                    inner = 0.0
                    for p, f in zip(pair, frames_here):
                        body += block(t + 1, int(rel + inner), [f], 0, grouped, p[1] * ms_per_sample, extra)
                        inner += p[1] * ms_per_sample
                    continue
                body += block(t + 1, int(rel), frames_here, lace_kind, grouped, n * ms_per_sample, extra)
            if subtitles and i == 0:
                body += el(0xA3, vint(count_tracks + 1) + struct.pack('>h', 0) + b'\x80' + b'Line ' + str(start).encode())
            rel += n * ms_per_sample
        time += rel
        clusters.append(el(CLUSTER, body) if not unknown else CLUSTER.to_bytes(4, 'big') + b'\xff' + body)
    duration = time

    info = uint(0x2AD7B1, 1000000) + flt(0x4489, float(duration)) + text(0x4D80, b'Fandango') + text(0x5741, b'Fandango mkv_file')
    title = _find(draft, '<title>')
    if title is not None:
        info += text(0x7BA9, bytes(title)[1:])
    if _find(draft, '<date>') is not None:
        # nanoseconds from 2001, in 8 bytes
        info += el(0x4461, (int.from_bytes(raw[200:204], 'big') * 1000000000).to_bytes(8, 'big', signed=True))
    if _find(draft, '<segment_uid>') is not None:
        info += el(0x73A4, raw[300:316])
    tags = b''
    for t in _all(draft, '<tag>'):
        key, value = bytes(t)[1:].split(b'=', 1)
        tags += el(0x7373, el(0x63C0, uint(0x68CA, 50)) + el(0x67C8, text(0x45A3, key) + text(0x4487, value)))
    chapters = b''
    atoms = _all(draft, '<chapter>')
    if atoms:
        body = b''
        for k, a in enumerate(atoms):
            begin = int(duration * k / len(atoms)) * 1000000
            atom = uint(0x73C4, 100 + k) + uint(0x91, begin) + el(0x80, text(0x85, bytes(a)[1:]) + text(0x437C, b'eng'))
            if _find(a, '<subchapter>') is not None:
                atom += el(0xB6, uint(0x73C4, 1000 + k) + uint(0x91, begin) + el(0x80, text(0x85, b'Part')))
            body += el(0xB6, atom)
        chapters = el(0x45B9, uint(0x45BC, 1) + body)
    attachments = b''
    for a in [] if webm else _all(draft, '<attachment>'):
        attachments += el(0x61A7, text(0x466E, b'notes.txt') + text(0x4660, b'text/plain') + el(0x465C, bytes(a)[1:])
                          + uint(0x46AE, 4242))
    unknown_element = _find(draft, '<unknown_element>')
    if unknown_element is not None:
        # an element of an ID no one has given, in the segment information, which readers skip
        info += el(0x3F7A11, bytes(unknown_element)[1:])
    parts = [(INFO, level1(INFO, info, with_crc, long_sizes)), (TRACKS, level1(TRACKS, tracks, with_crc, long_sizes))]
    if tags:
        parts.append((TAGS, level1(TAGS, tags, with_crc, long_sizes)))
    if chapters:
        parts.append((CHAPTERS, level1(CHAPTERS, chapters, with_crc, long_sizes)))
    if attachments:
        parts.append((ATTACHMENTS, level1(ATTACHMENTS, attachments, with_crc, long_sizes)))
    with_seek = _find(draft, '<seek_head>') is not None
    with_cues = _find(draft, '<cues>') is not None
    names = [p[0] for p in parts] + ([CUES] if with_cues else [])
    head_size = len(seek_head([(n, 0) for n in names])) if with_seek else 0
    void = b'' if _find(draft, '<void>') is None else el(VOID, bytes(1 + raw[400] % 40))
    pos = head_size + len(void)
    positions = []
    for ident, data in parts:
        positions.append((ident, pos))
        pos += len(data)
    cluster_positions = []
    for c in clusters:
        cluster_positions.append(pos)
        pos += len(c)
    cues = b''
    if with_cues:
        points = b''
        for t, p in zip(times, cluster_positions):
            points += el(0xBB, uint(0xB3, int(t)) + el(0xB7, uint(0xF7, 1) + uint(0xF1, p)))
        cues = level1(CUES, points, with_crc, long_sizes)
        positions.append((CUES, pos))
    segment = (seek_head(positions) if with_seek else b'') + void + b''.join(d for i, d in parts) + b''.join(clusters) + cues
    doctype = b'webm' if webm else b'matroska'
    header = el(EBML, uint(0x4286, 1) + uint(0x42F7, 1) + uint(0x42F2, 4) + uint(0x42F3, 8) + text(0x4282, doctype)
                + uint(0x4287, 4) + uint(0x4285, 2))
    if unknown:
        return header + SEGMENT.to_bytes(4, 'big') + b'\x01' + b'\xff' * 7 + segment
    return header + el(SEGMENT, segment, long_sizes)


<start> ::= <mkv>
<mkv> ::= <mkv_file> := mkv_file(<mkv_draft>)
<mkv_file> ::= rb'(?s).+'

# The draft: what mkv_file() writes
<mkv_draft> ::= <codec> <channels> <rate> <seek_head>? <void>? <title>? <date>? <segment_uid>? <track_name>? <language>? \
                <subtitles>? <block_groups>? <cues>? <tag>{0,3} <chapter>{0,3} <frames> <seed>
<codec> ::= b'li16' | b'li24' | b'li32' | b'bi16' | b'bi24' | b'f32' | b'f64' | b'u8' | b'alac16' | b'alac24'
<channels> ::= b'1' | b'2'
<rate> ::= b'8' | b'16' | b'22' | b'44' | b'48' | b'96'
<seek_head> ::= b'S'
<void> ::= b'V'
<title> ::= b'T' rb'[\x20-\x7e]{1,40}'
<date> ::= b'D'
<segment_uid> ::= b'U'
<track_name> ::= b'N' rb'[\x20-\x7e]{1,30}'
<language> ::= b'L' <byte>
<subtitles> ::= b's'
<block_groups> ::= b'g'
<cues> ::= b'C'
<tag> ::= b'#' rb'(TITLE|ARTIST|ALBUM|DATE_RELEASED|COMMENT|ENCODER)=[\x20-\x7e]{0,30}'
<chapter> ::= b'@' rb'[\x20-\x7e]{1,20}'
<frames> ::= <byte>{2}
<seed> ::= <byte>{1,8}
<byte> ::= rb'[\x00-\xff]'
