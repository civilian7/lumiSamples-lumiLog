// Sends log entries to the lumiLog viewer. One header, no dependencies (C++11; Windows, and UDP elsewhere).
//
//   #include "lumilog.h"
//   lumilog::start("MyApp");
//   lumilog::info("db", "connected");
//   lumilog::log(lumilog::Error, "http", "request failed", "{\"status\":500}", "json");
//   lumilog::stop();   // at exit: sends what is left
//
// Text is UTF-8. The thread that logs only puts the entry in a queue; a background thread sends them in batches.
// Where to: the environment variable LUMI_LOG_RELAY = pipe://name (default pipe://LumiLogRelay) or udp://host:port.
// The protocol: ../PROTOCOL.md
#ifndef LUMILOG_H
#define LUMILOG_H

#include <chrono>
#include <condition_variable>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <ctime>
#include <deque>
#include <mutex>
#include <string>
#include <thread>

#ifdef _WIN32
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <winsock2.h>
#include <ws2tcpip.h>
#include <windows.h>
#ifdef _MSC_VER
#pragma comment(lib, "ws2_32.lib")
#endif
#else
#include <arpa/inet.h>
#include <netdb.h>
#include <sys/socket.h>
#include <sys/time.h>
#include <unistd.h>
#endif

namespace lumilog {

enum Level { Trace = 0, Debug = 1, Information = 2, Warning = 3, Error = 4, Fatal = 5 };

namespace detail {

const size_t QueueLimit = 50000, BatchItems = 500, PipeBatchBytes = 256 * 1024, UdpBatchBytes = 48 * 1024;
const int RetryMs = 1000;

struct Entry {
    long long seq;
    std::string time, tag, text, detail, detailType;
    int level;
    bool hasDetail;
};

struct State {
    std::mutex gate;
    std::condition_variable wake;
    std::deque<Entry> waiting;
    long long seq = 0, dropped = 0;
    std::string app, exe, pipeName = "LumiLogRelay", udpHost;
    int udpPort = 51515;
    bool running = false, stopping = false;
    std::thread sender;
#ifdef _WIN32
    HANDLE pipe = INVALID_HANDLE_VALUE;
    SOCKET udp = INVALID_SOCKET;
#else
    int udp = -1;
#endif
    sockaddr_storage address;
    int addressSize = 0;
};

inline State& state() {
    static State one;
    return one;
}

inline std::string quote(const std::string& text) {
    std::string result = "\"";
    for (unsigned char letter : text) {
        switch (letter) {
        case '"': result += "\\\""; break;
        case '\\': result += "\\\\"; break;
        case '\n': result += "\\n"; break;
        case '\r': result += "\\r"; break;
        case '\t': result += "\\t"; break;
        default:
            if (letter < 0x20) {
                char code[8];
                std::snprintf(code, sizeof code, "\\u%04x", letter);
                result += code;
            } else
                result += static_cast<char>(letter);
        }
    }
    return result + "\"";
}

// ISO 8601 with the zone of this PC
inline std::string now() {
    char text[48];
#ifdef _WIN32
    SYSTEMTIME local;
    GetLocalTime(&local);
    TIME_ZONE_INFORMATION zone;
    long bias = GetTimeZoneInformation(&zone) == TIME_ZONE_ID_DAYLIGHT ? zone.Bias + zone.DaylightBias : zone.Bias + zone.StandardBias;
    long minutes = -bias;
    std::snprintf(text, sizeof text, "%04d-%02d-%02dT%02d:%02d:%02d.%03d%c%02ld:%02ld", local.wYear, local.wMonth, local.wDay,
        local.wHour, local.wMinute, local.wSecond, local.wMilliseconds, minutes < 0 ? '-' : '+', std::labs(minutes) / 60, std::labs(minutes) % 60);
#else
    timeval moment;
    gettimeofday(&moment, nullptr);
    tm utc;
    gmtime_r(&moment.tv_sec, &utc);
    std::snprintf(text, sizeof text, "%04d-%02d-%02dT%02d:%02d:%02d.%03dZ", utc.tm_year + 1900, utc.tm_mon + 1, utc.tm_mday,
        utc.tm_hour, utc.tm_min, utc.tm_sec, static_cast<int>(moment.tv_usec / 1000));
#endif
    return text;
}

inline std::string item(const Entry& entry) {
    std::string result = "{\"seq\":" + std::to_string(entry.seq) + ",\"time\":\"" + entry.time + "\",\"level\":" + std::to_string(entry.level) +
        ",\"tag\":" + quote(entry.tag) + ",\"text\":" + quote(entry.text);
    if (entry.hasDetail)
        result += ",\"detail\":" + quote(entry.detail) + ",\"detailType\":" + quote(entry.detailType.empty() ? "text" : entry.detailType);
    return result + "}";
}

inline void disconnect() {
    State& s = state();
#ifdef _WIN32
    if (s.pipe != INVALID_HANDLE_VALUE) { CloseHandle(s.pipe); s.pipe = INVALID_HANDLE_VALUE; }
    if (s.udp != INVALID_SOCKET) { closesocket(s.udp); s.udp = INVALID_SOCKET; }
#else
    if (s.udp >= 0) { close(s.udp); s.udp = -1; }
#endif
}

inline bool connect() {
    State& s = state();
    if (!s.udpHost.empty()) {
#ifdef _WIN32
        if (s.udp != INVALID_SOCKET) return true;
        WSADATA data;
        WSAStartup(MAKEWORD(2, 2), &data);
#else
        if (s.udp >= 0) return true;
#endif
        addrinfo hints;
        std::memset(&hints, 0, sizeof hints);
        hints.ai_family = AF_INET;
        hints.ai_socktype = SOCK_DGRAM;
        addrinfo* found = nullptr;
        if (getaddrinfo(s.udpHost.c_str(), std::to_string(s.udpPort).c_str(), &hints, &found) != 0 || found == nullptr) return false;
        std::memcpy(&s.address, found->ai_addr, found->ai_addrlen);
        s.addressSize = static_cast<int>(found->ai_addrlen);
        freeaddrinfo(found);
        s.udp = socket(AF_INET, SOCK_DGRAM, 0);
#ifdef _WIN32
        return s.udp != INVALID_SOCKET;
#else
        return s.udp >= 0;
#endif
    }
#ifdef _WIN32
    if (s.pipe != INVALID_HANDLE_VALUE) return true;
    std::string path = "\\\\.\\pipe\\" + s.pipeName;
    int size = MultiByteToWideChar(CP_UTF8, 0, path.c_str(), -1, nullptr, 0);
    std::wstring wide(size > 0 ? size : 1, L'\0');
    MultiByteToWideChar(CP_UTF8, 0, path.c_str(), -1, &wide[0], size);
    s.pipe = CreateFileW(wide.c_str(), GENERIC_WRITE, FILE_SHARE_READ | FILE_SHARE_WRITE, nullptr, OPEN_EXISTING, 0, nullptr);
    return s.pipe != INVALID_HANDLE_VALUE;
#else
    return false; // pipes are of Windows: set LUMI_LOG_RELAY=udp://host:port
#endif
}

// one write (or one datagram) is one message
inline bool send(const std::string& message) {
    State& s = state();
    bool sent;
    if (!s.udpHost.empty())
        sent = sendto(s.udp, message.data(), static_cast<int>(message.size()), 0, reinterpret_cast<const sockaddr*>(&s.address), s.addressSize) >= 0;
    else {
#ifdef _WIN32
        DWORD written = 0;
        sent = WriteFile(s.pipe, message.data(), static_cast<DWORD>(message.size()), &written, nullptr) != 0;
#else
        sent = false;
#endif
    }
    if (!sent) disconnect();
    return sent;
}

inline bool pause() {
    State& s = state();
    {
        std::lock_guard<std::mutex> lock(s.gate);
        if (s.stopping) return false;
    }
    std::this_thread::sleep_for(std::chrono::milliseconds(RetryMs));
    return true;
}

inline void run() {
    State& s = state();
    bool hello = false;
#ifdef _WIN32
    const std::string pid = std::to_string(GetCurrentProcessId());
#else
    const std::string pid = std::to_string(getpid());
#endif
    for (;;) {
        {
            std::unique_lock<std::mutex> lock(s.gate);
            s.wake.wait(lock, [&s] { return !s.waiting.empty() || s.stopping; });
            if (s.waiting.empty()) break;
        }
        if (!connect()) {
            if (!pause()) break;
            continue;
        }
        if (!hello) {
            hello = send("{\"type\":\"hello\",\"app\":" + quote(s.app) + ",\"pid\":" + pid + ",\"exe\":" + quote(s.exe) + "}");
            if (!hello) {
                if (!pause()) break;
                continue;
            }
        }

        // a batch: taken from the queue only when it has been sent
        const size_t limit = s.udpHost.empty() ? PipeBatchBytes : UdpBatchBytes;
        std::string items;
        size_t count = 0;
        long long lost;
        {
            std::lock_guard<std::mutex> lock(s.gate);
            lost = s.dropped;
            for (const Entry& entry : s.waiting) {
                const std::string one = item(entry);
                if (count > 0 && (count >= BatchItems || items.size() + one.size() + 1 > limit)) break;
                if (count > 0) items += ',';
                items += one;
                count++;
            }
        }
        if (send("{\"type\":\"batch\",\"app\":" + quote(s.app) + ",\"pid\":" + pid + ",\"dropped\":" + std::to_string(lost) + ",\"items\":[" + items + "]}")) {
            std::lock_guard<std::mutex> lock(s.gate);
            // the queue may have dropped some of these meanwhile
            for (size_t i = 0; i < count && !s.waiting.empty(); i++) s.waiting.pop_front();
            s.dropped -= lost;
        } else {
            hello = false;
            if (!pause()) break;
        }
    }
    disconnect();
}

inline std::string base64(const unsigned char* data, size_t size) {
    static const char letters[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    std::string result;
    result.reserve((size + 2) / 3 * 4);
    for (size_t i = 0; i < size; i += 3) {
        const unsigned value = (data[i] << 16) | (i + 1 < size ? data[i + 1] << 8 : 0) | (i + 2 < size ? data[i + 2] : 0);
        result += letters[(value >> 18) & 63];
        result += letters[(value >> 12) & 63];
        result += i + 1 < size ? letters[(value >> 6) & 63] : '=';
        result += i + 2 < size ? letters[value & 63] : '=';
    }
    return result;
}

inline void put(int level, const std::string& tag, const std::string& text, const std::string& more, const std::string& type, bool hasDetail) {
    State& s = state();
    std::lock_guard<std::mutex> lock(s.gate);
    if (!s.running) return;
    if (s.waiting.size() >= QueueLimit) {
        s.waiting.pop_front();
        s.dropped++;
    }
    Entry entry;
    entry.seq = ++s.seq;
    entry.time = now();
    entry.level = level;
    entry.tag = tag;
    entry.text = text;
    entry.detail = more;
    entry.detailType = type;
    entry.hasDetail = hasDetail;
    s.waiting.push_back(entry);
    if (s.waiting.size() == 1) s.wake.notify_one();
}

} // namespace detail

/// Starts the background thread. The viewer lists the program as "app (pid)".
inline void start(const std::string& app) {
    detail::State& s = detail::state();
    std::lock_guard<std::mutex> lock(s.gate);
    if (s.running) return;
    s.app = app;
#ifdef _WIN32
    wchar_t path[MAX_PATH];
    const DWORD length = GetModuleFileNameW(nullptr, path, MAX_PATH);
    char narrow[MAX_PATH * 3];
    const int size = WideCharToMultiByte(CP_UTF8, 0, path, static_cast<int>(length), narrow, sizeof narrow, nullptr, nullptr);
    s.exe.assign(narrow, size > 0 ? size : 0);
#endif
#ifdef _MSC_VER
#pragma warning(push)
#pragma warning(disable : 4996)
#endif
    const char* variable = std::getenv("LUMI_LOG_RELAY");
#ifdef _MSC_VER
#pragma warning(pop)
#endif
    const std::string target = variable ? variable : "";
    if (target.compare(0, 6, "udp://") == 0) {
        const std::string address = target.substr(6);
        const size_t colon = address.rfind(':');
        s.udpHost = colon == std::string::npos ? address : address.substr(0, colon);
        if (colon != std::string::npos) s.udpPort = std::atoi(address.c_str() + colon + 1);
        if (s.udpPort <= 0) s.udpPort = 51515;
    } else if (target.compare(0, 7, "pipe://") == 0 && target.size() > 7)
        s.pipeName = target.substr(7);
    s.running = true;
    s.stopping = false;
    s.sender = std::thread(detail::run);
}

/// Sends what is left and ends the background thread. Without a viewer it gives up at once.
inline void stop() {
    detail::State& s = detail::state();
    std::thread sender;
    {
        std::lock_guard<std::mutex> lock(s.gate);
        if (!s.running) return;
        s.running = false;
        s.stopping = true;
        sender.swap(s.sender);
        s.wake.notify_all();
    }
    if (sender.joinable()) sender.join();
}

/// detailType: json, xml, html, sql, yaml, text.
inline void log(int level, const std::string& tag, const std::string& text) { detail::put(level, tag, text, "", "", false); }
inline void log(int level, const std::string& tag, const std::string& text, const std::string& more, const std::string& detailType = "text") {
    detail::put(level, tag, text, more, detailType, true);
}
inline void info(const std::string& tag, const std::string& text) { log(Information, tag, text); }
inline void warn(const std::string& tag, const std::string& text) { log(Warning, tag, text); }
inline void error(const std::string& tag, const std::string& text) { log(Error, tag, text); }

/// Bytes as the detail: the viewer shows them in its hex view.
inline void log_bytes(int level, const std::string& tag, const std::string& text, const void* data, size_t size) {
    detail::put(level, tag, text, detail::base64(static_cast<const unsigned char*>(data), size), "binary", true);
}

} // namespace lumilog

#endif
