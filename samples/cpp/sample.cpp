// cl /EHsc /std:c++14 /utf-8 /I..\..\clients\cpp sample.cpp
// g++ -std=c++11 -I../../clients/cpp sample.cpp -lws2_32 -o sample.exe
#include <iostream>

#include "lumilog.h"

int main() {
    lumilog::start("CppSample");

    lumilog::info("db", "connected");
    lumilog::warn("cache", "miss ratio 41%");
    lumilog::error("http", "request failed");
    lumilog::log(lumilog::Information, "order", "created", "{\"id\":\"20261225-0032\",\"total\":48000}", "json");

    const unsigned char packet[16] = {0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15};
    lumilog::log_bytes(lumilog::Debug, "packet", "received 16 bytes", packet, sizeof packet);

    lumilog::stop();
    std::cout << "sent\n";
    return 0;
}
