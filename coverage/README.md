# Measuring how much of a parser the files reach

`fanbase evaluate --coverage` asks how much of a library's own code the files of a spec run, compared with a few real
files, and how that grows with the number of files (see the
[fanbase-cli README](https://github.com/fandango-fuzzer/fanbase-cli#how-much-of-a-parser-the-files-reach---coverage)).
For that the libraries have to be built so that what runs is counted. This folder is the recipe, and CI uses the image
it makes so that nothing is compiled on every run.

| library | version | pinned as | what is counted (library's own reading code) |
|---|---|---|---|
| libpng | 1.6.59 | commit `cd952f4` of `v1.6.59` | `png*.c` without the writing code and `pngpread.c` |
| libjpeg-turbo | 3.2.0 | commit `c85e6b9` of `3.2.0` | the decompressor (`jd*.c`, `jerror`, `jmemmgr`, `jutils`, ...), no SIMD |
| giflib | 5.2.2 | SHA-256 of the tarball | `dgif_lib`, `gifalloc`, `gif_err`, `gif_hash` |
| libtiff | 4.7.2 | commit `d01a94b` of `v4.7.2` | `libtiff/tif_*.c` without the writing code and the rarely used codecs |
| libwebp | 1.6.0 | commit `4fa2191` of `v1.6.0` | `src/dec`, `src/dsp` (C only, no SIMD), `src/utils`, `src/demux` |
| stb_image | `2c980bb` | SHA-256 of the file | the header, compiled four times: for BMP only, TGA only, PSD only and Radiance HDR only (`stb-bmp`, `stb-tga`, `stb-psd`, `stb-hdr`) |
| qoi.h | `ffb2d2c` | SHA-256 of the file | the reference QOI decoder, one header (`qoi`) |
| libheif | 1.23.6 | commit `f81f28a` of `v1.23.6` | `libheif/` without the C API, the encoders and plugin loading; HEVC is decoded by the system's libde265, which is not counted |
| libjxl | 0.12.0 | commit `a7a9c78` of `v0.12.0` | the decoder, `lib/jxl` (what `jxl_dec` is made of); highway, brotli and skcms are the ones its commit pins, and highway is built without SIMD |
| FFmpeg | n9.0.2 | commit `946fcce` of `n9.0.2` | the decoders of PPM (`pnm*`), XBM and XPM, from a build that has only those; one build, counted as three libraries (`ffmpeg-pnm`, `ffmpeg-xbm`, `ffmpeg-xpm`) |
| FFmpeg | n9.0.2 | the same commit, built again | for sound, from a second build that has only these: the demuxers of WAV, FLAC, Ogg, MP3 and AAC (ADTS) and their decoders (PCM, FLAC, Vorbis, MPEG audio, AAC; Opus is built so that Ogg Opus files are read, and not counted), counted as five libraries (`ffmpeg-wav`, `ffmpeg-flac`, `ffmpeg-ogg`, `ffmpeg-mp3`, `ffmpeg-aac`) |
| FFmpeg | n9.0.2 | the same commit, built a third time | for images, from a build that has only these: the decoders of TGA, QOI, Radiance HDR and PSD, and the ICO demuxer with the BMP and PNG decoders that its images take (with the system's zlib); counted as five libraries (`ffmpeg-tga`, `ffmpeg-qoi`, `ffmpeg-hdr`, `ffmpeg-psd`, and `ffmpeg-ico`: the demuxer and the BMP decoder) |
| NanoSVG | `239e102` | SHA-256 of the file | the header, which reads a document into shapes (it is lenient: the program refuses a document that has no size) |
| libarchive | 3.8.10 | commit `0c48412` of `v3.8.10` | the readers of 7z, ar, Cabinet, cpio, RAR (and RAR 5), tar and ZIP, with the PPMd and BLAKE2 code they use; one build, counted as seven libraries (`libarchive-7z`, `-ar`, `-cab`, `-cpio`, `-rar`, `-tar`, `-zip`), and its program enables only the reader of the format it is told. The decompressors it calls into (zlib, bzip2, liblzma, zstd) are the system's |
| 7-Zip | 26.05 | commit `b88c6bc` of `26.05` | for ARJ, which libarchive does not read: its console program (`7zz`) with every format, of which only the ARJ reader and its LZH decoder are counted (`7zip-arj`), and its readers of gzip, bzip2, xz, Unix compress and Zstandard with their decoders (`7zip-gz`, `-bz2`, `-xz`, `-z`, `-zst`); the program is the one that counts, as it is |
| libxml2 | 2.15.4 | commit `9649899` of `v2.15.4` | its parser: `parser.c`, `parserInternals.c`, `SAX2.c`, `entities.c`, `valid.c`, `tree.c`, `encoding.c`, `uri.c` and the dictionary, hash and string code they use; the program reads a document as `xmllint` does, without the network |
| Expat | 2.10.0 | commit `a70841d` of `R_2_10_0` | `xmlparse.c`, `xmlrole.c` and `xmltok.c` (with the files it includes); the program reads a document as `xmlwf` does |
| json-c | 0.19 | commit `aa716cd` of `json-c-0.19-20260627` | the tokener, the objects it builds, and the hash table, array and buffer code they use; the program reads strictly (RFC 8259, UTF-8 checked), and only white space may follow the value |
| libcbor | 0.14.0 | commit `6730c20` of `v0.14.0` | the decoder (`cbor_load`, the streaming decoder, the loaders and builder callbacks) and the item code it uses, not the encoders; the program refuses data after the item |
| FreeType | 2.15.0 | commit `37515cf` of `VER-2-15-0` | for the fonts: its TrueType driver, its CFF driver (with psaux and pshinter), its sfnt module with the WOFF and WOFF2 readers, and its PCF driver, built with the system's zlib and Brotli; one build, counted as five libraries (`freetype-ttf`, `-otf`, `-woff`, `-woff2`, `-pcf`), each the drivers its format is read with. The program opens every face, and loads, hints and renders every glyph; the rasterizers are not counted |
| OTS | 9.3.0 | commit `884861e` of `v9.3.0` | the OpenType Sanitizer, for TrueType, OpenType, WOFF and WOFF2: all of its own code (`src/`), with the system's woff2, Brotli, zlib and lz4, which are not counted; its program (`ots-sanitize`) is the one that counts, as it is |
| zlib | 1.3.2 | commit `da607da` of `v1.3.2` | inflate (`inflate.c`, `inftrees.c`, `inffast.c`) and the Adler-32, CRC-32 and utility code it uses, not deflate; counted as two libraries, `zlib-gz` (the program reads the members of a gzip file one after the other, as gzip does) and `zlib` (one zlib stream, and nothing after it) |
| bzip2 | 1.0.8 | commit `6a8690f` of `bzip2-1.0.8` | the decompressor (`decompress.c`, `huffman.c`, `bzlib.c`, the tables), not the compressor; the program reads every stream |
| XZ Utils | 5.8.4 | commit `d3e650e` of `v5.8.4` | liblzma's .xz decoder: the stream, block and index decoders, the LZMA2, LZMA, Delta and BCJ decoders, and the checks; not the encoders, nor the .lzma, lzip and raw decoders. The program reads concatenated streams, as xz does |
| lzlib | 1.16 | SHA-256 of the tarball | the decoder (`decoder.c`, `cbuffer.c`, `lzlib.c`), not the encoder |
| LZ4 | 1.10.0 | commit `ebb370c` of `v1.10.0` | `lz4.c`, `lz4frame.c` and `xxhash.c` (which hold the compressors too); the program reads frames with LZ4F, and legacy frames block by block, as the lz4 tool does |
| Zstandard | 1.5.7 | commit `f8745da` of `v1.5.7` | the decompressor (`lib/decompress`, and the common code it uses), in C (not its assembly), without the decoders of the legacy formats |
| Snappy | 1.3.1 | commit `9c28114` of `1.3.1` | the library (`snappy.cc` and its C interface), without BMI2 and SSSE3; the program reads the framing format and checks every CRC-32C, and only the library's decoding is counted |
| ncompress | 5.0 | commit `e77a84c` of `v5.0` | `compress.c`, the program itself, which decompresses with `-d` and counts as it is |
| qpdf | 12.2.0 | commit `856d32c` of `v12.2.0` | libqpdf's reading code: the parser and tokenizer, the cross-reference tables and streams, object streams, the objects, the stream decoders (Flate, LZW, ASCII hex and 85, run length, the PNG and TIFF predictors, DCT, with the system's zlib and libjpeg, which are not counted), decryption with its own crypto, the linearization checks, and the pages; not the writer, the job and command-line code, or JSON. The program does what `qpdf --check` does, through the same code, and a warning rejects a file |
| msgpack-c | 6.1.0 | commit `4458801` of `c-6.1.0` | the unpacker (`unpack.c` and the template it includes) and the zone it allocates in; the program refuses data after the object |
| toml++ | 3.4.0 | commit `3017243` of `v3.4.0` | the parser and the tables, arrays and values it builds (`include/toml++/impl/`), compiled once as a library with its own `src/toml.cpp`; not the formatters or the path queries |
| libyaml | 0.2.5 | commit `2c891fc` of `0.2.5` | the reader, scanner, parser and loader; the program loads every document into nodes |
| libical | 3.0.20 | commit `57ce340` of `v3.0.20` | the parser, the components, properties, parameters and values, times, durations and periods, time zones (its own data) and recurrence rules; the program expands every rule (up to 100 occurrences, for half a second at most) and refuses a file that libical marks with X-LIC-ERROR. The accessors that libical generates at build time are not counted |
| nifti_clib | 3.0.1 | commit `96b9954` of `v3.0.1` | `nifti2_io.c`, the NIfTI-2 library, which reads NIfTI-1 too, and `znzlib.c`, with the system's zlib; the program reads the header, the extensions and the voxels |
| OpenSSL | 3.5.9 | commit `45e844f` of `openssl-3.5.9` | its ASN.1 parser (`asn1_parse.c`, `asn1_lib.c`), the template decoder it decodes integers, strings and objects with (`tasn_dec.c`, `tasn_utl.c`, `a_int.c`, `a_object.c`), and the names of objects (`obj_dat.c`); libcrypto is built in C, without assembly. The program does what `openssl asn1parse -inform DER` does |
| c-ares | 1.34.5 | commit `d3a507e` of `v1.34.5` | its DNS records: the parser, the names (with compression), the records and their fields, and character strings (`src/lib/record/`, not the writer); the program reads back every field of every record |
| FFmpeg | n9.0.2 | the same commit, built a fourth time | for AIFF, Sun AU, CAF, Creative Voice, WavPack, Matroska and MP4, from a build that has only their demuxers and the decoders of their sound (PCM, A-law and mu-law, IMA, G.726, G.722 and Creative ADPCM, ALAC, WavPack, Opus and FLAC), with the system's zlib; counted as seven libraries (`ffmpeg-aiff`, `-au`, `-caf`, `-voc`, `-wv`, `-mkv`, `-mp4`), each its demuxer and the decoders of its sound (Opus and FLAC are built so that the files are read, and not counted) |
| libsndfile | 1.2.2 | commit `72f6af1` of `1.2.2` | for AIFF, Sun AU, CAF and Creative Voice, without its external codecs; one build, counted as four libraries (`libsndfile-aiff`, `-au`, `-caf`, `-voc`), each its reader and the codecs its format has (PCM, floats, A-law and mu-law, IMA ADPCM, G.72x, ALAC); the program reads every frame |
| WavPack | 5.8.1 | commit `4827b98` of `5.8.1` | libwavpack's reading code (opening, unpacking, the entropy decoder, decorrelation, floats, DSD, tags), not the encoder; the program unpacks every block and checks its CRC, as `wvunpack -v` does |
| midicsv | 1.1 | SHA-256 of the tarball | `midicsv.c` and `midio.c`, the program itself, which reads a Standard MIDI File into CSV and counts as it is |

Everything is compiled with `gcc --coverage -O0` (`g++` for libheif, libjxl, 7-Zip, OTS, Snappy, qpdf and toml++). Each library has a small program (`harness/`) that reads a file the
way an application does and exits 0 if the library took it, 1 if it said no, and a name in `libs.json` that says which
files count (`include` and `exclude`, patterns on the path from the library's source folder; `objects`, if the build also
makes objects that are not for reading, says which of them gcov is asked about). `cov-reset LIB` clears
the counters, and `cov-snapshot LIB` asks gcov about every object that was built, so that code that never ran is in the
total, and prints what ran as JSON. The real files are made at build time, with ImageMagick, from its built-in picture
(`make-seeds.sh`): several encodings of each format, so that they reach different parts of a library. HEIC is made by libheif's
own `heif-enc` (HEVC by kvazaar), JPEG XL by `cjxl`, and the sound files by the system's FFmpeg from two tones (with LAME, libvorbis and libopus for MP3, Vorbis and Opus); the SVG files are written by hand (`seeds/svg/`), because no tool makes
a vector drawing from a picture. The archives are made from a small tree of files by the tools that write them (Info-ZIP's zip, 7-Zip, GNU tar and cpio,
binutils' ar and bsdtar, gcab, ARJ), in several of their variants; RAR, which no free tool writes, comes from the archives that libarchive's own tests read
(made by WinRAR; the ones that are about bugs are left out). The XML files are written by hand (`seeds/xml/`), and the SVG
ones count too; JSON is made by Python's `json` from a few kinds of data, and CBOR by cbor2 from Python values, with
the examples of RFC 8949's appendix A. The fonts are parts of DejaVu (TrueType) and GNU FreeFont (CFF), cut by fontTools'
subsetter, and Cantarell, a variable font with CFF2 outlines; WOFF and WOFF2 are made from them by the reference encoders
(`sfnt2woff`, Google's `woff2_compress`) and by fontTools, and PCF fonts are X11's misc fonts, and one of them written again
by `bdftopcf` with other paddings, scan units and byte and bit orders. The compressed files are the same data (this
image's harnesses, as text, zeros, and bytes from a seeded random) compressed by each format's own tools (gzip, bzip2, xz,
lzip, lz4, zstd, ncompress, Python's zlib and python-snappy), at their fastest and their best, and with the options that
change what is in a file (names, checks, filters, blocks, more than one member). The PDF files are drawings written by cairo
(`rsvg-convert`, from the SVG files), a page written by MuPDF (`mutool create`) and pictures written by Pillow, and the
same files written again by qpdf and MuPDF: with object and cross-reference streams, linearized, uncompressed, as QDF,
encrypted (AES-256, AES-128 and RC4) and cleaned. MessagePack is written by msgpack and msgspec, from values at the edges of
each of its forms; TOML by tomlkit and rtoml; YAML by PyYAML, in each of its styles, and by ruamel.yaml; iCalendar by
icalendar (recurrence rules of every frequency, a time zone, to-dos, journals, alarms) and by ics.py; NIfTI by NiBabel
(NIfTI-1 and NIfTI-2, each data type, scaling, extensions, big-endian); ASN.1 DER by OpenSSL (values of every type from
its generator, keys, a certificate, a certificate request, EC parameters, a signed CMS message); and DNS messages by
dnspython and dnslib (queries, and answers with records of many types and EDNS options). AIFF, Sun AU, CAF and Creative Voice are made from the same two tones by FFmpeg, SoX and libsndfile, in the sample formats and compressions each of them writes; WavPack by its own encoder, in each of its modes; Matroska and WebM by mkvmerge and FFmpeg (with chapters, tags, an attachment and compression); MP4 by FFmpeg (ALAC, PCM, floats, Opus, FLAC, and fragmented); and MIDI by csvmidi and mido.

What this does not tell: it is *line* and *branch* coverage of the reading path, with the library compiled without
optimisation and without SIMD; codecs a library calls into (zlib, the JPEG codec libtiff uses) are the system's and not
counted; and a high number says the files run much of the code, not that they run it with the values that break it.

```bash
docker build -t fanbase-coverage coverage/                      # about ten minutes
docker run --rm -v "$PWD":/registry -w /registry fanbase-coverage \
    fanbase evaluate png --coverage-only -n 1000 --curve 1,10,100,1000 --hide-crashes
```

`.github/workflows/coverage-image.yml` builds the image and publishes it as `ghcr.io/fandango-fuzzer/fanbase-coverage`
(on a change to this folder on `main`, or by hand); `.github/workflows/quality.yml` uses it, once a week. The package
has to be made public, and linked to this repository, once, in its settings on GitHub, for the pull to need no login.

## Adding a library

1. Pin its source in `build-libs.sh` (a tag's commit, or an archive's hash) and build it with `$CFLAGS_COV`.
2. Add a program to `harness/` that reads one file and exits 0 or 1, and to `build-harness.sh`.
3. Add it to `libs.json`, and check what it counts: `cov-reset`, run the seeds, `cov-snapshot` — the total should be
   the library's reading code, and nothing else.
4. Add a `targets/<name>-cov/target.yml` like the others, and the seeds to `make-seeds.sh`.
