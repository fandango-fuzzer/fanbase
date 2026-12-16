/* Reads a sound file with libsndfile (sf_open, then every frame read as doubles), as an application does. Exit 0:
   libsndfile took it. 1: it said no, or the file says it has frames and gave none. */
#include <sndfile.h>
#include <stdio.h>
#include <stdlib.h>

#define FRAMES 1024

int main(int argc, char **argv) {
    if (argc != 2) return 2;
    SF_INFO info = {0};
    SNDFILE *sound = sf_open(argv[1], SFM_READ, &info);
    if (!sound) {
        fprintf(stderr, "invalid sound: %s\n", sf_strerror(NULL));
        return 1;
    }
    double *buffer = malloc(sizeof(double) * FRAMES * (info.channels > 0 ? info.channels : 1));
    if (!buffer) return 2;
    sf_count_t total = 0, got;
    while ((got = sf_readf_double(sound, buffer, FRAMES)) > 0) total += got;
    int status = 0;
    if (sf_error(sound)) {
        fprintf(stderr, "invalid sound: %s\n", sf_strerror(sound));
        status = 1;
    } else if (total == 0 && info.frames != 0) {
        fprintf(stderr, "no audio decoded, though the file says it has %lld frames\n", (long long)info.frames);
        status = 1;
    }
    free(buffer);
    sf_close(sound);
    return status;
}
