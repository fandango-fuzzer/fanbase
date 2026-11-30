"""Ask dnspython about a file: exit 0 if it reads it as a DNS message in wire format, else say why and exit 1."""

import sys

try:
    import dns.message
    with open(sys.argv[1], 'rb') as f:
        dns.message.from_wire(f.read())
except Exception as exc:  # whatever it raises is a rejection
    print(f"{type(exc).__name__}: {str(exc).splitlines()[0] if str(exc) else ''}", file=sys.stderr)
    sys.exit(1)
