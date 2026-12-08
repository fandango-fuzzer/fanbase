# Core Audio Format files at the edges, besides what caf makes: 8-bit PCM,
# ALAC of 20 bits and (in one channel) of 32 bits, 3 to 8 channels (of PCM, A-law, mu-law and ALAC,
# in the elements Apple's layouts give) with a channel layout of
# descriptions, priming frames in the packet table, markers, regions, an
# instrument, MIDI, overview, peak, edit-comment and unknown chunks, chunks
# after the audio data, an edit count, and rates that are not whole
# numbers.
#
# TODO:
# * Chunks whose sizes run past the end of the file, and packet tables that
#   disagree with the data, are left out: readers differ on them by design.
# * A data size of -1 (data that runs to the end of the file) is left out:
#   libsndfile does not read it, and FFmpeg takes the last packet of such
#   data for a corrupt one.
# * IMA ADPCM of more than two channels, and ALAC of 32 bits in more than
#   one channel, are left out: FFmpeg does not decode them.

include("caf/caf.fan")

<caf_draft> ::= <sound> <rate> <layout>? <chunk>{0,4} <edit_count>? <frames> <seed>
<sound> ::= <format> <channels> | <format> <channels> | <format> <channels> | <format> <channels> | b'ima4' <channels_ima> | <mono32>
<mono32> ::= b'alac32' b'1'
<channels_ima> ::= b'1' | b'2'
<format> ::= <pcm> | b'alaw' | b'ulaw' | <alac> | <alac>
<pcm_kind> ::= b'i16' | b'i24' | b'i32' | b'f32' | b'f64' | b'i16le' | b'i24le' | b'i32le' | b'f32le' | b'f64le' | b'i8'
<alac> ::= b'alac16' | b'alac24' | b'alac20' | <alac_primed>
<alac_primed> ::= b'alac16' <priming>
<priming> ::= <byte>
<channels> ::= b'1' | b'2' | rb'[3-8]'
<rate> ::= b'8' | b'11' | b'22' | b'44' | b'48' | b'96' | b'f1' | b'f2'
<chunk> ::= <kinds> | <kinds> <after>
<kinds> ::= b'I' <info> | b'S' rb'[\x20-\x3a\x3c-\x7e]{1,20}' | b'F' <byte> | b'M' <byte>{9} | b'R' | b'N' | b'D' \
          | b'O' <byte>{0,32} | b'P' | b'E' rb'[\x20-\x7e]{0,20}' | b'U' <byte>{4,20}
<after> ::= b'>'
<edit_count> ::= <byte>
