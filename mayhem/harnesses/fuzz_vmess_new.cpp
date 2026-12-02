// File-input target: vmess:// (new URI format net+tls:uuid-aid@host:port/?params) parser,
// serialization::vmess_new::Deserialize. Usage: fuzz_vmess_new <input-file>.
//
// One input per process, on purpose: vmess_new::Deserialize keeps a function-local `static` lambda
// that captures the FIRST call's local QUrlQuery by reference, so every later call in the same
// process reads a dead stack object (SEGV in QUrlQuery::hasQueryItem, vmess_new.cpp:79). An
// in-process libFuzzer loop would crash on its second input whatever that input is; a fresh process
// per input fuzzes the parser itself. This file is its own reproducer (no -standalone twin).
#define MAYHEM_FILE_INPUT 1
#include "fuzz_common.hpp"

#include <QFile>
#include <cstdio>

int main(int argc, char **argv)
{
    if (argc < 2)
    {
        std::fprintf(stderr, "usage: %s <input-file>\n", argv[0]);
        return 2;
    }
    QFile f(QString::fromLocal8Bit(argv[1]));
    if (!f.open(QIODevice::ReadOnly))
    {
        std::perror(argv[1]);
        return 2;
    }
    const QByteArray bytes = f.readAll();
    mayhem_fuzz::Init();
    QString alias, err;
    const auto root = serialization::vmess_new::Deserialize(QString::fromUtf8(bytes), &alias, &err);
    (void) root;
    return 0;
}
