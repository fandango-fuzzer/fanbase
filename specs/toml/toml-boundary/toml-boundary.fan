# TOML at the edges, besides what toml makes: the largest and smallest
# integers in every base, +0 and -0, underscores between every digit;
# floats at the ends of their range and with many digits; strings with
# \U0010FFFF, \u0000 and every escape, empty strings of both kinds,
# multi-line strings that end in one or two quotes or apostrophes, a
# line-ending backslash before empty lines, 10,000 characters, backslashes
# in a literal string; the empty quoted key (once), keys that look like
# numbers, dotted keys with white space around the dots and quoted parts;
# table headers with white space and quoted parts, a super-table after its
# sub-table, a sub-table of an array of tables; arrays and inline tables
# nested 10 to 60 deep; February 29, the years 0001 and 9999, lowercase t
# and z, nine digits of a second, offsets of -23:59 and +23:59; CRLF line
# ends, and tabs around the equals signs.
#
# TODO:
# * Documents that TOML calls invalid, a byte-order mark, and what only
#   TOML 1.1 allows (newlines in inline tables, \x escapes, seconds left
#   out) are left out.

include("toml/toml.fan")

<toml_draft> ::= <head_comment>? <top> <tables> <seed> <crlf>? <loose>?
<crlf> ::= b'R'
<loose> ::= b'L'
<table> ::= b'[' <table_name> <table_pairs> | b'[[' <table_name> <aot_entries> <aot_sub>? \
          | b'[ ' <table_name> <table_pairs> | b'[S' <table_name> <table_pairs>
<aot_sub> ::= <pair>{1,2}
<key> ::= <bare_key> | <quoted_key> | <dotted_key> | <key_edge>
<key_edge> ::= b'K' rb'[\x00-\xff]'
<value> ::= <string> | <integer> | <float> | <boolean> | <date_time> | <array> | <inline_table> | <deep>
<deep> ::= b'D' rb'[\x00-\xff]{2}'
<string> ::= b'b' <str_text> | b'l' <str_text> | b'm' <str_text> | b'M' <str_text> | b'E' rb'[\x00-\xff]'
<integer> ::= b'd' <int_bytes> | b'x' <int_bytes> | b'o' <int_bytes> | b'b' <int_bytes> | b'E' rb'[\x00-\xff]'
<float> ::= b'f' <float_bytes> | b'e' <float_bytes> | b's' <float_bytes> | b'E' rb'[\x00-\xff]'
<date_time> ::= b'o' <dt_bytes> | b'l' <dt_bytes> | b'd' <dt_bytes> | b't' <dt_bytes> | b'E' rb'[\x00-\xff]'
