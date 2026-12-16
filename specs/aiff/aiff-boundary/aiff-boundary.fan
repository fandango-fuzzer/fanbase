# AIFF and AIFF-C at the edges, besides what aiff makes: IMA ADPCM (ima4,
# packets of 64 samples), sample sizes that are not whole bytes (1 to 31
# bits, left-justified), 3 to 8 channels, rates that are not whole numbers
# (22,254.5454 Hz, the Macintosh's), a sound data chunk with an offset and a
# block size, the sound data chunk before the common chunk, unknown chunks,
# an ID3 chunk, MIDI and AES chunks, no sound at all (no frames, no sound
# data chunk), comments of odd length with a pad byte after them, and fl32
# and fl64 in capitals.
#
# TODO:
# * Chunks whose sizes disagree with the FORM, and sound data longer or
#   shorter than the frames say, are left out: readers differ on them by
#   design.

include("aiff/aiff.fan")

<aiff_draft> ::= <kind> <channels> <rate> <chunk>{0,4} <marker>{0,4} <ssnd_offset>? <sound_first>? <odd_comments>? <length> <seed>
<compression> ::= b'NONE' <bits> | b'sowt' | b'twos' | b'in24' | b'in32' | b'fl32' | b'fl64' | b'alaw' | b'ulaw' | b'raw ' \
                | b'ima4' | b'FL32' | b'FL64'
<bits> ::= b'8' | b'16' | b'24' | b'32' | <odd_bits>
<odd_bits> ::= rb'[1-7]' | b'9' | rb'1[0-5]' | rb'1[7-9]' | rb'2[0-3]' | rb'2[5-9]' | b'30' | b'31'
<channels> ::= b'1' | b'2' | rb'[3-8]'
<rate> ::= b'8' | b'11' | b'22' | b'32' | b'44' | b'48' | b'96' | b'f1' | b'f2' | b'f3'
<chunk> ::= b'M' | b'I' <byte>{9} | b'C' <comment>{1,3} | b'T' <byte> rb'[\x20-\x7e]{0,60}' | b'A' <byte>{0,16} \
          | b'X' <byte>{4,24} | b'D' rb'[\x20-\x7e]{0,30}' | b'S' | b'E'
<ssnd_offset> ::= <byte>
<sound_first> ::= b'^'
<odd_comments> ::= b'o'
# Sound, or (one time in five) none
<length> ::= <frames> | <frames> | <frames> | <frames> | b'0'
