#!/bin/sh
# Builds the libraries the registry's formats are read by, from pinned sources, so that every line they run is
# counted (gcc --coverage, no optimisation), and one small program for each that reads a file with it.
# A source is pinned by the commit of its tag, or by the hash of its archive: what is built is what was read. A clone
# or a download that fails is tried again, and an archive may come from a second place: the hash says it is the same.
set -eu

SRC=/opt/cov/src BUILD=/opt/cov/build PREFIX=/opt/cov/prefix
CFLAGS_COV="--coverage -O0 -g"
mkdir -p "$SRC" "$BUILD" "$PREFIX"

pin_git() { # name url tag commit
    for try in 1 2 3; do
        git clone --quiet --depth 1 --branch "$3" "$2" "$SRC/$1" && break
        rm -rf "${SRC:?}/$1"
        [ "$try" = 3 ] && { echo "$1: could not clone $2" >&2; exit 1; }
        sleep 30
    done
    [ "$(git -C "$SRC/$1" rev-parse HEAD)" = "$4" ] || { echo "$1 $3 is not the commit $4" >&2; exit 1; }
}

fetch() { # file sha256 url...: the file from the first url that gives it whole (each one tried a few times)
    file=$1; sum=$2; shift 2
    for url in "$@"; do
        if curl -fsSL --retry 3 --retry-all-errors --retry-delay 10 --connect-timeout 30 "$url" -o "$file" \
            && echo "$sum  $file" | sha256sum -c - > /dev/null 2>&1; then
            return 0
        fi
        echo "$file: not from $url" >&2
    done
    echo "$file: no source gave it" >&2
    exit 1
}

cmake_build() { # name [options...]
    name=$1; shift
    cmake -S "$SRC/$name" -B "$BUILD/$name" -G Ninja -DCMAKE_BUILD_TYPE=None \
        -DCMAKE_C_FLAGS="$CFLAGS_COV" -DCMAKE_EXE_LINKER_FLAGS=--coverage \
        -DCMAKE_INSTALL_PREFIX="$PREFIX/$name" -DCMAKE_INSTALL_LIBDIR=lib -DBUILD_SHARED_LIBS=OFF "$@" > "$BUILD/$name.cmake.log" 2>&1 \
        || { tail -30 "$BUILD/$name.cmake.log" >&2; exit 1; }
    cmake --build "$BUILD/$name" > "$BUILD/$name.build.log" 2>&1 || { tail -30 "$BUILD/$name.build.log" >&2; exit 1; }
    cmake --install "$BUILD/$name" > /dev/null
}

# --- libpng 1.6.59
pin_git libpng https://github.com/pnggroup/libpng v1.6.59 cd952f49f95bb27154ae77dbb103032d95f6e580
cmake_build libpng -DPNG_SHARED=OFF -DPNG_STATIC=ON -DPNG_TESTS=OFF -DPNG_TOOLS=OFF -DPNG_HARDWARE_OPTIMIZATIONS=OFF

# --- libjpeg-turbo 3.2.0
pin_git libjpeg-turbo https://github.com/libjpeg-turbo/libjpeg-turbo 3.2.0 c85e6b905bf237038faa936dab160ebfc5da0344
cmake_build libjpeg-turbo -DENABLE_SHARED=0 -DENABLE_STATIC=1 -DWITH_SIMD=0 -DWITH_TURBOJPEG=0 -DWITH_JAVA=0

# --- giflib 5.2.2 (a tarball: its git has no release tags), from SourceForge or, the same file, from Debian's archive
fetch /tmp/giflib.tar.gz be7ffbd057cadebe2aa144542fd90c6838c6a083b5e8a9048b8ee3b66b29d5fb \
    "https://sourceforge.net/projects/giflib/files/giflib-5.2.2.tar.gz/download" \
    "https://deb.debian.org/debian/pool/main/g/giflib/giflib_5.2.2.orig.tar.gz"
mkdir -p "$SRC/giflib" && tar -xzf /tmp/giflib.tar.gz -C "$SRC/giflib" --strip-components=1 && rm /tmp/giflib.tar.gz
make -C "$SRC/giflib" CFLAGS="$CFLAGS_COV -fPIC -std=gnu99" libgif.a > "$BUILD/giflib.build.log" 2>&1 || { tail -30 "$BUILD/giflib.build.log" >&2; exit 1; }

# --- libtiff 4.7.2 (the codecs it calls into are the system's: only libtiff's own code is counted)
pin_git libtiff https://gitlab.com/libtiff/libtiff v4.7.2 d01a94be176f5f6a87f7ee1c0b32e65416aa2b4d
cmake_build libtiff -Dtiff-tools=OFF -Dtiff-tests=OFF -Dtiff-contrib=OFF -Dtiff-docs=OFF -Dtiff-opengl=OFF -Dtiff-cxx=OFF \
    -Dlibdeflate=OFF -Djbig=OFF -Dlerc=OFF -Dwebp=OFF -Dzstd=ON -Dlzma=ON -Djpeg=ON -Dzlib=ON

