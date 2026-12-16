#!/bin/sh
# A few real files of each format, made by real tools (ImageMagick, from its built-in picture; libheif's and libjxl's own
# encoders for HEIC and JPEG XL; FFmpeg, from two tones, for the sound formats) and not by a grammar: what the generated
# files are compared with. Different encodings, so that they reach different parts of a library. The SVG files are written
# by hand, in seed-sources/, since no tool makes a vector drawing from a picture. The archives are made by the tools that
# write them, from a small tree of files; RAR, which no free tool writes, comes from the archives that libarchive's own tests
# read (made by WinRAR). The XML files are written by hand (seed-sources/xml/), and the SVG ones count as XML too; JSON
# is written by Python's json, and CBOR by cbor2, with the examples of RFC 8949's appendix A. TGA, QOI, Radiance HDR, ICO,
# PSD and farbfeld are made by ImageMagick, and some of them by FFmpeg's and Pillow's writers too.
# PDF files are written by cairo, MuPDF and Pillow, and again by qpdf and MuPDF in the ways they can write one; the
# other formats by the libraries that write them (msgpack, tomlkit, PyYAML, icalendar, nibabel, dnspython and others),
# and ASN.1 DER by OpenSSL (its generator of values, keys, certificates). AIFF, Sun AU, CAF and Creative Voice are
# written by FFmpeg, SoX and libsndfile, WavPack by its own encoder, Matroska by mkvmerge and FFmpeg, MP4 by FFmpeg, and
# MIDI by csvmidi and mido.
set -eu
OUT=/opt/cov/seeds
mkdir -p "$OUT/png" "$OUT/jpeg" "$OUT/gif" "$OUT/tiff" "$OUT/webp" "$OUT/bmp" "$OUT/heic" "$OUT/jxl" "$OUT/ppm" "$OUT/xbm" "$OUT/xpm" "$OUT/svg" \
    "$OUT/wav" "$OUT/flac" "$OUT/ogg" "$OUT/mp3" "$OUT/aac" \
    "$OUT/zip" "$OUT/tar" "$OUT/7z" "$OUT/rar" "$OUT/cab" "$OUT/cpio" "$OUT/arj" "$OUT/ar" \
    "$OUT/xml" "$OUT/json" "$OUT/cbor" "$OUT/ttf" "$OUT/otf" "$OUT/woff" "$OUT/woff2" "$OUT/pcf" \
    "$OUT/tga" "$OUT/qoi" "$OUT/hdr" "$OUT/ico" "$OUT/psd" "$OUT/farbfeld" \
    "$OUT/pdf" "$OUT/msgpack" "$OUT/toml" "$OUT/yaml" "$OUT/ics" "$OUT/nii" "$OUT/der" "$OUT/dns" \
    "$OUT/aiff" "$OUT/au" "$OUT/caf" "$OUT/voc" "$OUT/wv" "$OUT/mkv" "$OUT/mp4" "$OUT/mid"
cd /tmp
convert rose: -resize 70x46 base.png

convert base.png "$OUT/png/plain.png"
convert base.png -interlace PNG "$OUT/png/interlaced.png"
convert base.png -colors 16 -depth 4 "$OUT/png/palette.png"
convert base.png -colorspace Gray "$OUT/png/gray.png"
convert base.png -alpha set -channel A -evaluate set 60% +channel "$OUT/png/alpha.png"
convert base.png -depth 16 "$OUT/png/sixteen-bit.png"

convert base.png -quality 85 "$OUT/jpeg/baseline.jpg"
convert base.png -quality 60 -interlace Plane "$OUT/jpeg/progressive.jpg"
convert base.png -colorspace Gray "$OUT/jpeg/gray.jpg"
convert base.png -sampling-factor 4:4:4 -quality 95 "$OUT/jpeg/full-colour.jpg"
convert base.png -define jpeg:restart-interval=4 "$OUT/jpeg/restarts.jpg"

convert base.png "$OUT/gif/plain.gif"
convert base.png -interlace GIF "$OUT/gif/interlaced.gif"
convert base.png \( +clone -rotate 90 \) \( +clone -rotate 90 \) -delay 10 -loop 0 "$OUT/gif/animated.gif"
convert base.png -colors 4 "$OUT/gif/four-colours.gif"

convert base.png "$OUT/tiff/plain.tif"
convert base.png -compress LZW "$OUT/tiff/lzw.tif"
convert base.png -compress Zip "$OUT/tiff/zip.tif"
convert base.png -compress JPEG "$OUT/tiff/jpeg.tif"
convert base.png -depth 16 "$OUT/tiff/sixteen-bit.tif"
convert base.png -define tiff:tile-geometry=32x32 "$OUT/tiff/tiled.tif"
convert base.png -colorspace Gray "$OUT/tiff/gray.tif"
convert base.png -colors 16 "$OUT/tiff/palette.tif"

convert base.png -quality 80 "$OUT/webp/lossy.webp"
convert base.png -define webp:lossless=true "$OUT/webp/lossless.webp"
convert base.png -alpha set -channel A -evaluate set 60% +channel -define webp:lossless=true "$OUT/webp/alpha.webp"
convert base.png \( +clone -rotate 90 \) \( +clone -rotate 90 \) -delay 10 -loop 0 "$OUT/webp/animated.webp"

convert base.png "$OUT/bmp/plain.bmp"
convert base.png BMP3:"$OUT/bmp/windows3.bmp"
convert base.png -colors 256 "$OUT/bmp/palette-8.bmp"
convert base.png -colors 16 "$OUT/bmp/palette-4.bmp"
convert base.png -colors 2 "$OUT/bmp/mono.bmp"
convert base.png -alpha set "$OUT/bmp/alpha.bmp"

convert base.png "$OUT/tga/plain.tga"
convert base.png -compress RLE "$OUT/tga/rle.tga"
convert base.png -colors 16 -type Palette "$OUT/tga/palette.tga"
convert base.png -colorspace Gray "$OUT/tga/gray.tga"
convert base.png -alpha set -channel A -evaluate set 60% +channel "$OUT/tga/alpha.tga"

convert base.png "$OUT/qoi/plain.qoi"
convert base.png -alpha set -channel A -evaluate set 60% +channel "$OUT/qoi/alpha.qoi"
ffmpeg -v error -i base.png -frames:v 1 -update 1 -c:v qoi "$OUT/qoi/ffmpeg.qoi"

convert base.png "$OUT/hdr/plain.hdr"
ffmpeg -v error -i base.png -frames:v 1 -update 1 -c:v hdr "$OUT/hdr/ffmpeg.hdr"

convert base.png -define icon:auto-resize=48,32,16 "$OUT/ico/sizes.ico"
convert base.png -resize 256x256! "$OUT/ico/large.ico"
python3 - "$OUT" <<'PYTHON'
import sys
from PIL import Image
out = sys.argv[1]
image = Image.open("base.png").convert("RGBA")
image.save(f"{out}/ico/pillow-png.ico", sizes=[(16, 16), (32, 32), (48, 48)])
image.save(f"{out}/ico/pillow-bmp.ico", sizes=[(16, 16), (32, 32)], bitmap_format="bmp")
image.save(f"{out}/tga/pillow-rle.tga", compression="tga_rle")
PYTHON

convert base.png "$OUT/psd/plain.psd"
convert base.png -compress RLE "$OUT/psd/rle.psd"
convert base.png \( +clone -rotate 90 -resize 46x46 \) "$OUT/psd/layers.psd"
convert base.png -depth 16 "$OUT/psd/sixteen-bit.psd"
convert base.png -colorspace CMYK "$OUT/psd/cmyk.psd"
convert base.png -colorspace Gray "$OUT/psd/gray.psd"
# ImageMagick writes PackBits by default, in a form FFmpeg refuses ("Invalid rle char"): raw ones too, which it reads
convert base.png -compress None "$OUT/psd/raw.psd"
convert base.png -colorspace Gray -compress None "$OUT/psd/raw-gray.psd"
convert base.png -colorspace CMYK -compress None "$OUT/psd/raw-cmyk.psd"
convert base.png -depth 16 -compress None "$OUT/psd/raw-sixteen-bit.psd"
convert base.png \( +clone -rotate 90 -resize 46x46 \) -compress None "$OUT/psd/raw-layers.psd"

convert base.png "$OUT/farbfeld/plain.ff"
convert base.png -alpha set -channel A -evaluate set 60% +channel "$OUT/farbfeld/alpha.ff"

convert base.png "$OUT/ppm/plain.ppm"
convert base.png -compress none "$OUT/ppm/ascii.ppm"
convert base.png -depth 16 "$OUT/ppm/sixteen-bit.ppm"
convert base.png -depth 16 -compress none "$OUT/ppm/sixteen-bit-ascii.ppm"
printf 'P6\n# a comment\n3 2\n255\n\000\001\002\003\004\005\006\007\010\011\012\013\014\015\016\017\020\021' > "$OUT/ppm/comment.ppm"

convert base.png "$OUT/xbm/plain.xbm"
convert base.png -resize 33x17! "$OUT/xbm/odd-size.xbm"
convert base.png -resize 8x8! "$OUT/xbm/tiny.xbm"

