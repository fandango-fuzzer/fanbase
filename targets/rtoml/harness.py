"""Ask rtoml about a file: exit 0 if it parses it as a TOML document (UTF-8), else say why and exit 1."""

import sys

try:
    import rtoml
    with open(sys.argv[1], encoding='utf-8') as f:
        rtoml.load(f)
except Exception as exc:  # whatever it raises is a rejection
    print(f"{type(exc).__name__}: {str(exc).splitlines()[0] if str(exc) else ''}", file=sys.stderr)
    sys.exit(1)
