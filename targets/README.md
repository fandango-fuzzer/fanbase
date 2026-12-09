# Targets

The parsers and tools that the files of a format are judged by, for `fanbase evaluate`. A format
names its targets in `specs/<format>/format.yml`. Each target is a folder with a `target.yml` that says
what to run for a file (its exit status is the verdict), what has to be installed, and how to read its
messages; see [the fanbase-cli README](https://github.com/fandango-fuzzer/fanbase-cli#evaluating-a-spec).

A target is code that the evaluation runs, so a change to one is reviewed like a change to a spec.

| target | judges | needs |
|---|---|---|
| `pillow` | bmp, gif, heic, ico, jpeg, png, ppm, psd, qoi, tga, tiff, webp, xbm, xpm | Python package Pillow (and `pillow-heif`, which gives it a HEIC reader) |
| `imagemagick` | the same, and farbfeld, hdr and svg | `identify` (ImageMagick); a file that it decodes is accepted, warnings or not. It reads SVG with `rsvg-convert` (`librsvg2-bin`) |
| `imagemagick-strict` | the same | the same, but a warning rejects the file: "is it clean?" rather than "does it decode?" (not in any format's `targets` by default) |
| `ffmpeg` | the same as Pillow, and aac, aiff, au, caf, flac, hdr, mkv, mp3, mp4, ogg, voc, wav, wv | `ffmpeg` (not for jxl: it exits 0 on a truncated JPEG XL file, so it accepts files that nothing decodes) |
| `djpeg` | jpeg | `djpeg` (libjpeg-turbo) |
| `djxl` | jxl | `djxl` (`libjxl-tools`); the picture is decoded in full. A small wrapper gives it a file to write to, since the flag that says not to is newer than Ubuntu 24.04's version |
| `tiffinfo` | tiff | `tiffinfo` (libtiff) |
| `webpinfo` | webp | `webpinfo` (libwebp) |
| `giftext` | gif | `giftext` (giflib) |
| `psd-tools` | psd | Python package psd-tools; the document is opened and composited, from its layers where it has them |
| `pngcheck` | png | `pngcheck` (a strict conformance checker: it says what in a file breaks the specification; a warning rejects it; a small wrapper leaves out its zlib-version warning, which is about the machine) |
| `libsndfile` | aiff, au, caf, flac, mp3, ogg, voc, wav | Python package soundfile, which brings libsndfile; every frame is read, and a file that says it has frames and gives none is rejected (libsndfile opens some Ogg files it cannot decode) |
| `flac` | flac | `flac` (libFLAC's own tool: `flac --test` decodes every frame and checks the MD5 sum of the audio) |
| `ogginfo` | ogg | `ogginfo` (`vorbis-tools`): checks the pages, and the headers of the Vorbis, Theora, Opus, Speex or FLAC streams in them; it does not decode the audio |
| `mpg123` | mp3 | `mpg123`; it exits 0 whatever it reads, so a small wrapper accepts a file only if mpg123 got audio out of it |
| `faad` | aac | `faad` (FAAD2); it exits 0 even when it cannot decode a file, so a small wrapper reads its `Error:` line |
| `uvl-python` | uvl | Python package uvlparser (`get_tree`), or the Python parser of a uvl-parser checkout that `UVL_PARSER_ROOT` names |
| `uvl-java` | uvl | `java`, `javac`, and a uvl-parser checkout built with `mvn package` that `UVL_PARSER_ROOT` names (not in any format's `targets` by default) |
| `uvl-js` | uvl | `node` (or `deno`, with `UVL_JS_RUNTIME=deno`), and a uvl-parser checkout with `make js_parser` and `npm install` done that `UVL_PARSER_ROOT` names (not in any format's `targets` by default) |
| `libarchive` | 7z, ar, cab, cpio, rar, tar, zip | `bsdtar` (`libarchive-tools`); every entry is read to its end, which is when the checksums are checked. A small wrapper sends the contents to nothing and leaves the names of the entries out of what it said |
| `7zip` | the same, and arj, bz2, gz, xz, z | `7z` (`7zip`, and `7zip-rar` for RAR); `7z t` decodes every entry and checks it (a compressed file is one entry). Left to itself it opens a file as whatever archive it finds in it, and checks fields its readers do not need, so a small wrapper tells it the format the file's extension names (`-t`) |
| `unzip` | zip | `unzip` (Info-ZIP); `unzip -t` decodes every entry and checks its CRC-32 |
| `python-zipfile` | zip | Python's `zipfile`; every member is read to its end |
| `gnu-tar` | tar | `tar` (GNU); every header and its checksum is read (tar has no checksum of the contents) |
| `python-tarfile` | tar | Python's `tarfile`; every member is read |
| `cpio` | cpio | `cpio` (GNU); every entry is read, nothing is written, and the sums of the `crc` format are checked |
| `cabextract` | cab | `cabextract` (libmspack); `cabextract -t` decodes every file and checks it |
| `unrar` | rar | `unrar` (RARLAB, non-free); `unrar t` decodes every file and checks it. A small wrapper drops the lines that say which file it is testing |
| `arj` | arj | `arj` (the open-source ARJ); `arj t` decodes every file and checks its CRC-32. It starts with a banner and puts the reason last, so a small wrapper prints the reason first |
| `unar` | 7z, arj, rar, zip | `lsar` (The Unarchiver, `unar`); `lsar -t` decodes every entry and checks it. It judges only the formats that have checksums, and a small wrapper accepts a file only if it was read as the format of its extension |
| `gnu-ar` | ar | `ar` (GNU binutils); a small wrapper reads out every member (`ar p`), to nothing, which is what finds an archive that ends inside a member |
| `libxml2` | xml | `xmllint` (`libxml2-utils`): is the document well-formed? It is not let at the network, and does not substitute entities. A small wrapper leaves the file's name, the line and the names of elements out of what it said |
| `expat` | xml | `xmlwf` (`expat`): is the document well-formed? A small wrapper takes its reason from "FILE:LINE:COLUMN: reason" |
| `xerces` | xml | `SAX2Count` (`libxerces-c-samples`), one of Xerces-C++'s sample programs, which parses a document without validating it. Xerces loads an external DTD that a document names, over the network too, so a small wrapper points every proxy it could use at a port where nothing listens: a document whose DTD is a URL is refused, as one is whose DTD is not there |
| `python-json` | json | Python's `json`, with its defaults (it takes NaN, Infinity and repeated keys); the file must be UTF-8 |
| `jq` | json | `jq`; it reads a stream of values, so a small wrapper accepts a file only if it holds exactly one |
| `yajl` | json | `json_verify` (`yajl-tools`, YAJL), which reads standard input: a small wrapper gives it the file |
| `json-pp` | json | `json_pp` (Perl's JSON::PP), which reads standard input: a small wrapper gives it the file and keeps its reason without the offset |
| `node-json` | json | Node.js, `JSON.parse` (V8); the file is decoded as strict UTF-8 first |
| `cbor2` | cbor | Python package cbor2; the file must be one data item and nothing after it. It turns the tags it knows into values and rejects content that does not fit its tag (a date that is not one), so it judges validity |
| `cbor-diag` | cbor | Python package cbor-diag, which calls the Rust crate of that name to write the file in diagnostic notation; well-formedness only. What the crate has not implemented is counted as unsupported |
| `freetype` | otf, pcf, ttf, woff, woff2 | the system's FreeType (`libfreetype6`, built with zlib and Brotli, which it has on Debian and Ubuntu), called through ctypes: every face is opened, and every glyph loaded, hinted and rendered (a font of bitmaps at its first size). The copy of FreeType that the Python package freetype-py brings reads neither WOFF nor WOFF2 |
| `fonttools` | otf, ttf, woff, woff2 | Python package fontTools (and brotli, for WOFF2): every table is decompiled, and every glyph's outline read |
| `ots` | otf, ttf, woff, woff2 | `ots-sanitize` (`opentype-sanitizer`), the OpenType Sanitizer that web browsers check a font with: would one take it? A small wrapper puts its errors before its warnings |
| `woff2-decompress` | woff2 | `woff2_decompress` (`woff2`, Google's WOFF2 library), which makes the font back into a TrueType or OpenType font; a small wrapper gives it a folder to write it to |
| `woff2sfnt` | woff | `woff2sfnt` (`woff-tools`), the code that came with the WOFF 1.0 specification; it checks the blocks and decompresses every table. A small wrapper sends the font it writes to nothing |
| `pcf2bdf` | pcf | `pcf2bdf`: the font is written back as BDF, to nothing |
| `pillow-pcf` | pcf | Python package Pillow's own PCF reader (`PcfFontFile`, not FreeType): every glyph's metrics and bitmap are read, and the font compiled |
| `gzip` | gz, z | `gzip` (GNU); `gzip -t` decompresses every member and checks its CRC-32 and size; it reads Unix compress too. A small wrapper leaves the file's name out of what it says; a warning (data after the last member) is a rejection |
| `python-gzip` | gz | Python's `gzip`; every member is read to its end |
| `isal` | gz, zlib | Python package isal (python-isal): Intel's ISA-L, a DEFLATE apart from zlib's; a gzip file is read to its end, a zlib stream must end where the file does |
| `busybox` | gz, bz2, z | `busybox`: its own gunzip, bunzip2 and uncompress, by the file's extension. Not for xz: its unxz is built without the Delta filter and calls a block that has one "corrupted data" |
| `bzip2` | bz2 | `bzip2`; `bzip2 -t` decompresses every stream and checks its CRCs |
| `python-bz2` | bz2 | Python's `bz2` (libbzip2); every stream is read to its end |
| `xz` | xz | `xz` (XZ Utils); `xz -t` decompresses every stream and checks every block. A warning (a check it does not know) is a rejection |
| `python-lzma` | xz | Python's `lzma` (liblzma), told that the file is .xz; every stream is read to its end. It refuses stream padding after the last stream |
| `lzip` | lz | `lzip`; `lzip -t` decompresses every member and checks its CRC-32 and sizes. Debian and Ubuntu install plzip as `lzip` when it is there: a small wrapper runs `lzip.lzip`, lzip itself, if there is one |
| `plzip` | lz | `plzip`, which decompresses with lzlib, a library apart from lzip's own decoder |
| `lz4` | lz4 | `lz4`; `lz4 -t` decodes every frame (LZ4 frames, legacy frames, skippable frames) and checks the checksums it has |
| `python-lz4` | lz4 | Python package lz4, its frame API; legacy frames and files of skippable frames alone are what it does not read (unsupported) |
| `zstd` | zst | `zstd`; `zstd -t` decodes every frame and checks its checksum. A frame that needs a dictionary or a window over 128 MiB is unsupported |
| `python-zstandard` | zst | Python package zstandard (libzstd); every frame is read to its end |
| `ncompress` | z | `compress -d` of ncompress, the compress of the Unix tradition (`uncompress` is gzip's on Debian and Ubuntu); a small wrapper gives it the file on its standard input |
| `python-zlib` | zlib | Python's `zlib`: the one stream, its Adler-32 checked, and nothing after it; a stream that needs a preset dictionary is unsupported |
| `python-snappy` | sz | Python package python-snappy, its reader of the framing format (the blocks are Google's Snappy); every CRC-32C is checked |
| `cramjam` | sz | Python package cramjam, whose Snappy is the Rust crate snap, an implementation apart from Google's; every CRC-32C is checked |
| `qpdf` | pdf | `qpdf`; `qpdf --check` reads the structure, every object and every stream, and parses the content of every page. A warning rejects the file |
| `poppler` | pdf | `pdftoppm` (`poppler-utils`); every page is drawn, at 10 dpi |
| `mutool` | pdf | `mutool` (`mupdf-tools`); `mutool draw` draws every page, at 10 dpi |
| `pypdf` | pdf | Python package pypdf; the file is read, and the text of every page extracted |
| `pikepdf` | pdf | Python package pikepdf (qpdf's library); the file is opened, and the content stream of every page parsed |
| `python-msgpack` | msgpack | Python package msgpack; the file must be one value, and nothing after it. It refuses the extension types that MessagePack keeps for itself (all but the timestamp) |
| `msgspec` | msgpack | Python package msgspec; the file must be one value |
| `python-tomllib` | toml | Python's own `tomllib` (TOML 1.0) |
| `tomlkit` | toml | Python package tomlkit, which keeps a document's style |
| `rtoml` | toml | Python package rtoml (the Rust crate toml) |
| `pyyaml` | yaml | Python package PyYAML, its safe loader in pure Python (YAML 1.1); every document is loaded |
| `ruamel-yaml` | yaml | Python package ruamel.yaml, its safe loader in pure Python (YAML 1.2); every document is loaded |
| `icalendar` | ics | Python package icalendar |
| `ics-py` | ics | Python package ics (ics.py) |
| `nibabel` | nii | Python package NiBabel; the header and every voxel are read |
| `nifti-tool` | nii | `nifti_tool` (`nifti-bin`): its checks of the header and of the image it describes, not of the voxels. It exits 0 whatever it finds, so a small wrapper reads what it says; it cannot check NIfTI-2, which is counted as unsupported |
| `openssl-asn1parse` | der | `openssl asn1parse -inform DER`; every value is parsed (it reads BER as well) |
| `pyasn1` | der | Python package pyasn1, its DER decoder, without a schema; the file must be one value, and nothing after it |
| `asn1crypto` | der | Python package asn1crypto; one value, read strictly and turned into Python values |
| `dnspython` | dns | Python package dnspython; a message in wire format |
| `dnslib` | dns | Python package dnslib; a message in wire format |
| `sox` | aiff, au, voc | `sox`; `sox FILE -n` reads every sample, and a warning (a header that the data does not match) rejects the file, but for the text of a VOC file, which SoX shows as one |
| `gstreamer` | aiff, au, mkv, mp4, wv | `gst-launch-1.0` (`gstreamer1.0-tools`, `-plugins-good` and `-plugins-bad`): `filesrc ! parsebin ! fakesink` reads the container to its end with GStreamer's own demuxers and parsers; it decodes nothing |
| `wvunpack` | wv | `wvunpack` (WavPack's own tool): `wvunpack -v` decodes every block and checks its CRC, and the MD5 of the audio where the file has one |
| `mkvmerge` | mkv | `mkvmerge` (MKVToolNix): the file remuxed, every block of every track, into a file that is then removed; a warning rejects it |
| `mutagen` | aiff, mid, mp4, wv | Python package mutagen: the container, its tags, and what it says of the audio |
| `mido` | mid | Python package mido: every track and event, values out of range as errors, and the file played through for its length |
| `midicsv` | mid | `midicsv`; every track and event read into CSV |

The `*-cov` targets are the libraries built to be measured, from [`coverage/`](../coverage/README.md), and run only in
its image, with `fanbase evaluate --coverage`: they are not named by any format, and `fanbase targets` shows them as
not ready anywhere else.

| target | judges | built from |
|---|---|---|
| `libpng-cov` | png | libpng 1.6.59 |
| `libjpeg-turbo-cov` | jpeg | libjpeg-turbo 3.2.0 |
| `giflib-cov` | gif | giflib 5.2.2 |
| `libtiff-cov` | tiff | libtiff 4.7.2 |
| `libwebp-cov` | webp | libwebp 1.6.0 |
| `stb-bmp-cov` | bmp | stb_image, BMP only |
| `libheif-cov` | heic | libheif 1.23.6 |
| `libjxl-cov` | jxl | libjxl 0.12.0 |
| `ffmpeg-pnm-cov` | ppm | FFmpeg n9.0.2, its PNM decoders |
| `ffmpeg-xbm-cov` | xbm | FFmpeg n9.0.2, its XBM decoder |
| `ffmpeg-xpm-cov` | xpm | FFmpeg n9.0.2, its XPM decoder |
| `nanosvg-cov` | svg | NanoSVG |
| `ffmpeg-wav-cov` | wav | FFmpeg n9.0.2, its WAV demuxer and PCM decoders |
| `ffmpeg-flac-cov` | flac | FFmpeg n9.0.2, its FLAC demuxer and decoder |
| `ffmpeg-ogg-cov` | ogg | FFmpeg n9.0.2, its Ogg demuxer and Vorbis decoder |
| `ffmpeg-mp3-cov` | mp3 | FFmpeg n9.0.2, its MP3 demuxer, tag readers and MPEG audio decoders |
| `ffmpeg-aac-cov` | aac | FFmpeg n9.0.2, its ADTS demuxer and AAC decoder |
| `libarchive-7z-cov` | 7z | libarchive 3.8.10, its 7z reader |
| `libarchive-ar-cov` | ar | libarchive 3.8.10, its ar reader |
| `libarchive-cab-cov` | cab | libarchive 3.8.10, its Cabinet reader |
| `libarchive-cpio-cov` | cpio | libarchive 3.8.10, its cpio reader |
| `libarchive-rar-cov` | rar | libarchive 3.8.10, its RAR readers (RAR 1.5 to 4, and RAR 5) |
| `libarchive-tar-cov` | tar | libarchive 3.8.10, its tar reader |
| `libarchive-zip-cov` | zip | libarchive 3.8.10, its ZIP reader |
| `7zip-arj-cov` | arj | 7-Zip 26.05, its ARJ reader |
| `libxml2-cov` | xml | libxml2 2.15.4, its parser |
| `expat-cov` | xml | Expat 2.10.0 |
| `json-c-cov` | json | json-c 0.19, its parser |
| `libcbor-cov` | cbor | libcbor 0.14.0, its decoder |
| `freetype-ttf-cov` | ttf | FreeType 2.15.0, its TrueType driver and sfnt module |
| `freetype-otf-cov` | otf | FreeType 2.15.0, its CFF driver (with psaux and pshinter) and sfnt module |
| `freetype-woff-cov` | woff | FreeType 2.15.0, its WOFF reader, with the TrueType and CFF drivers and the sfnt module |
| `freetype-woff2-cov` | woff2 | FreeType 2.15.0, its WOFF2 reader, with the TrueType and CFF drivers and the sfnt module |
| `freetype-pcf-cov` | pcf | FreeType 2.15.0, its PCF driver |
| `ots-ttf-cov`, `ots-otf-cov`, `ots-woff-cov`, `ots-woff2-cov` | ttf, otf, woff, woff2 | OTS 9.3.0, all of its own code, each with the real files of its format |
| `qpdf-cov` | pdf | qpdf 12.2.0, libqpdf's reading code (what `qpdf --check` runs) |
| `msgpack-c-cov` | msgpack | msgpack-c 6.1.0, its unpacker |
| `tomlplusplus-cov` | toml | toml++ 3.4.0, its parser |
| `libyaml-cov` | yaml | libyaml 0.2.5, its parser and loader |
| `libical-cov` | ics | libical 3.0.20, its parser, its values and its recurrence rules |
| `nifti-clib-cov` | nii | nifti_clib 3.0.1, its NIfTI-2 reader, which reads NIfTI-1 too |
| `openssl-asn1-cov` | der | OpenSSL 3.5.9, its ASN.1 parser (what `openssl asn1parse` runs) |
| `c-ares-cov` | dns | c-ares 1.34.5, its DNS message parser |
| `ffmpeg-aiff-cov`, `ffmpeg-au-cov`, `ffmpeg-caf-cov`, `ffmpeg-voc-cov`, `ffmpeg-wv-cov`, `ffmpeg-mkv-cov`, `ffmpeg-mp4-cov` | aiff, au, caf, voc, wv, mkv, mp4 | FFmpeg n9.0.2, each its demuxer and the decoders of its sound |
| `libsndfile-aiff-cov`, `libsndfile-au-cov`, `libsndfile-caf-cov`, `libsndfile-voc-cov` | aiff, au, caf, voc | libsndfile 1.2.2, each its reader and its codecs |
| `wavpack-cov` | wv | WavPack 5.8.1, libwavpack's reading code |
| `midicsv-cov` | mid | midicsv 1.1, the program itself |

On Debian or Ubuntu: `apt install imagemagick ffmpeg libjpeg-turbo-progs libtiff-tools webp giflib-tools pngcheck librsvg2-bin libjxl-tools
flac mpg123 faad vorbis-tools libarchive-tools 7zip 7zip-rar unzip cpio cabextract unrar arj unar libxml2-utils expat libxerces-c-samples jq
yajl-tools nodejs opentype-sanitizer woff2 woff-tools pcf2bdf qpdf poppler-utils mupdf-tools nifti-bin sox mkvtoolnix wavpack midicsv
gstreamer1.0-tools gstreamer1.0-plugins-good gstreamer1.0-plugins-bad` (`unrar` and `7zip-rar` are in Debian's non-free and Ubuntu's multiverse), and `pip install Pillow pillow-heif soundfile cbor2 cbor-diag fonttools brotli pypdf pikepdf msgpack msgspec tomlkit rtoml
pyyaml ruamel.yaml icalendar ics nibabel pyasn1 asn1crypto dnspython dnslib mutagen mido`. `fanbase targets` says which of them can run on your machine.

**Where a target runs.** On a pull request (`evaluate.yml`), with a read-only token and no secrets, because a pull
request from a fork brings its own targets. On `main`, once a week and by hand (`evaluate-main.yml`), in a job that
also has no secrets: the only job that has them (the one that mails the private record) runs none of the registry's
code.

**When a target crashes or hangs on a file.** That may be a bug in the parser that is not fixed yet, so it is never
public. A public report counts it as an error and says no more (`--hide-crashes`); on `main` the details go into an
encrypted file for the one who reports it (see [CONTRIBUTING.md](../CONTRIBUTING.md)). Do not describe such a file, or
paste it, in a pull request or an issue. Run the parser itself as the target (`run: [djpeg, ..., "{file}"]`), not
through a shell wrapper that turns a signal into an exit status: a crash is only seen as one if the process is killed
by the signal. A limit that the library sets on itself (Pillow's "decompression bomb" error) is a `resource-limit`,
and is not a crash.
