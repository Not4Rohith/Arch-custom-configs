// LD_PRELOAD shim for Quickshell 0.3.x
//
// Quickshell constructs QGuiApplication with argc = 0 (src/launch/launch.cpp),
// so QCoreApplication::arguments() is empty. Chromium (QtWebEngine) aborts with
// "Argument list is empty, the program name is not passed to QCoreApplication"
// as soon as a WebEngineView is created.
//
// This shim restores real arguments by reading /proc/self/cmdline. For the
// quickshell process itself only argv[0] is returned, so Chromium gets a valid
// program name without seeing Quickshell's own CLI flags. Any child process
// that inherits LD_PRELOAD (kitty, qt tools, ...) receives its true argv, so
// their command line handling stays intact.

#include <QCoreApplication>
#include <QFile>
#include <QStringList>

namespace {

QStringList processExecutablePath() {
    QFile f(QStringLiteral("/proc/self/exe"));
    if (!f.open(QIODevice::ReadOnly)) return {};
    return {QString::fromUtf8(f.readAll())};
}

QStringList realArguments() {
    QFile f(QStringLiteral("/proc/self/cmdline"));
    if (!f.open(QIODevice::ReadOnly)) return processExecutablePath();

    QStringList args;
    for (const QByteArray& part: f.readAll().split('\0')) {
        if (!part.isEmpty()) args.append(QString::fromLocal8Bit(part));
    }
    return args;
}

} // namespace

QStringList QCoreApplication::arguments() {
    static const QStringList cachedExecutable = processExecutablePath();
    static const QStringList cachedArguments = realArguments();

    if (!cachedExecutable.isEmpty() && cachedExecutable.first().endsWith(QStringLiteral("/quickshell"))) {
        return cachedExecutable; // Chromium only needs a program name
    }
    return cachedArguments;
}