convert base.png "$OUT/xpm/plain.xpm"
convert base.png -colors 4 "$OUT/xpm/four-colours.xpm"
convert base.png -colors 256 "$OUT/xpm/many-colours.xpm"
convert base.png -colorspace Gray "$OUT/xpm/gray.xpm"
convert base.png -alpha set -channel A -evaluate set 60% +channel "$OUT/xpm/alpha.xpm"

# JPEG XL, with cjxl
convert base.png base.jpg
convert base.png -alpha set -channel A -evaluate set 60% +channel alpha.png
convert base.png -colorspace Gray gray.png
convert base.png -depth 16 sixteen.png
cjxl base.png "$OUT/jxl/lossy.jxl" -d 1 > /dev/null 2>&1
cjxl base.png "$OUT/jxl/lossless.jxl" -d 0 > /dev/null 2>&1
cjxl base.png "$OUT/jxl/progressive.jxl" -d 1 --progressive > /dev/null 2>&1
cjxl base.png "$OUT/jxl/progressive-dc.jxl" -d 1 --progressive_dc=1 > /dev/null 2>&1
cjxl base.png "$OUT/jxl/modular.jxl" -d 1 -m 1 > /dev/null 2>&1
cjxl base.png "$OUT/jxl/fast.jxl" -d 2 -e 3 > /dev/null 2>&1
cjxl base.png "$OUT/jxl/slow.jxl" -d 1 -e 9 > /dev/null 2>&1
cjxl base.png "$OUT/jxl/container.jxl" -d 1 --container=1 > /dev/null 2>&1
cjxl base.png "$OUT/jxl/noise.jxl" -d 2 --photon_noise_iso=3200 > /dev/null 2>&1
cjxl base.png "$OUT/jxl/resampled.jxl" -d 2 --resampling=2 > /dev/null 2>&1
cjxl alpha.png "$OUT/jxl/alpha.jxl" -d 1 > /dev/null 2>&1
cjxl gray.png "$OUT/jxl/gray.jxl" -d 1 > /dev/null 2>&1
cjxl sixteen.png "$OUT/jxl/sixteen-bit.jxl" -d 1 > /dev/null 2>&1
cjxl base.jpg "$OUT/jxl/transcoded.jxl" > /dev/null 2>&1   # a JPEG, repacked without loss

# HEIC and HEIF, with the libheif that is measured (HEVC by kvazaar)
HEIF_ENC=/opt/cov/prefix/libheif/bin/heif-enc
convert base.png -colorspace Gray gray.jpg
"$HEIF_ENC" base.jpg -o "$OUT/heic/plain.heic" > /dev/null
"$HEIF_ENC" base.jpg -q 20 -o "$OUT/heic/low-quality.heic" > /dev/null
"$HEIF_ENC" base.jpg -q 95 -o "$OUT/heic/high-quality.heic" > /dev/null
"$HEIF_ENC" base.jpg --thumb 24 -o "$OUT/heic/thumbnail.heic" > /dev/null
"$HEIF_ENC" gray.jpg -o "$OUT/heic/gray.heic" > /dev/null
"$HEIF_ENC" alpha.png -o "$OUT/heic/alpha.heic" > /dev/null
"$HEIF_ENC" base.jpg --uncompressed -o "$OUT/heic/uncompressed.heif" > /dev/null
"$HEIF_ENC" base.jpg --jpeg -o "$OUT/heic/jpeg.heif" > /dev/null

# Sound, with the FFmpeg of the system (its own encoders, and LAME, libvorbis and libopus through it), from two tones
sound() { ffmpeg -nostdin -v error -y "$@"; }
sound -f lavfi -i "sine=frequency=440:duration=0.5" -f lavfi -i "sine=frequency=660:duration=0.5" -filter_complex amerge=inputs=2 \
    -ar 44100 tones.wav
sound -i tones.wav "$OUT/wav/plain.wav"
sound -i tones.wav -ac 1 -ar 8000 -c:a pcm_u8 "$OUT/wav/eight-bit.wav"
sound -i tones.wav -c:a pcm_s24le -ar 48000 "$OUT/wav/twenty-four-bit.wav"
sound -i tones.wav -c:a pcm_f32le "$OUT/wav/float.wav"
sound -i tones.wav -ac 1 -ar 8000 -c:a pcm_alaw "$OUT/wav/a-law.wav"
sound -i tones.wav -ac 1 -ar 8000 -c:a pcm_mulaw "$OUT/wav/mu-law.wav"
sound -i tones.wav -metadata title=Seed -metadata artist=Fanbase "$OUT/wav/tagged.wav"
sound -i tones.wav -rf64 always "$OUT/wav/rf64.wav"

sound -i tones.wav "$OUT/flac/plain.flac"
sound -i tones.wav -compression_level 0 "$OUT/flac/fast.flac"
sound -i tones.wav -compression_level 12 "$OUT/flac/best.flac"
sound -i tones.wav -ac 1 -ar 8000 "$OUT/flac/mono.flac"
sound -i tones.wav -sample_fmt s32 -bits_per_raw_sample 24 -ar 96000 "$OUT/flac/twenty-four-bit.flac"
sound -i tones.wav -metadata title=Seed -metadata artist=Fanbase "$OUT/flac/tagged.flac"

sound -i tones.wav -c:a libvorbis -q:a 2 "$OUT/ogg/vorbis-low.ogg"
sound -i tones.wav -c:a libvorbis -q:a 8 "$OUT/ogg/vorbis-high.ogg"
sound -i tones.wav -ac 1 -ar 22050 -c:a libvorbis "$OUT/ogg/vorbis-mono.ogg"
sound -i tones.wav -c:a libvorbis -metadata title=Seed -metadata artist=Fanbase "$OUT/ogg/tagged.ogg"
sound -i tones.wav -c:a libopus -b:a 64k "$OUT/ogg/opus.ogg"
sound -i tones.wav -c:a flac -f ogg "$OUT/ogg/flac.ogg"

sound -i tones.wav -c:a libmp3lame -b:a 128k "$OUT/mp3/cbr.mp3"
sound -i tones.wav -c:a libmp3lame -q:a 2 "$OUT/mp3/vbr.mp3"
sound -i tones.wav -c:a libmp3lame -ac 1 -ar 22050 -b:a 32k "$OUT/mp3/mpeg-2.mp3"
sound -i tones.wav -c:a libmp3lame -ac 1 -ar 8000 -b:a 16k "$OUT/mp3/mpeg-2-5.mp3"
sound -i tones.wav -c:a libmp3lame -id3v2_version 4 -write_id3v1 1 -metadata title=Seed -metadata artist=Fanbase "$OUT/mp3/tagged.mp3"
sound -i tones.wav -c:a mp2 -f mp2 "$OUT/mp3/layer-2.mp3"

sound -i tones.wav -c:a aac -f adts "$OUT/aac/plain.aac"
sound -i tones.wav -c:a aac -ac 1 -ar 8000 -f adts "$OUT/aac/mono.aac"
sound -i tones.wav -c:a aac -ac 6 -f adts "$OUT/aac/surround.aac"
sound -i tones.wav -c:a aac -b:a 32k -f adts "$OUT/aac/low-rate.aac"
sound -i tones.wav -c:a aac -profile:a aac_main -f adts "$OUT/aac/main-profile.aac"
sound -i tones.wav -c:a aac -profile:a aac_ltp -strict -2 -f adts "$OUT/aac/ltp.aac"   # LTP is "experimental" in FFmpeg's encoder

# Archives, of a small tree: text, numbers, bytes that do not compress, a folder in a folder, a link, a long name
mkdir -p tree/dir/sub/a-folder-whose-name-is-long-enough-that-a-path-in-it-is-more-than-a-hundred-characters
(cd tree && printf 'hello hello hello hello\n' > hello.txt && seq 1 3000 > dir/numbers.txt \
    && python3 -c "import random; random.seed(1); open('dir/sub/bytes.bin', 'wb').write(random.randbytes(2000))" \
    && cp hello.txt dir/sub/a-folder-whose-name-is-long-enough-that-a-path-in-it-is-more-than-a-hundred-characters/hello.txt \
    && ln -s hello.txt link)
