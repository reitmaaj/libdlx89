#ifndef DLX89_PRIV_H
#define DLX89_PRIV_H

/* dlx89_priv.h - cross-translation-unit private declarations.
 *
 * Never installed and never included by a public header. The memory helpers
 * funnel every allocation through one seam so a test build can replace
 * dlx89_priv_mem.o with an allocation-failure allocator. */

#include <stddef.h>

#include <dlx89.h>

/* Allocation through the selected seam. A NULL alloc selects libc. */
void *dlx89_priv_malloc(const dlx89_alloc *alloc, size_t size);
void *dlx89_priv_realloc(const dlx89_alloc *alloc, void *ptr, size_t size);
void dlx89_priv_free(const dlx89_alloc *alloc, void *ptr);

#endif /* DLX89_PRIV_H */