# --- libwebp 1.6.0
pin_git libwebp https://github.com/webmproject/libwebp v1.6.0 4fa21912338357f89e4fd51cf2368325b59e9bd9
cmake_build libwebp -DWEBP_ENABLE_SIMD=OFF -DWEBP_BUILD_ANIM_UTILS=OFF -DWEBP_BUILD_CWEBP=OFF -DWEBP_BUILD_DWEBP=OFF \
    -DWEBP_BUILD_GIF2WEBP=OFF -DWEBP_BUILD_IMG2WEBP=OFF -DWEBP_BUILD_VWEBP=OFF -DWEBP_BUILD_WEBPINFO=OFF \
    -DWEBP_BUILD_WEBPMUX=OFF -DWEBP_BUILD_EXTRAS=OFF -DWEBP_BUILD_LIBWEBPMUX=OFF

# --- stb_image (one header, at a pinned commit; BMP only, so that what is counted is BMP's code)
mkdir -p "$SRC/stb" "$BUILD/stb-bmp"
fetch "$SRC/stb/stb_image.h" 594c2fe35d49488b4382dbfaec8f98366defca819d916ac95becf3e75f4200b3 \
    "https://raw.githubusercontent.com/nothings/stb/2c980bb59875b0d32144a71867fbdebb2f77cd20/stb_image.h"
# and compiled again for TGA, PSD and Radiance HDR, one format each
mkdir -p "$BUILD/stb-tga" "$BUILD/stb-psd" "$BUILD/stb-hdr"

# --- qoi.h, the reference QOI decoder (one header, at a pinned commit; the program is the library, as with stb_image)
mkdir -p "$SRC/qoi" "$BUILD/qoi"
fetch "$SRC/qoi/qoi.h" 7de6fca1a285b1c20d38f2723dec8b774eb9f144edb9710800a95feeea09375a \
    "https://raw.githubusercontent.com/phoboslab/qoi/ffb2d2cb74a1de60819b21b939f7209aa53e91c1/qoi.h"

# --- libheif 1.23.6 (HEVC is decoded by the system's libde265, and the real files are made with kvazaar: codecs the
# library calls into are not counted; the tools are built to make those files)
pin_git libheif https://github.com/strukturag/libheif v1.23.6 f81f28ac014b1c28dee483ac45b72c6b05bc421a
cmake_build libheif -DCMAKE_CXX_FLAGS="$CFLAGS_COV" -DENABLE_PLUGIN_LOADING=OFF -DBUILD_TESTING=OFF -DWITH_EXAMPLES=ON -DWITH_FUZZERS=OFF \
    -DWITH_GDK_PIXBUF=OFF -DWITH_LIBDE265=ON -DWITH_LIBDE265_PLUGIN=OFF -DWITH_KVAZAAR=ON -DWITH_KVAZAAR_PLUGIN=OFF -DWITH_X265=OFF \
    -DWITH_AOM_DECODER=OFF -DWITH_AOM_ENCODER=OFF -DWITH_DAV1D=OFF -DWITH_RAV1E=OFF -DWITH_SvtEnc=OFF \
    -DWITH_OpenJPEG_DECODER=OFF -DWITH_OpenJPEG_ENCODER=OFF -DWITH_JPEG_DECODER=ON -DWITH_JPEG_ENCODER=ON -DWITH_UNCOMPRESSED_CODEC=ON

# --- libjxl 0.12.0 (with the highway, brotli and skcms that its own commit pins, and one instruction set: no SIMD)
pin_git libjxl https://github.com/libjxl/libjxl v0.12.0 a7a9c787341cf703dede03c2009fa460cae5e5df
git -C "$SRC/libjxl" submodule update --init --quiet --depth 1 third_party/skcms third_party/highway third_party/brotli
cmake_build libjxl -DCMAKE_CXX_FLAGS="$CFLAGS_COV -DHWY_COMPILE_ONLY_EMU128" -DBUILD_TESTING=OFF \
    -DJPEGXL_ENABLE_TOOLS=OFF -DJPEGXL_ENABLE_DOXYGEN=OFF -DJPEGXL_ENABLE_MANPAGES=OFF -DJPEGXL_ENABLE_BENCHMARK=OFF \
    -DJPEGXL_ENABLE_EXAMPLES=OFF -DJPEGXL_ENABLE_JNI=OFF -DJPEGXL_ENABLE_SJPEG=OFF -DJPEGXL_ENABLE_OPENEXR=OFF \
    -DJPEGXL_ENABLE_PLUGINS=OFF -DJPEGXL_ENABLE_VIEWERS=OFF -DJPEGXL_ENABLE_JPEGLI=OFF -DJPEGXL_ENABLE_JPEGLI_LIBJPEG=OFF \
    -DJPEGXL_ENABLE_AVX512=OFF -DJPEGXL_ENABLE_AVX512_ZEN4=OFF -DJPEGXL_ENABLE_AVX512_SPR=OFF \
    -DJPEGXL_ENABLE_SKCMS=ON -DJPEGXL_BUNDLE_SKCMS=ON

