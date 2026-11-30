# NIfTI-1 single-file images (.nii): the 348-byte header (dimensions,
# data type and bits per voxel, voxel sizes and qfac, the offset of the
# data, scaling, qform and sform codes with a quaternion, offsets and the
# rows of an affine, units of space and time, intent and its parameters,
# slice information, calibration, a description and auxiliary file name,
# the magic "n+1"), the four-byte extender with no extension or one to
# three (padded to multiples of 16: comments and ignored codes), and the
# voxels. Images of 1 to 4 dimensions and up to 4,096 voxels, of unsigned
# and signed integers of 8 to 64 bits, floats of 32 and 64 bits, RGB and
# RGBA; little-endian.
#
# Fandango draws the image as a draft (<nii_draft>), and nii_file() writes
# it: the bits per voxel are those of the data type, the offset of the
# data is past the header and the extensions, the quaternion is a unit one
# with b, c and d as the header holds them, and the voxels are as many as
# the dimensions say.
#
# nii_file() also makes what only nii-boundary draws: big-endian files,
# NIfTI-2, 5 to 7 dimensions, complex and 128-bit types, NaN and infinite
# voxels and scaling, other extension codes, and data past a padded offset
# (where there is no extension).
#
# TODO:
# * Pairs of .hdr and .img files, and the ANALYZE 7.5 header, are left
#   out: a spec makes one file.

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


# Data types: code, bits per voxel, how one voxel is packed ('rgb' and
# 'rgba' are bytes, 'c' a pair of floats)
DTYPES = {b'u8': (2, 8, 'B'), b'i16': (4, 16, 'h'), b'i32': (8, 32, 'i'), b'f32': (16, 32, 'f'), b'f64': (64, 64, 'd'),
          b'i8': (256, 8, 'b'), b'u16': (512, 16, 'H'), b'u32': (768, 32, 'I'), b'i64': (1024, 64, 'q'),
          b'u64': (1280, 64, 'Q'), b'rgb': (128, 24, 'rgb'), b'rgba': (2304, 32, 'rgba'),
          b'c64': (32, 64, 'c64'), b'c128': (1792, 128, 'c128')}

_LIMITS = {'B': (0, 255), 'b': (-128, 127), 'h': (-32768, 32767), 'H': (0, 65535), 'i': (-2 ** 31, 2 ** 31 - 1),
           'I': (0, 2 ** 32 - 1), 'q': (-2 ** 63, 2 ** 63 - 1), 'Q': (0, 2 ** 64 - 1)}


def voxels(fmt, n, rnd, odd, end):
    """n voxels of format fmt; with `odd`, floats may be NaN or infinite."""
    out = b''
    for i in range(n):
        r = rnd[8 * i:8 * i + 8]
        x = int.from_bytes(r, 'big')
        if fmt in _LIMITS:
            lo, hi = _LIMITS[fmt]
            out += struct.pack(end + fmt, lo + x % (hi - lo + 1))
        elif fmt in ('f', 'd'):
            v = (x % 2000001 - 1000000) / 997.0
            if odd and r[0] < 40:
                v = [float('nan'), float('inf'), float('-inf'), -0.0][r[1] % 4]
            out += struct.pack(end + fmt, v)
        elif fmt == 'rgb':
            out += r[:3]
        elif fmt == 'rgba':
            out += r[:4]
        else:
            f = 'f' if fmt == 'c64' else 'd'
            out += struct.pack(end + f + f, (x % 1000) / 7.0, (x % 777) / -3.0)
    return out


def quaternion(r):
    """b, c, d of a unit quaternion whose a (left out of the header) is not negative."""
    q = [(r[i] - 127.5) / 127.5 for i in range(4)]
    norm = math.sqrt(sum(v * v for v in q)) or 1.0
    q = [v / norm for v in q]
    if q[0] < 0:
        q = [-v for v in q]
    return q[1], q[2], q[3]


def _text(node, size):
    t = bytes(node) if node is not None else b''
    return (t + bytes(size))[:size]


