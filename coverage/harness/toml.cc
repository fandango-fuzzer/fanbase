/* Reads a TOML document with toml++ (toml::parse_file), into a table. Exit 0: toml++ took it. 1: it said no. */
#define TOML_HEADER_ONLY 0
#include <toml++/toml.hpp>
#include <iostream>

int main(int argc, char **argv) {
    if (argc != 2) return 2;
    try {
        toml::table table = toml::parse_file(argv[1]);
        (void)table;
        return 0;
    } catch (toml::parse_error const &e) {
        std::cerr << "invalid TOML: " << e.description() << " (line " << e.source().begin.line << ")\n";
        return 1;
    }
}
