#!/bin/sh
# One small program for each library, that reads a file with it and says whether the library took it: exit 0 if it
# did, 1 if the library said no. They are compiled without counting, and linked with the libraries that count.
set -eu

SRC=/opt/cov/src BUILD=/opt/cov/build PREFIX=/opt/cov/prefix BIN=/opt/cov/bin HARNESS=/opt/cov/harness
mkdir -p "$BIN"

harness() { # name source include-flags libs...
    name=$1; source=$2; includes=$3; shift 3
    mkdir -p "$BUILD/$name-harness"
    gcc -O0 -g -c "$HARNESS/$source" -o "$BUILD/$name-harness/$name.o" $includes
    gcc "$BUILD/$name-harness/$name.o" -o "$BIN/$name-harness" "$@" -lgcov
}

harness png png.c "-I$PREFIX/libpng/include" "$PREFIX/libpng/lib/libpng16.a" -lz -lm
harness jpeg jpeg.c "-I$PREFIX/libjpeg-turbo/include" "$PREFIX/libjpeg-turbo/lib/libjpeg.a" -lm
harness gif gif.c "-I$SRC/giflib" "$SRC/giflib/libgif.a"
harness tiff tiff.c "-I$PREFIX/libtiff/include" "$PREFIX/libtiff/lib/libtiff.a" -ljpeg -lz -llzma -lzstd -lm
harness webp webp.c "-I$PREFIX/libwebp/include" "$PREFIX/libwebp/lib/libwebpdemux.a" "$PREFIX/libwebp/lib/libwebp.a" \
    "$PREFIX/libwebp/lib/libsharpyuv.a" -lm -lpthread

# stb_image is one header: the program is the library, so it is the one that counts
mkdir -p "$BUILD/stb-bmp"
gcc --coverage -O0 -g -I"$SRC/stb" -c "$HARNESS/bmp.c" -o "$BUILD/stb-bmp/bmp.o"
gcc "$BUILD/stb-bmp/bmp.o" -o "$BIN/bmp-harness" -lm --coverage
for format in tga psd hdr; do
    gcc --coverage -O0 -g -I"$SRC/stb" -c "$HARNESS/$format.c" -o "$BUILD/stb-$format/$format.o"
    gcc "$BUILD/stb-$format/$format.o" -o "$BIN/$format-harness" -lm --coverage
done
# qoi.h too
gcc --coverage -O0 -g -I"$SRC/qoi" -c "$HARNESS/qoi.c" -o "$BUILD/qoi/qoi.o"
gcc "$BUILD/qoi/qoi.o" -o "$BIN/qoi-harness" --coverage

harness heic heic.c "-I$PREFIX/libheif/include" "$PREFIX/libheif/lib/libheif.a" -lde265 -lkvazaar -ljpeg -lbrotlidec -lbrotlienc \
    -lbrotlicommon -lz -lstdc++ -lm -lpthread
harness jxl jxl.c "-I$PREFIX/libjxl/include" "$PREFIX/libjxl/lib/libjxl.a" "$PREFIX/libjxl/lib/libjxl_cms.a" "$PREFIX/libjxl/lib/libhwy.a" \
    "$PREFIX/libjxl/lib/libbrotlidec.a" "$PREFIX/libjxl/lib/libbrotlienc.a" "$PREFIX/libjxl/lib/libbrotlicommon.a" -lstdc++ -lm -lpthread
# one program for the three formats FFmpeg's decoders are built for
harness ffmpeg ffmpeg.c "-I$PREFIX/ffmpeg/include" "$PREFIX/ffmpeg/lib/libavformat.a" "$PREFIX/ffmpeg/lib/libavcodec.a" \
    "$PREFIX/ffmpeg/lib/libavutil.a" -lm -lpthread
# and one for the five sound formats of the other FFmpeg build
# the same program again, for the image formats of the third FFmpeg build
harness ffmpeg-image ffmpeg.c "-I$PREFIX/ffmpeg-image/include" "$PREFIX/ffmpeg-image/lib/libavformat.a" \
    "$PREFIX/ffmpeg-image/lib/libavcodec.a" "$PREFIX/ffmpeg-image/lib/libavutil.a" -lz -lm -lpthread
harness ffmpeg-audio ffmpeg-audio.c "-I$PREFIX/ffmpeg-audio/include" "$PREFIX/ffmpeg-audio/lib/libavformat.a" \
    "$PREFIX/ffmpeg-audio/lib/libavcodec.a" "$PREFIX/ffmpeg-audio/lib/libswresample.a" "$PREFIX/ffmpeg-audio/lib/libavutil.a" -lm -lpthread

# NanoSVG is one header too: the program is the library, so it is the one that counts
mkdir -p "$BUILD/nanosvg"
gcc --coverage -O0 -g -I"$SRC/nanosvg" -c "$HARNESS/svg.c" -o "$BUILD/nanosvg/svg.o"
gcc "$BUILD/nanosvg/svg.o" -o "$BIN/svg-harness" -lm --coverage

