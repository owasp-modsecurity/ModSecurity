/*
 * ModSecurity, http://www.modsecurity.org/
 * Copyright (c) 2015 - 2021 Trustwave Holdings, Inc. (http://www.trustwave.com/)
 *
 * You may not use this file except in compliance with
 * the License.  You may obtain a copy of the License at
 *
 *     http://www.apache.org/licenses/LICENSE-2.0
 *
 * If any of the files related to licensing are missing or if you have any
 * other questions related to licensing please contact Trustwave Holdings, Inc.
 * directly using the email address security@modsecurity.org.
 *
 */

#include "src/utils/https_client.h"
#include "src/config.h"

#ifdef MSC_WITH_CURL
#include <curl/curl.h>
#endif

#ifndef WIN32
#include <sys/socket.h>
#include <sys/types.h>
#include <netinet/in.h>
#include <arpa/inet.h>
#else
#include <WinSock2.h>
#endif
#include <memory>
#include <new>
#include <stdexcept>
#include <string>

#include <fstream>
#include <iostream>

#include "modsecurity/modsecurity.h"
#include "src/unique_id.h"

namespace {

#ifdef MSC_WITH_CURL
constexpr long kDownloadConnectSeconds = 15;
constexpr long kDownloadTotalSeconds = 60;
constexpr size_t kMaxDownloadBytes = 10 * 1024 * 1024;
constexpr char kDownloadSizeError[] = "Remote download exceeds the 10 MiB size limit";
#ifdef CURL_WRITEFUNC_ERROR
constexpr size_t kWriteError = CURL_WRITEFUNC_ERROR;
#else
constexpr size_t kWriteError = 0;
#endif

struct DownloadBuffer {
    explicit DownloadBuffer(std::string& destination) : content(destination) { }

    size_t append(const char* data, size_t size, size_t count) {
        // Check before multiplying to keep the size bound valid on every platform.
        if (size != 0 && count > (kMaxDownloadBytes - content.size()) / size) {
            error = kDownloadSizeError;
            return kWriteError;
        }
        const size_t bytes = size * count;
        if (bytes == 0) {
            return 0;
        }
        try {
            content.append(data, bytes);
        } catch (const std::bad_alloc&) {
            error = "Unable to buffer the response";
            return kWriteError;
        } catch (const std::length_error&) {
            error = "Response exceeds the capacity of the receive buffer";
            return kWriteError;
        }
        return bytes;
    }

    std::string& content;
    const char* error = nullptr;
};

constexpr curl_write_callback appendDownload = [](auto data, size_t size,
        size_t count, auto* context) {
    return static_cast<DownloadBuffer*>(context)->append(data, size, count);
};

using CurlHandle = std::unique_ptr<CURL, decltype(&curl_easy_cleanup)>;

struct DownloadRequest {
    DownloadBuffer buffer;
    CurlHandle curl;
};

CURLcode configureDownload(DownloadRequest& request) {
    CURLcode result = CURLE_OK;
    auto setOption = [&result, &request](CURLoption option, auto value) {
        if (result == CURLE_OK) {
            result = curl_easy_setopt(request.curl.get(), option, value);
        }
    };
#if LIBCURL_VERSION_NUM >= 0x075500
    setOption(CURLOPT_PROTOCOLS_STR, "http,https");
#else
    setOption(CURLOPT_PROTOCOLS, static_cast<long>(CURLPROTO_HTTP | CURLPROTO_HTTPS));
#endif
    setOption(CURLOPT_FOLLOWLOCATION, 0L);
    setOption(CURLOPT_CONNECTTIMEOUT, kDownloadConnectSeconds);
    setOption(CURLOPT_TIMEOUT, kDownloadTotalSeconds);
    setOption(CURLOPT_NOSIGNAL, 1L);
    setOption(CURLOPT_MAXFILESIZE_LARGE, static_cast<curl_off_t>(kMaxDownloadBytes));
    setOption(CURLOPT_WRITEFUNCTION, appendDownload);
    setOption(CURLOPT_WRITEDATA, &request.buffer);
    return result;
}

bool performDownload(DownloadRequest& request, std::string& error) {
    // With NOSIGNAL, libcurl cannot enforce a deadline during synchronous DNS.
    if (const auto features = curl_version_info(CURLVERSION_NOW)->features;
        (features & CURL_VERSION_ASYNCHDNS) == 0) {
        error = "Remote downloads require libcurl with asynchronous DNS support.";
        return false;
    }

    CURLcode result = configureDownload(request);
    if (result == CURLE_OK) {
        result = curl_easy_perform(request.curl.get());
    }
    if (result != CURLE_OK) {
        request.buffer.content.clear();
        if (request.buffer.error != nullptr) {
            error = request.buffer.error;
        } else {
            error = result == CURLE_FILESIZE_EXCEEDED ? kDownloadSizeError : curl_easy_strerror(result);
        }
        return false;
    }

    long responseCode = 0;
    result = curl_easy_getinfo(request.curl.get(), CURLINFO_RESPONSE_CODE, &responseCode);
    if (result == CURLE_OK && responseCode == 200) {
        return true;
    }
    request.buffer.content.clear();
    if (result == CURLE_OK) {
        error = "Unexpected HTTP response status " + std::to_string(responseCode);
    } else {
        error = curl_easy_strerror(result);
    }
    return false;
}
#endif

}  // namespace

