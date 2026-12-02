// libFuzzer harness: ss:// (legacy base64 and SIP002) share-link parser, serialization::ss::Deserialize.
#include "fuzz_common.hpp"

extern "C" int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size)
{
    mayhem_fuzz::ResetLogs();
    QString alias, err;
    const auto root = serialization::ss::Deserialize(mayhem_fuzz::Input(data, size), &alias, &err);
    (void) root;
    mayhem_fuzz::ResetLogs();
    return 0;
}
