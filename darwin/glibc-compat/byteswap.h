/* Darwin (macOS) host: stand-in for the glibc <byteswap.h> */
#ifndef BR_DARWIN_BYTESWAP_H
#define BR_DARWIN_BYTESWAP_H

#define bswap_16(x) __builtin_bswap16(x)
#define bswap_32(x) __builtin_bswap32(x)
#define bswap_64(x) __builtin_bswap64(x)

#endif /* BR_DARWIN_BYTESWAP_H */