cd tree
zip -q -r -0 "$OUT/zip/stored.zip" .
zip -q -r "$OUT/zip/deflate.zip" .
zip -q -r -Z bzip2 "$OUT/zip/bzip2.zip" .
zip -q -r -y "$OUT/zip/symlink.zip" .
zip -q -r -fz "$OUT/zip/zip64.zip" .
zip -q - hello.txt dir/numbers.txt > "$OUT/zip/streamed.zip"          # to a pipe: sizes in data descriptors after the data
echo "an archive comment" | zip -q -r -z "$OUT/zip/comment.zip" .
7z a -bso0 -bsp0 -tzip -mm=LZMA "$OUT/zip/lzma.zip" .
7z a -bso0 -bsp0 -tzip -mm=PPMd "$OUT/zip/ppmd.zip" .
7z a -bso0 -bsp0 "$OUT/7z/lzma2.7z" .
7z a -bso0 -bsp0 -m0=LZMA "$OUT/7z/lzma.7z" .
7z a -bso0 -bsp0 -m0=PPMd "$OUT/7z/ppmd.7z" .
7z a -bso0 -bsp0 -m0=BZip2 "$OUT/7z/bzip2.7z" .
7z a -bso0 -bsp0 -m0=Deflate "$OUT/7z/deflate.7z" .
7z a -bso0 -bsp0 -mx0 "$OUT/7z/stored.7z" .
7z a -bso0 -bsp0 -ms=off "$OUT/7z/not-solid.7z" .
7z a -bso0 -bsp0 -mf=Delta:4 "$OUT/7z/delta.7z" .
tar --format=ustar -cf "$OUT/tar/ustar.tar" hello.txt dir/numbers.txt link
tar --format=gnu -cf "$OUT/tar/gnu.tar" .
tar --format=pax -cf "$OUT/tar/pax.tar" .
tar --format=v7 -cf "$OUT/tar/v7.tar" hello.txt dir/numbers.txt
tar --format=oldgnu -cf "$OUT/tar/oldgnu.tar" .
truncate -s 1M ../sparse.bin && printf 'data' | dd of=../sparse.bin bs=1 seek=500000 conv=notrunc 2>/dev/null
tar --format=gnu --sparse -cf "$OUT/tar/sparse.tar" -C .. sparse.bin
tar --format=pax --sparse -cf "$OUT/tar/sparse-pax.tar" -C .. sparse.bin
find . | cpio -o -H newc --quiet > "$OUT/cpio/newc.cpio"
find . | cpio -o -H crc --quiet > "$OUT/cpio/crc.cpio"
find . | cpio -o -H odc --quiet > "$OUT/cpio/odc.cpio"
find . | cpio -o -H bin --quiet > "$OUT/cpio/bin.cpio"
printf 'int fanbase(void) { return 1; }\n' > ../lib.c && gcc -c ../lib.c -o lib.o
ar rc "$OUT/ar/plain.a" hello.txt dir/numbers.txt
ar rcs "$OUT/ar/library.a" lib.o                                     # a static library: a symbol table first
ar rc "$OUT/ar/long-names.a" dir/sub/a-folder-whose-name-is-long-enough-that-a-path-in-it-is-more-than-a-hundred-characters/hello.txt
bsdtar --format arbsd -cf "$OUT/ar/bsd.a" hello.txt dir/numbers.txt
rm lib.o
gcab -c "$OUT/cab/stored.cab" hello.txt dir/numbers.txt dir/sub/bytes.bin
gcab -c -z "$OUT/cab/mszip.cab" hello.txt dir/numbers.txt dir/sub/bytes.bin
arj a -y -r -m1 "$OUT/arj/method1.arj" hello.txt dir > /dev/null
arj a -y -r -m2 "$OUT/arj/method2.arj" hello.txt dir > /dev/null
arj a -y -r -m3 "$OUT/arj/method3.arj" hello.txt dir > /dev/null
arj a -y -r -m4 "$OUT/arj/method4.arj" hello.txt dir > /dev/null
arj a -y -m0 "$OUT/arj/stored.arj" hello.txt dir/numbers.txt > /dev/null
cd /tmp
for name in rar rar_compress_best rar_filter rar_unicode rar5_stored rar5_compressed rar5_solid rar5_blake2 rar5_arm; do
    python3 -c "
import binascii, sys
out = open(sys.argv[2], 'wb')
for line in open(sys.argv[1]):
    if line.startswith('begin ') or line.strip() in ('', 'end', '\`'):
        continue
    out.write(binascii.a2b_uu(line))" "/opt/cov/src/libarchive/libarchive/test/test_read_format_$name.rar.uu" "$OUT/rar/$name.rar"
done

