"""Ask Mido about a Standard MIDI File: exit 0 if it reads every track and event (values out of range are errors, not
clipped) and plays the file through to find its length, else say why and exit 1."""

import sys

try:
    import mido
    midi = mido.MidiFile(sys.argv[1], clip=False)
    if midi.type != 2:
        midi.length  # merges the tracks and walks the tempo map
    for track in midi.tracks:
        for _ in track:
            pass
except Exception as exc:  # whatever it raises is a rejection
    print(f"{type(exc).__name__}: {str(exc).splitlines()[0] if str(exc) else ''}", file=sys.stderr)
    sys.exit(1)
