# MessagePack at the edges, besides what msgpack makes: integers at the
# edges of every form (0, 127, 128, 255, 256, 65535, 65536, 2^32 - 1, 2^32,
# 2^63 - 1, 2^63, 2^64 - 1, -1, -32, -33, -128, -129, -32768, -32769,
# -2^31, -2^31 - 1, -2^63), in the drafted form or the smallest that holds
# them; NaN, the infinities, -0 and the smallest and largest floats of 32
# and 64 bits; strings of 0, 31, 32, 255, 256 and 70,000 bytes, with a NUL,
# with every length of UTF-8 character; binaries of 0 to 256 bytes; arrays
# of 15 to 17 items (either side of the largest fixarray); map keys that
# are nil, booleans, floats or binaries; reserved extension types (-2 to
# -128); timestamps of the largest 32 and 64-bit values and of the first
# and last second of the years 1 to 9999; and arrays nested 50 to 250 deep.
#
# TODO:
# * More than one value in a file, arrays or maps as keys, and nesting
#   deeper than readers' limits are left out: readers differ on them by
#   design.

include("msgpack/msgpack.fan")

<mp_value> ::= <mp_nil> | <mp_bool> | <mp_int> | <mp_float> | <mp_str> | <mp_bin> \
             | <mp_array> | <mp_map> | <mp_ext> | <mp_time> | <mp_deep>
<mp_deep> ::= b'D' rb'[\x00-\xff]'
<mp_int> ::= <int_form> <int_bytes> | <int_form> <int_edge>
<int_edge> ::= rb'[\x00-\xff]'
<mp_float> ::= b'f32' <float_bytes> | b'f64' <float_bytes> | b'f32' <float_edge> | b'f64' <float_edge>
<float_edge> ::= rb'[\x00-\xff]'
<mp_str> ::= <str_form> <text> | <str_form> <str_edge>
<str_edge> ::= rb'[\x00-\xff]'
<mp_bin> ::= <bin_form> <bin_data> | <bin_form> <bin_edge>
<bin_edge> ::= rb'[\x00-\xff]'
<mp_items> ::= <mp_value>{0,4} | <mp_value>{15,17}
<mp_key> ::= <mp_str> | <mp_int> | <mp_nil> | <mp_bool> | <mp_float> | <mp_bin>
<mp_ext> ::= <ext_form> <ext_type> <ext_data> | <ext_form> <ext_type> <ext_data> <reserved>
<reserved> ::= b'R'
<mp_time> ::= b'4' <ts_bytes> | b'8' <ts_bytes> | b'12' <ts_bytes> \
            | b'4' <ts_bytes> <ts_edge> | b'8' <ts_bytes> <ts_edge> | b'12' <ts_bytes> <ts_edge>
<ts_edge> ::= b'E'
