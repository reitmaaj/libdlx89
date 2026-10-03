#ifndef DLX89_PRIV_H
#define DLX89_PRIV_H

/* dlx89_priv.h - cross-translation-unit private declarations.
 *
 * Never installed and never included by a public header. The memory helpers
 * funnel every allocation through one seam so a test build can replace
 * dlx89_priv_mem.o with an allocation-failure allocator. */

#include <stddef.h>

#include <dlx89.h>
#include <unicode89.h>

/* The empty GREEN_PURE annotation marks an effect-free function for green. */
#define GREEN_PURE

/* Allocation through the selected seam. A NULL alloc selects libc. */
void *dlx89_priv_malloc(const dlx89_alloc *alloc, size_t size);
void *dlx89_priv_realloc(const dlx89_alloc *alloc, void *ptr, size_t size);
void dlx89_priv_free(const dlx89_alloc *alloc, void *ptr);

/* ---- UTF-8 and source positions ----------------------------------------- */

/* Validate data[0..size). Returns DLX89_OK for well-formed UTF-8, or
 * DLX89_EUTF8 with *bad set to the first byte of the malformed sequence.
 * Returns DLX89_EINVAL when data is NULL and size is nonzero. */
dlx89_status dlx89_priv_utf8_scan(const unsigned char *data, size_t size,
                                  size_t *bad);

/* A forward cursor over validated UTF-8. line increments on LF, on a lone CR,
 * and once per CRLF; column counts scalars since the last line break. */
typedef struct dlx89_cursor
{
    const unsigned char *data;
    size_t size;
    size_t byte;
    size_t line;
    size_t column;
    int prev_cr;
} dlx89_cursor;

void dlx89_priv_cursor_init(dlx89_cursor *c, const unsigned char *data,
                            size_t size);
dlx89_pos dlx89_priv_cursor_pos(const dlx89_cursor *c);

/* Decode without advancing. Returns 1 with *cp set, 0 at end of input, or -1
 * for malformed bytes. */
int dlx89_priv_cursor_peek(const dlx89_cursor *c, unsigned int *cp);

/* Decode and advance. Return contract as for dlx89_priv_cursor_peek. */
int dlx89_priv_cursor_next(dlx89_cursor *c, unsigned int *cp);

/* ---- Unicode identifiers ------------------------------------------------ */

/* UAX #31 identifier predicates, delegated to libunicode89. */
int dlx89_priv_xid_start(unsigned int cp);
int dlx89_priv_xid_continue(unsigned int cp);

/* Verify that bytes[0..len) are already in NFC. Returns DLX89_OK when so,
 * DLX89_ENFC when normalization would change them, DLX89_ENOMEM on allocation
 * failure, and DLX89_EINVAL for NULL bytes with nonzero len. The input is
 * never rewritten. */
dlx89_status dlx89_priv_check_nfc(const dlx89_alloc *alloc,
                                  const unsigned char *bytes, size_t len);

#endif /* DLX89_PRIV_H */
