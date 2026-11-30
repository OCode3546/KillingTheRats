/* atomic.h — a tiny atomic int that works with MSVC (no <stdatomic.h> by default) and C11. */
#ifndef HS_ATOMIC_H
#define HS_ATOMIC_H

#if defined(_MSC_VER) && !defined(__clang__)
#  include <intrin.h>
typedef volatile long hs_atomic_int;
#  define hs_atomic_init(p, v)  (*(p) = (v))
#  define hs_atomic_store(p, v) ((void)_InterlockedExchange((p), (v)))
#  define hs_atomic_load(p)     _InterlockedCompareExchange((p), 0, 0)
#else
#  include <stdatomic.h>
typedef atomic_int hs_atomic_int;
#  define hs_atomic_init(p, v)  atomic_init((p), (v))
#  define hs_atomic_store(p, v) atomic_store((p), (v))
#  define hs_atomic_load(p)     atomic_load((p))
#endif

#endif
