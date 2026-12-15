#include "src/config.h"

#if defined(MSC_WITH_CURL) && !defined(_WIN32)

#include <arpa/inet.h>
#include <poll.h>
#include <sys/socket.h>
#include <unistd.h>

#include <csignal>
#include <cstdlib>
#include <functional>
#include <future>
#include <iostream>
#include <string>

#include <curl/curl.h>

#include "src/utils/https_client.h"

namespace {

bool respond(int listener, const std::string& response) {
    pollfd incoming{listener, POLLIN, 0};
    if (poll(&incoming, 1, 5000) != 1 || (incoming.revents & POLLIN) == 0) {
        return false;
    }
    int connection = accept(listener, nullptr, nullptr);
    if (connection < 0) {
        return false;
    }

    pollfd request{connection, POLLIN, 0};
    char buffer[4096];
    bool sent = poll(&request, 1, 5000) == 1 &&
        recv(connection, buffer, sizeof(buffer), 0) > 0 &&
        send(connection, response.data(), response.size(), 0) ==
            static_cast<ssize_t>(response.size());
    close(connection);
    return sent;
}

bool checkResponse(const char* name, const std::string& response,
    bool expectedSuccess, const std::string& expectedBody, const std::string& expectedError) {
    int listener = socket(AF_INET, SOCK_STREAM, 0);
    if (listener < 0) {
        std::cerr << name << ": unable to open the loopback socket\n";
        return false;
    }
    sockaddr_in address{};
    address.sin_family = AF_INET;
    address.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    socklen_t addressSize = sizeof(address);
    if (bind(listener, reinterpret_cast<sockaddr*>(&address), addressSize) < 0 ||
            getsockname(listener, reinterpret_cast<sockaddr*>(&address), &addressSize) < 0 ||
            listen(listener, 1) < 0) {
        std::cerr << name << ": unable to start the loopback server\n";
        close(listener);
        return false;
    }

    auto server = std::async(std::launch::async, respond, listener, std::cref(response));
    modsecurity::Utils::HttpsClient client;
    const bool success = client.download("http://127.0.0.1:" +
        std::to_string(ntohs(address.sin_port)) + "/rules");
    const bool sent = server.get();
    close(listener);
    if (!sent || success != expectedSuccess || client.content != expectedBody ||
            client.error != expectedError) {
        std::cerr << name << ": unexpected download result: " << client.error << '\n';
        return false;
    }
    return true;
}

}  // namespace

int main() {
    std::signal(SIGPIPE, SIG_IGN);
    setenv("NO_PROXY", "127.0.0.1", 1);
    setenv("no_proxy", "127.0.0.1", 1);
    if (curl_global_init(CURL_GLOBAL_DEFAULT) != CURLE_OK) {
        return EXIT_FAILURE;
    }
    const bool success = checkResponse("HTTP 200",
        "HTTP/1.1 200 OK\r\nContent-Length: 3\r\nConnection: close\r\n\r\nabc",
        true, "abc", "") &&
        checkResponse("HTTP 302",
            "HTTP/1.1 302 Found\r\nLocation: /other\r\nContent-Length: 3\r\n"
            "Connection: close\r\n\r\nabc", false, "", "Unexpected HTTP response status 302") &&
        checkResponse("Download size limit",
            "HTTP/1.1 200 OK\r\nContent-Length: 10485761\r\nConnection: close\r\n\r\n",
            false, "", "Remote download exceeds the 10 MiB size limit");
    curl_global_cleanup();
    return success ? EXIT_SUCCESS : EXIT_FAILURE;
}

#else

int main() {
    return 77;
}

#endif
