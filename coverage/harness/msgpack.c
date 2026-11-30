/* Reads a MessagePack object with msgpack-c (msgpack_unpack_next): the whole file must be one object. Exit 0: msgpack-c
   took it. 1: it said no. */
#include <msgpack.h>
#include <stdio.h>
#include <stdlib.h>

#define MAX_BYTES (64L * 1024 * 1024)

int main(int argc, char **argv) {
    if (argc != 2) return 2;
    FILE *file = fopen(argv[1], "rb");
    if (!file) return 2;
    char *data = malloc(MAX_BYTES);
    if (!data) return 2;
    size_t length = fread(data, 1, MAX_BYTES, file);
    fclose(file);

    msgpack_unpacked result;
    msgpack_unpacked_init(&result);
    size_t offset = 0;
    int status = 0;
    switch (msgpack_unpack_next(&result, data, length, &offset)) {
    case MSGPACK_UNPACK_SUCCESS:
        if (offset != length) {
            fprintf(stderr, "invalid MessagePack: data after the object\n");
            status = 1;
        }
        break;
    case MSGPACK_UNPACK_CONTINUE:
        fprintf(stderr, "invalid MessagePack: the object is cut short\n");
        status = 1;
        break;
    case MSGPACK_UNPACK_NOMEM_ERROR:
        /* also what msgpack-c says when arrays and maps are nested more than 32 deep */
        fprintf(stderr, "out of memory, or nested too deep\n");
        status = 1;
        break;
    default:
        fprintf(stderr, "invalid MessagePack: parse error\n");
        status = 1;
    }
    msgpack_unpacked_destroy(&result);
    free(data);
    return status;
}
