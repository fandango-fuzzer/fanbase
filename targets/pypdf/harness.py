"""Ask pypdf about a PDF: exit 0 if it reads it and extracts the text of every page, else say why and exit 1."""

import sys

try:
    from pypdf import PdfReader
    reader = PdfReader(sys.argv[1])
    for page in reader.pages:
        page.extract_text()
except Exception as exc:  # whatever it raises is a rejection
    print(f"{type(exc).__name__}: {str(exc).splitlines()[0] if str(exc) else ''}", file=sys.stderr)
    sys.exit(1)
