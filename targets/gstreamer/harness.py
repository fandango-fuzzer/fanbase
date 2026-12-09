"""Ask GStreamer about a file: exit 0 if its demuxer and parsers read it to the end (`filesrc ! parsebin ! fakesink`), else
say why and exit 1. parsebin finds the container's demuxer and the parsers of its streams, and decodes nothing, so a codec
that GStreamer cannot decode does not count against the file. One sink takes one stream; a demuxer stops for streams with
no sink only when none of its streams has one."""

import subprocess
import sys

try:
    run = subprocess.run(["gst-launch-1.0", "-q", "filesrc", f"location={sys.argv[1]}", "!", "parsebin", "!",
                          "fakesink", "sync=false"], capture_output=True, text=True, errors="replace", timeout=60)
except subprocess.TimeoutExpired:
    print("gst-launch-1.0 did not finish in 60 s", file=sys.stderr)
    sys.exit(1)
lines = (run.stdout + run.stderr).splitlines()
errors = [line for line in lines if line.startswith("ERROR")]
if run.returncode != 0 or errors:
    print((errors or lines or ["gst-launch-1.0 exited %d" % run.returncode])[0][:300], file=sys.stderr)
    sys.exit(1)
