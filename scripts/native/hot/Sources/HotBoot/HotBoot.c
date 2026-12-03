#include "HotBoot.h"
#include <stdlib.h>
extern void hot_start(void);
// Runs when the library is loaded, before the app's main. Loaded into anything but a hot run, it does nothing.
__attribute__((constructor)) void hot_boot(void) {
  if (getenv("GRABBER_HOT")) hot_start();
}