namespace modsecurity {
namespace Utils {


size_t HttpsClient::handle(char * data, size_t size, size_t nmemb, void * p) {
    return static_cast<HttpsClient*>(p)->handle_impl(data, size, nmemb);
}


size_t HttpsClient::handle_impl(char* data, size_t size, size_t nmemb) {
    content.append(data, size * nmemb);
    return size * nmemb;
}

void HttpsClient::setKey(const std::string& key) {
    m_key = "ModSec-key: " + key;
}

void HttpsClient::setRequestBody(const std::string& requestBody) {
    m_requestBody = requestBody;
}

void HttpsClient::setRequestType(const std::string& requestType) {
    m_requestType = requestType;
}


#ifdef MSC_WITH_CURL
bool HttpsClient::download(const std::string &uri) {
    const bool isDownload = m_requestBody.empty();
    if (isDownload) {
        content.clear();
        error.clear();
    }

    CURL *curl;
    CURLcode res;
    std::string uniqueId = "ModSec-unique-id: " + UniqueId::uniqueId();
    std::string status = "ModSec-status: " + std::to_string(MODSECURITY_VERSION_NUM);

    curl = curl_easy_init();
    if (!curl) {
        error = "Not able to initialize libcurl";
        return false;
    }

    struct curl_slist *headers_chunk = NULL;
    curl_easy_setopt(curl, CURLOPT_URL, uri.c_str());

    headers_chunk = curl_slist_append(headers_chunk, uniqueId.c_str());
    headers_chunk = curl_slist_append(headers_chunk, status.c_str());

    if (m_requestType.empty() == false) {
        std::string hdr = "Content-Type: " + m_requestType;
        headers_chunk = curl_slist_append(headers_chunk, hdr.c_str());
    }

    if (m_key.empty() == false) {
        headers_chunk = curl_slist_append(headers_chunk, m_key.c_str());
    }

    /* Make it TLS 1.2 at least. */
    curl_easy_setopt(curl, CURLOPT_SSLVERSION, CURL_SSLVERSION_TLSv1_2);

    /* those are the default options, but lets make sure */
    curl_easy_setopt(curl, CURLOPT_SSL_VERIFYPEER, 1);
    curl_easy_setopt(curl, CURLOPT_SSL_VERIFYHOST, 2L);

#ifdef WIN32
    /* use the operating system's native CA store for certificate verification.*/
    curl_easy_setopt(curl, CURLOPT_SSL_OPTIONS, (long)CURLSSLOPT_NATIVE_CA);
#endif

    /* send all data to this function  */
    curl_easy_setopt(curl, CURLOPT_WRITEFUNCTION, &HttpsClient::handle);

    /* we pass our 'chunk' struct to the callback function */
    curl_easy_setopt(curl, CURLOPT_WRITEDATA, this);

    curl_easy_setopt(curl, CURLOPT_USERAGENT, "ModSecurity3");

    /* We want Curl to return error in case there is an HTTP error code */
    curl_easy_setopt(curl, CURLOPT_FAILONERROR, 1);

    if (m_requestBody.empty() == false) {
        curl_easy_setopt(curl, CURLOPT_POSTFIELDS, m_requestBody.c_str());
        headers_chunk = curl_slist_append(headers_chunk, "Expect:"); // Disable Expect: 100-continue
    }

    /* set HTTP headers for request */
    curl_easy_setopt(curl, CURLOPT_HTTPHEADER, headers_chunk);

    if (isDownload) {
        DownloadRequest request{DownloadBuffer{content}, CurlHandle{curl, &curl_easy_cleanup}};
        const bool success = performDownload(request, error);
        curl_slist_free_all(headers_chunk);
        return success;
    }

    res = curl_easy_perform(curl);

    curl_slist_free_all(headers_chunk);

    if (res != CURLE_OK) {
        error = curl_easy_strerror(res);
    }

    curl_easy_cleanup(curl);

    return res == CURLE_OK;
}
#else
bool HttpsClient::download(const std::string &uri) {
    error = "Not compiled with libcurl support";
    return false;
}
#endif

}  // namespace Utils
}  // namespace modsecurity

