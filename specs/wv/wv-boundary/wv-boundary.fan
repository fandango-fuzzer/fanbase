# WavPack files at the edges, besides what wv makes: sample rates that are
# not standard (the index 15, and the rate in metadata), 3 to 8 channels in
# blocks of one or two channels (the first marked initial, the last final)
# with the channel information, false stereo (two channels that are the
# same, sent as one with the false-stereo flag), the total number of samples
# left unknown, a block of metadata alone after the audio (a RIFF trailer),
# 4 to 16 decorrelation passes, and stream versions 4.02 to 4.10.
#
# TODO:
# * Hybrid (lossy) streams, floats, 32-bit integers, DSD and the
#   cross-channel terms (-1 to -3) are left out: their encoding is a project
#   of its own.
# * An ID3v1 tag at the end is left out: FFmpeg takes it for a broken
#   block.

include("wv/wv.fan")

<wv_draft> ::= <bits> <channels> <rate> <signal> <block_size> <passes> <joint>? <false_stereo>? <riff>? <md5>? <tag>? \
               <unknown_total>? <metadata_block>? <version>? <frames> <seed>
<passes> ::= <decorr_pass>{1,3} | <decorr_pass>{4,16}
<channels> ::= b'1' | b'2' | rb'[3-8]'
<rate> ::= b'1' | b'3' | b'5' | b'6' | b'8' | b'9' | b'9' | b'10' | b'12' | b'13' | b'14' | <custom_rate>
<custom_rate> ::= b'r' <byte>{3}
<false_stereo> ::= b'f'
<unknown_total> ::= b'?'
<metadata_block> ::= b'm'
<version> ::= <byte>