# --- FFmpeg n9.0.2, with the decoders of PPM, XBM and XPM and nothing else (its tag is an annotated one: this is its commit)
pin_git ffmpeg https://github.com/FFmpeg/FFmpeg n9.0.2 946fcce07b6dcd0331c8cc609192aeff5e1924f8
mkdir -p "$BUILD/ffmpeg"
(cd "$BUILD/ffmpeg" && "$SRC/ffmpeg/configure" --prefix="$PREFIX/ffmpeg" --cc=gcc \
    --disable-everything --disable-autodetect --disable-programs --disable-doc --disable-network \
    --disable-avdevice --disable-avfilter --disable-swscale --disable-swresample \
    --disable-asm --disable-stripping --disable-debug --optflags=-O0 --extra-cflags="$CFLAGS_COV" --extra-ldflags=--coverage \
    --disable-shared --enable-static --enable-pic --enable-protocol=file \
    --enable-demuxer=image2,image_ppm_pipe,image_pbm_pipe,image_pgm_pipe,image_pam_pipe,image_xbm_pipe,image_xpm_pipe \
    --enable-parser=pnm --enable-decoder=ppm,pbm,pgm,pam,pgmyuv,xbm,xpm > "$BUILD/ffmpeg.configure.log" 2>&1) \
    || { tail -30 "$BUILD/ffmpeg.configure.log" >&2; exit 1; }
make -C "$BUILD/ffmpeg" -j"$(nproc)" > "$BUILD/ffmpeg.build.log" 2>&1 || { tail -30 "$BUILD/ffmpeg.build.log" >&2; exit 1; }
make -C "$BUILD/ffmpeg" install > /dev/null

# --- the same FFmpeg again, with the demuxers and decoders of WAV, FLAC, Ogg (Vorbis, Opus, FLAC), MP3 (layers I to III)
# and AAC (ADTS), in a build of its own, so that the one above stays as it is
mkdir -p "$BUILD/ffmpeg-audio"
(cd "$BUILD/ffmpeg-audio" && "$SRC/ffmpeg/configure" --prefix="$PREFIX/ffmpeg-audio" --cc=gcc \
    --disable-everything --disable-autodetect --disable-programs --disable-doc --disable-network \
    --disable-avdevice --disable-avfilter --disable-swscale \
    --disable-asm --disable-stripping --disable-debug --optflags=-O0 --extra-cflags="$CFLAGS_COV" --extra-ldflags=--coverage \
    --disable-shared --enable-static --enable-pic --enable-protocol=file \
    --enable-demuxer=wav,flac,ogg,mp3,aac --enable-parser=flac,vorbis,opus,mpegaudio,aac \
    --enable-decoder=pcm_u8,pcm_s16le,pcm_s24le,pcm_s32le,pcm_f32le,pcm_f64le,pcm_alaw,pcm_mulaw,flac,vorbis,opus,mp1float,mp2float,mp3float,aac \
    > "$BUILD/ffmpeg-audio.configure.log" 2>&1) || { tail -30 "$BUILD/ffmpeg-audio.configure.log" >&2; exit 1; }
make -C "$BUILD/ffmpeg-audio" -j"$(nproc)" > "$BUILD/ffmpeg-audio.build.log" 2>&1 || { tail -30 "$BUILD/ffmpeg-audio.build.log" >&2; exit 1; }
make -C "$BUILD/ffmpeg-audio" install > /dev/null

# --- the same FFmpeg a third time, with the decoders of TGA, QOI, Radiance HDR and PSD, and the ICO demuxer with the BMP
# and PNG decoders that the images of an icon take, in a build of its own, so that the two above stay as they are
mkdir -p "$BUILD/ffmpeg-image"
(cd "$BUILD/ffmpeg-image" && "$SRC/ffmpeg/configure" --prefix="$PREFIX/ffmpeg-image" --cc=gcc \
    --disable-everything --disable-autodetect --disable-programs --disable-doc --disable-network \
    --disable-avdevice --disable-avfilter --disable-swscale --disable-swresample \
    --disable-asm --disable-stripping --disable-debug --optflags=-O0 --extra-cflags="$CFLAGS_COV" --extra-ldflags=--coverage \
    --disable-shared --enable-static --enable-pic --enable-protocol=file --enable-zlib \
    --enable-demuxer=image2,image_qoi_pipe,image_psd_pipe,image_hdr_pipe,ico \
    --enable-decoder=targa,qoi,hdr,psd,bmp,png > "$BUILD/ffmpeg-image.configure.log" 2>&1) \
    || { tail -30 "$BUILD/ffmpeg-image.configure.log" >&2; exit 1; }
