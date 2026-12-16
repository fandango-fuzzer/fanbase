"""Ask Mutagen about a file: exit 0 if it recognizes the container, reads its tags and says what the audio is (its length,
and for sound its rate and channels), else say why and exit 1."""

import sys

try:
    import mutagen
    found = mutagen.File(sys.argv[1])
    if found is None:
        raise ValueError("not a file of a type mutagen knows")
    info = found.info
    if info is None or info.length is None or info.length < 0:
        raise ValueError("no length")
    for field in ("sample_rate", "channels"):
        if hasattr(info, field) and getattr(info, field) is not None and getattr(info, field) < 0:
            raise ValueError(f"{field} {getattr(info, field)}")
    if found.tags is not None:
        dict(found.tags)
except Exception as exc:  # whatever it raises is a rejection
    print(f"{type(exc).__name__}: {str(exc).splitlines()[0] if str(exc) else ''}", file=sys.stderr)
    sys.exit(1)
