#include <stdio.h>

int shared_mid_value(void);

int main(int argc, char **argv) {
    printf("value=%d\n", shared_mid_value());
    return 0;
}
