"""Ask mkvmerge about a Matroska file: exit 0 if it reads the whole file (it remuxes it, every block of every track, into a
file that is then removed) with no warning and no error, else say why and exit 1. mkvmerge exits 1 for warnings and 2 for
errors, and says what they are on its standard output."""

import os
import subprocess
import sys
import tempfile

with tempfile.TemporaryDirectory() as folder:
    run = subprocess.run(["mkvmerge", "--ui-language", "en_US", "-o", os.path.join(folder, "out.mkv"), sys.argv[1]],
                         capture_output=True, text=True, errors="replace", timeout=120)
said = [line for line in (run.stdout + run.stderr).splitlines() if line.startswith(("Warning", "Error"))]
if run.returncode != 0 or said:
    print((said or ["mkvmerge exited %d" % run.returncode])[0][:300], file=sys.stderr)
    sys.exit(1)
