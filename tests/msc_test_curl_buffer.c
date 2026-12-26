#include "msc_curl_buffer.h"

#include <stdio.h>

#ifdef WITH_CURL
static int test_append_chunks(void)
{
    struct msc_curl_memory_buffer_t buffer = { NULL, 0 };
    const char first[] = "first";
    const char second[] = " chunk";
    int passed = msc_curl_buffer_append(&buffer, first, 1, sizeof(first) - 1) == sizeof(first) - 1
        && msc_curl_buffer_append(&buffer, second, 1, sizeof(second) - 1) == sizeof(second) - 1
        && buffer.size == sizeof("first chunk") - 1
        && strcmp(buffer.memory, "first chunk") == 0;

    free(buffer.memory);
    if (!passed) {
        fputs("Remote download buffer failed to append and terminate chunks.\n", stderr);
    }
    return passed;
}

static int test_size_limit(void)
{
    struct msc_curl_memory_buffer_t buffer;
    const char *full_buffer;
    int passed;

    buffer.memory = malloc(MSC_REMOTE_DOWNLOAD_MAX_SIZE + 1U);
    if (buffer.memory == NULL) {
        fputs("Remote download buffer test allocation failed.\n", stderr);
        return 0;
    }
    buffer.size = MSC_REMOTE_DOWNLOAD_MAX_SIZE - 1U;
    if (msc_curl_buffer_append(&buffer, "x", 1, 1) != 1
        || buffer.size != MSC_REMOTE_DOWNLOAD_MAX_SIZE
        || buffer.memory[buffer.size - 1] != 'x' || buffer.memory[buffer.size] != '\0') {
        free(buffer.memory);
        fputs("Remote download buffer rejected a response at the exact limit.\n", stderr);
        return 0;
    }

    full_buffer = buffer.memory;
    passed = msc_curl_buffer_append(&buffer, "x", 1, 1) == 0
        && buffer.memory == full_buffer && buffer.size == MSC_REMOTE_DOWNLOAD_MAX_SIZE;
    free(buffer.memory);
    if (!passed) {
        fputs("Remote download buffer failed to preserve the response at the limit.\n", stderr);
    }
    return passed;
}
#endif

int main(void)
{
#ifdef WITH_CURL
    return test_append_chunks() && test_size_limit() ? 0 : 1;
#else
    return 77;
#endif
}
