"""Ask pikepdf about a PDF: exit 0 if it opens it and parses the content stream of every page, else say why and exit 1."""

import sys

try:
    import pikepdf
    with pikepdf.open(sys.argv[1]) as pdf:
        for page in pdf.pages:
            pikepdf.parse_content_stream(page)
except Exception as exc:  # whatever it raises is a rejection
    print(f"{type(exc).__name__}: {str(exc).splitlines()[0] if str(exc) else ''}", file=sys.stderr)
    sys.exit(1)
