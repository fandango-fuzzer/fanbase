"""Ask Poppler about a PDF: exit 0 if pdftoppm draws every page (at 10 dpi, into a directory that is then removed),
else say why and exit 1. pdftoppm says what it could not read on stderr and exits 1 or more."""

import subprocess
import sys
import tempfile

with tempfile.TemporaryDirectory() as out:
    run = subprocess.run(["pdftoppm", "-r", "10", sys.argv[1], out + "/page"], capture_output=True, text=True, errors="replace")
if run.returncode != 0:
    print((run.stderr.strip().splitlines() or ["pdftoppm exited %d" % run.returncode])[-1], file=sys.stderr)
    sys.exit(1)
