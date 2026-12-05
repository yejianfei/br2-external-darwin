/*
 * Darwin (macOS) host: glibc extensions missing from the macOS libc.
 *
 * Only for host packages that opt in through BR_DARWIN_GLIBC_COMPAT_CFLAGS,
 * which force-includes this file. The directory also holds stand-ins for a
 * few Linux headers (endian.h, byteswap.h, linux/module.h).
 */
#ifndef BR_DARWIN_GLIBC_COMPAT_H
#define BR_DARWIN_GLIBC_COMPAT_H

#include <errno.h>
#include <stdlib.h>
#include <time.h>
#include <unistd.h>

#define program_invocation_short_name getprogname()
#define get_current_dir_name() getcwd(NULL, 0)
/* macOS only has the locked stdio functions */
#define fread_unlocked fread

/* macOS has clock_gettime() but no clock_nanosleep() */
#ifndef TIMER_ABSTIME
#define TIMER_ABSTIME 1
static inline int br_darwin_clock_nanosleep(clockid_t clock, int flags,
					    const struct timespec *req,
					    struct timespec *rem)
{
	struct timespec now, delta = *req;

	if (flags & TIMER_ABSTIME) {
		if (clock_gettime(clock, &now) < 0)
			return errno;
		delta.tv_sec = req->tv_sec - now.tv_sec;
		delta.tv_nsec = req->tv_nsec - now.tv_nsec;
		if (delta.tv_nsec < 0) {
			delta.tv_sec--;
			delta.tv_nsec += 1000000000L;
		}
		if (delta.tv_sec < 0)
			return 0;
	}
	return nanosleep(&delta, rem) < 0 ? errno : 0;
}
#define clock_nanosleep br_darwin_clock_nanosleep
#endif

/*
 * Linux module syscall wrappers, which glibc provides. There's no kernel
 * to load modules into on macOS, so fail the way an old kernel would.
 * Weak, so that every translation unit can carry them.
 */
__attribute__((weak)) long init_module(const void *mem, unsigned long len,
				       const char *args)
{
	(void)mem; (void)len; (void)args;
	errno = ENOSYS;
	return -1;
}

__attribute__((weak)) long delete_module(const char *name, unsigned int flags)
{
	(void)name; (void)flags;
	errno = ENOSYS;
	return -1;
}

#endif /* BR_DARWIN_GLIBC_COMPAT_H */
