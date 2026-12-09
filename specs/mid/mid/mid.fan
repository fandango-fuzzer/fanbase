# Standard MIDI Files: the header chunk (format 0 with one track or format 1
# with 1 to 4, and a division in ticks per quarter note) and the track
# chunks, each a list of events with delta times: note on and off (and note
# on with velocity 0 for off), polyphonic and channel pressure, control and
# program changes, pitch bend, in any of the 16 channels, with running
# status or without; system exclusive messages; and the meta events:
# sequence number, the seven kinds of text, channel prefix, port, tempo,
# SMPTE offset, time and key signatures, sequencer-specific data, and the
# end of the track.
#
# Fandango draws the music as a draft (<mid_draft>), and mid_file() writes
# it: every delta time and length is a variable-length quantity, every data
# byte is below 128, running status is used only between channel messages
# (a system exclusive or meta event ends it), the sequence number and SMPTE
# offset come first in a track (and the SMPTE offset only in the first
# track of format 1), meta events have the lengths their types ask for,
# keys and time signatures are ones music has, a track ends with the end of
# the track and nothing after it, and the header's track count is that of
# the tracks.
#
# mid_file() also makes what only mid-boundary draws: format 2, an SMPTE
# division (24, 25, 29.97 and 30 frames a second), system exclusive packets
# that continue (the F7 escape), meta events of unknown types, delta times up to the largest a quantity of
# four bytes holds, text longer than 127 bytes and in UTF-8, tracks with no
# event but their end, and 5 to 16 tracks.
#
# TODO:
# * Running status across a system exclusive or meta event, and data past
#   the end of a track, are left out: readers differ on them by design.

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


def _all(node, name):
    if str(node.symbol) == name:
        return [node]
    found = []
    for c in _kids(node):
        found += _all(c, name)
    return found


def vlq(n):
    """A variable-length quantity: 7 bits a byte, the high bit set on all but the last."""
    out = [n & 0x7f]
    n >>= 7
    while n:
        out.insert(0, 0x80 | (n & 0x7f))
        n >>= 7
    return bytes(out)


def meta(kind, data):
    return bytes([0xff, kind]) + vlq(len(data)) + data


DIVISIONS = {b'96': 96, b'120': 120, b'192': 192, b'240': 240, b'384': 384, b'480': 480, b'960': 960,
             b's24': 0xe800 | 40, b's25': 0xe700 | 40, b's29': 0xe300 | 80, b's30': 0xe200 | 4}


def channel_message(kind, raw, running, last):
    """A channel message from its kind and raw bytes; the status is left out when running status repeats it."""
    channel = raw[0] % 16
    a, b = raw[1] & 0x7f, raw[2] & 0x7f
    if kind == b'n':
        status, data = 0x90 | channel, bytes([a, 1 + b % 127])
    elif kind == b'o':
        status, data = 0x80 | channel, bytes([a, b])
    elif kind == b'z':
        status, data = 0x90 | channel, bytes([a, 0])         # note on, velocity 0: a note off
    elif kind == b'a':
        status, data = 0xa0 | channel, bytes([a, b])
    elif kind == b'c':
        status, data = 0xb0 | channel, bytes([a % 120, b])   # 120 to 127 are channel mode messages
    elif kind == b'p':
        status, data = 0xc0 | channel, bytes([a])
    elif kind == b'd':
        status, data = 0xd0 | channel, bytes([a])
    else:
        status, data = 0xe0 | channel, bytes([a, b])
    if running and status == last:
        return data, status
    return bytes([status]) + data, status


TEXTS = {b'1': 1, b'2': 2, b'3': 3, b'4': 4, b'5': 5, b'6': 6, b'7': 7, b'8': 8, b'9': 9}


