/* Checks a PDF file with libqpdf the way `qpdf --check` does, through the same code (QPDFJob): the header, the
   cross-reference tables or streams, every object, every stream decoded (Flate, LZW, ASCII hex and 85, run length, the
   PNG and TIFF predictors, DCT), the encryption, the linearization, and the content streams of every page parsed.
   Exit 0: qpdf found nothing wrong. 1: it found an error, or a warning (as `qpdf --check` does, with 2 and 3). */
#include <qpdf/QPDFJob.hh>
#include <exception>
#include <iostream>

int main(int argc, char **argv) {
    if (argc != 2) return 2;
    char const *args[] = {"qpdf", "--check", argv[1], nullptr};
    try {
        QPDFJob job;
        job.initializeFromArgv(args);
        job.run();
        return job.getExitCode() == 0 ? 0 : 1;
    } catch (std::exception &e) {
        std::cerr << "invalid PDF: " << e.what() << "\n";
        return 1;
    }
}