# one program for the seven archive formats libarchive reads, which is told which of them a file is
harness archive archive.c "-I$PREFIX/libarchive/include" "$PREFIX/libarchive/lib/libarchive.a" -lz -lbz2 -llzma -lzstd

# 7-Zip is its own program, and the one that counts, as it is: under a name of its own, so that it is not taken for the
# 7-Zip the system has
ln -sf "$PREFIX/7zip/bin/7zz" "$BIN/7zz-cov"

# the data formats: XML with libxml2 and with Expat, JSON with json-c, CBOR with libcbor
harness xml xml.c "-I$PREFIX/libxml2/include/libxml2" "$PREFIX/libxml2/lib/libxml2.a" -lm
harness expat expat.c "-I$PREFIX/expat/include" "$PREFIX/expat/lib/libexpat.a"
harness json json.c "-I$PREFIX/json-c/include" "$PREFIX/json-c/lib/libjson-c.a"
harness cbor cbor.c "-I$PREFIX/libcbor/include" "$PREFIX/libcbor/lib/libcbor.a"

# the fonts: one program for every format FreeType reads; OTS is its own program (ots-sanitize), which bin/ots-sanitize-cov runs
harness freetype freetype.c "-I$PREFIX/freetype/include/freetype2" "$PREFIX/freetype/lib/libfreetype.a" -lz -lbrotlidec -lm

# the compression formats: zlib (for gzip and zlib), libbzip2, liblzma, lzlib, liblz4, libzstd, and Snappy
harness zlib zlib.c "-I$PREFIX/zlib/include" "$PREFIX/zlib/lib/libz.a"
harness bzip2 bzip2.c "-I$SRC/bzip2" "$SRC/bzip2/libbz2.a"
harness xz xz.c "-I$PREFIX/xz/include" "$PREFIX/xz/lib/liblzma.a" -lpthread
harness lzlib lzlib.c "-I$SRC/lzlib" "$SRC/lzlib/liblz.a"
harness lz4 lz4.c "-I$SRC/lz4/lib" "$SRC/lz4/lib/liblz4.a"
harness zstd zstd.c "-I$SRC/zstd/lib" "$SRC/zstd/lib/libzstd.a" -lpthread
harness snappy snappy.c "-I$PREFIX/snappy/include" "$PREFIX/snappy/lib/libsnappy.a" -lstdc++ -lm

# PDF with libqpdf (the way `qpdf --check` reads a file), MessagePack with msgpack-c, TOML with toml++, YAML with
# libyaml, iCalendar with libical, NIfTI with nifti_clib, ASN.1 DER with OpenSSL, DNS messages with c-ares
harness pdf pdf.cc "-std=c++20 -I$SRC/qpdf/include" "$BUILD/qpdf/libqpdf/libqpdf.a" -ljpeg -lz -lstdc++ -lm
harness msgpack msgpack.c "-I$PREFIX/msgpack-c/include" "$PREFIX/msgpack-c/lib/libmsgpack-c.a"
harness toml toml.cc "-std=c++17 -I$SRC/tomlplusplus/include" "$BUILD/tomlplusplus/libtomlplusplus.a" -lstdc++ -lm
harness yaml yaml.c "-I$PREFIX/libyaml/include" "$PREFIX/libyaml/lib/libyaml.a"
harness ical ical.c "-I$PREFIX/libical/include" "$PREFIX/libical/lib/libical.a" -lpthread -lm
harness nifti nifti.c "-I$PREFIX/nifti_clib/include/nifti" "$PREFIX/nifti_clib/lib/libnifti2.a" "$PREFIX/nifti_clib/lib/libznz.a" -lz -lm
harness der der.c "-I$BUILD/openssl/include -I$SRC/openssl/include" "$BUILD/openssl/libcrypto.a" -lpthread
harness dns dns.c "-I$PREFIX/c-ares/include" "$PREFIX/c-ares/lib/libcares.a"

# AIFF, Sun AU, CAF, Creative Voice, WavPack, Matroska and MP4 with the fourth FFmpeg build (the program of the
# second, its sound decoded); AIFF, AU, CAF and VOC with libsndfile; WavPack with libwavpack. midicsv is its own program
harness ffmpeg-media ffmpeg-audio.c "-I$PREFIX/ffmpeg-media/include" "$PREFIX/ffmpeg-media/lib/libavformat.a" \
    "$PREFIX/ffmpeg-media/lib/libavcodec.a" "$PREFIX/ffmpeg-media/lib/libswresample.a" "$PREFIX/ffmpeg-media/lib/libavutil.a" \
    -lz -lm -lpthread
harness sndfile sndfile.c "-I$PREFIX/libsndfile/include" "$PREFIX/libsndfile/lib/libsndfile.a" -lm
harness wavpack wavpack.c "-I$PREFIX/wavpack/include" "$PREFIX/wavpack/lib/libwavpack.a" -lm

echo "built:"; ls "$BIN"
