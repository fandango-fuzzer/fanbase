# Sun and NeXT audio at the edges, besides what au makes: the ADPCM
# encodings (G.721, G.722, and G.723 of 3 and 5 bits, in one channel), 3 to
# 32 channels, rates of 1, 2,000, 192,000 and 384,000 Hz, an annotation of
# up to 2,048 bytes of any value (with no NUL at its end), no annotation (a
# header of 24 bytes), and a data offset that is not a multiple of 8.
#
# TODO:
# * A data size larger than the data, or smaller, is left out: readers
#   differ on it by design.
# * A file with no samples is left out: FFmpeg does not open one.

include("au/au.fan")

<au_draft> ::= <sound> <rate> <note> <unpadded>? <size> <frames> <seed>
<sound> ::= <encoding> <channels> | <encoding_adpcm>
<encoding_adpcm> ::= b'g721' | b'g722' | b'g723_3' | b'g723_5'
<channels> ::= b'1' | b'2' | rb'[3-8]' | b'9' | b'12' | b'16' | b'24' | b'32'
<rate> ::= b'8' | b'11' | b'16' | b'22' | b'32' | b'44' | b'48' | b'96' | b'1' | b'2k' | b'192' | b'384'
<note> ::= b'-' | b'T' rb'[\x20-\x7e]{1,64}' | b'B' rb'[\x00-\xff]{1,2048}'
<unpadded> ::= b'!'
