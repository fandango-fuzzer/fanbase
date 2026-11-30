# PDF documents (ISO 32000): the header and a binary comment, the objects of
# the document, the cross-reference and the trailer. A document of 1 to 4
# pages: a catalog, a page tree, pages of a usual or any size (rotated or
# not), content streams of paths (every painting operator), text (the
# standard 14 fonts, Tj, TJ, ', ", positioning and text state), saved and
# restored graphics state, images and inline images, and marked content;
# resources (fonts, images of gray, RGB, CMYK or indexed colour, graphics
# states); link, text and square annotations; an outline; and the document
# information. Streams are written as they are, or with FlateDecode,
# ASCIIHexDecode or ASCII85Decode. The cross-reference is a table, a
# cross-reference stream (PDF 1.5), or one with object streams, and an
# incremental update may follow, with a new document information and a new
# annotation.
#
# Fandango draws the document as a draft (<pdf_draft>), and pdf_file() makes
# the file from it: it writes every object and stream, the /Length of each
# stream, the byte offset of each object, the cross-reference and the
# trailer, so that they agree with each other.
#
# pdf_file() also makes what only pdf-boundary draws: RunLength and LZW,
# two filters in a chain and the PNG predictor; free objects and generation
# numbers; hybrid files; several updates; nested page trees; contents in
# several streams and pages of none; strings, names and numbers as writers
# seldom write them; UTF-8 text in PDF 2.0; images of 1 to 16 bits, stencil
# and soft masks, decode arrays; Type3 fonts; highlight, circle, line, free
# text, ink and appearance-stream annotations; a form with a text field;
# page labels, named destinations, viewer preferences and an open action.
#
# TODO:
# * Encryption, linearization, embedded fonts, forms and tagged structure
#   are left out.

import base64
import hashlib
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
    """Every symbol called `name` under `node`, in file order."""
    if str(node.symbol) == name:
        return [node]
    found = []
    for c in _kids(node):
        found += _all(c, name)
    return found


def _stream(seed, n):
    """n bytes made from seed (SHA-256 in counter mode)."""
    out = b''
    while len(out) < n:
        out += hashlib.sha256(seed + len(out).to_bytes(4, 'little')).digest()
    return out[:n]


# The delimiters of dictionaries and hex strings, as bytes: Fandango reads
# a name in angle brackets in a spec's code as a symbol
LT = b'\x3c'
GT = b'\x3e'
D_OPEN = LT + LT
D_CLOSE = GT + GT


def num(x):
    """A PDF number: an integer, or a real with up to three decimals."""
    if float(x) == int(x):
        return str(int(x)).encode()
    return ('%.3f' % x).rstrip('0').encode()


def lit(s):
    """A literal string, with the characters that need it escaped."""
    out = bytearray(b'(')
    for c in s:
        if c in b'()\\':
            out += b'\\' + bytes([c])
        elif c == 10:
            out += b'\\n'
        elif c == 13:
            out += b'\\r'
        elif c < 32 or c > 126:
            out += ('\\%03o' % c).encode()
        else:
            out.append(c)
    return bytes(out) + b')'


def hexstr(s):
    return LT + s.hex().encode() + GT


def text_string(s, utf8=False):
    """A text string: PDFDocEncoding where it is ASCII, else UTF-16BE with its
    BOM (or, in PDF 2.0 if asked, UTF-8 with its BOM)."""
    if all(32 <= c < 127 for c in s):
        return lit(s)
    if utf8:
        return lit(b'\xef\xbb\xbf' + s.decode('latin-1').encode('utf-8'))
    return hexstr(b'\xfe\xff' + s.decode('latin-1').encode('utf-16-be'))


def name(s):
    """A name, with every byte outside the regular characters as #xx."""
    out = bytearray(b'/')
    for c in s:
        if c <= 32 or c >= 127 or c in b'#()<>[]{}/%':
            out += ('#%02X' % c).encode()
        else:
            out.append(c)
    return bytes(out)


def pdict(items):
    return D_OPEN + b' '.join(k + b' ' + v for k, v in items) + b' ' + D_CLOSE


def ref(n):
    return num(n) + b' 0 R'


def arr(items):
    return b'[' + b' '.join(items) + b']'


# --- filters

def run_length(data):
    out, i = bytearray(), 0
    while i < len(data):
        run = 1
        while i + run < len(data) and run < 128 and data[i + run] == data[i]:
            run += 1
        if run >= 2:
            out += bytes([257 - run, data[i]])
            i += run
            continue
        j = i + 1
        while j < len(data) and j - i < 128 and not (j + 1 < len(data) and data[j] == data[j + 1]):
            j += 1
        out += bytes([j - i - 1]) + data[i:j]
        i = j
    return bytes(out) + b'\x80'


