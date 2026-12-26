#ifndef MSC_CURL_BUFFER_H
#define MSC_CURL_BUFFER_H

#include <stddef.h>
#include <stdlib.h>
#include <string.h>

struct msc_curl_memory_buffer_t {
    char *memory;
    size_t size;
};

#if defined(WITH_CURL) && !defined(__cplusplus)
#define MSC_REMOTE_DOWNLOAD_MAX_SIZE (10U * 1024U * 1024U)

static inline size_t msc_curl_buffer_append(struct msc_curl_memory_buffer_t *buffer,
    const char *contents, size_t size, size_t count)
{
    size_t length;
    char *memory;

    if (size == 0 || count == 0) {
        return 0;
    }

    /* Check space before multiplying the callback arguments. */
    if (buffer->size > MSC_REMOTE_DOWNLOAD_MAX_SIZE ||
        count > (MSC_REMOTE_DOWNLOAD_MAX_SIZE - buffer->size) / size) {
        return 0;
    }

    length = size * count;
    memory = realloc(buffer->memory, buffer->size + length + 1);
    if (memory == NULL) {
        return 0;
    }

    memcpy(memory + buffer->size, contents, length);
    buffer->size += length;
    memory[buffer->size] = '\0';
    buffer->memory = memory;
    return length;
}
#endif

#endif
