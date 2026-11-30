"""Ask msgpack about a file: exit 0 if it decodes it as one MessagePack value (and nothing after it), else say why and
exit 1."""

import sys

try:
    import msgpack
    with open(sys.argv[1], 'rb') as f:
        msgpack.unpackb(f.read(), raw=False, strict_map_key=False)
except Exception as exc:  # whatever it raises is a rejection
    print(f"{type(exc).__name__}: {str(exc).splitlines()[0] if str(exc) else ''}", file=sys.stderr)
    sys.exit(1)