def lzw(data):
    """LZWDecode with EarlyChange 1: codes of 9 to 12 bits, 256 clears, 257 ends."""
    table = {bytes([i]): i for i in range(256)}
    nxt, width = 258, 9
    codes = [(256, 9)]
    w = b''
    for c in data:
        wc = w + bytes([c])
        if wc in table:
            w = wc
            continue
        codes.append((table[w], width))
        table[wc] = nxt
        nxt += 1
        if nxt + 1 > (1 << width) and width < 12:
            width += 1
        if nxt >= 4094:
            codes.append((256, width))
            table = {bytes([i]): i for i in range(256)}
            nxt, width = 258, 9
        w = bytes([c])
    if w:
        codes.append((table[w], width))
        # the decoder adds one more entry on reading that code, which may
        # widen the end code
        nxt += 1
        if nxt + 1 > (1 << width) and width < 12:
            width += 1
    codes.append((257, width))
    acc, nbits, out = 0, 0, bytearray()
    for code, cw in codes:
        acc = (acc << cw) | code
        nbits += cw
        while nbits >= 8:
            nbits -= 8
            out.append((acc >> nbits) & 0xff)
        acc &= (1 << nbits) - 1
    if nbits:
        out.append((acc << (8 - nbits)) & 0xff)
    return bytes(out)


def png_up(data, columns):
    """The PNG Up predictor (12), for FlateDecode with /DecodeParms."""
    rows = [data[i:i + columns] for i in range(0, len(data), columns)]
    out, prev = b'', bytes(columns)
    for r in rows:
        r = r + bytes(columns - len(r))
        out += b'\x02' + bytes((r[i] - prev[i]) % 256 for i in range(columns))
        prev = r
    return out


# Each filter: its name, and how data is encoded for it
FILTERS = {
    b'flate': (b'/FlateDecode', zlib.compress),
    b'ahx': (b'/ASCIIHexDecode', lambda d: d.hex().encode() + GT),
    b'a85': (b'/ASCII85Decode', lambda d: base64.a85encode(d) + b'~' + GT),
    b'rl': (b'/RunLengthDecode', run_length),
    b'lzw': (b'/LZWDecode', lzw),
}


class Doc:
    """The objects of a document, numbered from 1: each one its bytes, or a
    stream (its dictionary entries and its data)."""

    def __init__(self, filters):
        self.objects = {}
        self.gens = {}
        self.filters = filters
        self.next = 1

    def reserve(self):
        n = self.next
        self.next += 1
        return n

    def put(self, n, body):
        self.objects[n] = ('obj', body)
        return n

    def add(self, body):
        return self.put(self.reserve(), body)

    def stream(self, items, data, n=None, filters=None):
        filters = self.filters if filters is None else filters
        for f in reversed(filters):
            data = FILTERS[f][1](data)
        if filters:
            names = [FILTERS[f][0] for f in filters]
            items = items + [(b'/Filter', names[0] if len(names) == 1 else arr(names))]
        n = self.reserve() if n is None else n
        self.objects[n] = ('stream', (items, data))
        return n

    def body(self, n):
        kind, value = self.objects[n]
        if kind == 'obj':
            return value
        items, data = value
        return pdict(items + [(b'/Length', num(len(data)))]) + b'\nstream\n' + data + b'\nendstream'


# --- page content

