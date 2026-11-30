"""Ask ruamel.yaml about a file: exit 0 if its safe loader (pure Python, YAML 1.2) loads every document, else say why
and exit 1."""

import sys

try:
    import warnings
    from ruamel.yaml import YAML
    warnings.simplefilter('ignore')
    with open(sys.argv[1], 'rb') as f:
        list(YAML(typ='safe', pure=True).load_all(f))
except Exception as exc:  # whatever it raises is a rejection
    print(f"{type(exc).__name__}: {str(exc).splitlines()[0] if str(exc) else ''}", file=sys.stderr)
    sys.exit(1)
