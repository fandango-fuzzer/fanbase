# Standard MIDI Files at the edges, besides what mid makes: format 2
# (independent sequences), SMPTE divisions (24, 25, 29.97 and 30 frames a
# second), system exclusive messages in packets (the F7 escape), meta events
# of types no one has given a meaning, delta times up to 0x0FFFFFFF, text
# longer than 127 bytes and text in UTF-8, tracks with no event but their
# end, and 5 to 16 tracks.
#
# TODO:
# * Running status across a system exclusive or meta event, and data past
#   the end of a track, are left out: readers differ on them by design.
# * Chunks of unknown types among the tracks are left out: the format asks
#   readers to skip them, and neither mido nor midicsv does.

include("mid/mid.fan")

<mid_draft> ::= <format> <division> <tracks>
<tracks> ::= <track>{1,4} | <track>{1,4} | <track>{5,16}
<format> ::= b'0' | b'1' | b'1' | b'2'
<division> ::= b'96' | b'120' | b'192' | b'240' | b'384' | b'480' | b'960' | b's24' | b's25' | b's29' | b's30'
<delta> ::= <byte> | <byte> <byte> | b'L' <byte>{4}
<other_event> ::= b'x' <byte>{1,24} | b't' <byte> rb'[\x20-\x7e]{0,40}' | b'T' <byte>{3} | b'S' <byte>{3} | b'K' <byte>{2} \
                | b'P' <byte> | b'Q' <byte> | b'X' <byte>{0,12} \
                | b'e' <byte>{2,24} | b'u' <byte>{1,30} | b't' <byte> <long_text>
<long_text> ::= rb'[\x20-\x7e]{128,300}' | rb'(\xc3[\xa0-\xbf]|\xe4\xb8[\x80-\xbf]|\xf0\x9f\x8e[\xb5-\xbc]){1,60}'
