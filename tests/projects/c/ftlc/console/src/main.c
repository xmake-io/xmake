#include <stdio.h>

#include "config.h"
#include "greeter.hpp"
#include "util.h"

int main(void)
{
    printf("%d %s %s %s\n", util_add(20, 22), util_tag(), greeter_message(), FTLC_GREETING);
    return 0;
}
