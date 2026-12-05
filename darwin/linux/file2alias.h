/*
 * Force-included into the kernel's scripts/mod/file2alias.c on macOS.
 *
 * <unistd.h> on macOS typedefs uuid_t as unsigned char[16], which clashes
 * with the struct file2alias.c declares for mod_devicetable.h. Get the
 * system typedef in first, then rename the kernel's one out of the way.
 */
#include <unistd.h>
#define uuid_t kernel_uuid_t
