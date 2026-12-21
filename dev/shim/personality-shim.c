/* personality-shim.c — LD_PRELOAD shim ONLY for guix-daemon in the sandbox.
 *
 * podman's default seccomp profile allows personality() only with
 * fixed arguments; before starting a builder guix-daemon calls
 * personality(cur | ADDR_NO_RANDOMIZE) and gets ENOSYS ->
 * "in phase setPersonality: cannot set personality".
 * The shim turns the refusal into "success, nothing changed": builds run
 * with ASLR, which only affects rare non-deterministic builds (guix build
 * --check).  The proper fix is to run podman with a seccomp profile that
 * allows personality; then the shim is not needed.
 */
#define _GNU_SOURCE
#include <dlfcn.h>
/* no <errno.h>: gcc-toolchain lacks linux-libre-headers */
extern int *__errno_location(void);
#define errno (*__errno_location())
#define ENOSYS 38

int personality(unsigned long p) {
  static int (*real)(unsigned long);
  if (!real) real = (int (*)(unsigned long))dlsym(RTLD_NEXT, "personality");
  int r = real(p);
  if (r == -1 && errno == ENOSYS && p != 0xffffffffUL) {
    errno = 0;
    return real(0xffffffffUL);   /* current value, as on success */
  }
  return r;
}
