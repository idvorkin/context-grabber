#include "HotBoot.h"
extern void hot_start(void);
// Runs when the library is loaded, before the app's main. Only `just hot` loads it.
__attribute__((constructor)) void hot_boot(void) { hot_start(); }