# XML: written by hand, and the SVG drawings
cp /opt/cov/seed-sources/xml/*.xml "$OUT/xml/"
for drawing in /opt/cov/seed-sources/svg/*.svg; do cp "$drawing" "$OUT/xml/svg-$(basename "$drawing" .svg).xml"; done

# JSON, by Python's json, from a few kinds of data
python3 - "$OUT/json" <<'PYTHON'
import json, sys
out = sys.argv[1]
record = {"id": 7, "name": "Ada", "tags": ["a", "b"], "active": True, "score": 9.5, "parent": None, "nested": {"x": [1, 2, {"y": []}]}}
def write(name, text):
    open(f"{out}/{name}.json", "w", encoding="utf-8").write(text)
write("pretty", json.dumps(record, indent=2))
write("compact", json.dumps([record, record], separators=(",", ":")))
write("escaped", json.dumps({"text": "café ☺ \U0001F600 \"q\" \\ / \b\f\n\r\t \u0001", "kéy": "v"}))
write("utf8", json.dumps({"de": "Grüße", "el": "καλημέρα", "ja": "こんにちは"}, ensure_ascii=False))
write("numbers", '[0, -0, 1, -1, 9223372036854775807, -9223372036854775808, 1.5, -0.25, 1e10, 1E-10, 2.5e+300, 0.1e1]')
write("deep", "[" * 30 + "{\"leaf\": true}" + "]" * 30)
write("empty", '{"a": {}, "b": [], "c": "", "d": [{}, []]}')
write("scalar", '"just a string"')
write("records", json.dumps([{"n": i, "sq": i * i, "even": i % 2 == 0} for i in range(30)]))
PYTHON

# CBOR, by cbor2 from Python values (its tags too), and the examples of RFC 8949, appendix A
python3 - "$OUT/cbor" <<'PYTHON'
import cbor2, datetime, decimal, fractions, ipaddress, re, sys, uuid
out = sys.argv[1]
values = {
    "record": {"id": 7, "name": "Ada", "tags": ["a", "b"], "active": True, "score": 9.5, "parent": None, "raw": b"\x00\x01"},
    "integers": [0, 23, 24, 255, 256, 65535, 65536, 2**32, 2**64 - 1, -1, -24, -25, -2**64, 2**70, -2**70],
    "floats": [0.0, -0.0, 1.5, 65504.0, 1e300, float("inf"), float("-inf"), float("nan"), 5e-324],
    "strings": ["", "a", "café", "\U0001F600", "x" * 300, b"", b"\xff" * 300],
    "tags": [datetime.datetime(2013, 3, 21, 20, 4, tzinfo=datetime.timezone.utc), decimal.Decimal("273.15"),
             fractions.Fraction(1, 3), uuid.UUID(int=2**127), ipaddress.ip_address("192.168.0.1"),
             ipaddress.ip_network("10.0.0.0/8"), re.compile("a+b*"), {1, 2, 3}, datetime.date(2020, 1, 1)],
    "nested": [[[[{"k": [1, {"j": [2, 3]}]}]]]],
}
for name, value in values.items():
    open(f"{out}/{name}.cbor", "wb").write(cbor2.dumps(value, datetime_as_timestamp=False, value_sharing=False))
open(f"{out}/canonical.cbor", "wb").write(cbor2.dumps(values["record"], canonical=True))
appendix_a = ["1b000000e8d4a51000", "1bffffffffffffffff", "c249010000000000000000", "3bffffffffffffffff", "3903e7",
              "f93c00", "fb3ff199999999999a", "f97bff", "fa7f7fffff", "f90001", "f9c400", "f97e00", "f0", "f8ff",
              "c074323031332d30332d32315432303a30343a30305a", "c1fb41d452d9ec200000", "d74401020304", "d818456449455446",
              "d82076687474703a2f2f7777772e6578616d706c652e636f6d", "64f0908591", "8301820203820405",
              "98190102030405060708090a0b0c0d0e0f101112131415161718181819",
              "a56161614161626142616361436164614461656145", "5f42010243030405ff", "7f657374726561646d696e67ff", "9fff",
              "9f018202039f0405ffff", "83019f0203ff820405", "bf61610161629f0203ffff", "bf6346756ef563416d7421ff"]
for number, item in enumerate(appendix_a):
    open(f"{out}/rfc8949-{number:02d}.cbor", "wb").write(bytes.fromhex(item))
PYTHON

# Fonts: parts of DejaVu (TrueType, hinted) and GNU FreeFont (CFF), cut by fontTools' subsetter, and Cantarell, a variable
# font with CFF2 outlines; WOFF made from them by sfnt2woff (the WOFF reference code) and by fontTools, WOFF2 by
# woff2_compress (Google's) and by fontTools (with hmtx transformed too); PCF fonts of X11's misc set, and the same fonts
# written again by bdftopcf with other paddings, scan units and byte and bit orders
latin=U+0020-007E,U+00A0-00FF
dejavu=/usr/share/fonts/truetype/dejavu freefont=/usr/share/fonts/opentype/freefont
pyftsubset "$dejavu/DejaVuSans.ttf" --unicodes=$latin --output-file="$OUT/ttf/dejavu-sans-latin.ttf"
pyftsubset "$dejavu/DejaVuSerif-Bold.ttf" --unicodes=$latin,U+0391-03C9 --output-file="$OUT/ttf/dejavu-serif-bold-greek.ttf"
pyftsubset "$dejavu/DejaVuSans-Bold.ttf" --unicodes=U+0020-007E --no-hinting --output-file="$OUT/ttf/dejavu-sans-bold-unhinted.ttf"
pyftsubset "$dejavu/DejaVuSerif.ttf" --unicodes=U+0020-024F,U+0400-04FF --layout-features='*' --output-file="$OUT/ttf/dejavu-serif-cyrillic.ttf"
pyftsubset "$freefont/FreeSans.otf" --unicodes=$latin --output-file="$OUT/otf/freesans-latin.otf"
pyftsubset "$freefont/FreeSerifBold.otf" --unicodes=$latin,U+0391-03C9 --output-file="$OUT/otf/freeserif-bold-greek.otf"
pyftsubset "$freefont/FreeMono.otf" --unicodes=U+0020-007E --desubroutinize --output-file="$OUT/otf/freemono-desubroutinized.otf"
pyftsubset /usr/share/fonts/opentype/cantarell/Cantarell-VF.otf --unicodes=$latin --output-file="$OUT/otf/cantarell-variable.otf"
for font in "$OUT/ttf/dejavu-sans-latin.ttf" "$OUT/otf/freesans-latin.otf"; do
    cp "$font" . && sfnt2woff "$(basename "$font")" && mv "$(basename "${font%.*}").woff" "$OUT/woff/sfnt2woff-$(basename "${font%.*}").woff"
    cp "$font" . && woff2_compress "$(basename "$font")" > /dev/null && mv "$(basename "${font%.*}").woff2" "$OUT/woff2/google-$(basename "${font%.*}").woff2"
    rm -f "$(basename "$font")"
done
pyftsubset "$dejavu/DejaVuSerif-Bold.ttf" --unicodes=$latin --flavor=woff --output-file="$OUT/woff/fonttools-dejavu-serif-bold.woff"
python3 -m fontTools.ttLib.woff2 compress --hmtx-transform -o "$OUT/woff2/fonttools-hmtx-dejavu-serif-bold.woff2" "$OUT/ttf/dejavu-serif-bold-greek.ttf"
python3 -m fontTools.ttLib.woff2 compress --no-glyf-transform -o "$OUT/woff2/fonttools-null-dejavu-sans-bold.woff2" "$OUT/ttf/dejavu-sans-bold-unhinted.ttf"
for font in 6x13 9x15B 10x20 7x14 cursor 12x13ja; do gunzip -c "/usr/share/fonts/X11/misc/$font.pcf.gz" > "$OUT/pcf/$font.pcf"; done
pcf2bdf -o 6x13.bdf "$OUT/pcf/6x13.pcf"
bdftopcf -p1 -u1 -l -L -o "$OUT/pcf/6x13-lsb-pad1.pcf" 6x13.bdf
bdftopcf -p8 -u4 -m -M -o "$OUT/pcf/6x13-msb-pad8.pcf" 6x13.bdf
bdftopcf -p2 -u2 -m -L -o "$OUT/pcf/6x13-mixed-pad2.pcf" 6x13.bdf
bdftopcf -t -o "$OUT/pcf/6x13-terminal.pcf" 6x13.bdf
rm -f 6x13.bdf

# The compression formats: the same data (this image's harnesses, as text; 300 kB of zeros; 70 kB that does not
# compress, from Python's random with a fixed seed) compressed by the tools of each format, at their fastest and their
# best, and with the options that change what is in a file (names, checks, filters, blocks, more than one member)
mkdir -p "$OUT/gz" "$OUT/bz2" "$OUT/xz" "$OUT/lz" "$OUT/lz4" "$OUT/zst" "$OUT/z" "$OUT/zlib" "$OUT/sz"
cat /opt/cov/harness/*.c > text.txt
head -c 300000 /dev/zero > zeros.bin
python3 -c "import random, sys; random.seed(1); sys.stdout.buffer.write(random.randbytes(70000))" > noise.bin
for data in text zeros noise; do
    file=$data.$( [ $data = text ] && echo txt || echo bin )
    gzip -n -9 -c "$file" > "$OUT/gz/$data.gz"
    bzip2 -9 -c "$file" > "$OUT/bz2/$data.bz2"
    xz -6 -c "$file" > "$OUT/xz/$data.xz"
    lzip -9 -c "$file" > "$OUT/lz/$data.lz"
    lz4 -q -9 -c "$file" > "$OUT/lz4/$data.lz4"
    zstd -q -19 -c "$file" > "$OUT/zst/$data.zst"
    compress -c "$file" > "$OUT/z/$data.Z"
done
gzip -n -1 -c text.txt > "$OUT/gz/fastest.gz"
cp text.txt named.txt && gzip -9 named.txt && mv named.txt.gz "$OUT/gz/with-name.gz"
(gzip -n -c text.txt; gzip -n -c noise.bin) > "$OUT/gz/two-members.gz"
bzip2 -1 -c text.txt > "$OUT/bz2/fastest.bz2"
(bzip2 -c text.txt; bzip2 -c zeros.bin) > "$OUT/bz2/two-streams.bz2"
xz -0 -c text.txt > "$OUT/xz/fastest.xz"
xz -9e -c text.txt > "$OUT/xz/extreme.xz"
xz --check=crc32 -c text.txt > "$OUT/xz/crc32.xz"
xz --check=sha256 -c text.txt > "$OUT/xz/sha256.xz"
xz --check=none -c text.txt > "$OUT/xz/no-check.xz"
xz --delta=dist=4 --lzma2=preset=6 -c text.txt > "$OUT/xz/delta.xz"
xz --x86 --lzma2=preset=6 -c text.txt > "$OUT/xz/x86.xz"
xz --block-size=20000 -c text.txt > "$OUT/xz/blocks.xz"
(xz -c text.txt; xz -c noise.bin) > "$OUT/xz/two-streams.xz"
lzip -0 -c text.txt > "$OUT/lz/fastest.lz"
lzip -b 20KiB -c text.txt > "$OUT/lz/members.lz"
lz4 -q -1 -c text.txt > "$OUT/lz4/fastest.lz4"
lz4 -q -l -c text.txt > "$OUT/lz4/legacy.lz4"
lz4 -q -BD -B4 -c text.txt > "$OUT/lz4/linked-blocks.lz4"
lz4 -q -BX --content-size -c text.txt > "$OUT/lz4/block-checksums.lz4"
lz4 -q --no-frame-crc -c text.txt > "$OUT/lz4/no-checksum.lz4"
zstd -q -1 -c text.txt > "$OUT/zst/fastest.zst"
zstd -q --fast=5 -c text.txt > "$OUT/zst/negative-level.zst"
zstd -q --no-check -c text.txt > "$OUT/zst/no-check.zst"
zstd -q --ultra -22 -c text.txt > "$OUT/zst/ultra.zst"
(zstd -q -c text.txt; zstd -q -c noise.bin) > "$OUT/zst/two-frames.zst"
compress -b 10 -c text.txt > "$OUT/z/ten-bits.Z"
compress -b 12 -c text.txt > "$OUT/z/twelve-bits.Z"
python3 - "$OUT" <<'PYTHON'
import io, snappy, sys, zlib
out = sys.argv[1]
data = {name: open(f, "rb").read() for name, f in (("text", "text.txt"), ("zeros", "zeros.bin"), ("noise", "noise.bin"))}
for name, value in data.items():
    open(f"{out}/zlib/{name}.zlib", "wb").write(zlib.compress(value, 9))
    stream = io.BytesIO()
    snappy.stream_compress(io.BytesIO(value), stream)
    open(f"{out}/sz/{name}.sz", "wb").write(stream.getvalue())
for level in (0, 1):
    open(f"{out}/zlib/level-{level}.zlib", "wb").write(zlib.compress(data["text"], level))
for wbits, strategy, name in ((9, zlib.Z_DEFAULT_STRATEGY, "window-512"), (15, zlib.Z_FIXED, "fixed-codes"),
                              (15, zlib.Z_HUFFMAN_ONLY, "huffman-only"), (15, zlib.Z_RLE, "rle")):
    c = zlib.compressobj(6, zlib.DEFLATED, wbits, 8, strategy)
    open(f"{out}/zlib/{name}.zlib", "wb").write(c.compress(data["text"]) + c.flush())
PYTHON
rm -f text.txt zeros.bin noise.bin

# PDF: drawings that cairo writes (rsvg-convert, from the SVG files), a page that MuPDF writes from its own content stream
# (mutool create), and pictures that Pillow writes; then written again by qpdf and MuPDF in the ways they can write a
# file: object and cross-reference streams, linearized, uncompressed, QDF, encrypted (AES-256, AES-128, RC4), cleaned
for name in shapes paths gradients style; do
    rsvg-convert -f pdf -o "$OUT/pdf/cairo-$name.pdf" "/opt/cov/seed-sources/svg/$name.svg"
done
cat > page.txt <<'PAGE'
%%MediaBox 0 0 300 200
%%Font F1 Helvetica
1 0 0 RG 0 0 1 rg 20 20 100 60 re B
q 0.5 w [4 2] 0 d 10 150 m 290 150 l 150 190 l h S Q
BT /F1 18 Tf 30 120 Td (Hello, PDF) Tj 0 -24 Td [(Kerned) -200 (text)] TJ ET
PAGE
mutool create -o "$OUT/pdf/mupdf-create.pdf" page.txt
python3 - "$OUT/pdf" <<'PYTHON'
import sys
from PIL import Image
out = sys.argv[1]
image = Image.open("base.png").convert("RGB")
image.save(f"{out}/pillow-jpeg.pdf", resolution=72)
image.save(f"{out}/pillow-pages.pdf", save_all=True, append_images=[image.convert("L"), image.rotate(90, expand=True)])
PYTHON
base="$OUT/pdf/cairo-shapes.pdf"
qpdf --object-streams=generate "$base" "$OUT/pdf/qpdf-object-streams.pdf"
qpdf --linearize "$base" "$OUT/pdf/qpdf-linearized.pdf"
qpdf --qdf --object-streams=disable "$base" "$OUT/pdf/qpdf-qdf.pdf"
qpdf --stream-data=uncompress "$OUT/pdf/pillow-pages.pdf" "$OUT/pdf/qpdf-uncompressed.pdf"
qpdf --encrypt --user-password= --owner-password=owner --bits=256 -- "$base" "$OUT/pdf/qpdf-aes256.pdf"
qpdf --encrypt --user-password= --owner-password=owner --bits=128 --use-aes=y -- "$base" "$OUT/pdf/qpdf-aes128.pdf"
qpdf --allow-weak-crypto --encrypt --user-password= --owner-password=owner --bits=128 --use-aes=n -- "$base" "$OUT/pdf/qpdf-rc4.pdf"
qpdf --empty --pages "$base" "$OUT/pdf/mupdf-create.pdf" "$OUT/pdf/pillow-jpeg.pdf" -- "$OUT/pdf/qpdf-merged.pdf"
mutool clean -d "$OUT/pdf/cairo-paths.pdf" "$OUT/pdf/mupdf-decompressed.pdf"
mutool clean -gggz "$OUT/pdf/qpdf-merged.pdf" "$OUT/pdf/mupdf-compressed.pdf"
rm -f page.txt

# MessagePack, by msgpack (Python) from values at the edges of each of its forms (fixint to 64 bits, floats of 32 and
# 64 bits, strings, binary and extensions of every length form, timestamps of 32, 64 and 96 bits), and by msgspec
python3 - "$OUT/msgpack" <<'PYTHON'
import msgpack, msgspec, sys
out = sys.argv[1]
values = {
    "integers": [0, 1, 127, 128, 255, 256, 65535, 65536, 2**32 - 1, 2**32, 2**64 - 1,
                 -1, -32, -33, -128, -129, -32768, -32769, -2**31, -2**31 - 1, -2**63],
    "floats": [0.0, -0.0, 1.5, 3.141592653589793, 1e300, -2.5e-310, float("inf"), float("-inf"), float("nan")],
    "strings": ["", "a", "x" * 31, "y" * 32, "z" * 255, "w" * 256, "v" * 65536, "ünïcödé ✓ 漢字"],
    "binary": [b"", b"\x00\xff", bytes(range(256)), bytes(65536)],
    "extensions": [msgpack.ExtType(code, bytes(range(size % 256)) * (size // 256 + 1))
                   for code, size in ((1, 1), (2, 2), (3, 4), (4, 8), (5, 16), (6, 3), (7, 300), (127, 70000), (42, 17))],
    "timestamps": [msgpack.Timestamp(0), msgpack.Timestamp(2**32 - 1), msgpack.Timestamp(1, 5),
                   msgpack.Timestamp(2**34 - 1, 999999999), msgpack.Timestamp(-1, 0), msgpack.Timestamp(2**40, 7)],
    "nested": {"a": [1, [2, [3, [4, {"b": [None, True, False]}]]]], "": {}, "list": []},
    "big array": list(range(70000)),
    "big map": {str(i): i for i in range(70000)},
    "map16": {i: -i for i in range(20)},
}
record = {"name": "Fandango", "version": [1, 3, 1], "ok": True, "ratio": 0.75, "tags": ["fuzzer", "grammar"], "data": b"\x89PNG"}
for name, value in values.items():
    open(f"{out}/{name.replace(' ', '-')}.msgpack", "wb").write(msgpack.packb(value))
open(f"{out}/record.msgpack", "wb").write(msgpack.packb(record))
open(f"{out}/single-floats.msgpack", "wb").write(msgpack.packb([0.0, -0.0, 1.5, 3.4e38, 1e-40, float("inf"), float("nan")], use_single_float=True))
open(f"{out}/msgspec-record.msgpack", "wb").write(msgspec.msgpack.encode(record))
open(f"{out}/scalar.msgpack", "wb").write(msgpack.packb(42))
PYTHON

# TOML, by tomlkit (tables, arrays of tables, inline tables, dotted keys, every kind of string, number and date, comments)
# and by rtoml
python3 - "$OUT/toml" <<'PYTHON'
import datetime, rtoml, sys, tomlkit
out = sys.argv[1]
data = {
    "title": "TOML seeds", "integer": 42, "negative": -17, "big": 9223372036854775807, "float": 3.14159, "exponent": -1e-10,
    "infinity": float("inf"), "boolean": True,
    "offset-date-time": datetime.datetime(1979, 5, 27, 7, 32, tzinfo=datetime.timezone(datetime.timedelta(hours=-8))),
    "local-date-time": datetime.datetime(1979, 5, 27, 0, 32, 0, 999999), "local-date": datetime.date(1979, 5, 27),
    "local-time": datetime.time(7, 32, 0, 500000),
    "array": [1, 2, 3], "mixed": [[1, 2], ["a", "b"], [1.5, True]], "empty": [],
    "owner": {"name": "Tom Preston-Werner", "unicode": "Ünïcödé ✓ \"quoted\" \\ \t tab"},
    "database": {"ports": [8000, 8001, 8002], "limits": {"cpu": 79.5, "memory": 2048}},
    "products": [{"name": "Hammer", "sku": 738594937}, {}, {"name": "Nail", "sku": 284758393, "color": "gray"}],
}
open(f"{out}/tomlkit.toml", "w").write(tomlkit.dumps(data))
open(f"{out}/rtoml.toml", "w").write(rtoml.dumps(data))
doc = tomlkit.document()
doc.add(tomlkit.comment("written with tomlkit's items, one of each"))
doc.add("literal", tomlkit.string("C:\\Users\\path", literal=True))
doc.add("multiline", tomlkit.string("Roses are red\nViolets are blue\n", multiline=True))
doc.add("multiline-literal", tomlkit.string("first line\n  raw \\n text\n", literal=True, multiline=True))
doc.add("hex", tomlkit.integer("0xDEADBEEF")); doc.add("octal", tomlkit.integer("0o755")); doc.add("binary", tomlkit.integer("0b1101"))
doc.add("underscores", tomlkit.integer("1_000_000")); doc.add("nan", tomlkit.float_("nan"))
doc.add(tomlkit.nl())
point = tomlkit.inline_table(); point.update({"x": 1, "y": -2, "label": "origin"}); doc.add("point", point)
fruit = tomlkit.table(); fruit.add("name", "apple"); fruit.add(tomlkit.comment("a dotted key inside a table"))
physical = tomlkit.table(is_super_table=True); physical.add("color", "red"); fruit.add("physical", physical)
doc.add("fruit", fruit)
servers = tomlkit.aot()
for name, ip in (("alpha", "10.0.0.1"), ("beta", "10.0.0.2")):
    t = tomlkit.table(); t.add("name", name); t.add("ip", ip); servers.append(t)
doc.add("servers", servers)
open(f"{out}/tomlkit-items.toml", "w").write(tomlkit.dumps(doc))
open(f"{out}/empty.toml", "w").write("")
PYTHON

# YAML, by PyYAML in each of its styles (block, flow, canonical, quoted, literal, several documents, anchors and
# aliases, tags, binary, Unicode) and by ruamel.yaml (comments, block scalars, YAML 1.2 directive)
python3 - "$OUT/yaml" <<'PYTHON'
import datetime, io, sys, yaml
from ruamel.yaml import YAML
from ruamel.yaml.scalarstring import FoldedScalarString, LiteralScalarString
out = sys.argv[1]
shared = {"host": "localhost", "port": 5432}
data = {"name": "YAML seeds", "version": 1.2, "count": 42, "negative": -7, "octal": 0o17, "big": 2**70, "on": True,
        "nothing": None, "date": datetime.date(2001, 12, 14), "time": datetime.datetime(2001, 12, 14, 21, 59, 43, 100000),
        "list": [1, "two", 3.0, [4, [5]], {"six": 6}], "empty list": [], "empty map": {},
        "text": "a line\nanother line\n", "unicode": "Ünïcödé ✓ 漢字", "quotes": "it's \"quoted\": # not a comment",
        "development": shared, "production": shared, "binary": b"\x00\x01\x89PNG\xff", "set": {1, 2, 3}}
open(f"{out}/block.yaml", "w").write(yaml.dump(data, allow_unicode=True))
open(f"{out}/flow.yaml", "w").write(yaml.dump(data, default_flow_style=True, width=60))
open(f"{out}/canonical.yaml", "w").write(yaml.dump(data, canonical=True))
open(f"{out}/double-quoted.yaml", "w").write(yaml.safe_dump({k: str(v) for k, v in data.items()}, default_style='"'))
open(f"{out}/single-quoted.yaml", "w").write(yaml.safe_dump({k: str(v) for k, v in data.items()}, default_style="'"))
open(f"{out}/literal.yaml", "w").write(yaml.safe_dump({"a": "one\ntwo\n", "b": "three\n  indented\n"}, default_style="|"))
open(f"{out}/documents.yaml", "w").write(yaml.dump_all([data["list"], shared, "a scalar", None], explicit_start=True,
                                                     explicit_end=True, version=(1, 1), tags={"!e!": "tag:example.com,2000:"}))
open(f"{out}/python-tags.yaml", "w").write(yaml.dump({"tuple": (1, 2), "complex": 1 + 2j, "range": [range(3)][0:0]}))
rt = YAML()
rt.version = (1, 2)
rt.explicit_start = True
doc = rt.load("# settings\nname: ruamel  # inline comment\nitems:\n- 1\n- 2\nnested: {a: 1, b: [x, y]}\n")
doc["literal"] = LiteralScalarString("first\nsecond\n")
doc["folded"] = FoldedScalarString("a long folded line that goes on\n")
stream = io.StringIO(); rt.dump(doc, stream)
open(f"{out}/ruamel.yaml", "w").write(stream.getvalue())
PYTHON

# iCalendar, by icalendar (events, to-dos, journals, free/busy, alarms, a time zone from the system's data, recurrence
# rules of every frequency with their BY parts, exceptions and extra dates) and by ics-py
python3 - "$OUT/ics" <<'PYTHON'
import datetime, sys, zoneinfo
import ics
from icalendar import Alarm, Calendar, Event, FreeBusy, Journal, Timezone, Todo, vRecur
out = sys.argv[1]
berlin = zoneinfo.ZoneInfo("Europe/Berlin")
cal = Calendar(); cal.add("prodid", "-//Fanbase//seeds//EN"); cal.add("version", "2.0")
cal.add_component(Timezone.from_tzinfo(berlin, first_date=datetime.date(2020, 1, 1), last_date=datetime.date(2026, 1, 1)))
rules = [{"freq": "daily", "count": 10}, {"freq": "weekly", "interval": 2, "byday": ["mo", "we", "fr"], "until": datetime.datetime(2025, 12, 31, tzinfo=datetime.timezone.utc)},
         {"freq": "monthly", "byday": ["-1fr"], "count": 12}, {"freq": "monthly", "bymonthday": [1, 15, -1]},
         {"freq": "yearly", "bymonth": [2], "bymonthday": [29], "count": 3}, {"freq": "yearly", "byweekno": [1, 20], "byday": ["mo"], "wkst": "su"},
         {"freq": "monthly", "byday": ["mo", "tu", "we", "th", "fr"], "bysetpos": [-1], "count": 6},
         {"freq": "yearly", "byyearday": [1, 100, -1]}, {"freq": "hourly", "interval": 6, "byhour": [0, 12], "count": 8},
         {"freq": "minutely", "interval": 90, "count": 5}, {"freq": "secondly", "bysecond": [0, 30], "count": 4}]
for i, rule in enumerate(rules):
    e = Event(); e.add("uid", f"rule-{i}@fanbase"); e.add("summary", f"Rule {i}")
    e.add("dtstamp", datetime.datetime(2024, 1, 1, tzinfo=datetime.timezone.utc))
    e.add("dtstart", datetime.datetime(2024, 1, 1 + i, 9, 30, tzinfo=berlin)); e.add("duration", datetime.timedelta(hours=1, minutes=15))
    e.add("rrule", vRecur(rule))
    if i == 0:
        e.add("exdate", [datetime.datetime(2024, 1, 3, 9, 30, tzinfo=berlin)])
        e.add("rdate", [datetime.datetime(2024, 2, 1, 9, 30, tzinfo=berlin)])
        a = Alarm(); a.add("action", "DISPLAY"); a.add("description", "Reminder"); a.add("trigger", datetime.timedelta(minutes=-15)); e.add_component(a)
    cal.add_component(e)
t = Todo(); t.add("uid", "todo@fanbase"); t.add("summary", "A to-do"); t.add("dtstamp", datetime.datetime(2024, 1, 1, tzinfo=datetime.timezone.utc))
t.add("due", datetime.date(2024, 3, 1)); t.add("priority", 1); t.add("status", "NEEDS-ACTION"); t.add("categories", ["work", "fuzzing"]); cal.add_component(t)
j = Journal(); j.add("uid", "journal@fanbase"); j.add("dtstamp", datetime.datetime(2024, 1, 1, tzinfo=datetime.timezone.utc))
j.add("description", "A journal entry, long enough to be folded over more than one line by the writer, with commas, semicolons; and a backslash \\ too.")
cal.add_component(j)
f = FreeBusy(); f.add("uid", "busy@fanbase"); f.add("dtstamp", datetime.datetime(2024, 1, 1, tzinfo=datetime.timezone.utc))
f.add("freebusy", (datetime.datetime(2024, 1, 1, 8, tzinfo=datetime.timezone.utc), datetime.datetime(2024, 1, 1, 9, tzinfo=datetime.timezone.utc))); cal.add_component(f)
open(f"{out}/icalendar.ics", "wb").write(cal.to_ical())
c = ics.Calendar()
for i in range(3):
    c.events.add(ics.Event(name=f"Event {i}", begin=datetime.datetime(2024, 5, 1 + i, 10, tzinfo=datetime.timezone.utc),
                           duration=datetime.timedelta(minutes=30 * (i + 1)), location="Saarbrücken", description="ics-py"))
open(f"{out}/ics-py.ics", "w").write(c.serialize())
PYTHON

# NIfTI, by nibabel: NIfTI-1 and NIfTI-2 images of 2 to 5 dimensions and of each data type, with scaling, qform and
# sform, extensions, and big-endian
python3 - "$OUT/nii" <<'PYTHON'
import sys
import numpy as np
import nibabel as nib
out = sys.argv[1]
rng = np.random.default_rng(1)
affine = np.array([[-2.0, 0, 0, 90], [0, 2.0, 0, -126], [0, 0, 2.0, -72], [0, 0, 0, 1]])
images = {"uint8-3d": rng.integers(0, 255, (8, 8, 4), dtype=np.uint8), "int16-4d": rng.integers(-500, 500, (6, 6, 3, 2), dtype=np.int16),
          "float32-2d": rng.standard_normal((16, 12)).astype(np.float32), "float64-5d": rng.standard_normal((3, 3, 2, 2, 2)),
          "int32": rng.integers(-2**30, 2**30, (5, 5, 5), dtype=np.int32), "uint16": rng.integers(0, 65535, (7, 9), dtype=np.uint16),
          "int8": rng.integers(-128, 127, (4, 4, 4), dtype=np.int8), "int64": rng.integers(-2**40, 2**40, (3, 3, 3), dtype=np.int64),
          "complex64": (rng.standard_normal((4, 4)) + 1j * rng.standard_normal((4, 4))).astype(np.complex64)}
for name, data in images.items():
    nib.save(nib.Nifti1Image(data, affine, dtype=data.dtype), f"{out}/{name}.nii")
rgb = np.zeros((6, 5, 2), dtype=[("R", "u1"), ("G", "u1"), ("B", "u1")]); rgb["R"] = 200; rgb["B"] = 30
nib.save(nib.Nifti1Image(rgb, affine), f"{out}/rgb.nii")
scaled = nib.Nifti1Image(images["int16-4d"], affine); scaled.header.set_slope_inter(0.25, -10); scaled.header.set_xyzt_units("mm", "sec")
scaled.header["descrip"] = b"scaled, with units"; scaled.set_qform(affine, code=1); scaled.set_sform(affine, code=2)
nib.save(scaled, f"{out}/scaled.nii")
ext = nib.Nifti1Image(images["uint8-3d"], affine)
ext.header.extensions.append(nib.nifti1.Nifti1Extension("comment", b"a comment, in an extension"))
ext.header.extensions.append(nib.nifti1.Nifti1Extension(4, b"<AFNI_attributes/>"))
nib.save(ext, f"{out}/extensions.nii")
nib.save(nib.Nifti2Image(images["float32-2d"], affine), f"{out}/nifti2-float32.nii")
nib.save(nib.Nifti2Image(images["int16-4d"], affine), f"{out}/nifti2-int16.nii")
big = nib.Nifti1Image(images["int32"].astype(">i4"), affine, header=nib.Nifti1Header(endianness=">"))
nib.save(big, f"{out}/big-endian.nii")
PYTHON

# ASN.1 DER, by OpenSSL: values of every type from its own generator (asn1parse -genconf), keys, a self-signed
# certificate with extensions, a certificate request, EC parameters, and a signed CMS message
cat > values.cnf <<'CNF'
asn1 = SEQUENCE:top
[top]
boolean = BOOLEAN:TRUE
false = BOOLEAN:FALSE
null = NULL
small = INTEGER:5
negative = INTEGER:-129
big = INTEGER:0x0123456789ABCDEF0123456789ABCDEF
enumerated = ENUMERATED:3
oid = OID:1.2.840.113549.1.1.11
named = OID:commonName
utc = UTCTIME:991231235959Z
generalized = GENTIME:20251231235959Z
utf8 = UTF8:Ünïcödé ✓
printable = PRINTABLESTRING:Hello World
ia5 = IA5STRING:user@example.com
t61 = T61STRING:teletex
bmp = BMPSTRING:bmp text
universal = UNIVERSALSTRING:universal
visible = VISIBLESTRING:visible
numeric = NUMERICSTRING:12345 678
bits = FORMAT:HEX,BITSTRING:F0F0A5
bitlist = BITWRAP,SEQUENCE:inner
octets = FORMAT:HEX,OCTETSTRING:DEADBEEF
wrapped = OCTWRAP,SEQUENCE:inner
explicit = EXPLICIT:0,INTEGER:7
implicit = IMPLICIT:1,UTF8:implicit
application = EXPLICIT:3A,SEQUENCE:inner
bigtag = IMPLICIT:1000C,OCTETSTRING:x
set = SET:inner
[inner]
a = INTEGER:1
b = PRINTABLESTRING:inner
c = SEQUENCE:empty
[empty]
CNF
openssl asn1parse -genconf values.cnf -out "$OUT/der/genconf-values.der" > /dev/null
openssl genpkey -quiet -algorithm EC -pkeyopt ec_paramgen_curve:P-256 -outform DER -out "$OUT/der/ec-key.der"
openssl genpkey -quiet -algorithm RSA -pkeyopt rsa_keygen_bits:1024 -outform DER -out "$OUT/der/rsa-key.der"
openssl genpkey -quiet -algorithm ED25519 -outform DER -out "$OUT/der/ed25519-key.der"
openssl pkey -inform DER -in "$OUT/der/rsa-key.der" -pubout -outform DER -out "$OUT/der/rsa-public.der"
openssl req -x509 -new -key "$OUT/der/ec-key.der" -keyform DER -subj "/C=DE/O=Fanbase/CN=seed.example" -days 365 \
    -addext "subjectAltName=DNS:seed.example,IP:192.0.2.1,email:a@seed.example" -addext "keyUsage=critical,digitalSignature" \
    -addext "extendedKeyUsage=serverAuth" -addext "certificatePolicies=1.2.3.4" -outform DER -out "$OUT/der/certificate.der"
openssl req -new -key "$OUT/der/rsa-key.der" -keyform DER -subj "/CN=request/O=Fanbase/OU=Ünit" -utf8 -outform DER -out "$OUT/der/request.der"
openssl ecparam -name secp384r1 -outform DER -out "$OUT/der/ec-parameters.der"
openssl ecparam -name prime256v1 -param_enc explicit -outform DER -out "$OUT/der/ec-explicit.der"
echo "a message" > message.txt
openssl cms -sign -in message.txt -signer "$OUT/der/certificate.der" -inkey "$OUT/der/ec-key.der" -keyform DER -outform DER \
    -nodetach -out "$OUT/der/cms-signed.der"
rm -f values.cnf message.txt

# DNS messages, by dnspython (queries with EDNS, and answers with records of many types, compressed names, and EDNS
# options) and by dnslib
python3 - "$OUT/dns" <<'PYTHON'
import sys
import dns.edns, dns.flags, dns.message, dns.name, dns.rdata, dns.rdataclass, dns.rdatatype, dns.rrset
import dnslib
out = sys.argv[1]
q = dns.message.make_query("www.example.com.", "A")
open(f"{out}/query.dns", "wb").write(q.to_wire())
q2 = dns.message.make_query("example.org.", "AAAA", use_edns=0, want_dnssec=True, payload=4096,
                            options=[dns.edns.ECSOption("192.0.2.0", 24), dns.edns.GenericOption(10, b"\x01\x02\x03\x04\x05\x06\x07\x08")])
open(f"{out}/query-edns.dns", "wb").write(q2.to_wire())
records = {
    "A": ["192.0.2.1", "198.51.100.7"], "AAAA": ["2001:db8::1"], "NS": ["ns1.example.com.", "ns2.example.com."],
    "CNAME": ["alias.example.com."], "MX": ["10 mail.example.com.", "20 mail2.example.com."],
    "TXT": ['"v=spf1 -all"', '"two" "strings" ""'], "SOA": ["ns1.example.com. hostmaster.example.com. 2024010101 7200 3600 1209600 300"],
    "PTR": ["host.example.com."], "SRV": ["10 60 5060 sip.example.com."], "CAA": ['0 issue "letsencrypt.org"'],
    "NAPTR": ['100 10 "U" "E2U+sip" "!^.*$!sip:info@example.com!" .'], "HINFO": ['"ARM" "Linux"'],
    "SSHFP": ["1 1 dd465c09cfa51fb45020cc83316fff21b9ec74ac"],
    "TLSA": ["3 1 1 0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"],
    "DS": ["60485 5 1 2bb183af5f22588179a53b0a98631fad1a292118"],
    "DNSKEY": ["257 3 13 mdsswUyr3DPW132mOi8V9xESWE8jTo0dxCjjnopKl+GqJxpVXckHAeF+KkxLbxILfDLUT0rAK9iUzy1L53eKGQ=="],
    "RRSIG": ["A 13 3 3600 20240201000000 20240101000000 12345 example.com. dGVzdHNpZ25hdHVyZQ=="],
    "NSEC": ["next.example.com. A MX RRSIG NSEC TYPE1234"], "NSEC3": ["1 1 12 aabbccdd 2vptu5timamqttgl4luu9kg21e0aor3s A RRSIG"],
    "URI": ['10 1 "https://example.com/"'], "SVCB": ['1 svc.example.com. alpn="h2,h3" port=8443'],
    "HTTPS": ['1 . alpn="h3" ipv4hint=192.0.2.1 ipv6hint=2001:db8::1'], "LOC": ["52 14 05.000 N 13 11 22.000 E 34.00m 1m 10000m 10m"],
    "OPENPGPKEY": ["dGVzdA=="], "CERT": ["1 0 0 dGVzdA=="], "SPF": ['"v=spf1 -all"'], "TYPE65000": [r"\# 4 deadbeef"],
}
response = dns.message.make_response(dns.message.make_query("example.com.", "ANY"))
response.flags |= dns.flags.AA
for rtype, texts in records.items():
    rrset = dns.rrset.from_text_list("example.com." if rtype not in ("PTR",) else "1.2.0.192.in-addr.arpa.", 3600, "IN", rtype, texts)
    response.answer.append(rrset)
response.authority.append(dns.rrset.from_text("example.com.", 3600, "IN", "NS", "ns1.example.com."))
response.additional.append(dns.rrset.from_text("ns1.example.com.", 3600, "IN", "A", "192.0.2.53"))
response.use_edns(0, 0, 1232, options=[dns.edns.GenericOption(dns.edns.COOKIE, bytes(range(24)))])
open(f"{out}/answer-many-types.dns", "wb").write(response.to_wire())
nx = dns.message.make_response(dns.message.make_query("missing.example.com.", "A")); nx.set_rcode(3)
nx.authority.append(dns.rrset.from_text("example.com.", 300, "IN", "SOA", records["SOA"][0]))
open(f"{out}/nxdomain.dns", "wb").write(nx.to_wire())
chaos = dns.message.make_query("version.bind.", "TXT", "CH")
open(f"{out}/chaos.dns", "wb").write(chaos.to_wire())
reply = dnslib.DNSRecord.question("example.net", "MX").reply()
for rr in dnslib.RR.fromZone("example.net. 60 IN MX 5 mx.example.net.\nmx.example.net. 60 IN A 203.0.113.5\nexample.net. 60 IN TXT \"dnslib\""):
    reply.add_answer(rr)
open(f"{out}/dnslib-reply.dns", "wb").write(reply.pack())
open(f"{out}/dnslib-query.dns", "wb").write(dnslib.DNSRecord.question("_sip._udp.example.net", "SRV").pack())
PYTHON

# AIFF, Sun AU, CAF and Creative Voice, by the system's FFmpeg, SoX and libsndfile (through soundfile) from the two
# tones: the sample formats and compressions each of them writes. WavPack by its own encoder in its modes (fast, high,
# very high, extra, joint stereo off, MD5, hybrid) and by FFmpeg; Matroska and WebM by mkvmerge and FFmpeg (PCM, FLAC,
# ALAC, Opus; chapters, tags, an attachment, compression); MP4 by FFmpeg (ALAC, PCM, floats, Opus, FLAC; fragmented,
# moved to the front, tagged); MIDI by csvmidi, from CSV, and by mido
for codec in pcm_s16be pcm_s24be pcm_s32be pcm_s8 pcm_f32be pcm_f64be pcm_alaw pcm_mulaw adpcm_ima_qt; do
    sound -i tones.wav -c:a "$codec" "$OUT/aiff/ffmpeg-$codec.aiff"
done
sound -i tones.wav -metadata title=Seed -metadata artist=Fanbase -metadata copyright=CC0 -write_id3v2 1 "$OUT/aiff/ffmpeg-tagged.aiff"
sox tones.wav -b 8 "$OUT/aiff/sox-eight-bit.aiff"
sox tones.wav --comment "a comment for the seed" "$OUT/aiff/sox-comment.aiff"
for codec in pcm_mulaw pcm_alaw pcm_s8 pcm_s16be pcm_s24be pcm_s32be pcm_f32be pcm_f64be; do
    sound -i tones.wav -ac 1 -c:a "$codec" "$OUT/au/ffmpeg-$codec.au"
done
sound -i tones.wav -ac 1 -ar 16000 -c:a adpcm_g722 "$OUT/au/ffmpeg-g722.au"
sox tones.wav -e u-law -r 8000 -c 1 "$OUT/au/sox-u-law.au"
sox tones.wav --comment "annotation" -b 16 "$OUT/au/sox-annotated.au"
for codec in pcm_s16le pcm_s24be pcm_f32le pcm_f64be pcm_alaw pcm_mulaw adpcm_ima_qt alac; do
    sound -i tones.wav -c:a "$codec" "$OUT/caf/ffmpeg-$codec.caf"
done
for codec in pcm_u8 pcm_s16le pcm_alaw pcm_mulaw; do
    sound -i tones.wav -ac 1 -ar 22050 -c:a "$codec" "$OUT/voc/ffmpeg-$codec.voc"
done
sox tones.wav -b 8 -e unsigned "$OUT/voc/sox-eight-bit.voc"
sox tones.wav -b 16 -e signed "$OUT/voc/sox-sixteen-bit.voc"
python3 - "$OUT" <<'PYTHON'
import sys
import soundfile
out = sys.argv[1]
data, rate = soundfile.read("tones.wav")
for kind, subtypes in (("AIFF", ["PCM_U8", "PCM_16", "PCM_24", "FLOAT", "ULAW", "ALAW", "IMA_ADPCM"]),
                       ("AU", ["PCM_16", "FLOAT", "DOUBLE", "G721_32", "G723_24", "G723_40"]),
                       ("CAF", ["PCM_16", "PCM_24", "FLOAT", "ALAC_16", "ALAC_20", "ALAC_24", "ALAC_32", "ULAW"]),
                       ("VOC", ["PCM_U8", "PCM_16", "ULAW", "ALAW"])):
    for subtype in subtypes:
        sound = data[:, 0] if subtype.startswith("G72") or kind == "VOC" else data
        soundfile.write(f"{out}/{kind.lower()}/libsndfile-{subtype.lower()}.{kind.lower()}", sound,
                        8000 if subtype.startswith("G72") else rate, subtype=subtype, format=kind)
PYTHON
for mode in "" -f -h -hh -x6 -j0 -m -b2.5 -b3.0x; do
    wavpack -q -y $mode tones.wav -o "$OUT/wv/wavpack${mode:--default}.wv"
done
sound -i tones.wav -ac 1 -ar 8000 -c:a pcm_u8 eight.wav && wavpack -q -y eight.wav -o "$OUT/wv/wavpack-eight-bit.wv"
sound -i tones.wav -c:a pcm_s24le t24.wav && wavpack -q -y -m t24.wav -o "$OUT/wv/wavpack-24-bit.wv"
sound -i tones.wav -c:a pcm_f32le tf.wav && wavpack -q -y tf.wav -o "$OUT/wv/wavpack-float.wv"
sound -i tones.wav -af "pan=5.1|FL=c0|FR=c1|FC=c0|LFE=c1|BL=c0|BR=c1" t6.wav && wavpack -q -y t6.wav -o "$OUT/wv/wavpack-six-channels.wv"
sound -i tones.wav -c:a wavpack "$OUT/wv/ffmpeg.wv"
rm -f eight.wav t24.wav tf.wav t6.wav
mkvmerge -q -o "$OUT/mkv/mkvmerge-pcm.mkv" tones.wav
sound -i tones.wav -c:a flac tones.flac && mkvmerge -q -o "$OUT/mkv/mkvmerge-flac.mkv" --title Seed tones.flac
mkvmerge -q -o "$OUT/mkv/mkvmerge-zlib.mkv" --compression 0:zlib tones.wav
printf ';FFMETADATA1\ntitle=Seed\n[CHAPTER]\nTIMEBASE=1/1000\nSTART=0\nEND=250\ntitle=First\n[CHAPTER]\nTIMEBASE=1/1000\nSTART=250\nEND=500\ntitle=Second\n' > chapters.txt
sound -i tones.wav -i chapters.txt -map_metadata 1 -map_chapters 1 -c:a alac "$OUT/mkv/ffmpeg-alac-chapters.mkv"
sound -i tones.wav -c:a pcm_f32le -metadata title=Seed -metadata artist=Fanbase "$OUT/mkv/ffmpeg-float-tags.mkv"
sound -i tones.wav -c:a pcm_s16le -attach chapters.txt -metadata:s:t mimetype=text/plain "$OUT/mkv/ffmpeg-attachment.mkv"
sound -i tones.wav -c:a libopus "$OUT/mkv/ffmpeg-opus.webm"
sound -i tones.wav -c:a pcm_s16le -live 1 -cluster_time_limit 100 "$OUT/mkv/ffmpeg-live.mkv"
sound -i tones.wav -c:a alac "$OUT/mp4/ffmpeg-alac.m4a"
sound -i tones.wav -c:a pcm_s16le "$OUT/mp4/ffmpeg-ipcm.mp4"
sound -i tones.wav -c:a pcm_s24be "$OUT/mp4/ffmpeg-ipcm-24.mp4"
sound -i tones.wav -c:a pcm_f32le "$OUT/mp4/ffmpeg-fpcm.mp4"
sound -i tones.wav -c:a libopus "$OUT/mp4/ffmpeg-opus.mp4"
sound -i tones.wav -c:a flac "$OUT/mp4/ffmpeg-flac.mp4"
sound -i tones.wav -c:a alac -movflags frag_keyframe+empty_moov "$OUT/mp4/ffmpeg-fragmented.mp4"
sound -i tones.wav -c:a alac -movflags +faststart -metadata title=Seed -metadata artist=Fanbase -metadata album=Seeds "$OUT/mp4/ffmpeg-faststart-tags.m4a"
rm -f tones.flac chapters.txt
cat > zero.csv <<'CSV'
0, 0, Header, 0, 1, 480
1, 0, Start_track
1, 0, Title_t, "A seed"
1, 0, Tempo, 500000
1, 0, Time_signature, 4, 2, 24, 8
1, 0, Key_signature, -3, "major"
1, 0, Program_c, 0, 19
1, 0, Note_on_c, 0, 60, 90
1, 240, Note_on_c, 0, 64, 90
1, 480, Note_off_c, 0, 60, 0
1, 480, Control_c, 0, 7, 100
1, 600, Pitch_bend_c, 0, 9000
1, 720, Note_off_c, 0, 64, 64
1, 960, End_track
0, 0, End_of_file
CSV
cat > one.csv <<'CSV'
0, 0, Header, 1, 3, 96
1, 0, Start_track
1, 0, Copyright_t, "CC0"
1, 0, Tempo, 600000
1, 0, SMPTE_offset, 96, 0, 0, 0, 0
1, 0, Sequencer_specific, 3, 0, 0, 65
1, 384, End_track
2, 0, Start_track
2, 0, Title_t, "Melody"
2, 0, MIDI_port, 0
2, 0, Note_on_c, 1, 72, 100
2, 96, Poly_aftertouch_c, 1, 72, 50
2, 192, Note_on_c, 1, 72, 0
2, 192, Channel_aftertouch_c, 1, 30
2, 200, System_exclusive, 5, 126, 127, 9, 1, 247
2, 384, End_track
3, 0, Start_track
3, 0, Text_t, "Drums"
3, 0, Channel_prefix, 9
3, 0, Note_on_c, 9, 36, 127
3, 48, Note_on_c, 9, 36, 0
3, 96, Marker_t, "Bar 2"
3, 96, Cue_point_t, "Cue"
3, 96, Lyric_t, "la"
3, 384, End_track
0, 0, End_of_file
CSV
csvmidi zero.csv "$OUT/mid/csvmidi-format-0.mid"
csvmidi one.csv "$OUT/mid/csvmidi-format-1.mid"
csvmidi -z one.csv "$OUT/mid/csvmidi-no-running-status.mid"
rm -f zero.csv one.csv
python3 - "$OUT/mid" <<'PYTHON'
import sys
import mido
out = sys.argv[1]
for kind in (0, 1, 2):
    song = mido.MidiFile(type=kind, ticks_per_beat=240)
    for t in range(1 if kind == 0 else 3):
        track = mido.MidiTrack()
        song.tracks.append(track)
        track.append(mido.MetaMessage("track_name", name=f"Track {t}"))
        for k in range(16):
            track.append(mido.Message("note_on", channel=t, note=48 + k, velocity=80, time=0 if k == 0 else 60))
            track.append(mido.Message("note_off", channel=t, note=48 + k, velocity=0, time=60))
        track.append(mido.Message("control_change", channel=t, control=64, value=127, time=0))
        track.append(mido.Message("sysex", data=[0x7e, 0x7f, 0x09, 0x01]))
    song.save(f"{out}/mido-type-{kind}.mid")
PYTHON

cp /opt/cov/seed-sources/svg/*.svg "$OUT/svg/"
rm -f base.png base.jpg gray.jpg gray.png alpha.png sixteen.png tones.wav sparse.bin lib.c && rm -r tree
find "$OUT" -type f | sort | sed 's#^#seed: #'
