# DNS messages in wire format (RFC 1035 and later): the header (ID, QR,
# opcode QUERY, STATUS or NOTIFY, AA, TC, RD, RA, AD, CD, rcode, and the
# four counts), one question, and answer, authority and additional records
# of the types A, AAAA, NS, CNAME, PTR, MX, TXT, SOA, SRV, CAA, HINFO,
# SSHFP, TLSA, DS, DNSKEY and NSEC (with type bitmaps), in the classes IN,
# CH and HS, and an EDNS0 OPT record (UDP size, DO bit, options) in the
# additional section. Names of one to four labels, compressed or not.
#
# Fandango draws the message as a draft (<dns_draft>), and dns_file() writes
# it: the counts are those of the sections, every RDLENGTH that of its
# data, names are compressed with pointers to names written before them
# only where RFC 1035 lets them be (owner names, and the names in NS, CNAME,
# PTR, MX and SOA), at most one OPT record, and NSEC bitmaps as RFC 4034
# writes them.
#
# dns_file() also makes what only dns-boundary draws: unknown types, the
# question types ANY, AXFR and IXFR, no question or two, the classes NONE
# and ANY, names of 255 bytes and labels of any byte, TXT strings of 255
# bytes, a compressed SRV target, the Z bit, TTLs at their edges, and EDNS
# version 1 with an unknown option.
#
# TODO:
# * Messages that are not whole (a count past the records, a pointer
#   forward or in a loop) are left out: readers differ on them by design.

import hashlib


def _kids(node):
    return [c for c in node.children if c.is_non_terminal]


def _find(node, name):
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


TYPES = {b'a': 1, b'ns': 2, b'cname': 5, b'soa': 6, b'ptr': 12, b'hinfo': 13, b'mx': 15, b'txt': 16, b'aaaa': 28,
         b'srv': 33, b'ds': 43, b'sshfp': 44, b'nsec': 47, b'dnskey': 48, b'tlsa': 52, b'caa': 257, b'unknown': 65280,
         b'txtbig': 16, b'any': 255, b'axfr': 252, b'ixfr': 251}
CLASSES = {b'IN': 1, b'CH': 3, b'HS': 4, b'NONE': 254, b'ANY': 255}
_LABELS = [b'www', b'mail', b'example', b'com', b'org', b'net', b'ns1', b'_sip', b'_tcp', b'a-b', b'xn--bcher-kva', b'host7']


class Message:
    """The bytes of a message so far, and where each name was written."""

    def __init__(self, compress):
        self.out = bytearray()
        self.names = {}
        self.compress = compress

    def name(self, labels, compressible):
        """A name: its labels, then 0; or, where it may, a pointer to the
        rest of it written before."""
        for i in range(len(labels)):
            rest = tuple(l.lower() for l in labels[i:])
            if compressible and self.compress and rest in self.names:
                for k, l in enumerate(labels[:i]):
                    self._remember(labels[k:])
                    self.out += bytes([len(l)]) + l
                self.out += (0xc000 | self.names[rest]).to_bytes(2, 'big')
                return
        for k, l in enumerate(labels):
            self._remember(labels[k:])
            self.out += bytes([len(l)]) + l
        self.out += b'\x00'

    def _remember(self, labels):
        key = tuple(l.lower() for l in labels)
        if key not in self.names and len(self.out) < 0x3fff:
            self.names[key] = len(self.out)


# Labels of bytes that need care: a dot, a space, a NUL, a backslash, case
ODD_LABELS = [b'a.b', b'with space', b'nul\x00byte', b'back\\slash', b'MiXeD', b'\xff\xfe', b'@', b'-']


def labels_of(node):
    """The labels of a name of the draft: chosen ones, or any bytes (or, at
    the edges, four labels that make 255 bytes, or labels of odd bytes)."""
    kid = _kids(node)
    if kid and str(kid[0].symbol) == '<long_name>':
        return [b'a' * 63, b'b' * 63, b'c' * 63, b'd' * 61]
    if kid and str(kid[0].symbol) == '<odd_name>':
        raw = bytes(kid[0])
        return [ODD_LABELS[b % len(ODD_LABELS)] for b in raw[:4]] or [b'x']
    raw = bytes(node)
    out = []
    for k in range(min(len(raw), 4)):
        b = raw[k]
        out.append(_LABELS[b % len(_LABELS)] if b < 200 else bytes([b % 26 + 97]) * (1 + b % 10))
    return out


