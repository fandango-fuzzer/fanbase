/* Reads a NIfTI image with nifti_clib (nifti_image_read, of its NIfTI-2 library, which reads NIfTI-1 too): the header,
   the extensions and the voxels. Exit 0: nifti_clib took it. 1: it said no. nifti_clib goes by the name of a file, so
   one that does not end in .nii is read through a link that does. */
#include <nifti2_io.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

int main(int argc, char **argv) {
    if (argc != 2) return 2;
    const char *path = argv[1];
    char folder[] = "/tmp/nifti-XXXXXX", link[64] = "";
    size_t n = strlen(path);
    if (n < 4 || strcmp(path + n - 4, ".nii") != 0) {
        char *real = realpath(path, NULL);
        if (!real || !mkdtemp(folder)) return 2;
        snprintf(link, sizeof link, "%s/image.nii", folder);
        if (symlink(real, link) != 0) return 2;
        free(real);
        path = link;
    }
    nifti_image *image = nifti_image_read(path, 1);
    int status = 0;
    if (!image) {
        fprintf(stderr, "invalid NIfTI: not read\n");
        status = 1;
    } else if (!image->data && image->nvox > 0) {
        fprintf(stderr, "invalid NIfTI: the voxels were not read\n");
        status = 1;
    }
    if (image) nifti_image_free(image);
    if (*link) {
        unlink(link);
        rmdir(folder);
    }
    return status;
}
