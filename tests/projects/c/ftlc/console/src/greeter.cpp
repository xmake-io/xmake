#include "config.h"
#include "greeter.hpp"

#include <string>

extern "C" const char *greeter_message(void)
{
    static std::string message = std::string("greeter:") + FTLC_GREETING;
    return message.c_str();
}
