# Creative Voice files at the edges, besides what voc makes: Creative's
# ADPCM (4, 3 and 2 bits from 8 bits, in old blocks, and 4 bits from 16, the
# new blocks' codec 0x200), sound repeated a number of times or for ever
# (types 6 and 7), the slowest and fastest rates an old block can give
# (3,906 Hz and 1 MHz), silence after the sound, text of 255 characters,
# and no terminator (a file may end without one).
#
# TODO:
# * A file whose sound changes from one block to another (rate, codec or
#   channels) is left out: readers differ on it by design.
# * New blocks of 3 to 8 channels, silence before the sound, and empty
#   continuation blocks are left out: FFmpeg cuts the sound of more than two
#   channels into packets that are not whole frames, takes the format of a
#   stereo sound from a silence block before it, and loses its place in the
#   data after an empty block.

include("voc/voc.fan")

<voc_draft> ::= <version> <sound> <rate> <before> <split> <between>{0,2} <after> <repeat>? <ending> <frames> <seed>
<old_codec> ::= b'u8' | b'sb4' | b'sb3' | b'sb2'
<new_codec> ::= b'u8' | b's16' | b'alaw' | b'ulaw' | b'ct4'
<rate> ::= b'8' | b'11' | b'22' | b'44' | b'4k' | b'1m'
<after> ::= <edge_note>{0,2}
<edge_note> ::= <text> | <silence>
<extra> ::= b'T' rb'[\x20-\x7e]{0,40}' | b'T' rb'[\x20-\x7e]{255}'
# Repeat the sound: a count, or 0xFFFF for ever
<repeat> ::= b'R' <byte>{2} | b'R' b'\xff\xff'
<ending> ::= b'z' | b'-'
