/* notls_win64.c: what a Windows program of the Studio has in the place
   of the runtime's TLS shim (tlsshim.c), which needs OpenSSL, and the
   Studio's Windows build has none.  A program that names Http -- m9c's
   Zip does, for Zip.OpenUrl, and MapChart uses Zip to unpack its lines
   -- gets plain sockets (the runtime's tcpshim.c, which Windows has)
   and these, which refuse: https is not there on Windows yet.  A
   handle is never made, so the rest is never called with one. */
#include <stddef.h>
#include <stdint.h>

int tls_connect (const char *host, int port) { (void) host ; (void) port ; return -1 ; }
int tls_connect_ms (const char *host, int port, int64_t ms) { (void) host ; (void) port ; (void) ms ; return -1 ; }
int tls_wrap (int fd, const char *host) { (void) fd ; (void) host ; return -1 ; }
int tls_wrap_ms (int fd, const char *host, int64_t ms) { (void) fd ; (void) host ; (void) ms ; return -1 ; }
int64_t tls_read (int h, void *buf, size_t n) { (void) h ; (void) buf ; (void) n ; return -1 ; }
int64_t tls_read_to (int h, void *buf, size_t n) { (void) h ; (void) buf ; (void) n ; return -1 ; }
int64_t tls_write (int h, const void *buf, size_t n) { (void) h ; (void) buf ; (void) n ; return -1 ; }
int tls_rcvtimeo (int h, int64_t ms) { (void) h ; (void) ms ; return -1 ; }
int tls_close (int h) { (void) h ; return -1 ; }
int tls_server_init (const char *cert, const char *key) { (void) cert ; (void) key ; return -1 ; }
int tls_accept (int fd, int64_t ms) { (void) fd ; (void) ms ; return -1 ; }
/* the reason a certificate was refused (m9 0.34's runtime): none is, as
   nothing connects, so nothing is copied */
size_t tls_refusal (char *buf, size_t cap) { (void) buf ; (void) cap ; return 0 ; }
