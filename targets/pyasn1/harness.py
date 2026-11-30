"""Ask pyasn1 about a file: exit 0 if its DER decoder decodes it as one value, with no schema and nothing after it,
else say why and exit 1."""

import sys

try:
    from pyasn1.codec.der import decoder
    with open(sys.argv[1], 'rb') as f:
        value, rest = decoder.decode(f.read())
    if rest:
        raise ValueError('data after the value (%d bytes)' % len(rest))
except Exception as exc:  # whatever it raises is a rejection
    print(f"{type(exc).__name__}: {str(exc).splitlines()[0] if str(exc) else ''}", file=sys.stderr)
    sys.exit(1)
