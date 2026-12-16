# MP4 files (the ISO base media file format, ISO/IEC 14496-12 and -14, and
# the iTunes M4A conventions): the file type (major and compatible brands),
# the movie (its header; an audio track with its header, an edit list or
# none, its media header with timescale, duration and language, its handler,
# the sound media header, the data reference, and the sample table: sample
# description, decoding times, samples to chunks, sample sizes and chunk
# offsets), iTunes tags (title, artist, album, year, encoder, track number,
# in a meta box with its handler and an item list), free space, and the
# media data before or after the movie. The audio is ISO PCM (ipcm: signed
# integers of 16, 24 or 32 bits in either byte order, with its pcmC box),
# IEEE floats (fpcm, 32 or 64 bits), Apple Lossless (alac, 16 or 24 bits,
# with its configuration) or Opus (with its dOps box and the pre-skip in the
# edit list), in one or two channels at 8,000 to 48,000 Hz.
#
# Fandango draws the file as a draft (<mp4_draft>), and mp4_file() writes
# it: every box size is that of its contents, the chunk offsets are where
# the chunks are in the file, the sample sizes, the decoding times and the
# samples-to-chunks table agree with the samples, the durations of the
# movie, the track and the media agree, and the next track ID is past the
# tracks; ALAC samples are ALAC frames written uncompressed (the last one
# partial), and Opus samples are packets of 20 ms of silence.
#
# mp4_file() also makes what only mp4-boundary draws: 64-bit chunk offsets
# (co64), compact sample sizes (stz2), headers of version 1 (64-bit times),
# media data of a 64-bit size, or of size 0 (to the end of the file), a
# fragmented file (mvex and trex in the movie, then movie fragments with
# their headers, track fragments, decode times and track runs), more audio
# tracks, ALAC of 3 to 8 channels, a roll group for Opus (sgpd and sbgp), an
# edit list that starts with an empty edit, and boxes of unknown and uuid
# types.
#
# TODO:
# * AAC, MP3 and video tracks are left out: their frames would have to be
#   encoded.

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


def box(kind, data):
    return struct.pack('>I', 8 + len(data)) + kind + data


def full(kind, version, flags, data):
    return box(kind, bytes([version]) + flags.to_bytes(3, 'big') + data)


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



MATRIX = struct.pack('>9i', 0x10000, 0, 0, 0, 0x10000, 0, 0, 0, 0x40000000)
RATES = {b'8': 8000, b'16': 16000, b'22': 22050, b'32': 32000, b'44': 44100, b'48': 48000}
# PCM: entry type, bits, little-endian
PCM = {b'i16le': (b'ipcm', 16, 1), b'i16be': (b'ipcm', 16, 0), b'i24le': (b'ipcm', 24, 1), b'i24be': (b'ipcm', 24, 0),
       b'i32le': (b'ipcm', 32, 1), b'f32': (b'fpcm', 32, 0), b'f64': (b'fpcm', 64, 0), b'f32le': (b'fpcm', 32, 1)}


def language(code):
    """A language in the media header: three letters of five bits each."""
    a, b, c = code
    return ((a - 0x60) << 10) | ((b - 0x60) << 5) | (c - 0x60)


def samples_of(kind, channels, rate, frames, raw):
    """The samples of the track (PCM: one frame each; ALAC: frames of 1024; Opus: packets of 960) and their durations."""
    out = []
    if kind == b'opus':
        for start in range(0, frames, 960):
            out.append((bytes([0xf8 | (4 if channels == 2 else 0)]) + b'\xff\xfe', 960))
        return out
    if kind[:4] == b'alac':
        depth = int(kind[4:])
        for start in range(0, frames, 1024):
            n = min(1024, frames - start)
            samples = [int.from_bytes(raw[(start * channels + i) * 4:(start * channels + i) * 4 + 4], 'big') >> (32 - depth)
                       for i in range(n * channels)]
            out.append((alac_frame(samples, channels, depth, n != 1024), n))
        return out
    entry, bits, little = PCM[kind]
    size = bits // 8 * channels
    if entry == b'fpcm':
        values = [math.sin(i / (4 + raw[i % 97] % 21)) * 0.7 for i in range(frames * channels)]
        data = struct.pack(('<' if little else '>') + ('f' if bits == 32 else 'd') * len(values), *values)
    else:
        data = raw[:frames * size]
    return [(data[i * size:(i + 1) * size], 1) for i in range(frames)]


