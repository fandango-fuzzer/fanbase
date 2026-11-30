# PDF documents at the edges, besides those of pdf: RunLength and LZW
# streams, two filters in a chain, FlateDecode with the PNG predictor; free
# object numbers chained in the cross-reference, and generation numbers
# above 0; hybrid files (a table, and a cross-reference stream for the
# objects in an object stream, which /XRefStm points to); cross-reference
# streams with fields of 3 and of 8 bytes; entries that end in CR LF, and
# comments between objects; two or three incremental updates; a page tree
# of two levels whose nodes give their pages a media box; contents in two
# streams, and pages with none; strings with unescaped balanced
# parentheses, octal escapes, a line continuation, a raw line end, a hex
# string of an odd count of digits, a name with #xx escapes; numbers with a
# leading or trailing point, a sign, leading zeros; UTF-8 text strings in
# PDF 2.0; images of 1, 2, 4 and 16 bits, stencil masks, soft masks, decode
# arrays, interpolation; Type3 fonts; highlight, circle, line, free text,
# ink and appearance-stream annotations; a form with a text field; page
# labels, page mode and layout, viewer preferences, named destinations and
# an open action.
#
# TODO:
# * Encryption, linearization, embedded font programs, JavaScript and
#   files with junk before the header or after the last %%EOF are left out
#   (the last ones because readers differ on them by design).

include("pdf/pdf.fan")

<pdf_draft> ::= <version> <info>? <pages> <outline>? <filters> <xref_kind> <doc_id> <updates>? \
                <nested>? <free>? <gen>? <crlf>? <comments>? <widths>? <utf8>? <odd_strings>? <form>? <cat_extra>{0,3}
<updates> ::= <update> | <update> <update> | <update> <update> <update>
<page> ::= <media> <rotate>? <blocks> <font> <type3>? <image>? <annots> <seed> <words> <empty_page>? <split>?
# Numbers as writers seldom write them (x)
<block> ::= b'p' | b't' | b'q' | b'i' | b'n' | b'm' | b'x'
<image> ::= b'X' <colour_space> <bpc>? <img_extra>{0,3}
<bpc> ::= b'1' | b'2' | b'4' | b'16'
# Stencil mask, soft mask, decode array, interpolation, PNG predictor
<img_extra> ::= b'mask' | b'smask' | b'decode' | b'interp' | b'pred'
# Link, text, square, highlight, circle, line, free text, ink, square with an appearance
<annot> ::= b'L' <word> | b'T' <word> | b'S' | b'H' | b'C' | b'N' | b'F' <word> | b'K' | b'A'
<filters> ::= b'-' | <filter> | <filter> <filter>
<filter> ::= b'flate' | b'ahx' | b'a85' | b'rl' | b'lzw'
# Table, stream, stream with object streams, hybrid
<xref_kind> ::= b't' | b's' | b'o' | b'h'
<nested> ::= b'N'
<free> ::= rb'[\x00-\xff]'
<gen> ::= rb'[\x00-\xff]'
<crlf> ::= b'R'
<comments> ::= b'%'
# Fields of 1, 3 and 2 bytes, or 1, 8 and 2
<widths> ::= b'132' | b'182'
<utf8> ::= b'U'
<odd_strings> ::= b'S'
<type3> ::= b'3'
<empty_page> ::= b'E'
<split> ::= b'/'
<form> ::= b'F' <word>
<cat_extra> ::= b'labels' | b'mode' | b'prefs' | b'names' | b'open'