def track(node, first, fmt, number):
    running = _find(node, '<running>') is not None
    out = b''
    if _find(node, '<sequence_number>') is not None:
        out += b'\x00' + meta(0x00, number.to_bytes(2, 'big'))
    if first and fmt == 1 and _find(node, '<smpte_offset>') is not None:
        out += b'\x00' + meta(0x54, bytes([0x60 | 1, 2, 3, 4, 50]))
    last = None
    for e in _all(node, '<event>'):
        delta = _find(e, '<delta>')
        d = bytes(delta)
        if d[:1] == b'L':
            time = int.from_bytes(d[1:], 'big') % 0x10000000
        else:
            time = d[0] * (1 + d[1] % 8) if len(d) > 1 else d[0]
        body = _kids(e)[1]
        kind, raw = bytes(body)[:1], bytes(body)[1:] + bytes(4)
        if str(body.symbol) == '<channel_event>':
            message, last = channel_message(kind, raw, running, last)
        elif kind == b'x':
            # a system exclusive message: F0, its length, the data, F7
            data = bytes(c & 0x7f for c in raw[:-4]) + b'\xf7'
            message, last = b'\xf0' + vlq(len(data)) + data, None
        elif kind == b'e':
            # a system exclusive message in packets: F0 and its first packet, then F7 and the others, the last ending with F7
            data = bytes(c & 0x7f for c in raw[:-4])
            half = len(data) // 2
            message = b'\xf0' + vlq(half) + data[:half]
            out += vlq(time) + message
            message, time, last = b'\xf7' + vlq(len(data) - half + 1) + data[half:] + b'\xf7', 0, None
        elif kind == b't':
            text = raw[1:-4]
            message, last = meta(TEXTS[bytes([0x31 + raw[0] % 9])], text), None
        elif kind == b'T':
            tempo = 250000 + int.from_bytes(raw[:3], 'big') % 1750000
            message, last = meta(0x51, tempo.to_bytes(3, 'big')), None
        elif kind == b'S':
            message, last = meta(0x58, bytes([1 + raw[0] % 12, raw[1] % 5, [24, 36, 48, 12][raw[2] % 4], 8])), None
        elif kind == b'K':
            message, last = meta(0x59, bytes([(raw[0] % 15 - 7) & 0xff, raw[1] % 2])), None
        elif kind == b'P':
            message, last = meta(0x20, bytes([raw[0] % 16])), None
        elif kind == b'Q':
            message, last = meta(0x21, bytes([raw[0] % 16])), None
        elif kind == b'X':
            message, last = meta(0x7f, b'\x00\x00\x41' + raw[:-4]), None
        else:
            # a meta event of a type no one has given a meaning
            message, last = meta(0x60 + raw[0] % 0x1f, raw[1:-4]), None
        out += vlq(time) + message
    end = _find(node, '<end_delta>')
    out += vlq(0 if end is None else bytes(end)[0]) + meta(0x2f, b'')
    return b'MTrk' + len(out).to_bytes(4, 'big') + out


def mid_file(draft):
    fmt = int(bytes(_find(draft, '<format>')))
    tracks = _all(draft, '<track>')
    if fmt == 0:
        tracks = tracks[:1]
    division = DIVISIONS[bytes(_find(draft, '<division>'))]
    body = b''
    for i, t in enumerate(tracks):
        body += track(t, i == 0, fmt, i)
    head = b'MThd' + (6).to_bytes(4, 'big') + fmt.to_bytes(2, 'big') + len(tracks).to_bytes(2, 'big') + division.to_bytes(2, 'big')
    return head + body


<start> ::= <mid>
<mid> ::= <mid_file> := mid_file(<mid_draft>)
<mid_file> ::= rb'(?s).+'

# The draft: what mid_file() writes
<mid_draft> ::= <format> <division> <track>{1,4}
<format> ::= b'0' | b'1'
<division> ::= b'96' | b'120' | b'192' | b'240' | b'384' | b'480' | b'960'
# A track: whether it uses running status, a sequence number and SMPTE offset (first in it), its events, and the delta
# time of its end
<track> ::= b'[' <running>? <sequence_number>? <smpte_offset>? <event>{0,24} <end_delta>? b']'
<running> ::= b'r'
<sequence_number> ::= b'#'
<smpte_offset> ::= b'@'
<event> ::= <delta> <channel_event> | <delta> <channel_event> | <delta> <channel_event> | <delta> <other_event>
# A delta time: a tick count, or one up to eight times larger
<delta> ::= <byte> | <byte> <byte>
<channel_event> ::= rb'[noazcpdb]' <byte>{3}
# System exclusive (x), text (t), tempo (T), time signature (S), key signature (K), channel prefix (P), port (Q),
# sequencer-specific data (X)
<other_event> ::= b'x' <byte>{1,24} | b't' <byte> rb'[\x20-\x7e]{0,40}' | b'T' <byte>{3} | b'S' <byte>{3} | b'K' <byte>{2} \
                | b'P' <byte> | b'Q' <byte> | b'X' <byte>{0,12}
<end_delta> ::= <byte>
<byte> ::= rb'[\x00-\xff]'