make -C "$BUILD/ffmpeg-image" -j"$(nproc)" > "$BUILD/ffmpeg-image.build.log" 2>&1 || { tail -30 "$BUILD/ffmpeg-image.build.log" >&2; exit 1; }
make -C "$BUILD/ffmpeg-image" install > /dev/null

# --- NanoSVG (one header, at a pinned commit; the program is the library, as with stb_image)
mkdir -p "$SRC/nanosvg" "$BUILD/nanosvg"
fetch "$SRC/nanosvg/nanosvg.h" e34fd5d084be106cea972d19ce5d27fd96d17ba89f8d06bdceee058420c8b2b0 \
    "https://raw.githubusercontent.com/memononen/nanosvg/239e102ec2c691f2902e20ace2ed36ee4a35cfe6/src/nanosvg.h"

# --- libarchive 3.8.10, for the archive formats (its tag is an annotated one: this is its commit); the decompressors it
# calls into (zlib, bzip2, liblzma, zstd) are the system's, and only its readers are counted
pin_git libarchive https://github.com/libarchive/libarchive v3.8.10 0c48412be2d94afe1859a807ea7896a18d8900bd
cmake_build libarchive -DENABLE_TEST=OFF -DENABLE_TAR=OFF -DENABLE_CPIO=OFF -DENABLE_CAT=OFF -DENABLE_UNZIP=OFF \
    -DENABLE_OPENSSL=OFF -DENABLE_MBEDTLS=OFF -DENABLE_NETTLE=OFF -DENABLE_CNG=OFF -DENABLE_LIBB2=OFF -DENABLE_LIBXML2=OFF \
    -DENABLE_EXPAT=OFF -DENABLE_PCREPOSIX=OFF -DENABLE_PCRE2POSIX=OFF -DENABLE_ACL=OFF -DENABLE_XATTR=OFF -DENABLE_ICONV=OFF \
    -DENABLE_LZ4=OFF -DENABLE_LZO=OFF -DENABLE_ZLIB=ON -DENABLE_BZip2=ON -DENABLE_LZMA=ON -DENABLE_ZSTD=ON

# --- 7-Zip 26.05, for ARJ, which libarchive does not read: its console program with every format (7zz), of which only the
# ARJ reader is counted. Its own makefile, with counting and without optimisation (the last -O wins)
pin_git 7zip https://github.com/ip7z/7zip 26.05 b88c6bc09339de32f7d18bbab900686b244f42ba
mkdir -p "$BUILD/7zip" "$PREFIX/7zip/bin"
make -C "$SRC/7zip/CPP/7zip/Bundles/Alone2" -f ../../cmpl_gcc.mak -j"$(nproc)" O="$BUILD/7zip" \
    CFLAGS_BASE_LIST="-c $CFLAGS_COV" LDFLAGS_STATIC_3=--coverage CFLAGS_WARN_WALL= LFLAGS_STRIP= > "$BUILD/7zip.build.log" 2>&1 \
    || { tail -30 "$BUILD/7zip.build.log" >&2; exit 1; }
cp "$BUILD/7zip/7zz" "$PREFIX/7zip/bin/7zz"

# --- libxml2 2.15.4, for XML (its tag is an annotated one: this is its commit); no Python, ICU, iconv, zlib or lzma
pin_git libxml2 https://gitlab.gnome.org/GNOME/libxml2.git v2.15.4 96498992efa48d52b0e8b83058bd88dbdaf153c1
cmake_build libxml2 -DLIBXML2_WITH_PYTHON=OFF -DLIBXML2_WITH_ICU=OFF -DLIBXML2_WITH_LZMA=OFF -DLIBXML2_WITH_ZLIB=OFF \
    -DLIBXML2_WITH_TESTS=OFF -DLIBXML2_WITH_PROGRAMS=OFF -DLIBXML2_WITH_ICONV=OFF -DLIBXML2_WITH_THREADS=OFF