def charstr(b):
    return bytes([len(b[:255])]) + b[:255]


def nsec_bitmap(types):
    """Type bitmaps (RFC 4034): one window for each 256 types, its length
    the bytes up to the last set bit."""
    out = b''
    for window in sorted(set(t >> 8 for t in types)):
        bits = bytearray(32)
        for t in types:
            if t >> 8 == window:
                bits[(t & 0xff) // 8] |= 0x80 >> (t & 7)
        n = max(i for i in range(32) if bits[i]) + 1
        out += bytes([window, n]) + bytes(bits[:n])
    return out


def rdata(msg, kind, r, raw_labels, srv_compressed=False):
    """The data of one record, written into msg (names may be compressed)."""
    start = len(msg.out)
    if kind == b'a':
        msg.out += r[:4]
    elif kind == b'aaaa':
        msg.out += r[:16]
    elif kind in (b'ns', b'cname', b'ptr'):
        msg.name(raw_labels, True)
    elif kind == b'mx':
        msg.out += r[:2]
        msg.name(raw_labels, True)
    elif kind == b'soa':
        msg.name(raw_labels, True)
        msg.name([b'hostmaster'] + raw_labels[1:], True)
        msg.out += r[:20]
    elif kind == b'txt':
        for k in range(1 + r[0] % 3):
            msg.out += charstr(r[1 + 20 * k:1 + 20 * k + r[2 + k] % 20])
    elif kind == b'srv':
        msg.out += r[:6]
        msg.name(raw_labels, srv_compressed)
    elif kind == b'txtbig':
        for k in range(2 + r[0] % 3):
            msg.out += charstr(bytes([97 + (r[k] % 26)]) * 255)
    elif kind == b'caa':
        tag = [b'issue', b'issuewild', b'iodef'][r[0] % 3]
        msg.out += bytes([r[1] & 0x80, len(tag)]) + tag + b'letsencrypt.org'
    elif kind == b'hinfo':
        msg.out += charstr(b'x86-' + r[:4].hex().encode()) + charstr(b'Linux')
    elif kind == b'sshfp':
        msg.out += bytes([1 + r[0] % 4, 1 + r[1] % 2]) + r[2:22 if r[1] % 2 == 0 else 34]
    elif kind == b'tlsa':
        msg.out += bytes([r[0] % 4, r[1] % 2, 1]) + r[2:34]
    elif kind == b'ds':
        msg.out += r[:2] + bytes([[8, 13, 15][r[2] % 3], 2]) + r[3:35]
    elif kind == b'dnskey':
        msg.out += bytes([1, 1 if r[0] % 2 else 0, 3, [8, 13, 15][r[1] % 3]]) + r[2:34]
    elif kind == b'nsec':
        msg.name(raw_labels, False)
        # types 1 to 255 (type 0 is reserved)
        msg.out += nsec_bitmap(sorted(set([1, 2, 6, 46, 47] + [1 + r[k] % 255 for k in range(1 + r[0] % 4)])))
    else:
        msg.out += r[:1 + r[0] % 12]
    return bytes(msg.out[start:])


def record(msg, rr, section_seed):
    kind = bytes(_find(rr, '<rr_type>'))
    cls = CLASSES[bytes(_find(rr, '<rr_class>'))]
    # outside IN, A (and others) have other formats (CHAOS A is a name and an
    # address): only TXT and HINFO are of class CH or HS
    if kind not in (b'txt', b'hinfo', b'txtbig'):
        cls = 1
    r = _stream(bytes(_find(rr, '<rr_bytes>')) + section_seed, 64)
    msg.name(labels_of(_find(rr, '<name>')), True)
    ttl = int.from_bytes(r[40:44], 'big')
    if _find(rr, '<ttl_edge>') is not None:
        ttl = [0x7fffffff, 0xffffffff, 0][r[45] % 3]
    msg.out += TYPES[kind].to_bytes(2, 'big') + cls.to_bytes(2, 'big') + ttl.to_bytes(4, 'big')
    at = len(msg.out)
    msg.out += b'\x00\x00'
    data = rdata(msg, kind, r, labels_of(_find(rr, '<rdata_name>')), _find(rr, '<srv_compressed>') is not None)
    msg.out[at:at + 2] = len(data).to_bytes(2, 'big')


def opt_record(msg, opt):
    """EDNS0: the root name, type OPT, the UDP size as the class, extended
    rcode, version 0 and the DO bit as the TTL, and options."""
    r = _stream(bytes(opt)[:9], 32)
    options = b''
    for k in range(r[0] % 3):
        code = [10, 8, 12][r[1 + k] % 3]
        if code == 10:
            body = r[4:12]
        elif code == 8:
            body = b'\x00\x01' + bytes([24, 0]) + r[4:7]
        else:
            body = bytes(r[5] % 8)
        options += code.to_bytes(2, 'big') + len(body).to_bytes(2, 'big') + body
    version = 0
    if _find(opt, '<opt_edge>') is not None:
        # an option code no one has registered, and version 1
        options += (65001).to_bytes(2, 'big') + (3).to_bytes(2, 'big') + b'abc'
        version = 1
    msg.out += b'\x00' + (41).to_bytes(2, 'big') + (512 + int.from_bytes(r[2:4], 'big') % 3584).to_bytes(2, 'big')
    msg.out += bytes([0, version, 0x80 if r[6] % 2 else 0, 0]) + len(options).to_bytes(2, 'big') + options


def dns_file(draft):
    h = bytes(_find(draft, '<header>'))
    msg = Message(_find(draft, '<compress>') is not None)
    qs = [q for q in _kids(_find(draft, '<questions>')) if str(q.symbol) == '<question>']
    an = _kids(_find(draft, '<answers>'))
    ns = _kids(_find(draft, '<authority>'))
    ar = _kids(_find(draft, '<additional>'))
    opt = _find(draft, '<opt>')
    opcode = [0, 2, 4][h[2] % 3]
    flags = (0x8000 if h[3] % 2 else 0) | (opcode << 11) | (h[4] & 0x07) << 8 & 0x0700 | (h[5] & 0xb0) | (h[6] % 6)
    if _find(draft, '<z_bit>') is not None:
        flags |= 0x40
    msg.out += h[:2] + flags.to_bytes(2, 'big')
    for n in (len(qs), len(an), len(ns), len(ar) + (1 if opt is not None else 0)):
        msg.out += n.to_bytes(2, 'big')
    for q in qs:
        msg.name(labels_of(_find(q, '<name>')), True)
        qt = _find(q, '<q_type>')
        if qt is None:
            qt = _find(q, '<rr_type>')
        msg.out += TYPES[bytes(qt)].to_bytes(2, 'big') + CLASSES[bytes(_find(q, '<rr_class>'))].to_bytes(2, 'big')
    for k, section in enumerate((an, ns, ar)):
        for rr in section:
            record(msg, rr, bytes([k]))
    if opt is not None:
        opt_record(msg, opt)
    return bytes(msg.out)


<start> ::= <dns>
<dns> ::= <dns_file> := dns_file(<dns_draft>)
<dns_file> ::= rb'(?s).+'

# The draft: what dns_file() writes
<dns_draft> ::= <header> <questions> <answers> <authority> <additional> <opt>? <compress>?
# ID, opcode, QR, AA/TC/RD, RA/AD/CD, rcode
<header> ::= rb'[\x00-\xff]{7}'
# One question: a QUERY has no more than one (RFC 9619), and readers take one
<questions> ::= <question>
<question> ::= <name> <rr_type> <rr_class>
<answers> ::= <rr>{0,4}
<authority> ::= <rr>{0,2}
<additional> ::= <rr>{0,2}
<rr> ::= <name> <rr_type> <rr_class> <rdata_name> <rr_bytes>
<rr_type> ::= b'a' | b'aaaa' | b'ns' | b'cname' | b'ptr' | b'mx' | b'txt' | b'soa' | b'srv' | b'caa' | b'hinfo' \
            | b'sshfp' | b'tlsa' | b'ds' | b'dnskey' | b'nsec'
<rr_class> ::= b'IN' | b'IN' | b'CH' | b'HS'
# One to four labels: chosen ones, or a letter repeated
<name> ::= rb'[\x00-\xff]{1,4}'
<rdata_name> ::= rb'[\x00-\xff]{1,4}'
<rr_bytes> ::= rb'[\x00-\xff]{1,8}'
<opt> ::= b'O' rb'[\x00-\xff]{1,8}'
<compress> ::= b'C'
