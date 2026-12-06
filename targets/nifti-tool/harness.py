"""Ask the NIfTI C library about a file: exit 0 if nifti_tool finds its header and the image it describes good, else say
why and exit 1. nifti_tool exits 0 whatever it finds, so its words decide: both checks must say IS GOOD, and nothing
may say FAILURE or ERROR. It does not read the voxels."""

import subprocess
import sys

# Its checks go through the NIfTI-1 header: a NIfTI-2 file (a header of 540 bytes) is not one it can judge
with open(sys.argv[1], "rb") as f:
    first = f.read(4)
if len(first) == 4 and 540 in (int.from_bytes(first, "little"), int.from_bytes(first, "big")):
    print("NIfTI-2: not supported by nifti_tool's checks", file=sys.stderr)
    sys.exit(1)

run = subprocess.run(["nifti_tool", "-check_hdr", "-check_nim", "-infiles", sys.argv[1]], capture_output=True, text=True,
                     errors="replace")
said = run.stdout + run.stderr
if run.returncode != 0 or "header IS GOOD" not in said or "nifti_image IS GOOD" not in said or "FAILURE" in said or "ERROR" in said:
    problems = [line for line in said.splitlines() if "ERROR" in line or "FAILURE" in line or "bad" in line]
    print((problems or ["nifti_tool did not find the file good"])[0].strip(), file=sys.stderr)
    sys.exit(1)
