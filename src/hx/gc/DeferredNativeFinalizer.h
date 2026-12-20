#ifndef HXCPP_DEFERRED_NATIVE_FINALIZER_H
#define HXCPP_DEFERRED_NATIVE_FINALIZER_H

#if defined(HXCPP_M64) && !defined(HXCPP_SINGLE_THREADED_APP) && !defined(HX_MEMORY_H_OVERRIDE) && \
    (defined(ANDROID) || (defined(HX_WINDOWS) && !defined(HX_WINRT)))
#define HXCPP_DEFER_IMMIX_NATIVE_FREES

#include <stddef.h>

namespace hx
{
struct NativeFinalizerRelease
{
   void *resource;
   void *auxiliary;
   void (*release)(void *, void *);
   size_t (*measure)(void *, void *);
};

// During an Immix finalizer, transfer native resources with no managed references.
bool DeferNativeFinalizerRelease(const NativeFinalizerRelease &release);
}
#endif

#endif