# --- Expat 2.10.0, for XML too (its CMake project is in expat/, so not cmake_build)
pin_git expat https://github.com/libexpat/libexpat R_2_10_0 a70841d9ffa64ddde29ab824ed6305035ebe4c47
cmake -S "$SRC/expat/expat" -B "$BUILD/expat" -G Ninja -DCMAKE_BUILD_TYPE=None -DCMAKE_C_FLAGS="$CFLAGS_COV" \
    -DCMAKE_INSTALL_PREFIX="$PREFIX/expat" -DCMAKE_INSTALL_LIBDIR=lib -DEXPAT_SHARED_LIBS=OFF -DEXPAT_BUILD_TOOLS=OFF \
    -DEXPAT_BUILD_EXAMPLES=OFF -DEXPAT_BUILD_TESTS=OFF -DEXPAT_BUILD_DOCS=OFF -DEXPAT_BUILD_PKGCONFIG=OFF > "$BUILD/expat.cmake.log" 2>&1 \
    || { tail -30 "$BUILD/expat.cmake.log" >&2; exit 1; }
cmake --build "$BUILD/expat" > "$BUILD/expat.build.log" 2>&1 || { tail -30 "$BUILD/expat.build.log" >&2; exit 1; }
cmake --install "$BUILD/expat" > /dev/null

# --- json-c 0.19, for JSON
pin_git json-c https://github.com/json-c/json-c json-c-0.19-20260627 aa716cd8d663c976b99b0f30f102ee1d8ef63146
cmake_build json-c -DBUILD_TESTING=OFF -DBUILD_APPS=OFF -DDISABLE_EXTRA_LIBS=ON -DBUILD_STATIC_LIBS=ON

# --- libcbor 0.14.0, for CBOR
pin_git libcbor https://github.com/PJK/libcbor v0.14.0 6730c20ab487c0b4dc5fb3fea918937085355bac
cmake_build libcbor -DWITH_TESTS=OFF -DWITH_EXAMPLES=OFF -DSANITIZE=OFF

# --- FreeType 2.15.0, for the fonts (its tag is an annotated one: this is its commit); with the system's zlib, for WOFF,
# and Brotli, for WOFF2, without PNG, bzip2 and HarfBuzz, and with its error messages
pin_git freetype https://gitlab.freedesktop.org/freetype/freetype.git VER-2-15-0 37515cf56ba3349656049edbed89ffc6f6466f2d
cmake_build freetype -DFT_REQUIRE_ZLIB=ON -DFT_REQUIRE_BROTLI=ON -DFT_DISABLE_BZIP2=ON -DFT_DISABLE_PNG=ON -DFT_DISABLE_HARFBUZZ=ON \
    -DFT_ENABLE_ERROR_STRINGS=ON

# --- OTS 9.3.0, the OpenType Sanitizer, for TrueType, OpenType, WOFF and WOFF2 (its tag is an annotated one: this is its
# commit): its own program, ots-sanitize, is the one that counts. The libraries it uses (zlib, woff2 and brotli for WOFF2,
# lz4) are the system's, and only its own code is counted
pin_git ots https://github.com/khaledhosny/ots v9.3.0 884861e0103b41d7e9845fdaf9fd1e3c12819103
CFLAGS="$CFLAGS_COV" CXXFLAGS="$CFLAGS_COV" LDFLAGS=--coverage meson setup "$BUILD/ots" "$SRC/ots" --buildtype=plain \
    --wrap-mode=nofallback -Ddefault_library=static > "$BUILD/ots.setup.log" 2>&1 || { tail -30 "$BUILD/ots.setup.log" >&2; exit 1; }
meson compile -C "$BUILD/ots" ots-sanitize > "$BUILD/ots.build.log" 2>&1 || { tail -30 "$BUILD/ots.build.log" >&2; exit 1; }

# --- the compression formats: the library of each, with its decoder counted (7-Zip, above, reads gzip, bzip2, xz,
# Unix compress and Zstandard too)
# --- zlib 1.3.2, for gzip and zlib (its tag is an annotated one: this is its commit)
pin_git zlib https://github.com/madler/zlib v1.3.2 da607da739fa6047df13e66a2af6b8bec7c2a498
cmake_build zlib -DZLIB_BUILD_TESTING=OFF -DZLIB_BUILD_SHARED=OFF -DZLIB_BUILD_MINIZIP=OFF

# --- bzip2 1.0.8 (its tag is an annotated one: this is its commit); its makefile, in its source folder
pin_git bzip2 https://gitlab.com/bzip2/bzip2.git bzip2-1.0.8 6a8690fc8d26c815e798c588f796eabe9d684cf0
make -C "$SRC/bzip2" libbz2.a CFLAGS="$CFLAGS_COV -D_FILE_OFFSET_BITS=64" > "$BUILD/bzip2.build.log" 2>&1 \
    || { tail -30 "$BUILD/bzip2.build.log" >&2; exit 1; }

