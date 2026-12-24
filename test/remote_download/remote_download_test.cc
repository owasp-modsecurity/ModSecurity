#include "src/config.h"

#if defined(MSC_WITH_CURL) && !defined(_WIN32)

#include <netdb.h>
#include <poll.h>
#include <sys/socket.h>
#include <unistd.h>

#include <array>
#include <csignal>
#include <cstdlib>
#include <iostream>
#include <string>
#include <string_view>
#include <thread>

#include <curl/curl.h>

#include "src/utils/https_client.h"

namespace {

constexpr char kLoopbackHost[] = "127.0.0.1";

bool respond(int listener, std::string_view response) {
    if (pollfd incoming{listener, POLLIN, 0};
            poll(&incoming, 1, 5000) != 1 || (incoming.revents & POLLIN) == 0) {
        return false;
    }
    int connection = accept(listener, nullptr, nullptr);
    if (connection < 0) {
        return false;
    }

    pollfd request{connection, POLLIN, 0};
    std::array<char, 4096> buffer{};
    const bool sent = poll(&request, 1, 5000) == 1 &&
        recv(connection, buffer.data(), buffer.size(), 0) > 0 &&
        send(connection, response.data(), response.size(), 0) ==
            static_cast<ssize_t>(response.size());
    close(connection);
    return sent;
}

bool startListener(int listener, std::array<char, 6>& port) {
    addrinfo hints{};
    hints.ai_flags = AI_NUMERICHOST | AI_NUMERICSERV;
    hints.ai_family = AF_INET;
    hints.ai_socktype = SOCK_STREAM;
    addrinfo* loopback = nullptr;
    if (getaddrinfo(kLoopbackHost, "0", &hints, &loopback) != 0) {
        return false;
    }
    const bool ready = bind(listener, loopback->ai_addr, loopback->ai_addrlen) == 0 &&
        getsockname(listener, loopback->ai_addr, &loopback->ai_addrlen) == 0 &&
        getnameinfo(loopback->ai_addr, loopback->ai_addrlen, nullptr, 0,
            port.data(), port.size(), NI_NUMERICSERV) == 0 &&
        listen(listener, 1) == 0;
    freeaddrinfo(loopback);
    return ready;
}

bool checkResponse(const char* name, std::string_view response,
    bool expectedSuccess, std::string_view expectedBody, std::string_view expectedError) {
    int listener = socket(AF_INET, SOCK_STREAM, 0);
    if (listener < 0) {
        std::cerr << name << ": unable to open the loopback socket\n";
        return false;
    }
    std::array<char, 6> port{};
    if (!startListener(listener, port)) {
        std::cerr << name << ": unable to start the loopback server\n";
        close(listener);
        return false;
    }

    modsecurity::Utils::HttpsClient client;
    const std::string url = "http://127.0.0.1:" + std::string(port.data()) + "/rules";
    bool sent = false;
    std::thread server([listener, response, &sent] { sent = respond(listener, response); });
    const bool success = client.download(url);
    server.join();
    close(listener);
    if (!sent || success != expectedSuccess || client.content != expectedBody ||
            client.error != expectedError) {
        std::cerr << name << ": unexpected download result: " << client.error << '\n';
        return false;
    }
    return true;
}

bool checkDownloads() {
    if (const auto features = curl_version_info(CURLVERSION_NOW)->features;
        (features & CURL_VERSION_ASYNCHDNS) == 0) {
        modsecurity::Utils::HttpsClient client;
        return !client.download("") && client.content.empty() &&
            client.error == "Remote downloads require libcurl with asynchronous DNS support.";
    }

    return checkResponse("HTTP 200",
        "HTTP/1.1 200 OK\r\nContent-Length: 3\r\nConnection: close\r\n\r\nabc",
        true, "abc", "") &&
        checkResponse("HTTP 302",
            "HTTP/1.1 302 Found\r\nLocation: /other\r\nContent-Length: 3\r\n"
            "Connection: close\r\n\r\nabc", false, "", "Unexpected HTTP response status 302") &&
        checkResponse("Download size limit",
            "HTTP/1.1 200 OK\r\nContent-Length: 10485761\r\nConnection: close\r\n\r\n",
            false, "", "Remote download exceeds the 10 MiB size limit");
}

}  // namespace

int main() {
    std::signal(SIGPIPE, SIG_IGN);
    setenv("NO_PROXY", kLoopbackHost, 1);
    setenv("no_proxy", kLoopbackHost, 1);
    if (curl_global_init(CURL_GLOBAL_DEFAULT) != CURLE_OK) {
        return EXIT_FAILURE;
    }
    const bool success = checkDownloads();
    curl_global_cleanup();
    return success ? EXIT_SUCCESS : EXIT_FAILURE;
}

#else

int main() {
    return 77;
}

#endif
