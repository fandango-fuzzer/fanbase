/* Reads a YAML stream with libyaml (yaml_parser_load): every document, into its nodes, as a loader does. Exit 0: libyaml
   took it. 1: it said no. */
#include <yaml.h>
#include <stdio.h>

int main(int argc, char **argv) {
    if (argc != 2) return 2;
    FILE *file = fopen(argv[1], "rb");
    if (!file) return 2;
    yaml_parser_t parser;
    if (!yaml_parser_initialize(&parser)) return 2;
    yaml_parser_set_input_file(&parser, file);
    int status = 0;
    for (;;) {
        yaml_document_t document;
        if (!yaml_parser_load(&parser, &document)) {
            if (parser.error == YAML_MEMORY_ERROR)
                fprintf(stderr, "out of memory\n");
            else
                fprintf(stderr, "invalid YAML: %s (line %lu)\n", parser.problem ? parser.problem : "error",
                        (unsigned long)parser.problem_mark.line + 1);
            status = 1;
            break;
        }
        int end = yaml_document_get_root_node(&document) == NULL;  /* the stream ends with an empty document */
        yaml_document_delete(&document);
        if (end) break;
    }
    yaml_parser_delete(&parser);
    fclose(file);
    return status;
}
