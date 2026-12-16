# WavPack files (lossless, version 4 and 5 streams): blocks of 1 to 16,384
# samples, each with its 32-byte header (version, block index, total
# samples, flags: bytes per sample, mono or stereo, joint stereo, the
# magnitude of the samples and the index of the sample rate) and its
# metadata: the decorrelation terms (1 to 3 passes of terms 1 to 8, 17 and
# 18 with their deltas), weights and samples, the entropy variables, and the
# bitstream of the residuals, encoded as WavPack encodes them (the adaptive
# medians, runs of zeros and of ones); integers of 8, 16 and 24 bits, one or
# two channels at the standard rates; and, as the encoder may add them, the
# RIFF header of the original file in the first block, the MD5 of the audio
# in a block of its own after the audio, and an APEv2 tag at the end of the
# file.
#
# Fandango draws the sound as a draft (<wv_draft>), and wv_file() writes
# it: the residuals are those the decoder turns back into the samples (from
# weights and histories that start at 0 in every block), each block's CRC is
# that of its samples, the magnitude is that of the largest, the block
# indexes and the total agree, the RIFF header describes the audio, and the
# MD5 is that of the audio as the RIFF file would hold it.
#
# wv_file() also makes what only wv-boundary draws: rates that are not
# standard (given in metadata), 3 to 8 channels in blocks of one or two
# channels with their channel information, false stereo (two channels that
# are the same, sent as one), the total number of samples left unknown,
# blocks of no samples that hold only metadata, many decorrelation passes,
# and versions 4.02 to 4.10.
#
# TODO:
# * Hybrid (lossy) streams, floats, 32-bit integers, DSD and the cross-channel
#   terms (-1 to -3) are left out: their encoding is a project of its own.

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