# --- XZ Utils 5.8.4, its liblzma, for .xz (its tag is an annotated one: this is its commit); no tools
pin_git xz https://github.com/tukaani-project/xz v5.8.4 d3e650e63c110e830fd5391e7f8b45df0b91d3da
cmake_build xz -DXZ_NLS=OFF -DXZ_TOOL_XZ=OFF -DXZ_TOOL_XZDEC=OFF -DXZ_TOOL_LZMADEC=OFF -DXZ_TOOL_LZMAINFO=OFF \
    -DXZ_TOOL_SCRIPTS=OFF -DXZ_DOC=OFF -DBUILD_TESTING=OFF

# --- lzlib 1.16, for lzip (a tarball: lzip's projects have no public git), from Savannah or its other download host
fetch /tmp/lzlib.tar.gz 203228de911780309dad6813e51541d7ea89469784f01cb661edba080ff1b038 \
    "https://download.savannah.gnu.org/releases/lzip/lzlib/lzlib-1.16.tar.gz" \
    "https://download-mirror.savannah.gnu.org/releases/lzip/lzlib/lzlib-1.16.tar.gz"
mkdir -p "$SRC/lzlib" && tar -xzf /tmp/lzlib.tar.gz -C "$SRC/lzlib" --strip-components=1 && rm /tmp/lzlib.tar.gz
(cd "$SRC/lzlib" && ./configure CFLAGS="$CFLAGS_COV" > "$BUILD/lzlib.configure.log" 2>&1 && make liblz.a > "$BUILD/lzlib.build.log" 2>&1) \
    || { tail -30 "$BUILD/lzlib.build.log" >&2; exit 1; }

# --- LZ4 1.10.0, for LZ4: its library's makefile, in its source folder
pin_git lz4 https://github.com/lz4/lz4 v1.10.0 ebb370ca83af193212df4dcbadcc5d87bc0de2f0
make -C "$SRC/lz4/lib" liblz4.a CFLAGS="$CFLAGS_COV" > "$BUILD/lz4.build.log" 2>&1 || { tail -30 "$BUILD/lz4.build.log" >&2; exit 1; }

# --- Zstandard 1.5.7, for .zst (its tag is an annotated one: this is its commit): the decoder of today's format only
# (no legacy formats), in C (not its assembly)
pin_git zstd https://github.com/facebook/zstd v1.5.7 f8745da6ff1ad1e7bab384bd1f9d742439278e99
make -C "$SRC/zstd/lib" libzstd.a CFLAGS="$CFLAGS_COV" ZSTD_LEGACY_SUPPORT=0 ZSTD_NO_ASM=1 > "$BUILD/zstd.build.log" 2>&1 \
    || { tail -30 "$BUILD/zstd.build.log" >&2; exit 1; }

# --- Snappy 1.3.1, for the Snappy framing format: the library decodes the blocks, the program reads the framing
pin_git snappy https://github.com/google/snappy 1.3.1 9c28114a38866f6deeaa826db918293bc28ae410
cmake_build snappy -DCMAKE_CXX_FLAGS="$CFLAGS_COV" -DSNAPPY_BUILD_TESTS=OFF -DSNAPPY_BUILD_BENCHMARKS=OFF \
    -DSNAPPY_HAVE_BMI2=OFF -DSNAPPY_HAVE_SSSE3=OFF

# --- ncompress 5.0, for Unix compress: a program, not a library, so the program counts
pin_git ncompress https://github.com/vapier/ncompress v5.0 e77a84ca5a69f01ccfe149e48d10ac563e6c375b
make -C "$SRC/ncompress" compress CFLAGS="$CFLAGS_COV" LDFLAGS=--coverage > "$BUILD/ncompress.build.log" 2>&1 \
    || { tail -30 "$BUILD/ncompress.build.log" >&2; exit 1; }
mkdir -p "$PREFIX/ncompress/bin" && cp "$SRC/ncompress/compress" "$PREFIX/ncompress/bin/compress"

# --- qpdf 12.2.0, for PDF (its tag is an annotated one: this is its commit): libqpdf alone (no tools, tests or examples),
# with its own crypto, and the system's zlib and libjpeg, which are not counted
pin_git qpdf https://github.com/qpdf/qpdf v12.2.0 856d32c610334855d30e96d25eb5f9636fb62f08
cmake -S "$SRC/qpdf" -B "$BUILD/qpdf" -G Ninja -DCMAKE_BUILD_TYPE=None -DCMAKE_C_FLAGS="$CFLAGS_COV" -DCMAKE_CXX_FLAGS="$CFLAGS_COV" \
    -DBUILD_SHARED_LIBS=OFF -DBUILD_STATIC_LIBS=ON -DUSE_IMPLICIT_CRYPTO=OFF -DREQUIRE_CRYPTO_NATIVE=ON -DBUILD_DOC=OFF \
    -DINSTALL_EXAMPLES=OFF > "$BUILD/qpdf.cmake.log" 2>&1 || { tail -30 "$BUILD/qpdf.cmake.log" >&2; exit 1; }
