// Shared fixture for the Qv2ray share-link fuzz harnesses.
// The parsers read GlobalConfig (QvCoreApplication->ConfigObject) and log through Qv2ray's global
// log streams, so a QCoreApplication + Qv2rayApplicationInterface (as upstream's test/Common.hpp
// does) is created once in LLVMFuzzerInitialize. Per input the global log buffers are reset, so each
// input's result depends only on that input and memory does not grow across iterations.
#pragma once
#include "base/Qv2rayBaseApplication.hpp"
#include "core/connection/Serialization.hpp"

#include <QCoreApplication>
#include <cstddef>
#include <cstdint>
#include <cstdlib>

using namespace Qv2ray;
using namespace Qv2ray::core::connection;

namespace mayhem_fuzz
{
    inline int argc = 1;
    inline char arg0[] = "qv2ray-fuzz";
    inline char *argv[] = { arg0, nullptr };

    class FuzzApplication
        : public QCoreApplication
        , public Qv2rayApplicationInterface
    {
      public:
        FuzzApplication() : QCoreApplication(argc, argv), Qv2rayApplicationInterface(){};
        void MessageBoxWarn(QWidget *, const QString &, const QString &) override{};
        void MessageBoxInfo(QWidget *, const QString &, const QString &) override{};
        MessageOpt MessageBoxAsk(QWidget *, const QString &, const QString &, const QList<MessageOpt> &) override
        {
            return {};
        };
        void OpenURL(const QString &) override{};
        // Qv2rayApplicationInterface leaves StartupArguments.debugLog uninitialised (the real app fills
        // it from the command line after construction) yet its constructor already logs through
        // DEBUG(), which reads it: UBSan reports "load of value N, which is not a valid value for type
        // 'bool'" at Qv2rayLog.hpp:64 during start-up, before any input. Zero-filled storage gives
        // the fixture a defined debugLog=false, as the real app has after argument parsing.
        static void *operator new(size_t n)
        {
            void *p = std::calloc(1, n);
            if (!p)
                std::abort();
            return p;
        }
        static void operator delete(void *p)
        {
            std::free(p);
        }
    };

    inline void Init()
    {
        static FuzzApplication *app = new FuzzApplication();
        (void) app;
    }

    inline void ResetLogs()
    {
        Qv2ray::base::logStream.flush();
        Qv2ray::base::tempStream.flush();
        Qv2ray::base::logBuffer.clear();
        Qv2ray::base::tempBuffer.clear();
        Qv2ray::base::logStream.seek(0);
        Qv2ray::base::tempStream.seek(0);
    }

    inline QString Input(const uint8_t *data, size_t size)
    {
        return QString::fromUtf8(reinterpret_cast<const char *>(data), static_cast<int>(size));
    }
} // namespace mayhem_fuzz

#ifndef MAYHEM_FILE_INPUT
extern "C" int LLVMFuzzerInitialize(int *, char ***)
{
    mayhem_fuzz::Init();
    return 0;
}
#endif
