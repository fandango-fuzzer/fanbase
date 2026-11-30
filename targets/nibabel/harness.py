"""Ask NiBabel about a NIfTI file: exit 0 if it loads the header and every voxel, else say why and exit 1."""

import sys

try:
    import warnings
    import nibabel
    import numpy
    warnings.simplefilter('ignore')
    numpy.asanyarray(nibabel.load(sys.argv[1]).dataobj)
except Exception as exc:  # whatever it raises is a rejection
    print(f"{type(exc).__name__}: {str(exc).splitlines()[0] if str(exc) else ''}", file=sys.stderr)
    sys.exit(1)
