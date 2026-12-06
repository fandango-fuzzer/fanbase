"""Ask icalendar about a file: exit 0 if it parses it as an iCalendar stream, else say why and exit 1."""

import sys

try:
    from icalendar import Calendar
    with open(sys.argv[1], 'rb') as f:
        Calendar.from_ical(f.read())
except Exception as exc:  # whatever it raises is a rejection
    print(f"{type(exc).__name__}: {str(exc).splitlines()[0] if str(exc) else ''}", file=sys.stderr)
    sys.exit(1)
