"""Ask PyYAML about a file: exit 0 if its safe loader (the Python one) loads every document, else say why and exit 1."""

import sys

try:
    import yaml
    with open(sys.argv[1], 'rb') as f:
        list(yaml.load_all(f, Loader=yaml.SafeLoader))
except Exception as exc:  # whatever it raises is a rejection
    print(f"{type(exc).__name__}: {str(exc).splitlines()[0] if str(exc) else ''}", file=sys.stderr)
    sys.exit(1)
