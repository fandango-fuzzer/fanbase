# MP4 files at the edges, besides what mp4 makes: 64-bit chunk offsets
# (co64), compact sample sizes (stz2), headers of version 1 (64-bit times
# and durations), media data with a 64-bit size, or of size 0 (it runs to
# the end of the file), a fragmented file (the movie's tables empty, track
# extends in mvex, then fragments of one track run each, their data offsets
# from the fragment), more audio tracks, ALAC and PCM of 3 to 8 channels, a
# roll group for Opus (sgpd and sbgp), an edit list that starts with an
# empty edit, and boxes of unknown and uuid types in the movie. Each file
# has one to four of these.
#
# TODO:
# * AAC, MP3 and video tracks are left out: their frames would have to be
#   encoded.
# * Chunk offsets past the end of the file, and tables that disagree with
#   each other, are left out: readers differ on them by design.

include("mp4/mp4.fan")

<mp4_draft> ::= <brand> <sound> <edit>? <free>? <moov_last>? <tag>{0,5} <edge>{1,4} <frames> <seed>
<sound> ::= <codec> <channels> <rate> | <codec> <channels> <rate> | <codec_multi> <channels_multi> <rate>
<codec_multi> ::= b'alac16' | b'alac24' | b'i16le' | b'i24le'
<channels_multi> ::= rb'[3-8]'
<edge> ::= <wide> | <compact> | <version1> | <large_mdat> | <open_mdat> | <fragmented> | <more_track> | <roll> \
         | <empty_edit> | <unknown_box>
<wide> ::= b'w'
<compact> ::= b'c'
<version1> ::= b'1'
<large_mdat> ::= b'g'
<open_mdat> ::= b'o'
<fragmented> ::= b'f'
<more_track> ::= b'm'
<roll> ::= b'r'
<empty_edit> ::= b'e'
# A box of an unknown type (k) or a uuid box (u): its name (or the seed of its UUID) and data
<unknown_box> ::= b'k' <byte>{4} <byte>{0,16} | b'u' <byte>{4} <byte>{0,16}