def audio_entry(channels, bits, rate):
    """The fields of an audio sample entry (version 0): data reference 1, channels, sample size, rate (16.16)."""
    return bytes(6) + struct.pack('>H', 1) + bytes(8) + struct.pack('>HHHHI', channels, bits, 0, 0, (rate << 16) & 0xffffffff)


def sample_entry(kind, channels, rate, sizes, extra):
    """The sample entry of the track (its type, its fields, the box of its codec, and `extra` boxes), and the media's
    timescale."""
    if kind == b'opus':
        dops = box(b'dOps', struct.pack('>BBHIhB', 0, channels, 312, 48000, 0, 0))
        return box(b'Opus', audio_entry(channels, 16, 48000) + dops + extra), 48000
    if kind[:4] == b'alac':
        depth = int(kind[4:])
        config = struct.pack('>IBBBBBBHIII', 1024, 0, depth, 40, 10, 14, channels, 255, max(sizes), 0, rate)
        return box(b'alac', audio_entry(channels, depth, rate) + full(b'alac', 0, 0, config) + extra), rate
    entry, bits, little = PCM[kind]
    return box(entry, audio_entry(channels, bits, rate) + full(b'pcmC', 0, 0, bytes([little, bits])) + extra), rate


def stbl_tables(samples, per_chunk, offsets, compact, wide):
    """The decoding times, samples to chunks, sample sizes and chunk offsets of a track."""
    if not samples:
        return full(b'stts', 0, 0, bytes(4)) + full(b'stsc', 0, 0, bytes(4)) + full(b'stsz', 0, 0, bytes(8)) \
            + full(b'stco', 0, 0, bytes(4))
    runs = []
    for data, n in samples:
        if runs and runs[-1][1] == n:
            runs[-1][0] += 1
        else:
            runs.append([1, n])
    stts = full(b'stts', 0, 0, struct.pack('>I', len(runs)) + b''.join(struct.pack('>II', c, d) for c, d in runs))
    chunks = (len(samples) + per_chunk - 1) // per_chunk
    last = len(samples) - (chunks - 1) * per_chunk
    if chunks == 1:
        rows = [(1, len(samples), 1)]
    elif last == per_chunk:
        rows = [(1, per_chunk, 1)]
    else:
        rows = [(1, per_chunk, 1), (chunks, last, 1)]
    stsc = full(b'stsc', 0, 0, struct.pack('>I', len(rows)) + b''.join(struct.pack('>III', *r) for r in rows))
    sizes = [len(d) for d, n in samples]
    if compact:
        field = 8 if max(sizes) < 256 else 16
        stsz = full(b'stz2', 0, 0, bytes(3) + bytes([field]) + struct.pack('>I', len(sizes))
                    + b''.join(s.to_bytes(field // 8, 'big') for s in sizes) + (b'\x00' if field == 4 else b''))
    elif len(set(sizes)) == 1:
        stsz = full(b'stsz', 0, 0, struct.pack('>II', sizes[0], len(sizes)))
    else:
        stsz = full(b'stsz', 0, 0, struct.pack('>II', 0, len(sizes)) + b''.join(struct.pack('>I', s) for s in sizes))
    if wide:
        stco = full(b'co64', 0, 0, struct.pack('>I', len(offsets)) + b''.join(struct.pack('>Q', o) for o in offsets))
    else:
        stco = full(b'stco', 0, 0, struct.pack('>I', len(offsets)) + b''.join(struct.pack('>I', o) for o in offsets))
    return stts + stsc + stsz + stco


def trak(track_id, kind, channels, rate, samples, per_chunk, offsets, movie_duration, options):
    """A track: its header, edit list, media (header, handler, information: sound header, data reference, sample
    table)."""
    entry, timescale = sample_entry(kind, channels, rate, options['sizes'], options.get('entry_extra', b''))
    media_duration = sum(n for d, n in samples)
    v1 = options.get('v1')
    if v1:
        tkhd = full(b'tkhd', 1, 3, struct.pack('>QQIIQ', 3600, 3600, track_id, 0, movie_duration) + bytes(8)
                    + struct.pack('>hhhH', 0, 0, 0x100, 0) + MATRIX + struct.pack('>II', 0, 0))
        mdhd = full(b'mdhd', 1, 0, struct.pack('>QQIQHH', 3600, 3600, timescale, media_duration, options['lang'], 0))
    else:
        tkhd = full(b'tkhd', 0, 3, struct.pack('>IIIII', 3600, 3600, track_id, 0, movie_duration) + bytes(8)
                    + struct.pack('>hhhH', 0, 0, 0x100, 0) + MATRIX + struct.pack('>II', 0, 0))
        mdhd = full(b'mdhd', 0, 0, struct.pack('>IIIIHH', 3600, 3600, timescale, media_duration, options['lang'], 0))
    edts = b''
    if kind == b'opus' or options.get('edit') or options.get('empty_edit'):
        entries = []
        if options.get('empty_edit'):
            entries.append((1000, -1))
        start = 312 if kind == b'opus' else 0
        entries.append((movie_duration, start))
        elst = full(b'elst', 0, 0, struct.pack('>I', len(entries))
                    + b''.join(struct.pack('>IihH', d, t, 1, 0) for d, t in entries))
        edts = box(b'edts', elst)
    hdlr = full(b'hdlr', 0, 0, struct.pack('>I', 0) + b'soun' + bytes(12) + b'SoundHandler\x00')
    smhd = full(b'smhd', 0, 0, struct.pack('>hH', 0, 0))
    dinf = box(b'dinf', full(b'dref', 0, 0, struct.pack('>I', 1) + full(b'url ', 0, 1, b'')))
    stsd = full(b'stsd', 0, 0, struct.pack('>I', 1) + entry)
    tables = stbl_tables(samples, per_chunk, offsets, options.get('compact'), options.get('wide'))
    roll = b''
    if kind == b'opus' and options.get('roll'):
        roll = full(b'sgpd', 1, 0, b'roll' + struct.pack('>II', 2, 1) + struct.pack('>h', -4)) \
            + full(b'sbgp', 0, 0, b'roll' + struct.pack('>III', 1, len(samples), 1))
    stbl = box(b'stbl', stsd + tables + roll)
    minf = box(b'minf', smhd + dinf + stbl)
    mdia = box(b'mdia', mdhd + hdlr + minf)
    return box(b'trak', tkhd + edts + mdia)


def ilst(items):
    """iTunes tags: a meta box (with its handler) and an item list of data boxes."""
    body = b''
    for key, value in items:
        if key == b'trkn':
            data = full(b'data', 0, 0, struct.pack('>I', 0) + struct.pack('>HHHH', 0, value[0], value[1], 0))
        else:
            data = full(b'data', 0, 1, struct.pack('>I', 0) + value)
        body += box(key, data)
    handler = full(b'hdlr', 0, 0, struct.pack('>I', 0) + b'mdir' + b'appl' + bytes(8) + b'\x00')
    return box(b'udta', full(b'meta', 0, 0, handler + box(b'ilst', body)))


def fragments(tracks, samples, per_fragment):
    """The movie fragments of a fragmented file: for every run of samples, a fragment header, a track fragment for
    every track (its header with the fragment as the base, its decode time, and a run of the samples' durations and
    sizes, with the offset of its data from the fragment), and the media data."""
    out = b''
    decode = 0
    for number, start in enumerate(range(0, len(samples), per_fragment)):
        part = samples[start:start + per_fragment]
        data = b''.join(d for d, n in part)
        rows = b''.join(struct.pack('>II', n, len(d)) for d, n in part)
        trafs = []
        for t in range(tracks):
            tfhd = full(b'tfhd', 0, 0x020000, struct.pack('>I', t + 1))
            tfdt = full(b'tfdt', 1, 0, struct.pack('>Q', decode))
            trafs.append((tfhd, tfdt))
        # the run's data offset is from the start of the fragment: measured with offsets of 0, then written
        def_size = 8 + len(full(b'mfhd', 0, 0, bytes(4)))
        sizes = [len(box(b'traf', h + d + full(b'trun', 0, 0x301, struct.pack('>Ii', len(part), 0) + rows))) for h, d in trafs]
        moof_size = def_size + sum(sizes)
        body = full(b'mfhd', 0, 0, struct.pack('>I', number + 1))
        for t in range(tracks):
            h, d = trafs[t]
            offset = moof_size + 8 + t * len(data)
            body += box(b'traf', h + d + full(b'trun', 0, 0x301, struct.pack('>Ii', len(part), offset) + rows))
        out += box(b'moof', body) + box(b'mdat', data * tracks)
        decode += sum(n for d, n in part)
    return out


def movie(tracks, kind, channels, rate, samples, per_chunk, offsets, movie_duration, options, extra):
    """The movie box: its header (the next track ID past the tracks), the tracks, and the boxes in `extra`."""
    times = struct.pack('>QQIQ', 3600, 3600, 1000, movie_duration) if options['v1'] else \
        struct.pack('>IIII', 3600, 3600, 1000, movie_duration)
    mvhd = full(b'mvhd', 1 if options['v1'] else 0, 0, times + struct.pack('>ih', 0x10000, 0x100) + bytes(10) + MATRIX
                + bytes(24) + struct.pack('>I', tracks + 1))
    traks = b''
    for t in range(tracks):
        traks += trak(t + 1, kind, channels, rate, samples, per_chunk, offsets[t], movie_duration, options)
    return box(b'moov', mvhd + traks + extra)


TAG_KEYS = {b'n': b'\xa9nam', b'a': b'\xa9ART', b'l': b'\xa9alb', b'd': b'\xa9day', b't': b'\xa9too'}
BRANDS = {b'm': (b'M4A ', [b'M4A ', b'mp42', b'isom']), b'i': (b'isom', [b'isom', b'iso2', b'mp41']),
          b'2': (b'mp42', [b'mp42', b'isom']), b'6': (b'iso6', [b'iso6', b'isom'])}


def mp4_file(draft):
    seed = bytes(_find(draft, '<seed>'))
    chosen = _find(draft, '<codec>')
    if chosen is None:
        chosen = _find(draft, '<codec_multi>')
    kind = bytes(chosen)
    count = _find(draft, '<channels>')
    if count is None:
        count = _find(draft, '<channels_multi>')
    channels = int(bytes(count))
    rate = 48000 if kind == b'opus' else RATES[bytes(_find(draft, '<rate>'))]
    # Opus packets are a few bytes each; the sound of the others is kept small for Fandango to read back
    limit = 16384 if kind == b'opus' else 4096 // max(1, channels // 2)
    frames = 1 + int.from_bytes(bytes(_find(draft, '<frames>')), 'big') % limit
    raw = _stream(seed, frames * channels * 8 + 1024)
    samples = samples_of(kind, channels, rate, frames, raw)
    tracks = 1 + len(_all(draft, '<more_track>'))
    # samples in a chunk (and in a fragment): PCM frames, ALAC frames of 1024, Opus packets of 960
    per_chunk = (256 if kind[:4] != b'alac' and kind != b'opus' else 1 if kind[:4] == b'alac' else 4) * (1 + raw[50] % 4)
    major, compatible = BRANDS[bytes(_find(draft, '<brand>'))]
    ftyp = box(b'ftyp', major + struct.pack('>I', 0x200) + b''.join(compatible))
    media = sum(n for d, n in samples)
    movie_duration = int(media * 1000 / (48000 if kind == b'opus' else rate))
    lang = language([b'eng', b'deu', b'spa', b'jpn', b'und'][raw[60] % 5])
    options = {'sizes': [len(d) for d, n in samples], 'lang': lang, 'v1': _find(draft, '<version1>') is not None, 'compact': _find(draft, '<compact>') is not None,
               'wide': _find(draft, '<wide>') is not None, 'edit': _find(draft, '<edit>') is not None,
               'empty_edit': _find(draft, '<empty_edit>') is not None, 'roll': _find(draft, '<roll>') is not None}
    # the media data: the chunks of every track, one track after another
    chunk_data = []
    for t in range(tracks):
        chunks = []
        for c in range(0, len(samples), per_chunk):
            chunks.append(b''.join(d for d, n in samples[c:c + per_chunk]))
        chunk_data.append(chunks)
    tags = b''
    items = []
    for item in _all(draft, '<tag>'):
        key = bytes(item)[:1]
        if key == b'#':
            items.append((b'trkn', (1 + bytes(item)[1] % 20, 20)))
        else:
            items.append((TAG_KEYS[key], bytes(item)[1:]))
    if items:
        tags = ilst(items)
    free = box(b'free', bytes(raw[70] % 32)) if _find(draft, '<free>') is not None else b''
    unknown = b''
    for u in _all(draft, '<unknown_box>'):
        name = bytes(0x61 + b % 26 for b in bytes(u)[1:5].ljust(4, b'x'))
        unknown += box(name, bytes(u)[5:]) if bytes(u)[:1] == b'k' else box(b'uuid', _stream(bytes(u), 16) + bytes(u)[5:])

    if _find(draft, '<fragmented>') is not None:
        # the movie with no samples in its tables, and the track extends (defaults) of every track; then the fragments
        trex = b''.join(full(b'trex', 0, 0, struct.pack('>IIIII', t + 1, 1, 0, 0, 0)) for t in range(tracks))
        empty = [[] for t in range(tracks)]
        moov = movie(tracks, kind, channels, rate, [], per_chunk, empty, movie_duration, options,
                     box(b'mvex', trex) + tags + unknown)
        return ftyp + free + moov + fragments(tracks, samples, per_chunk)
    # the movie's size does not depend on the chunk offsets in it: measured with offsets of 0, then written
    zero = [[0] * len(chunk_data[t]) for t in range(tracks)]
    moov_size = len(movie(tracks, kind, channels, rate, samples, per_chunk, zero, movie_duration, options, tags + unknown))
    at_end = _find(draft, '<moov_last>') is not None
    # media data of size 0 runs to the end of the file, so it is last, after the movie, with a header of 8 bytes
    open_ended = _find(draft, '<open_mdat>') is not None and not at_end
    large = _find(draft, '<large_mdat>') is not None and not open_ended
    mdat_head = 16 if large else 8
    data = b''.join(b''.join(chunks) for chunks in chunk_data)
    start = len(ftyp) + len(free) + (0 if at_end else moov_size) + mdat_head
    offsets = []
    pos = start
    for chunks in chunk_data:
        row = []
        for c in chunks:
            row.append(pos)
            pos += len(c)
        offsets.append(row)
    moov = movie(tracks, kind, channels, rate, samples, per_chunk, offsets, movie_duration, options, tags + unknown)
    if large:
        mdat = struct.pack('>I', 1) + b'mdat' + struct.pack('>Q', 16 + len(data)) + data
    else:
        mdat = box(b'mdat', data)
    if at_end:
        return ftyp + free + mdat + moov
    if open_ended:
        return ftyp + free + moov + struct.pack('>I', 0) + b'mdat' + data
    return ftyp + free + moov + mdat


<start> ::= <mp4>
<mp4> ::= <mp4_file> := mp4_file(<mp4_draft>)
<mp4_file> ::= rb'(?s).+'

# The draft: what mp4_file() writes
<mp4_draft> ::= <brand> <codec> <channels> <rate> <edit>? <free>? <moov_last>? <tag>{0,5} <frames> <seed>
# M4A, isom, mp42 or iso6 as the major brand
<brand> ::= b'm' | b'i' | b'2' | b'6'
<codec> ::= b'i16le' | b'i16be' | b'i24le' | b'i24be' | b'i32le' | b'f32' | b'f64' | b'f32le' | b'alac16' | b'alac24' | b'opus'
<channels> ::= b'1' | b'2'
<rate> ::= b'8' | b'16' | b'22' | b'32' | b'44' | b'48'
<edit> ::= b'E'
<free> ::= b'F'
<moov_last> ::= b'L'
# A tag: title (n), artist (a), album (l), year (d), encoder (t), or the track number (#)
<tag> ::= rb'[nald]' rb'[\x20-\x7e]{1,30}' | b't' rb'[\x20-\x7e]{1,30}' | b'#' <byte>
<frames> ::= <byte>{2}
<seed> ::= <byte>{1,8}
<byte> ::= rb'[\x00-\xff]'