cmake --build "$BUILD/qpdf" --target libqpdf > "$BUILD/qpdf.build.log" 2>&1 || { tail -30 "$BUILD/qpdf.build.log" >&2; exit 1; }

# --- msgpack-c 6.1.0 (C), for MessagePack
pin_git msgpack-c https://github.com/msgpack/msgpack-c c-6.1.0 445880108a1d171f755ff6ac77e03fbebbb23729
cmake_build msgpack-c -DMSGPACK_BUILD_TESTS=OFF -DMSGPACK_BUILD_EXAMPLES=OFF

# --- toml++ 3.4.0, for TOML: a header library, compiled once as the library it can also be (its own src/toml.cpp)
pin_git tomlplusplus https://github.com/marzer/tomlplusplus v3.4.0 30172438cee64926dc41fdd9c11fb3ba5b2ba9de
mkdir -p "$BUILD/tomlplusplus"
g++ $CFLAGS_COV -std=c++17 -I"$SRC/tomlplusplus/include" -c "$SRC/tomlplusplus/src/toml.cpp" -o "$BUILD/tomlplusplus/toml.o"
ar rcs "$BUILD/tomlplusplus/libtomlplusplus.a" "$BUILD/tomlplusplus/toml.o"

# --- libyaml 0.2.5, for YAML (its tag is an annotated one: this is its commit)
pin_git libyaml https://github.com/yaml/libyaml 0.2.5 2c891fc7a770e8ba2fec34fc6b545c672beb37e6
cmake_build libyaml -DBUILD_TESTING=OFF

# --- libical 3.0.20, for iCalendar (its tag is an annotated one: this is its commit), with its own time zones; no
# bindings, documentation or tests
pin_git libical https://github.com/libical/libical v3.0.20 57ce34025066935f356fd539e6deb7a7a9952618
cmake_build libical -DSTATIC_ONLY=ON -DICAL_GLIB=OFF -DICAL_BUILD_DOCS=OFF -DLIBICAL_BUILD_TESTING=OFF -DWITH_CXX_BINDINGS=OFF \
    -DGOBJECT_INTROSPECTION=OFF -DICAL_ERRORS_ARE_FATAL=OFF -DUSE_BUILTIN_TZDATA=ON -DCMAKE_DISABLE_FIND_PACKAGE_ICU=ON \
    -DCMAKE_DISABLE_FIND_PACKAGE_BDB=ON

# --- nifti_clib 3.0.1, for NIfTI (its tag is an annotated one: this is its commit): its NIfTI-2 library, which reads
# NIfTI-1 too, and znzlib, with the system's zlib; no tools
pin_git nifti_clib https://github.com/NIFTI-Imaging/nifti_clib v3.0.1 96b9954fafcf3bd69a4ee2091b0d707ed2077697
cmake_build nifti_clib -DNIFTI_BUILD_APPLICATIONS=OFF -DUSE_NIFTICDF_CODE=OFF -DUSE_NIFTI2_CODE=ON -DUSE_CIFTI_CODE=OFF \
    -DUSE_FSL_CODE=OFF -DBUILD_TESTING=OFF

# --- OpenSSL 3.5.9, for ASN.1 DER (its tag is an annotated one: this is its commit): libcrypto alone, in C (no assembly)
pin_git openssl https://github.com/openssl/openssl openssl-3.5.9 45e844fa2a14ec92d146bd8f5778ac130b6625fb
mkdir -p "$BUILD/openssl"
(cd "$BUILD/openssl" && "$SRC/openssl/Configure" no-shared no-asm no-apps no-tests no-docs no-module no-dso no-engine \
    --prefix="$PREFIX/openssl" CFLAGS="$CFLAGS_COV" LDFLAGS=--coverage > "$BUILD/openssl.configure.log" 2>&1) \
    || { tail -30 "$BUILD/openssl.configure.log" >&2; exit 1; }
{ make -C "$BUILD/openssl" -j"$(nproc)" build_generated && make -C "$BUILD/openssl" -j"$(nproc)" libcrypto.a; } \
    > "$BUILD/openssl.build.log" 2>&1 || { tail -30 "$BUILD/openssl.build.log" >&2; exit 1; }

# --- c-ares 1.34.5, for DNS messages (its tag is an annotated one: this is its commit); no tools or tests
pin_git c-ares https://github.com/c-ares/c-ares v1.34.5 d3a507e920e7af18a5efb7f9f1d8044ed4750013
cmake_build c-ares -DCARES_STATIC=ON -DCARES_SHARED=OFF -DCARES_BUILD_TOOLS=OFF -DCARES_BUILD_TESTS=OFF -DCARES_THREADS=OFF

