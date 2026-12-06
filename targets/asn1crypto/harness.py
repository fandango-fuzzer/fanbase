"""Ask asn1crypto about a file: exit 0 if it parses it as one value, strictly, and turns it into Python values, else
say why and exit 1."""

import sys

try:
    from asn1crypto import core
    with open(sys.argv[1], 'rb') as f:
        core.load(f.read(), strict=True).native
except Exception as exc:  # whatever it raises is a rejection
    print(f"{type(exc).__name__}: {str(exc).splitlines()[0] if str(exc) else ''}", file=sys.stderr)
    sys.exit(1)
