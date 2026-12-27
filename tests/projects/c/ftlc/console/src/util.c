#include "config.h"
#include "util.h"

#include <sysconfig.h>

int util_add(int a, int b)
{
    return a + b;
}

const char *util_tag(void)
{
    return FTLC_GREETING ":" FTLC_SYS_TAG;
}