def _coords(rnd, k, w, h):
    return [num(rnd[2 * i] * w // 255) if i % 2 == 0 else num(rnd[2 * i + 1] * h // 255) for i in range(k)]


def _colour(rnd):
    pick = rnd[0] % 6
    v = [num(rnd[1 + i] / 255.0) for i in range(4)]
    return [v[0] + b' g', v[0] + b' G', b' '.join(v[:3]) + b' rg', b' '.join(v[:3]) + b' RG',
            b' '.join(v) + b' k', b' '.join(v) + b' K'][pick]


_PAINT = [b'S', b's', b'f', b'F', b'f*', b'B', b'B*', b'b', b'b*', b'n']


def content_block(kind, seed, w, h, text):
    rnd = _stream(seed + kind, 64)
    if kind == b'p':
        ops = [_colour(rnd), num(rnd[5] % 8) + b' w']
        for k in range(1 + rnd[6] % 4):
            r = _stream(seed + bytes([k]), 16)
            shape = r[0] % 4
            c = _coords(r[1:], 6, w, h)
            if shape == 0:
                ops.append(b' '.join(c[:2]) + b' ' + num(1 + r[9] * w // 512) + b' ' + num(1 + r[10] * h // 512) + b' re')
            elif shape == 1:
                ops.append(b' '.join(c[:2]) + b' m ' + b' '.join(c[2:4]) + b' l')
            elif shape == 2:
                ops.append(b' '.join(c[:2]) + b' m ' + b' '.join(c) + b' c h')
            else:
                ops.append(b' '.join(c[:2]) + b' m ' + b' '.join(c[2:6]) + b' v ' + b' '.join(c[2:6]) + b' y')
        ops.append(_PAINT[rnd[7] % len(_PAINT)])
        return b'\n'.join(ops)
    if kind == b't':
        x, y = _coords(rnd, 2, w, h)
        size = num(4 + rnd[8] % 40)
        ops = [b'BT', b'/F1 ' + size + b' Tf', x + b' ' + y + b' Td', num(rnd[9] % 3) + b' Tr',
               num(rnd[10] % 5) + b' Tc', num(rnd[11] % 5) + b' Tw', num(80 + rnd[12] % 60) + b' Tz', size + b' TL']
        words = [text[i:i + 12] for i in range(0, max(1, len(text)), 12)] or [b'']
        for k, word in enumerate(words[:4]):
            op = rnd[13 + k] % 4
            if op == 0:
                ops.append(lit(word) + b' Tj')
            elif op == 1:
                ops.append(arr([lit(word[:4]), num(-(rnd[20] % 400)), lit(word[4:])]) + b' TJ')
            elif op == 2:
                ops.append(b'T* ' + lit(word) + b" '")
            else:
                ops.append(num(rnd[21] % 3) + b' ' + num(rnd[22] % 3) + b' ' + lit(word) + b' "')
        ops.append(b'ET')
        return b'\n'.join(ops)
    if kind == b'q':
        c = _coords(rnd, 2, w, h)
        inner = content_block(b'p', seed + b'q', w, h, text)
        return b'\n'.join([b'q', b'1 0 0 1 ' + c[0] + b' ' + c[1] + b' cm', num(rnd[8] % 3) + b' J ' + num(rnd[9] % 3) + b' j',
                           arr([num(1 + rnd[10] % 5), num(1 + rnd[11] % 5)]) + b' 0 d', b'/GS1 gs', inner, b'Q'])
    if kind == b'i':
        x, y = _coords(rnd, 2, w, h)
        return b'q ' + num(10 + rnd[8] % 200) + b' 0 0 ' + num(10 + rnd[9] % 200) + b' ' + x + b' ' + y + b' cm /Im1 Do Q'
    if kind == b'n':
        iw, ih = 1 + rnd[8] % 8, 1 + rnd[9] % 8
        data = _stream(seed + b'inline', iw * ih * 3)
        return (b'q ' + num(iw * 4) + b' 0 0 ' + num(ih * 4) + b' 10 10 cm\nBI /W ' + num(iw) + b' /H ' + num(ih) +
                b' /CS /RGB /BPC 8 /F /AHx\nID ' + data.hex().encode() + GT + b'\nEI\nQ')
    if kind == b'x':
        # numbers as a writer seldom writes them: a leading point, a trailing
        # point, a plus sign, leading zeros
        return b'q .5 0 0 -.5 +30 0040. cm\n0 0 m 10. .25 l -.0 +007 l S\nQ'
    # marked content around text
    inner = content_block(b't', seed + b'm', w, h, text)
    if rnd[8] % 2:
        return b'/Span BMC\n' + inner + b'\nEMC'
    return b'/P ' + pdict([(b'/MCID', num(rnd[9] % 10))]) + b' BDC\n' + inner + b'\nEMC'


_FONTS = [b'Helvetica', b'Helvetica-Bold', b'Times-Roman', b'Times-Italic', b'Courier', b'Courier-BoldOblique',
          b'Symbol', b'ZapfDingbats']

_MEDIA = {b'L': (612, 792), b'A': (595, 842), b'S': (100, 100)}


def _pack(values, bpc):
    """Values already in range, bpc bits each, packed in a row padded to a byte."""
    if bpc == 8:
        return bytes(values)
    if bpc == 16:
        return b''.join(v.to_bytes(2, 'big') for v in values)
    out, acc, nbits = bytearray(), 0, 0
    for v in values:
        acc = (acc << bpc) | v
        nbits += bpc
        while nbits >= 8:
            nbits -= 8
            out.append((acc >> nbits) & 0xff)
            acc &= (1 << nbits) - 1
    if nbits:
        out.append((acc << (8 - nbits)) & 0xff)
    return bytes(out)


def _scale(v, bpc):
    """An 8-bit sample as a sample of bpc bits."""
    if bpc == 16:
        return v * 257
    return v >> (8 - bpc)


def image_object(doc, space, seed, bpc=8, extras=()):
    """An image XObject: gray, RGB, CMYK or indexed, of 1 to 16 bits a
    component, or a stencil mask; with a soft mask, a decode array,
    interpolation, or the PNG predictor where it is asked for."""
    rnd = _stream(seed + b'img', 8)
    iw, ih = 1 + rnd[0] % 32, 1 + rnd[1] % 32
    items = [(b'/Type', b'/XObject'), (b'/Subtype', b'/Image'), (b'/Width', num(iw)), (b'/Height', num(ih))]
    pix = _stream(seed + b'pix', iw * ih * 4)
    if b'mask' in extras:
        rows = b''.join(_pack([pix[y * iw + x] & 1 for x in range(iw)], 1) for y in range(ih))
        items += [(b'/ImageMask', b'true'), (b'/BitsPerComponent', b'1')]
        if b'decode' in extras:
            items.append((b'/Decode', b'[1 0]'))
        return doc.stream(items, rows)
    if space == b'I':
        bpc = min(bpc, 8)
        n = min(1 + rnd[2] % 16, 1 << bpc)
        cs = arr([b'/Indexed', b'/DeviceRGB', num(n - 1), hexstr(_stream(seed + b'pal', 3 * n))])
        comps = 1
        rows = b''.join(_pack([pix[y * iw + x] % n for x in range(iw)], bpc) for y in range(ih))
        decode = arr([num((1 << bpc) - 1), b'0'])
    else:
        comps = {b'G': 1, b'R': 3, b'C': 4}[space]
        cs = {b'G': b'/DeviceGray', b'R': b'/DeviceRGB', b'C': b'/DeviceCMYK'}[space]
        row = iw * comps
        rows = b''.join(_pack([_scale(v, bpc) for v in pix[y * row:(y + 1) * row]], bpc) for y in range(ih))
        decode = arr([b'1', b'0'] * comps)
    items += [(b'/ColorSpace', cs), (b'/BitsPerComponent', num(bpc))]
    if b'decode' in extras:
        items.append((b'/Decode', decode))
    if b'interp' in extras:
        items.append((b'/Interpolate', b'true'))
    if b'smask' in extras:
        smask = doc.stream([(b'/Type', b'/XObject'), (b'/Subtype', b'/Image'), (b'/Width', num(iw)), (b'/Height', num(ih)),
                            (b'/ColorSpace', b'/DeviceGray'), (b'/BitsPerComponent', b'8')], _stream(seed + b'smask', iw * ih))
        items.append((b'/SMask', ref(smask)))
    if b'pred' in extras and doc.filters == [b'flate']:
        items.append((b'/DecodeParms', pdict([(b'/Predictor', b'12'), (b'/Colors', num(comps)), (b'/BitsPerComponent', num(bpc)),
                                              (b'/Columns', num(iw))])))
        return doc.stream(items, png_up(rows, len(rows) // ih))
    return doc.stream(items, rows)


def form_xobject(doc, w, h, content):
    return doc.stream([(b'/Type', b'/XObject'), (b'/Subtype', b'/Form'), (b'/BBox', arr([b'0', b'0', num(w), num(h)]))], content)


def annotation(doc, a, page_ref, w, h):
    kind = bytes(a)[:1]
    r = _stream(bytes(a), 16)
    x0, y0 = r[0] * w // 512, r[1] * h // 512
    x1, y1 = x0 + 10 + r[2] % 100, y0 + 10 + r[3] % 100
    rect = arr([num(x0), num(y0), num(x1), num(y1)])
    colour = arr([num(r[4] / 255.0), num(r[5] / 255.0), num(r[6] / 255.0)])
    items = [(b'/Type', b'/Annot'), (b'/Rect', rect), (b'/P', ref(page_ref))]
    word = _find(a, '<word>')
    word = bytes(word) if word is not None else b'note'
    if kind == b'L':
        items += [(b'/Subtype', b'/Link'), (b'/Border', b'[0 0 0]'),
                  (b'/A', pdict([(b'/S', b'/URI'), (b'/URI', lit(b'https://example.org/' + word))]))]
    elif kind == b'T':
        items += [(b'/Subtype', b'/Text'), (b'/Contents', text_string(word)), (b'/Open', b'false')]
    elif kind == b'H':
        quad = [num(x0), num(y1), num(x1), num(y1), num(x0), num(y0), num(x1), num(y0)]
        items += [(b'/Subtype', b'/Highlight'), (b'/QuadPoints', arr(quad)), (b'/C', b'[1 1 0]')]
    elif kind == b'C':
        items += [(b'/Subtype', b'/Circle'), (b'/C', colour), (b'/IC', b'[0 0 1]')]
    elif kind == b'N':
        items += [(b'/Subtype', b'/Line'), (b'/L', arr([num(x0), num(y0), num(x1), num(y1)])), (b'/LE', b'[/OpenArrow /None]'), (b'/C', colour)]
    elif kind == b'F':
        items += [(b'/Subtype', b'/FreeText'), (b'/DA', lit(b'/Helv 12 Tf 0 g')), (b'/Contents', text_string(word))]
    elif kind == b'K':
        items += [(b'/Subtype', b'/Ink'), (b'/InkList', arr([arr([num(x0), num(y0), num((x0 + x1) // 2), num(y1), num(x1), num(y0)])])), (b'/C', colour)]
    elif kind == b'A':
        ap = form_xobject(doc, x1 - x0, y1 - y0, b'0 0 1 rg 0 0 ' + num(x1 - x0) + b' ' + num(y1 - y0) + b' re f')
        items += [(b'/Subtype', b'/Square'), (b'/C', colour), (b'/AP', pdict([(b'/N', ref(ap))]))]
    else:
        items += [(b'/Subtype', b'/Square'), (b'/C', colour)]
    return doc.add(pdict(items))


def type3_font(doc):
    """A Type3 font of two glyphs, a and b, each drawn by a content stream."""
    a = doc.stream([], b'1000 0 0 0 750 750 d1\n0 0 750 750 re f')
    b = doc.stream([], b'1000 0 d0\n0 0 m 375 750 l 750 0 l f')
    return doc.add(pdict([(b'/Type', b'/Font'), (b'/Subtype', b'/Type3'), (b'/FontBBox', b'[0 0 750 750]'),
                          (b'/FontMatrix', b'[0.001 0 0 0.001 0 0]'), (b'/CharProcs', pdict([(b'/a', ref(a)), (b'/b', ref(b))])),
                          (b'/Encoding', pdict([(b'/Type', b'/Encoding'), (b'/Differences', b'[97 /a /b]')])),
                          (b'/FirstChar', b'97'), (b'/LastChar', b'98'), (b'/Widths', b'[1000 1000]'), (b'/Resources', pdict([]))]))


# --- the file

def _date(d):
    return b'D:' + ('%04d%02d%02d%02d%02d%02dZ' % (1990 + d[0] % 40, 1 + d[1] % 12, 1 + d[2] % 28, d[3] % 24, d[4] % 60, d[5] % 60)).encode()


# Strings and names written as a writer seldom writes them: balanced
# parentheses unescaped, octal escapes of one to three digits, a line
# continuation, a raw CR LF, a hex string of an odd count of digits with
# white space in it, a name with #xx escapes
ODD_STRINGS = [(b'/Note#20One', b'(a (balanced (pair)) of parentheses)'), (b'/Octal', b'(\\0\\53\\101\\1234)'),
               (b'/Continued', b'(one line \\\ncontinued)'), (b'/RawEOL', b'(two\r\nlines)'),
               (b'/OddHex', LT + b'4A 6F 6 ' + GT), (b'/Empty', b'()')]


def build_doc(draft, doc, utf8=False):
    """The objects of the document; returns the catalog, the information and the pages."""
    catalog = doc.reserve()
    pages_root = doc.reserve()
    gs = doc.add(pdict([(b'/Type', b'/ExtGState'), (b'/CA', b'0.5'), (b'/ca', b'0.75'), (b'/LW', b'2')]))
    kids, boxes = [], []
    for p in _all(draft, '<page>'):
        page = doc.reserve()
        media = bytes(_find(p, '<media>'))
        if media[:1] in _MEDIA:
            w, h = _MEDIA[media[:1]]
        else:
            w, h = 10 + int.from_bytes(media[1:3], 'big') % 2000, 10 + int.from_bytes(media[3:5], 'big') % 2000
        seed = bytes(_find(p, '<seed>'))
        text = bytes(_find(p, '<words>'))
        blocks = [bytes(b) for b in _all(p, '<block>')]
        if _find(p, '<type3>') is not None:
            f1 = type3_font(doc)
        else:
            font = bytes(_find(p, '<font>'))[0] % len(_FONTS)
            f1 = doc.add(pdict([(b'/Type', b'/Font'), (b'/Subtype', b'/Type1'), (b'/BaseFont', b'/' + _FONTS[font])] +
                               ([] if font >= 6 else [(b'/Encoding', b'/WinAnsiEncoding')])))
        res = [(b'/Font', pdict([(b'/F1', ref(f1))])), (b'/ExtGState', pdict([(b'/GS1', ref(gs))]))]
        img = _find(p, '<image>')
        if b'i' in blocks or img is not None:
            space, bpc, extras = b'R', 8, []
            if img is not None:
                space = bytes(_find(img, '<colour_space>'))
                b = _find(img, '<bpc>')
                bpc = int(bytes(b)) if b is not None else 8
                extras = [bytes(e) for e in _all(img, '<img_extra>')]
            res.append((b'/XObject', pdict([(b'/Im1', ref(image_object(doc, space, seed, bpc, extras)))])))
        items = [(b'/Type', b'/Page'), (b'/Parent', ref(pages_root)), (b'/MediaBox', arr([b'0', b'0', num(w), num(h)])),
                 (b'/Resources', pdict(res))]
        if _find(p, '<empty_page>') is None:
            parts = [content_block(b, seed + bytes([k]), w, h, text) for k, b in enumerate(blocks)]
            if _find(p, '<split>') is not None and len(parts) > 1:
                cut = (len(parts) + 1) // 2
                streams = [doc.stream([], b'\n'.join(parts[:cut])), doc.stream([], b'\n'.join(parts[cut:]))]
                items.append((b'/Contents', arr([ref(s) for s in streams])))
            else:
                items.append((b'/Contents', ref(doc.stream([], b'\n'.join(parts)))))
        rot = _find(p, '<rotate>')
        if rot is not None:
            items.append((b'/Rotate', bytes(rot)))
        annots = [annotation(doc, a, page, w, h) for a in _all(p, '<annot>')]
        if annots:
            items.append((b'/Annots', arr([ref(a) for a in annots])))
        doc.put(page, pdict(items))
        kids.append(page)
        boxes.append((w, h))
    if _find(draft, '<nested>') is not None:
        # two levels: the pages under one or two nodes, which give the media
        # box of their first page to every page of theirs that has the same
        half = (len(kids) + 1) // 2
        groups = [g for g in (kids[:half], kids[half:]) if g]
        nodes = []
        for g in groups:
            node = doc.reserve()
            box = boxes[kids.index(g[0])]
            for k in g:
                body = doc.objects[k][1].replace(ref(pages_root), ref(node), 1)
                if boxes[kids.index(k)] == box:
                    body = body.replace(b'/MediaBox ' + arr([b'0', b'0', num(box[0]), num(box[1])]) + b' ', b'', 1)
                doc.put(k, body)
            doc.put(node, pdict([(b'/Type', b'/Pages'), (b'/Parent', ref(pages_root)), (b'/Kids', arr([ref(k) for k in g])),
                                 (b'/Count', num(len(g))), (b'/MediaBox', arr([b'0', b'0', num(box[0]), num(box[1])]))]))
            nodes.append(node)
        doc.put(pages_root, pdict([(b'/Type', b'/Pages'), (b'/Kids', arr([ref(n) for n in nodes])), (b'/Count', num(len(kids)))]))
    else:
        doc.put(pages_root, pdict([(b'/Type', b'/Pages'), (b'/Kids', arr([ref(k) for k in kids])), (b'/Count', num(len(kids)))]))
    cat = [(b'/Type', b'/Catalog'), (b'/Pages', ref(pages_root))]
    outline = _find(draft, '<outline>')
    if outline is not None:
        titles = [bytes(t) for t in _all(outline, '<word>')]
        root = doc.reserve()
        items = [doc.reserve() for _ in titles]
        for k in range(len(items)):
            n, t = items[k], titles[k]
            it = [(b'/Title', text_string(t)), (b'/Parent', ref(root)), (b'/Dest', arr([ref(kids[k % len(kids)]), b'/Fit']))]
            if k > 0:
                it.append((b'/Prev', ref(items[k - 1])))
            if k + 1 < len(items):
                it.append((b'/Next', ref(items[k + 1])))
            doc.put(n, pdict(it))
        doc.put(root, pdict([(b'/Type', b'/Outlines'), (b'/First', ref(items[0])), (b'/Last', ref(items[-1])), (b'/Count', num(len(items)))]))
        cat.append((b'/Outlines', ref(root)))
    extras = []
    for e in _all(draft, '<cat_extra>'):
        if bytes(e) not in extras:
            extras.append(bytes(e))
    # each at most once: a key twice in a dictionary is an error
    for e in extras:
        if e == b'labels':
            cat.append((b'/PageLabels', pdict([(b'/Nums', arr([b'0', pdict([(b'/S', b'/r')]), b'1', pdict([(b'/S', b'/D'), (b'/St', b'5'), (b'/P', b'(A-)')])]))])))
        elif e == b'mode':
            cat += [(b'/PageMode', b'/UseOutlines'), (b'/PageLayout', b'/TwoColumnLeft')]
        elif e == b'prefs':
            cat.append((b'/ViewerPreferences', pdict([(b'/HideToolbar', b'true'), (b'/DisplayDocTitle', b'true'), (b'/Direction', b'/R2L')])))
        elif e == b'names':
            cat.append((b'/Names', pdict([(b'/Dests', pdict([(b'/Names', arr([b'(first)', arr([ref(kids[0]), b'/Fit'])]))]))])))
        elif e == b'open':
            cat.append((b'/OpenAction', arr([ref(kids[-1]), b'/XYZ', b'null', b'null', b'0'])))
    form = _find(draft, '<form>')
    if form is not None:
        helv = doc.add(pdict([(b'/Type', b'/Font'), (b'/Subtype', b'/Type1'), (b'/BaseFont', b'/Helvetica')]))
        widget = doc.add(pdict([(b'/Type', b'/Annot'), (b'/Subtype', b'/Widget'), (b'/FT', b'/Tx'), (b'/T', b'(field1)'),
                                (b'/V', text_string(bytes(_find(form, '<word>')))), (b'/Rect', b'[50 50 250 80]'), (b'/F', b'4'),
                                (b'/P', ref(kids[0])), (b'/DA', b'(/Helv 12 Tf 0 g)')]))
        body = doc.objects[kids[0]][1]
        if b'/Annots [' in body:
            body = body.replace(b'/Annots [', b'/Annots [' + ref(widget) + b' ', 1)
        else:
            body = body[:-len(D_CLOSE)].rstrip() + b' /Annots [' + ref(widget) + b'] ' + D_CLOSE
        doc.put(kids[0], body)
        cat.append((b'/AcroForm', pdict([(b'/Fields', arr([ref(widget)])), (b'/DA', b'(/Helv 0 Tf 0 g)'),
                                         (b'/DR', pdict([(b'/Font', pdict([(b'/Helv', ref(helv))]))]))])))
    doc.put(catalog, pdict(cat))
    info = None
    inf = _find(draft, '<info>')
    if inf is not None:
        words = [bytes(t) for t in _all(inf, '<word>')]
        d = bytes(_find(inf, '<when>'))
        items = [(b'/Title', text_string(words[0], utf8)), (b'/Author', text_string(words[1], utf8)),
                 (b'/Producer', lit(b'Fandango')), (b'/CreationDate', lit(_date(d)))]
        if _find(draft, '<odd_strings>') is not None:
            items += ODD_STRINGS
        info = doc.add(pdict(items))
    return catalog, info, kids


# Line ends of cross-reference entries: space and LF, or CR and LF
def write_objects(doc, numbers, out, offsets, comments=False):
    for n in numbers:
        offsets[n] = len(out)
        out += num(n) + b' ' + num(doc.gens.get(n, 0)) + b' obj\n' + doc.body(n) + b'\nendobj\n'
        if comments:
            out += b'% after object ' + num(n) + b'\n'
    return out


def xref_table(entries, eol=b' \n'):
    """A classic cross-reference: subsections of consecutive numbers."""
    out = b'xref\n'
    nums = sorted(entries)
    i = 0
    while i < len(nums):
        j = i
        while j + 1 < len(nums) and nums[j + 1] == nums[j] + 1:
            j += 1
        out += num(nums[i]) + b' ' + num(j - i + 1) + b'\n'
        for n in nums[i:j + 1]:
            off, gen, kind = entries[n]
            out += ('%010d %05d %s' % (off, gen, kind)).encode() + eol
        i = j + 1
    return out


def xref_stream(doc, entries, trailer, at, widths):
    """A cross-reference stream: its own entry too, at `at`."""
    n = doc.reserve()
    entries[n] = (at, 0, 'n')
    nums = sorted(entries)
    index, i = [], 0
    while i < len(nums):
        j = i
        while j + 1 < len(nums) and nums[j + 1] == nums[j] + 1:
            j += 1
        index += [num(nums[i]), num(j - i + 1)]
        i = j + 1
    data = b''
    for k in nums:
        off, gen, kind = entries[k]
        t = {'f': 0, 'n': 1, 'o': 2}[kind]
        data += t.to_bytes(widths[0], 'big') + off.to_bytes(widths[1], 'big') + gen.to_bytes(widths[2], 'big')
    items = [(b'/Type', b'/XRef'), (b'/Size', num(max(nums) + 1)), (b'/W', arr([num(x) for x in widths])), (b'/Index', arr(index))] + trailer
    doc.stream(items, data, n=n, filters=[b'flate'])
    return n


def object_stream(doc, numbers):
    """The objects `numbers` (not streams) in one object stream; returns it."""
    heads, body = [], b''
    for n in numbers:
        heads.append(num(n) + b' ' + num(len(body)))
        body += doc.objects[n][1] + b'\n'
    head = b' '.join(heads) + b'\n'
    return doc.stream([(b'/Type', b'/ObjStm'), (b'/N', num(len(numbers))), (b'/First', num(len(head)))], head + body,
                      filters=[b'flate'])


def pdf_file(draft):
    version = bytes(_find(draft, '<version>'))
    filters = [bytes(f) for f in _all(draft, '<filter>')]
    doc = Doc(filters)
    utf8 = version == b'2.0' and _find(draft, '<utf8>') is not None
    catalog, info, kids = build_doc(draft, doc, utf8)
    xk = bytes(_find(draft, '<xref_kind>'))
    if xk != b't' and version < b'1.5':
        version = b'1.5'
    eol = b'\r\n' if _find(draft, '<crlf>') is not None else b' \n'
    comments = _find(draft, '<comments>') is not None
    wd = _find(draft, '<widths>')
    widths = {b'132': [1, 3, 2], b'182': [1, 8, 2]}.get(bytes(wd), [1, 4, 2]) if wd is not None else [1, 4, 2]
    seed = bytes(_find(draft, '<doc_id>'))
    ident = arr([hexstr(_stream(seed, 16)), hexstr(_stream(seed + b'2', 16))])
    # the information with a generation number above 0
    gen = _find(draft, '<gen>')
    if gen is not None and info is not None:
        doc.gens[info] = 1 + bytes(gen)[0] % 5
    info_ref = (num(info) + b' ' + num(doc.gens.get(info, 0)) + b' R') if info is not None else None
    # object numbers that are free: never written, and chained in the cross-reference
    free = [doc.reserve() for _ in range(bytes(_find(draft, '<free>'))[0] % 3 + 1)] if _find(draft, '<free>') is not None else []
    out = b'%PDF-' + version + b'\n%\xe2\xe3\xcf\xd3\n'
    if comments:
        out += b'% made from a draft\n'
    offsets = {}
    trailer = [(b'/Root', ref(catalog)), (b'/ID', ident)] + ([(b'/Info', info_ref)] if info is not None else [])
    entries = {0: (free[0] if free else 0, 65535, 'f')}
    for k, f in enumerate(free):
        entries[f] = (free[k + 1] if k + 1 < len(free) else 0, 1, 'f')
    if xk in (b'o', b'h'):
        # the objects that are not streams go into an object stream: all of
        # them but the information, or, in a hybrid file, the fonts, graphics
        # states, annotations and outline items only (the table, which
        # readers of PDF 1.4 read, holds the others)
        candidates = [n for n in sorted(doc.objects) if doc.objects[n][0] == 'obj' and n != info]
        if xk == b'h':
            keep = set([catalog] + kids) | set(n for n in candidates if b'/Type /Pages' in doc.objects[n][1])
            candidates = [n for n in candidates if n not in keep]
        objstm = object_stream(doc, candidates)
        rest = [n for n in sorted(doc.objects) if n not in candidates and n not in free]
        out = write_objects(doc, rest, out, offsets, comments)
        for n in rest:
            entries[n] = (offsets[n], doc.gens.get(n, 0), 'n')
        compressed = {}
        for k, n in enumerate(candidates):
            compressed[n] = (objstm, k, 'o')
        if xk == b'o':
            entries.update(compressed)
    else:
        written = [n for n in sorted(doc.objects) if n not in free]
        out = write_objects(doc, written, out, offsets, comments)
        for n in written:
            entries[n] = (offsets[n], doc.gens.get(n, 0), 'n')
    if xk == b'h':
        # the stream of the compressed objects, then the table
        stm_at = len(out)
        stm = xref_stream(doc, dict(compressed), [], stm_at, widths)
        out = write_objects(doc, [stm], out, offsets, comments)
        entries[stm] = (stm_at, 0, 'n')
        at = len(out)
        out += xref_table(entries, eol) + b'trailer\n' + pdict([(b'/Size', num(doc.next))] + trailer + [(b'/XRefStm', num(stm_at))]) + b'\n'
    elif xk == b't':
        at = len(out)
        out += xref_table(entries, eol) + b'trailer\n' + pdict([(b'/Size', num(doc.next))] + trailer) + b'\n'
    else:
        at = len(out)
        n = xref_stream(doc, entries, trailer, at, widths)
        out = write_objects(doc, [n], out, offsets, comments)
    out += b'startxref\n' + num(at) + b'\n%%EOF\n'

    # incremental updates: each one new document information, and a note
    # on a page of its own
    for u, update in enumerate(_all(draft, '<update>')):
        prev = at
        changed = {}
        words = [bytes(t) for t in _all(update, '<word>')]
        if info is None:
            info = doc.reserve()
            info_ref = ref(info)
        doc.put(info, pdict([(b'/Title', text_string(words[0], utf8)), (b'/ModDate', lit(_date(bytes(_find(update, '<when>')))))]))
        page = kids[u % len(kids)]
        note = doc.add(pdict([(b'/Type', b'/Annot'), (b'/Subtype', b'/Text'), (b'/Rect', b'[10 10 30 30]'),
                              (b'/Contents', text_string(words[-1], utf8)), (b'/P', ref(page))]))
        body = doc.objects[page][1]
        if b'/Annots [' in body:
            body = body.replace(b'/Annots [', b'/Annots [' + ref(note) + b' ', 1)
        else:
            body = body[:-len(D_CLOSE)].rstrip() + b' /Annots [' + ref(note) + b'] ' + D_CLOSE
        doc.put(page, body)
        out = write_objects(doc, [info, note, page], out, changed, comments)
        entries = {n: (changed[n], doc.gens.get(n, 0), 'n') for n in changed}
        trailer = [(b'/Root', ref(catalog)), (b'/ID', ident), (b'/Info', info_ref), (b'/Prev', num(prev))]
        at = len(out)
        if xk in (b't', b'h'):
            out += xref_table(entries, eol) + b'trailer\n' + pdict([(b'/Size', num(doc.next))] + trailer) + b'\n'
        else:
            n = xref_stream(doc, entries, trailer, at, widths)
            out = write_objects(doc, [n], out, changed, comments)
        out += b'startxref\n' + num(at) + b'\n%%EOF\n'
    return out


<start> ::= <pdf>
<pdf> ::= <pdf_file> := pdf_file(<pdf_draft>)
<pdf_file> ::= rb'(?s).+'

# The draft: what pdf_file() makes the file from
<pdf_draft> ::= <version> <info>? <pages> <outline>? <filters> <xref_kind> <doc_id> <update>?
<version> ::= b'1.3' | b'1.4' | b'1.5' | b'1.6' | b'1.7' | b'2.0'
<info> ::= b'I' <word> <word> <when>
<when> ::= rb'[\x00-\xff]{6}'
<pages> ::= <page> | <page> <page> | <page> <page> <page> | <page> <page> <page> <page>
# Letter, A4, small, or any width and height
<page> ::= <media> <rotate>? <blocks> <font> <image>? <annots> <seed> <words>
<media> ::= b'L' | b'A' | b'S' | b'W' rb'[\x00-\xff]{4}'
<rotate> ::= b'0' | b'90' | b'180' | b'270'
# Paths, text, saved state, images, inline images, marked content
<blocks> ::= <block>{1,6}
<block> ::= b'p' | b't' | b'q' | b'i' | b'n' | b'm'
<font> ::= rb'[\x00-\xff]'
# Gray, RGB, CMYK, indexed
<image> ::= b'X' <colour_space>
<colour_space> ::= b'G' | b'R' | b'C' | b'I'
<annots> ::= <annot>{0,2}
# Link, text, square
<annot> ::= b'L' <word> | b'T' <word> | b'S'
<seed> ::= rb'[\x00-\xff]{1,8}'
# Text of any byte: escaped in strings, and UTF-16 where it is not ASCII
<words> ::= rb'[\x20-\x7e]{0,48}' | rb'[\x00-\xff]{0,24}'
<word> ::= rb'[\x20-\x7e]{1,24}' | rb'[\xa0-\xff]{1,12}'
<outline> ::= b'O' <word>{1,3}
# How streams are encoded: as they are, or with one filter
<filters> ::= b'-' | <filter>
<filter> ::= b'flate' | b'ahx' | b'a85'
# Table, stream, or stream with object streams
<xref_kind> ::= b't' | b's' | b'o'
<doc_id> ::= rb'[\x00-\xff]{4}'
<update> ::= b'U' <word> <word> <when>
