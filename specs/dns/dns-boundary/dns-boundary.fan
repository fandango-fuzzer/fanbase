# DNS messages at the edges, besides what dns makes: a type no one has
# registered (65280, RFC 3597); the question types ANY, AXFR and IXFR; no
# question, or two (which RFC 9619 forbids in a QUERY, and some readers
# read); the classes NONE and ANY; names of 255 bytes (labels of 63); labels
# with a dot, a space, a NUL, a backslash, mixed case, bytes above 127; TXT
# strings of 255 bytes; an SRV target compressed (which RFC 2782 forbids,
# and readers read); 20 to 30 answers; the reserved Z bit set; TTLs of
# 2^31 - 1, 2^32 - 1 and 0; and EDNS version 1 with an option of an
# unregistered code.
#
# TODO:
# * UPDATE messages, messages over 512 bytes with TC set and cut short,
#   pointers forward or in loops, and counts past the records are left
#   out: readers differ on them by design.

include("dns/dns.fan")

<dns_draft> ::= <header> <questions> <answers> <authority> <additional> <opt>? <compress>? <z_bit>?
<z_bit> ::= b'Z'
<questions> ::= <question> | <no_question> | <question> <question>
<no_question> ::= b'-'
<question> ::= <name> <q_type> <rr_class>
<q_type> ::= <rr_type> | b'any' | b'axfr' | b'ixfr'
<answers> ::= <rr>{0,4} | <rr>{20,30}
<rr> ::= <name> <rr_type> <rr_class> <rdata_name> <rr_bytes> <ttl_edge>? <srv_compressed>?
<ttl_edge> ::= b'T'
<srv_compressed> ::= b'S'
<rr_type> ::= b'a' | b'aaaa' | b'ns' | b'cname' | b'ptr' | b'mx' | b'txt' | b'soa' | b'srv' | b'caa' | b'hinfo' \
            | b'sshfp' | b'tlsa' | b'ds' | b'dnskey' | b'nsec' | b'unknown' | b'txtbig'
<rr_class> ::= b'IN' | b'IN' | b'CH' | b'HS' | b'NONE' | b'ANY'
<name> ::= rb'[\x00-\xff]{1,4}' | <long_name> | <odd_name>
<long_name> ::= b'L'
<odd_name> ::= rb'[\x00-\xff]{1,4}'
<rdata_name> ::= rb'[\x00-\xff]{1,4}' | <long_name> | <odd_name>
<opt> ::= b'O' rb'[\x00-\xff]{1,8}' <opt_edge>?
<opt_edge> ::= b'E'
