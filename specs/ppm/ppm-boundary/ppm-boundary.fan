# Same as ppm, with values taken from the edges of what the format allows:
# maxval 1, 255, 256 and 65535; leading-zero dimensions; comment lines woven
# through the header; every whitespace flavour including VT and FF. The raster
# has <height> rows of <width> pixels.

<start> ::= <p6_1> | <p6_255> | <p6_256> | <p6_65535> | <p3_255> | <p3_65535>

<p6_1>     ::= "P6" <sp> <width> <sp> <height> <sp> "1" <sws> <ras8>
<p6_255>   ::= "P6" <sp> <width> <sp> <height> <sp> "255" <sws> <ras8>
<p6_256>   ::= "P6" <sp> <width> <sp> <height> <sp> "256" <sws> <ras16>
<p6_65535> ::= "P6" <sp> <width> <sp> <height> <sp> "65535" <sws> <ras16>
<p3_255>   ::= "P3" <sp> <width> <sp> <height> <sp> "255" <sp> <p3r255>
<p3_65535> ::= "P3" <sp> <width> <sp> <height> <sp> "65535" <sp> <p3r65535>

# Dimensions: minimums and a leading-zero form (Netpbm parses "01" as 1).
<width>  ::= "1" | "2" | "3" | "01"
<height> ::= "1" | "2" | "3" | "01"

# Header whitespace: at least one item; items include comments and VT/FF.
<sp>  ::= <spi> <spi>*
<spi> ::= " " | "\t" | "\n" | "\r" | "\x0b" | "\x0c" | <comment>
<comment> ::= "#" <ctext> "\n"
<ctext>   ::= r'[^\n]*'

# Exactly ONE whitespace char ends MAXVAL before a P6 raster.
<sws> ::= " " | "\t" | "\n" | "\r"

# P6 raster bytes (comment/whitespace-free binary blob).
<ras8>    ::= <row8>{int(<height>)}
<row8>    ::= <pixel8>{int(<width>)}
<pixel8>  ::= <b>{3}
<ras16>   ::= <row16>{int(<height>)}
<row16>   ::= <pixel16>{int(<width>)}
<pixel16> ::= <b>{6}
<b> ::= rb'[\x00-\xff]'

# P3 raster: numeric samples, each with whitespace after it and none above
# MAXVAL (no comments here).
<p3r255>   ::= <row255>{int(<height>)}
<row255>   ::= <pixel255>{int(<width>)}
<pixel255> ::= (<s255> <nws>){3}
<s255>     ::= r'([0-9]|[1-9][0-9]|1[0-9][0-9]|2[0-4][0-9]|25[0-5])'
<p3r65535>   ::= <row65535>{int(<height>)}
<row65535>   ::= <pixel65535>{int(<width>)}
<pixel65535> ::= (<s16> <nws>){3}
<s16>        ::= r'([0-9]{1,4}|[0-5][0-9]{4}|6[0-4][0-9]{3}|65[0-4][0-9]{2}|655[0-2][0-9]|6553[0-5])'
<nws>        ::= " " | "\t" | "\n" | "\r\n"
