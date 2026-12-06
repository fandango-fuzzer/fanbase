# YAML at the edges, besides what yaml makes: merge keys (<<: *anchor),
# sets, ordered maps and pairs; verbatim tags (!<tag:yaml.org,2002:str>)
# and the non-specific tag (!); explicit keys (? on one line, : on the
# next); flow sequences nested 50 to 150 deep and block mappings nested 20
# to 40 deep; plain scalars over two lines, double-quoted scalars with an
# escaped line break, literal scalars whose first line starts with spaces
# (with an indentation indicator); integers, floats and timestamps at the
# edges and in the forms of YAML 1.1 (binary, sexagesimal, underscores,
# lowercase t, a space before the zone); a byte-order mark; up to ten
# documents; anchor names of 40 characters and more.
#
# TODO:
# * Collections as keys, tags without a constructor in the standard
#   schemas, %TAG handles, and tabs in indentation are left out: readers
#   differ on them by design.

include("yaml/yaml.fan")

<yaml_draft> ::= <bom>? <y_head_comment>? <y_docs>
<bom> ::= b'B'
<y_docs> ::= <y_doc> | <y_doc> <y_doc> | <y_doc> <y_doc> <y_doc> | <y_doc>{8,10}
<y_value> ::= <y_scalar> | <y_map> | <y_seq> | <y_alias> | <y_special>
# Merge, set, ordered map, pairs, verbatim tag, non-specific tag, deep flow
# (d), deep block (D), a value at the edges (E)
<y_special> ::= b'*' <special_kind> rb'[\x00-\xff]{0,4}'
<special_kind> ::= b'm' | b's' | b'o' | b'p' | b'v' | b'n' | b'd' | b'D' | b'E'
<scalar_kind> ::= b's' | b'i' | b'f' | b'b' | b'n' | b't' | b'x' | b'E'
# And: plain over lines (w), double-quoted over lines (e), indentation indicator (i)
<scalar_style> ::= b'p' | b'q' | b'd' | b'l' | b'f' | b'w' | b'e' | b'i'
<y_pair> ::= <y_key> <y_node> | <explicit> <y_key> <y_node>
<explicit> ::= b'?'
<anchor> ::= b'&' | b'&&'