# The residual coder of WavPack (write_words.c and the bitstream of bits.c, lossless), and the decorrelation passes of
# terms 1 to 8, 17 and 18, as the decoder undoes them
class WvBits:
    """WavPack's bitstream: bits sent least significant first into 16-bit little-endian words."""
    def __init__(self):
        self.acc = 0
        self.n = 0

    def put(self, value, nbits):
        self.acc |= (value & ((1 << nbits) - 1)) << self.n
        self.n += nbits

    def close(self):
        """The bytes, the last word filled with ones (bs_close_write)."""
        while self.n % 16:
            self.acc |= 1 << self.n
            self.n += 1
        return self.acc.to_bytes(self.n // 8, 'little')


def flush_word(st, bs):
    """Sends the held run of zeros, the held ones, the held zero and the pending bits (flush_word of write_words.c)."""
    if st['za']:
        cbits = st['za'].bit_length()
        bs.put((1 << cbits) - 1, cbits)
        bs.put(0, 1)
        z = st['za']
        while z > 1:
            bs.put(z & 1, 1)
            z >>= 1
        st['za'] = 0
    if st['ho']:
        if st['ho'] >= 16:
            bs.put(0xffff, 17)
            st['ho'] -= 16
            cbits = st['ho'].bit_length()
            bs.put((1 << cbits) - 1, cbits)
            bs.put(0, 1)
            h = st['ho']
            while h > 1:
                bs.put(h & 1, 1)
                h >>= 1
            st['hz'] = 0
        else:
            bs.put((1 << st['ho']) - 1, st['ho'])
        st['ho'] = 0
    if st['hz']:
        bs.put(0, 1)
        st['hz'] = 0
    if st['pc']:
        bs.put(st['pd'], st['pc'])
        st['pd'] = 0
        st['pc'] = 0


def encode_words(samples, stereo):
    """The residuals as WavPack's lossless coder sends them (send_words_lossless of write_words.c), medians from 0."""
    med = [[0, 0, 0], [0, 0, 0]]
    st = {'hz': 0, 'ho': 0, 'za': 0, 'pd': 0, 'pc': 0}
    bs = WvBits()
    for i, value in enumerate(samples):
        c = med[i & 1] if stereo else med[0]
        sign = 1 if value < 0 else 0
        if med[0][0] < 2 and not st['hz'] and med[1][0] < 2:
            if st['za']:
                if value:
                    flush_word(st, bs)
                else:
                    st['za'] += 1
                    continue
            elif value:
                bs.put(0, 1)
            else:
                med[0][:] = [0, 0, 0]
                med[1][:] = [0, 0, 0]
                st['za'] = 1
                continue
        if sign:
            value = ~value
        # the zone of the value: below the first median, between it and the second, the third, or above in steps of the
        # third; each median moves up or down with the value (GET_MED, INC_MED, DEC_MED)
        g0 = (c[0] >> 4) + 1
        if value < g0:
            ones = 0
            low = 0
            high = g0 - 1
            c[0] -= ((c[0] + 126) // 128) * 2
        else:
            low = g0
            c[0] += ((c[0] + 128) // 128) * 5
            g1 = (c[1] >> 4) + 1
            if value - low < g1:
                ones = 1
                high = low + g1 - 1
                c[1] -= ((c[1] + 62) // 64) * 2
            else:
                low += g1
                c[1] += ((c[1] + 64) // 64) * 5
                g2 = (c[2] >> 4) + 1
                if value - low < g2:
                    ones = 2
                    high = low + g2 - 1
                    c[2] -= ((c[2] + 30) // 32) * 2
                else:
                    ones = 2 + (value - low) // g2
                    low += (ones - 2) * g2
                    high = low + g2 - 1
                    c[2] += ((c[2] + 32) // 32) * 5
        if st['hz']:
            if ones:
                st['ho'] += 1
            flush_word(st, bs)
            if ones:
                st['hz'] = 1
                ones -= 1
            else:
                st['hz'] = 0
        else:
            st['hz'] = 1
        st['ho'] = ones * 2
        # the value within its zone, in as few bits as the zone needs, and the sign
        if high != low:
            maxcode = high - low
            code = value - low
            bitcount = maxcode.bit_length()
            extras = (1 << bitcount) - maxcode - 1
            if code < extras:
                st['pd'] |= code << st['pc']
                st['pc'] += bitcount - 1
            else:
                st['pd'] |= ((code + extras) >> 1) << st['pc']
                st['pc'] += bitcount - 1
                st['pd'] |= ((code + extras) & 1) << st['pc']
                st['pc'] += 1
        st['pd'] |= sign << st['pc']
        st['pc'] += 1
        if not st['hz']:
            flush_word(st, bs)
    flush_word(st, bs)
    return bs.close()

def decorrelate(samples, stereo, terms, joint):
    """The residuals of one pass per term (weights from 0, history from 0), as the decoder will undo them."""
    ch = 2 if stereo else 1
    chans = [samples[c::ch] for c in range(ch)]
    if joint:
        L, R = chans
        L = [l - r for l, r in zip(L, R)]
        R = [r + (l >> 1) for l, r in zip(L, R)]
        chans = [L, R]
    for term, delta in terms:
        for c in range(ch):
            xs = chans[c]
            hist = []   # earlier inputs of this pass, newest last
            w = 0
            out = []
            for x in xs:
                if term <= 8:
                    sam = hist[-term] if len(hist) >= term else 0
                elif term == 17:
                    a0 = hist[-1] if hist else 0
                    a1 = hist[-2] if len(hist) > 1 else 0
                    sam = 2 * a0 - a1
                else:
                    a0 = hist[-1] if hist else 0
                    a1 = hist[-2] if len(hist) > 1 else 0
                    sam = (3 * a0 - a1) >> 1
                res = x - ((w * sam + 512) >> 10)
                if sam and res:
                    w += -delta if (sam < 0) != (res < 0) else delta
                hist.append(x)
                out.append(res)
            chans[c] = out
    flat = []
    for i in range(len(chans[0])):
        for c in range(ch):
            flat.append(chans[c][i])
    return flat


RATES = [6000, 8000, 9600, 11025, 12000, 16000, 22050, 24000, 32000, 44100, 48000, 64000, 88200, 96000, 192000]
TERMS = {b'1': 1, b'2': 2, b'3': 3, b'4': 4, b'5': 5, b'6': 6, b'7': 7, b'8': 8, b'a': 17, b'b': 18}


def signal(kind, frames, channels, bits, seed):
    """Interleaved samples: noise, tones, silence with bursts, or a square wave."""
    r = _stream(seed, frames * channels * 4 + 64)
    top = (1 << (bits - 1)) - 1
    out = []
    for i in range(frames):
        for c in range(channels):
            if kind == b'n':
                v = int.from_bytes(r[(i * channels + c) * 4:(i * channels + c) * 4 + 4], 'little', signed=True) >> (32 - bits)
            elif kind == b't':
                v = int(top * 0.8 * math.sin(i * (1 + r[c] % 40) / 50.0)) + r[(i * 7 + c) % len(r)] % 3 - 1
            elif kind == b's':
                v = 0 if (i // 300) % 3 else (r[(i + c) % len(r)] % 64) - 32
            else:
                v = top // 2 if (i // (8 + r[c] % 60)) % 2 else -(top // 2)
            out.append(max(-top - 1, min(top, v)))
    return out


def sub(ident, data):
    """A metadata sub-block: its ID (odd size and large flags as needed), its size in words, its data."""
    if len(data) % 2:
        ident |= 0x40
        data += b'\x00'
    words = len(data) // 2
    if words > 255:
        return bytes([ident | 0x80]) + words.to_bytes(3, 'little') + data
    return bytes([ident, words]) + data


def wav_bytes(samples, bits):
    if bits == 8:
        return bytes((s + 128) & 0xff for s in samples)
    return b''.join(s.to_bytes(bits // 8, 'little', signed=True) for s in samples)


def riff_header(channels, rate, bits, frames):
    data_size = frames * channels * (bits // 8)
    fmt = struct.pack('<HHIIHH', 1, channels, rate, rate * channels * bits // 8, channels * bits // 8, bits)
    return b'RIFF' + struct.pack('<I', 4 + 8 + len(fmt) + 8 + data_size) + b'WAVE' + b'fmt ' + struct.pack('<I', len(fmt)) + fmt \
        + b'data' + struct.pack('<I', data_size)


def ape_tag(items, header):
    body = b''
    for key, value in items:
        body += struct.pack('<II', len(value), 0) + key + b'\x00' + value
    size = len(body) + 32
    footer = b'APETAGEX' + struct.pack('<IIIIQ', 2000, size, len(items), 0x80000000 if header else 0, 0)
    head = b'APETAGEX' + struct.pack('<IIIIQ', 2000, size, len(items), 0xa0000000, 0) if header else b''
    return head + body + footer


def wv_block(samples, channels_here, nbytes, index, total, flags_extra, terms, joint, extra_meta, version):
    stereo = channels_here == 2
    crc = 0xffffffff
    if stereo:
        for k in range(0, len(samples), 2):
            crc = (crc * 9 + 3 * samples[k] + samples[k + 1]) & 0xffffffff
    else:
        for s in samples:
            crc = (crc * 3 + s) & 0xffffffff
    mag = 0
    for s in samples:
        mag |= s if s >= 0 else ~s
    flags = (nbytes - 1) | (0 if stereo else 4) | (mag.bit_length() << 18) | flags_extra | (0x10 if joint else 0)
    if not samples:
        # a block of metadata alone, as the encoder writes the MD5 after the audio: none of the audio's flags
        flags = flags_extra
    meta = extra_meta
    if samples:
        terms_bytes = bytes(((t + 5) & 0x1f) | ((d << 5) & 0xe0) for t, d in terms)
        residuals = decorrelate(samples, stereo, terms, joint)
        meta += sub(2, terms_bytes) + sub(3, b'') + sub(4, b'') + sub(5, bytes(12 if stereo else 6))
        meta += sub(0xa, encode_words(residuals, stereo))
    n = len(samples) // channels_here
    head = struct.pack('<4sIHBBIIIII', b'wvpk', 24 + len(meta), version, index >> 32, (total >> 32) & 0xff,
                       total & 0xffffffff, index & 0xffffffff, n, flags, crc)
    return head + meta


def wv_file(draft):
    seed = bytes(_find(draft, '<seed>'))
    bits = int(bytes(_find(draft, '<bits>')))
    nbytes = bits // 8
    channels = int(bytes(_find(draft, '<channels>')))
    rate_node = bytes(_find(draft, '<rate>'))
    custom = rate_node[:1] == b'r'
    rate = int.from_bytes(rate_node[1:4], 'big') % 400000 + 1 if custom else RATES[int(rate_node) % 15]
    frames = 1 + int.from_bytes(bytes(_find(draft, '<frames>')), 'big') % 12000
    per_block = 256 + bytes(_find(draft, '<block_size>'))[0] * 64
    terms = [(TERMS[bytes(_find(p, '<term>'))], int(bytes(_find(p, '<delta>')))) for p in _all(draft, '<decorr_pass>')]
    joint = _find(draft, '<joint>') is not None
    false_stereo = _find(draft, '<false_stereo>') is not None and channels == 2
    samples = signal(bytes(_find(draft, '<signal>')), frames, channels, bits, seed)
    if false_stereo:
        samples = [samples[i - i % 2] for i in range(len(samples))]
    version = 0x407
    v = _find(draft, '<version>')
    if v is not None:
        version = 0x402 + bytes(v)[0] % 15
    total = 0xffffffff if _find(draft, '<unknown_total>') is not None else frames
    srate_index = 15 if custom else RATES.index(rate)
    # the channels in blocks: one block for one or two, else pairs and singles, the first INITIAL, the last FINAL
    if channels <= 2:
        groups = [list(range(channels))]
    else:
        groups = [[c, c + 1] if c + 1 < channels and c % 3 == 0 else [c] for c in range(channels)]
        merged, used = [], set()
        for g in groups:
            if g[0] in used:
                continue
            merged.append(g)
            used.update(g)
        groups = merged
    out = b''
    index = 0
    first = True
    while index < frames:
        n = min(per_block, frames - index)
        for gi, group in enumerate(groups):
            flags = srate_index << 23
            if gi == 0:
                flags |= 0x800
            if gi == len(groups) - 1:
                flags |= 0x1000
            chunk = [samples[(index + i) * channels + c] for i in range(n) for c in group]
            here = len(group)
            extra = b''
            if first and gi == 0 and _find(draft, '<riff>') is not None:
                extra += sub(0x21, riff_header(channels, rate, bits, frames))
            # a rate that is not standard in every block, and the channels of more than two in the first block of every
            # frame, as the encoder writes them
            if custom:
                extra += sub(0x27, rate.to_bytes(3, 'little'))
            if gi == 0 and channels > 2:
                mask = (1 << channels) - 1
                extra += sub(0xd, bytes([channels]) + mask.to_bytes(3, 'little'))
            if false_stereo:
                chunk = chunk[0::2]
                here = 1
                flags |= 0x40000000
                block = wv_block(chunk, 1, nbytes, index, total, flags, terms, False, extra, version)
                # the block says it is stereo: the false-stereo flag in place of mono
                head = bytearray(block[:32])
                f = struct.unpack('<I', head[24:28])[0] & ~4
                head[24:28] = struct.pack('<I', f)
                block = bytes(head) + block[32:]
            else:
                block = wv_block(chunk, here, nbytes, index, total, flags, terms, joint and here == 2, extra, version)
            out += block
        first = False
        index += n
        if _find(draft, '<metadata_block>') is not None and index >= frames:
            out += wv_block([], 1, nbytes, index, total, 0, terms, False, sub(0x22, b'LIST\x04\x00\x00\x00INFO'), version)
    if _find(draft, '<md5>') is not None:
        md5 = hashlib.md5(wav_bytes(samples, bits)).digest()
        out += wv_block([], 1, nbytes, frames, total, 0, terms, False, sub(0x26, md5), version)
    tag = _find(draft, '<tag>')
    if tag is not None:
        items = []
        for item in _all(tag, '<item>'):
            key, value = bytes(item).split(b'=', 1)
            items.append((key, value))
        out += ape_tag(items, _find(tag, '<tag_header>') is not None)
    return out


<start> ::= <wv>
<wv> ::= <wv_file> := wv_file(<wv_draft>)
<wv_file> ::= rb'(?s).+'

# The draft: what wv_file() writes
<wv_draft> ::= <bits> <channels> <rate> <signal> <block_size> <decorr_pass>{1,3} <joint>? <riff>? <md5>? <tag>? <frames> <seed>
<bits> ::= b'8' | b'16' | b'16' | b'24'
<channels> ::= b'1' | b'2'
# The index of a standard rate (8,000 to 192,000 Hz)
<rate> ::= b'1' | b'3' | b'5' | b'6' | b'8' | b'9' | b'9' | b'10' | b'12' | b'13' | b'14'
# Noise, tones, silence with bursts, a square wave
<signal> ::= b'n' | b't' | b's' | b'q'
<block_size> ::= <byte>
# A decorrelation pass: its term (1 to 8, a for 17, b for 18) and its delta
<decorr_pass> ::= <term> <delta>
<term> ::= rb'[1-8ab]'
<delta> ::= rb'[0-7]'
<joint> ::= b'j'
<riff> ::= b'R'
<md5> ::= b'M'
<tag> ::= b'A' <tag_header>? <item>{1,5} b';'
<tag_header> ::= b'h'
<item> ::= rb'(Title|Artist|Album|Year|Track|Genre|Comment)=[\x20-\x3a\x3c-\x7e]{0,30}' b';'
<frames> ::= <byte>{2}
<seed> ::= <byte>{1,8}
<byte> ::= rb'[\x00-\xff]'
