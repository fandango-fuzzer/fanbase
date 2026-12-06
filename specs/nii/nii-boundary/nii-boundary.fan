# NIfTI at the edges, besides what nii makes: big-endian files; NIfTI-2
# (the 540-byte header of 64-bit dimensions and doubles, magic "n+2");
# images of 5 to 7 dimensions; complex voxels of 64 and 128 bits; NaN,
# infinite and -0 voxels, and a scaling slope that is NaN, infinite or 0;
# RGB and RGBA with a scaling (which readers ought to ignore); extensions
# with the codes of AFNI, DICOM and others, with binary data; and data
# that starts past the header at a padded offset.
#
# TODO:
# * 128-bit floats, a vox_offset inside the header, dimensions of 0 or
#   negative, and voxels short of what the dimensions say are left out:
#   readers differ on them by design.

include("nii/nii.fan")

<nii_draft> ::= <nifti2>? <big>? <ndim> <dtype> <descrip> <exts> <seed> <odd_values>? <padded>? <scaled_rgb>?
<nifti2> ::= b'2'
<big> ::= b'B'
<ndim> ::= b'1' | b'2' | b'3' | b'4' | b'5' | b'6' | b'7'
<dtype> ::= b'u8' | b'i16' | b'i32' | b'f32' | b'f64' | b'i8' | b'u16' | b'u32' | b'i64' | b'u64' | b'rgb' | b'rgba' \
          | b'c64' | b'c128'
# And AFNI (a), DICOM (d), and two other codes (x, j)
<ext> ::= b'c' <ext_data> | b'i' <ext_data> | b'a' <ext_data> | b'd' <ext_data> | b'x' <ext_data> | b'j' <ext_data>
<ext_data> ::= rb'[\x20-\x7e]{0,40}' | rb'[\x00-\xff]{0,64}'
<odd_values> ::= b'O'
<padded> ::= rb'[\x00-\xff]'
<scaled_rgb> ::= b'S'
