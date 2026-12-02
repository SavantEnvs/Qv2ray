// libFuzzer harness: vless:// share-link parser, serialization::vless::Deserialize.
#include "fuzz_common.hpp"

extern "C" int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size)
{
    mayhem_fuzz::ResetLogs();
    QString alias, err;
    const auto root = serialization::vless::Deserialize(mayhem_fuzz::Input(data, size), &alias, &err);
    (void) root;
    mayhem_fuzz::ResetLogs();
    return 0;
}
