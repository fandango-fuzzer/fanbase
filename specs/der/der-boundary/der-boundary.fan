# ASN.1 values at the edges, besides what der makes: what BER allows and
# DER does not (TRUE as 0x01, a constructed OCTET STRING of two segments,
# SETs in any order, lengths in more bytes than they need, indefinite
# lengths ended by two zero bytes, UTCTime without seconds or with an
# offset, GeneralizedTime in local time or with an offset); tag numbers of
# 31 and more (several identifier bytes), explicit and implicit; REAL
# (zero, the special values, base 2, decimal); integers and strings of 100
# to 300 bytes; and SEQUENCEs nested 50 to 120 deep.
#
# TODO:
# * Lengths past the end of the file, end-of-contents bytes where no
#   indefinite length is open, and identifiers of the reserved tag number 0
#   are left out: readers differ on them by design.

include("der/der.fan")

<der_value> ::= <boolean> | <integer> | <bit_string> | <octet_string> | <null> | <oid> | <enumerated> \
              | <string> | <time> | <sequence> | <set> | <tagged> | <real> | <deep_nest>
<boolean> ::= b'T' | b'F' | b'1'
<octet_string> ::= b'O' <raw> | b'C' <raw>
# DER, a length in more bytes (L), indefinite length (I)
<sequence> ::= b'S' <elements> | b'L' <len_extra> <elements> | b'I' <elements>
<len_extra> ::= rb'[\x00-\xff]'
# Sorted (T) or in any order (U)
<set> ::= b'T' <elements> | b'U' <elements>
<time_kind> ::= b'utc' | b'gen' | b'utcb' | b'genb'
<tagged> ::= b'cx' <tag_number> <der_value> | b'ci' <tag_number> <der_value> | b'ax' <tag_number> <der_value> \
           | b'cb' <big_tag> <der_value> | b'ab' <big_tag> <der_value>
<big_tag> ::= rb'[\x00-\xff]{3}'
<real> ::= b'R' <raw>
<deep_nest> ::= b'Z' rb'[\x00-\xff]'
<raw> ::= rb'[\x00-\xff]{0,20}' | rb'[\x00-\xff]{100,300}'