# --- the same FFmpeg a fourth time, with the demuxers of AIFF, Sun AU, CAF, Creative Voice, WavPack, Matroska and MP4
# (mov) and the decoders of their sound (PCM, A-law and mu-law, IMA, G.726, G.722 and Creative ADPCM, ALAC, WavPack, Opus
# and FLAC), with the system's zlib for Matroska's compressed tracks, in a build of its own
mkdir -p "$BUILD/ffmpeg-media"
(cd "$BUILD/ffmpeg-media" && "$SRC/ffmpeg/configure" --prefix="$PREFIX/ffmpeg-media" --cc=gcc \
    --disable-everything --disable-autodetect --disable-programs --disable-doc --disable-network \
    --disable-avdevice --disable-avfilter --disable-swscale \
    --disable-asm --disable-stripping --disable-debug --optflags=-O0 --extra-cflags="$CFLAGS_COV" --extra-ldflags=--coverage \
    --disable-shared --enable-static --enable-pic --enable-protocol=file --enable-zlib \
    --enable-demuxer=aiff,au,caf,voc,wv,matroska,mov --enable-parser=opus,flac \
    --enable-decoder=pcm_u8,pcm_s8,pcm_s16le,pcm_s16be,pcm_s24le,pcm_s24be,pcm_s32le,pcm_s32be,pcm_f32le,pcm_f32be,pcm_f64le,pcm_f64be,pcm_alaw,pcm_mulaw,adpcm_ima_qt,adpcm_g726le,adpcm_g722,adpcm_sbpro_2,adpcm_sbpro_3,adpcm_sbpro_4,adpcm_ct,alac,wavpack,opus,flac \
    > "$BUILD/ffmpeg-media.configure.log" 2>&1) || { tail -30 "$BUILD/ffmpeg-media.configure.log" >&2; exit 1; }
make -C "$BUILD/ffmpeg-media" -j"$(nproc)" > "$BUILD/ffmpeg-media.build.log" 2>&1 || { tail -30 "$BUILD/ffmpeg-media.build.log" >&2; exit 1; }
make -C "$BUILD/ffmpeg-media" install > /dev/null

# --- libsndfile 1.2.2, for AIFF, Sun AU, CAF and Creative Voice (its tag is an annotated one: this is its commit); no
# external codecs (FLAC, Ogg, Opus, MPEG) and no programs
pin_git libsndfile https://github.com/libsndfile/libsndfile 1.2.2 72f6af15e8f85157bd622ed45b979025828b7001
cmake_build libsndfile -DBUILD_PROGRAMS=OFF -DBUILD_EXAMPLES=OFF -DBUILD_TESTING=OFF -DENABLE_EXTERNAL_LIBS=OFF \
    -DENABLE_MPEG=OFF -DENABLE_CPACK=OFF -DINSTALL_MANPAGES=OFF -DINSTALL_PKGCONFIG_MODULE=OFF

# --- WavPack 5.8.1, its library (libwavpack); no programs, no assembly
pin_git wavpack https://github.com/dbry/WavPack 5.8.1 4827b9889665b937b6ed71b9c6c0123152cd7a02
cmake_build wavpack -DWAVPACK_BUILD_PROGRAMS=OFF -DWAVPACK_BUILD_DOCS=OFF -DWAVPACK_INSTALL_DOCS=OFF -DBUILD_TESTING=OFF \
    -DWAVPACK_ENABLE_LIBCRYPTO=OFF -DWAVPACK_ENABLE_ASM=OFF

# --- midicsv 1.1, for MIDI (a tarball: it has no public git): a program, not a library, so the program counts
fetch /tmp/midicsv.tar.gz 7c5a749ab5c4ebac4bd7361df0af65892f380245be57c838e08ec6e4ac9870ef \
    "https://www.fourmilab.ch/webtools/midicsv/midicsv-1.1.tar.gz"
mkdir -p "$SRC/midicsv" && tar -xzf /tmp/midicsv.tar.gz -C "$SRC/midicsv" --strip-components=1 && rm /tmp/midicsv.tar.gz
make -C "$SRC/midicsv" midicsv CC=gcc CFLAGS="$CFLAGS_COV" LDFLAGS=--coverage > "$BUILD/midicsv.build.log" 2>&1 \
    || { tail -30 "$BUILD/midicsv.build.log" >&2; exit 1; }
mkdir -p "$PREFIX/midicsv/bin" && cp "$SRC/midicsv/midicsv" "$PREFIX/midicsv/bin/midicsv"

echo "built:"; ls "$PREFIX"
