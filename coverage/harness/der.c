/* Reads ASN.1 values with OpenSSL the way `openssl asn1parse -inform DER` does (ASN1_parse_dump): every value, into its
   parts, with the objects, integers and strings in them decoded. Exit 0: OpenSSL took it. 1: it said no. */
#include <openssl/asn1.h>
#include <openssl/bio.h>
#include <openssl/err.h>
#include <stdio.h>
#include <stdlib.h>

#define MAX_BYTES (64L * 1024 * 1024)

int main(int argc, char **argv) {
    if (argc != 2) return 2;
    FILE *file = fopen(argv[1], "rb");
    if (!file) return 2;
    unsigned char *data = malloc(MAX_BYTES);
    if (!data) return 2;
    long length = (long)fread(data, 1, MAX_BYTES, file);
    fclose(file);

    BIO *out = BIO_new(BIO_s_null());
    int status = 0;
    if (ASN1_parse_dump(out, data, length, 0, 0) <= 0) {
        unsigned long error = ERR_get_error();
        fprintf(stderr, "invalid DER: %s\n", error ? ERR_reason_error_string(error) : "error in encoding");
        status = 1;
    }
    BIO_free(out);
    free(data);
    return status;
}
