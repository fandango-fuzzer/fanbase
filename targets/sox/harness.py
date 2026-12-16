"""Ask SoX about a file: exit 0 if `sox FILE -n` reads every sample with nothing to say, else say why and exit 1. SoX reads
on past a header that does not match the data (a length that the file is too short for, a short VOC block) and only warns;
a warning rejects the file here, but for the text of a VOC file, which SoX shows as a warning."""

import subprocess
import sys

run = subprocess.run(["sox", "-V2", sys.argv[1], "-n"], capture_output=True, text=True, errors="replace")
said = [line for line in run.stderr.splitlines()
        if (" WARN " in line or " FAIL " in line) and "VOC TEXT" not in line]
if run.returncode != 0 or said:
    print((said or run.stderr.strip().splitlines() or ["sox exited %d" % run.returncode])[-1], file=sys.stderr)
    sys.exit(1)
