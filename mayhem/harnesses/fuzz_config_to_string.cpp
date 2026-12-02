// libFuzzer harness: imported JSON connection config -> share link, serialization::ConvertConfigToString,
// in both share-link formats (old base64-JSON vmess::Serialize and new vmess_new::Serialize).
// The input is parsed as a JSON document (QJsonDocument::fromJson) into a CONFIGROOT, the type
// ConvertConfigToString takes. Outbound protocols other than vmess/shadowsocks are delegated by
// ConvertConfigToString to PluginHost->SerializeOutbound, i.e. to a loaded protocol plugin; there is no
// plugin host in a share-link-only process (upstream's tests don't create one either), so those
// inputs are rejected (-1) rather than dereferencing the absent host.
#include "fuzz_common.hpp"

#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>

extern "C" int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size)
{
    mayhem_fuzz::ResetLogs();
    const auto doc = QJsonDocument::fromJson(QByteArray(reinterpret_cast<const char *>(data), static_cast<int>(size)));
    if (!doc.isObject())
        return -1;
    const CONFIGROOT root(doc.object());
    // Mirrors ConvertConfigToString's own protocol lookup: outbounds[0].protocol.
    const auto protocol = root["outbounds"].toArray().first().toObject()["protocol"].toString();
    if (!protocol.isEmpty() && protocol != "vmess" && protocol != "shadowsocks")
        return -1;
    // ConvertConfigToString picks the vmess serializer from the user setting
    // uiConfig.useOldShareLinkFormat (vmess::Serialize when set, vmess_new::Serialize otherwise), and the
    // real caller (ConnectionInfoWidget) passes isSip002 = !useOldShareLinkFormat. Both formats are
    // exercised per input; the flag is set before every call so nothing carries over between inputs.
    for (const bool old : { false, true })
    {
        GlobalConfig.uiConfig.useOldShareLinkFormat = old;
        const auto link = serialization::ConvertConfigToString("alias", "group", root, !old);
        (void) link;
    }
    GlobalConfig.uiConfig.useOldShareLinkFormat = false;
    mayhem_fuzz::ResetLogs();
    return 0;
}
