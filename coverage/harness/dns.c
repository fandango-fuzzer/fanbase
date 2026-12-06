/* Reads a DNS message with c-ares (ares_dns_parse), as a resolver reads an answer: the header, the questions, and every
   record with its data; then every field of every record is read back. Exit 0: c-ares took it. 1: it said no. */
#include <ares.h>
#include <stdio.h>
#include <stdlib.h>

#define MAX_BYTES 65535

static void read_back(const ares_dns_rr_t *rr) {
    size_t count = 0, size;
    const ares_dns_rr_key_t *keys = ares_dns_rr_get_keys(ares_dns_rr_get_type(rr), &count);
    for (size_t k = 0; k < count; k++) {
        switch (ares_dns_rr_key_datatype(keys[k])) {
        case ARES_DATATYPE_INADDR: ares_dns_rr_get_addr(rr, keys[k]); break;
        case ARES_DATATYPE_INADDR6: ares_dns_rr_get_addr6(rr, keys[k]); break;
        case ARES_DATATYPE_U8: ares_dns_rr_get_u8(rr, keys[k]); break;
        case ARES_DATATYPE_U16: ares_dns_rr_get_u16(rr, keys[k]); break;
        case ARES_DATATYPE_U32: ares_dns_rr_get_u32(rr, keys[k]); break;
        case ARES_DATATYPE_NAME:
        case ARES_DATATYPE_STR: ares_dns_rr_get_str(rr, keys[k]); break;
        case ARES_DATATYPE_BIN:
        case ARES_DATATYPE_BINP: ares_dns_rr_get_bin(rr, keys[k], &size); break;
        case ARES_DATATYPE_ABINP:
            for (size_t i = 0; i < ares_dns_rr_get_abin_cnt(rr, keys[k]); i++) ares_dns_rr_get_abin(rr, keys[k], i, &size);
            break;
        case ARES_DATATYPE_OPT:
            for (size_t i = 0; i < ares_dns_rr_get_opt_cnt(rr, keys[k]); i++) {
                const unsigned char *value;
                ares_dns_rr_get_opt(rr, keys[k], i, &value, &size);
            }
            break;
        }
    }
}

int main(int argc, char **argv) {
    if (argc != 2) return 2;
    FILE *file = fopen(argv[1], "rb");
    if (!file) return 2;
    unsigned char *data = malloc(MAX_BYTES + 1);
    if (!data) return 2;
    size_t length = fread(data, 1, MAX_BYTES + 1, file);
    fclose(file);
    if (length > MAX_BYTES) {
        fprintf(stderr, "invalid DNS message: longer than 65,535 bytes\n");
        return 1;
    }

    ares_dns_record_t *record = NULL;
    ares_status_t status = ares_dns_parse(data, length, 0, &record);
    if (status != ARES_SUCCESS) {
        fprintf(stderr, "invalid DNS message: %s\n", ares_strerror((int)status));
        free(data);
        return 1;
    }
    for (size_t i = 0; i < ares_dns_record_query_cnt(record); i++) {
        const char *name;
        ares_dns_rec_type_t type;
        ares_dns_class_t class;
        ares_dns_record_query_get(record, i, &name, &type, &class);
    }
    ares_dns_section_t sections[] = {ARES_SECTION_ANSWER, ARES_SECTION_AUTHORITY, ARES_SECTION_ADDITIONAL};
    for (int s = 0; s < 3; s++)
        for (size_t i = 0; i < ares_dns_record_rr_cnt(record, sections[s]); i++)
            read_back(ares_dns_record_rr_get_const(record, sections[s], i));
    ares_dns_record_destroy(record);
    free(data);
    return 0;
}