def nii_file(draft):
    nifti2 = _find(draft, '<nifti2>') is not None
    end = '>' if _find(draft, '<big>') is not None else '<'
    r = _stream(bytes(_find(draft, '<seed>')), 512)
    ndim = int(bytes(_find(draft, '<ndim>')))
    dims = [1 + r[i] % 16 for i in range(ndim)]
    while math.prod(dims) > 4096:
        dims[dims.index(max(dims))] //= 2
    code, bitpix, fmt = DTYPES[bytes(_find(draft, '<dtype>'))]
    odd = _find(draft, '<odd_values>') is not None
    pixdim = [-1.0 if r[20] % 2 else 1.0] + [0.5 + r[21 + i] % 8 / 2.0 for i in range(7)]
    qb, qc, qd = quaternion(r[40:44])
    qform, sform = r[44] % 5, r[45] % 5
    srow = [[(r[50 + 4 * k + j] - 128) / 16.0 for j in range(4)] for k in range(3)]
    slope = (0.0, 1.0, 2.5, 0.001)[r[60] % 4]
    inter = (r[61] - 128) / 4.0
    if odd and r[62] % 3 == 0:
        slope = [float('nan'), float('inf'), 0.0][r[63] % 3]
    # RGB and RGBA are not scaled: writers leave scl_slope and scl_inter at 0
    # (nii-boundary scales them all the same)
    if fmt in ('rgb', 'rgba') and _find(draft, '<scaled_rgb>') is None:
        slope, inter = 0.0, 0.0
    units = (0, 1, 2, 3)[r[64] % 4] | (0, 8, 16, 24)[r[65] % 4]
    intent = (0, 2, 3, 5, 1002, 1005, 1007, 2001, 2003, 2005)[r[66] % 10]
    slice_code = r[67] % 7
    descrip = _text(_find(draft, '<descrip>'), 80)
    exts = b''
    for e in _all(draft, '<ext>'):
        data = bytes(_find(e, '<ext_data>'))
        ecode = {b'c': 6, b'i': 0, b'a': 4, b'd': 2, b'x': 18, b'j': 20}[bytes(e)[:1]]
        size = 8 + len(data)
        size += (-size) % 16
        exts += struct.pack(end + 'ii', size, ecode) + data + bytes(size - 8 - len(data))
    hdr_size = 540 if nifti2 else 348
    offset = hdr_size + 4 + len(exts)
    offset += (-offset) % 16
    pad = _find(draft, '<padded>')
    # padding only where there are no extensions: readers read extensions
    # up to the offset of the data, and padding there would read as one
    if pad is not None and not exts:
        offset += 16 * (1 + bytes(pad)[0] % 64)
    dim = [ndim] + dims + [1] * (7 - ndim)
    n = math.prod(dims)
    data = voxels(fmt, n, _stream(r, 8 * n), odd, end)
    if nifti2:
        hdr = struct.pack(end + 'i8shh8q3d8dq6d2q80s24s2i6d12d3i16sB15s', 540, b'n+2\x00\r\n\x1a\n', code, bitpix,
                          *dim, 0.0, 0.0, 0.0, *pixdim, offset, slope, inter, 0.0, 0.0, 0.0, 0.0, 0, max(0, dims[-1] - 1),
                          descrip, _text(None, 24), qform, sform, qb, qc, qd, 1.0, -2.0, 3.0,
                          *srow[0], *srow[1], *srow[2], slice_code, units, intent, b'fandango'.ljust(16, b'\x00'),
                          r[68] % 64, bytes(15))
    else:
        hdr = struct.pack(end + 'i10s18sihcc8h3f4h8ff2fhcc4f2i80s24s2h6f12f16s4s', 348, bytes(10), bytes(18), 0, 0, b'r',
                          bytes([r[68] % 64]), *dim, 1.5, 0.0, 0.0, intent, code, bitpix, 0, *pixdim, float(offset),
                          slope, inter, max(0, dims[-1] - 1), bytes([slice_code]), bytes([units]), 0.0, 0.0, 0.0, 0.0,
                          0, 0, descrip, _text(None, 24), qform, sform, qb, qc, qd, 1.0, -2.0, 3.0,
                          *srow[0], *srow[1], *srow[2], b'fandango'.ljust(16, b'\x00'), b'n+1\x00')
    extender = b'\x01\x00\x00\x00' if exts else bytes(4)
    head = hdr + extender + exts
    return head + bytes(offset - len(head)) + data


<start> ::= <nii>
<nii> ::= <nii_file> := nii_file(<nii_draft>)
<nii_file> ::= rb'(?s).+'

# The draft: what nii_file() writes
<nii_draft> ::= <ndim> <dtype> <descrip> <exts> <seed>
<ndim> ::= b'1' | b'2' | b'3' | b'4'
<dtype> ::= b'u8' | b'i16' | b'i32' | b'f32' | b'f64' | b'i8' | b'u16' | b'u32' | b'i64' | b'u64' | b'rgb' | b'rgba'
<descrip> ::= rb'[\x20-\x7e]{0,80}'
# No extension, or one to three: a comment (c), or a code to ignore (i)
<exts> ::= b'-' | <ext> | <ext> <ext> | <ext> <ext> <ext>
<ext> ::= b'c' <ext_data> | b'i' <ext_data>
<ext_data> ::= rb'[\x20-\x7e]{0,40}'
<seed> ::= rb'[\x00-\xff]{1,8}'
