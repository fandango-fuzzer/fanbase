"""Ask ics.py about a file: exit 0 if it parses it as a calendar (UTF-8), else say why and exit 1."""

import sys

try:
    from ics import Calendar
    with open(sys.argv[1], encoding='utf-8') as f:
        Calendar(f.read())
except Exception as exc:  # whatever it raises is a rejection
    print(f"{type(exc).__name__}: {str(exc).splitlines()[0] if str(exc) else ''}", file=sys.stderr)
    sys.exit(1)
