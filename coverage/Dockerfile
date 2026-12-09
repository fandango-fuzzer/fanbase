# The libraries that read the registry's formats, built so that every line a run reaches is counted, and the
# programs and tools that `fanbase evaluate --coverage` needs to count them. CI uses this image rather than
# compiling anything: building it takes a while (about ten minutes), running it does not.
#
#   docker build -t fanbase-coverage coverage/
#   docker run --rm -v "$PWD":/registry -w /registry fanbase-coverage \
#       fanbase evaluate png --coverage --curve 1,10,100,1000 -n 1000 --hide-crashes
#
# What is in it is pinned (see build-libs.sh); the base image is not.
FROM python:3.12-slim

# These say which repository the package belongs to, so that GitHub links it there (and it can be made public from it).
LABEL org.opencontainers.image.source="https://github.com/fandango-fuzzer/fanbase" \
      org.opencontainers.image.description="The libraries that read the Fanbase registry's formats, built so that what a run reaches is counted" \
      org.opencontainers.image.licenses="Apache-2.0"

# unrar and 7-Zip's RAR codec are in Debian's non-free
RUN sed -i 's/^Components: main$/Components: main non-free/' /etc/apt/sources.list.d/debian.sources \
    && apt-get update \
    && apt-get install -y --no-install-recommends build-essential cmake ninja-build pkg-config git ca-certificates curl \
        zlib1g-dev libjpeg-dev liblzma-dev libzstd-dev libbz2-dev imagemagick webp age ffmpeg libjpeg-turbo-progs libtiff-tools giflib-tools pngcheck \
        libpng-dev libde265-dev libkvazaar-dev libbrotli-dev libjxl-tools librsvg2-bin flac mpg123 faad vorbis-tools \
        libarchive-tools 7zip 7zip-rar unzip zip cpio cabextract unrar arj unar gcab \
        libxml2-utils expat libxerces-c-samples jq yajl-tools perl nodejs \
        meson libwoff-dev liblz4-dev libgtest-dev opentype-sanitizer woff2 woff-tools pcf2bdf xfonts-utils xfonts-base \
        fonts-dejavu-core fonts-freefont-otf fonts-cantarell \
        gzip bzip2 xz-utils lzip plzip lz4 zstd ncompress busybox \
        qpdf poppler-utils mupdf-tools nifti-bin openssl \
        sox mkvtoolnix wavpack midicsv gstreamer1.0-tools gstreamer1.0-plugins-good gstreamer1.0-plugins-bad \
    && rm -rf /var/lib/apt/lists/*

# `fanbase` is the one to evaluate with; pass FANBASE=/path/to/a.whl to build with a version that is not released.
ARG FANBASE="fanbase>=0.5"
RUN pip install --no-cache-dir fandango-fuzzer Pillow pillow-heif soundfile cbor2 cbor-diag fonttools brotli psd-tools \
        isal lz4 zstandard python-snappy cramjam pypdf pikepdf msgpack msgspec tomlkit rtoml pyyaml ruamel.yaml \
        icalendar ics nibabel pyasn1 asn1crypto dnspython dnslib mutagen mido ${FANBASE:+"$FANBASE"}
# uvlparser pins an older ANTLR runtime than Fandango's: without its dependencies, Fandango keeps its own
RUN pip install --no-cache-dir --no-deps uvlparser

# the libraries, from pinned sources, built with counting; the slow part, so first
COPY build-libs.sh /opt/cov/build-libs.sh
RUN /opt/cov/build-libs.sh

# the programs that read a file with them, and the tools that clear and read the counters
COPY libs.json /opt/cov/libs.json
COPY harness /opt/cov/harness
COPY build-harness.sh /opt/cov/build-harness.sh
RUN /opt/cov/build-harness.sh
COPY bin /opt/cov/bin
COPY seeds /opt/cov/seed-sources
COPY make-seeds.sh /opt/cov/make-seeds.sh
RUN chmod +x /opt/cov/bin/* && /opt/cov/make-seeds.sh

ENV PATH=/opt/cov/bin:$PATH
WORKDIR /registry
