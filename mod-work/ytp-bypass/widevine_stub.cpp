// Minimal Widevine CDM exports for simulator dyld (no DRM runtime).
namespace widevine {
namespace Cdm {

enum SecureOutputType { kUnspecified = 0 };
enum LogLevel { kInfo = 0 };

class ClientInfo {};
class IStorage {};
class IClock {};
class ITimer {};
class IEventListener {};

void initialize(SecureOutputType, const ClientInfo &, IStorage *, IClock *, ITimer *, LogLevel) {}

void *create(IEventListener *, IStorage *, bool) { return nullptr; }

const char *version(void) { return "sim-stub/0"; }

} // namespace Cdm
} // namespace widevine