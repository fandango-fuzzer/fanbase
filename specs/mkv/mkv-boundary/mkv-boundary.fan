# Matroska files at the edges, besides what mkv makes: WebM (the DocType
# "webm", Opus audio with its OpusHead, codec delay and seek pre-roll, in
# packets of 20 ms of silence), lacing (Xiph, EBML and fixed: two packets a
# block), sizes left unknown (a live segment and clusters), sizes in 8
# bytes, CRC-32 elements first in the top-level elements, a track whose
# blocks are compressed with zlib or (ALAC, whose frames all start alike)
# have their first byte stripped, attachments, nested chapters, more audio
# tracks, invisible and discardable blocks, and elements of IDs no one has
# given. Each file has one to four of these.
#
# TODO:
# * Video tracks are left out: their frames would have to be encoded.
# * Elements whose sizes run past their parents, and blocks of a track no
#   track entry names, are left out: readers differ on them by design.

include("mkv/mkv.fan")

<mkv_draft> ::= <sound> <seek_head>? <void>? <title>? <date>? <segment_uid>? <track_name>? <language>? <subtitles>? \
                <block_groups>? <cues>? <tag>{0,3} <chapter>{0,3} <edge>{1,4} <frames> <seed>
<sound> ::= <codec> <channels> <rate> | <codec> <channels> <rate> | <webm> <channels>
<webm> ::= b'W'
<chapter> ::= b'@' rb'[\x20-\x7e]{1,20}' <subchapter>?
<subchapter> ::= b'+'
<edge> ::= <lacing> | <unknown_sizes> | <long_sizes> | <crc> | <compressed> | <attachment> | <more_track> | <odd_blocks> \
         | <unknown_element>
<lacing> ::= b'l' <byte>
<unknown_sizes> ::= b'u'
<long_sizes> ::= b'8'
<crc> ::= b'k'
# zlib (z), or header stripping (h)
<compressed> ::= b'c' rb'[zh]'
<attachment> ::= b'a' <byte>{1,64}
<more_track> ::= b'm'
<odd_blocks> ::= b'o'
<unknown_element> ::= b'?' <byte>{0,16}
