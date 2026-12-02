// libFuzzer harness: ssd:// (base64 JSON airport document) subscription parser, serialization::ssd::Deserialize.
#include "fuzz_common.hpp"

extern "C" int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size)
{
    mayhem_fuzz::ResetLogs();
    QString group;
    QStringList logs;
    const auto servers = serialization::ssd::Deserialize(mayhem_fuzz::Input(data, size), &group, &logs);
    (void) servers;
    mayhem_fuzz::ResetLogs();
    return 0;
}
