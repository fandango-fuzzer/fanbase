/* Reads a WavPack file with libwavpack, as `wvunpack -v` does: every block unpacked and its CRC checked, and the tags
   read. Exit 0: the library counted no error, and gave as many samples as the file says it holds. 1: it did not. */
#include <wavpack/wavpack.h>
#include <stdio.h>
#include <stdlib.h>

#define SAMPLES 4096

int main(int argc, char **argv) {
    if (argc != 2) return 2;
    char error[128] = "";
    WavpackContext *context = WavpackOpenFileInput(argv[1], error, OPEN_TAGS | OPEN_WRAPPER | OPEN_DSD_NATIVE, 0);
    if (!context) {
        fprintf(stderr, "invalid WavPack: %s\n", error);
        return 1;
    }
    char item[256], value[1024];
    for (int i = 0; i < WavpackGetNumTagItems(context); i++)
        if (WavpackGetTagItemIndexed(context, i, item, sizeof item))
            WavpackGetTagItem(context, item, value, sizeof value);
    int channels = WavpackGetNumChannels(context);
    int32_t *buffer = malloc(sizeof(int32_t) * SAMPLES * (channels > 0 ? channels : 1));
    if (!buffer) return 2;
    int64_t total = 0;
    uint32_t got;
    while ((got = WavpackUnpackSamples(context, buffer, SAMPLES)) > 0) total += got;
    int64_t expected = WavpackGetNumSamples64(context);
    int status = 0;
    if (WavpackGetNumErrors(context)) {
        fprintf(stderr, "invalid WavPack: %d blocks with errors (a CRC that does not match)\n", WavpackGetNumErrors(context));
        status = 1;
    } else if (expected != -1 && total != expected) {
        fprintf(stderr, "invalid WavPack: %lld samples, though the file says %lld\n", (long long)total, (long long)expected);
        status = 1;
    }
    free(buffer);
    WavpackCloseFile(context);
    return status;
}
