"""Ask Python's tomllib about a file: exit 0 if it parses it as a TOML document, else say why and exit 1."""

import sys

try:
    import tomllib
    with open(sys.argv[1], 'rb') as f:
        tomllib.load(f)
except Exception as exc:  # whatever it raises is a rejection
    print(f"{type(exc).__name__}: {str(exc).splitlines()[0] if str(exc) else ''}", file=sys.stderr)
    sys.exit(1)
