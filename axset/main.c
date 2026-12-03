// iPadmini4Car by Dr.MDF - MIT License
// axset [transparency 0|1] [motion 0|1] : Reduce Transparency / Reduce Motion
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <dlfcn.h>
typedef unsigned char Boolean;
int main(int argc, char **argv) {
    void *ax = dlopen("/usr/lib/libAccessibility.dylib", RTLD_NOW);
    void (*setT)(Boolean) = dlsym(ax, "_AXSSetEnhanceBackgroundContrastEnabled");
    Boolean (*getT)(void) = dlsym(ax, "_AXSEnhanceBackgroundContrastEnabled");
    void (*setM)(Boolean) = dlsym(ax, "_AXSSetReduceMotionEnabled");
    Boolean (*getM)(void) = dlsym(ax, "_AXSReduceMotionEnabled");
    for (int i = 1; i + 1 < argc; i += 2) {
        int v = atoi(argv[i + 1]);
        if (!strcmp(argv[i], "transparency") && setT) setT(v);
        if (!strcmp(argv[i], "motion") && setM) setM(v);
    }
    printf("reduceTransparency=%d reduceMotion=%d\n", getT ? getT() : -1, getM ? getM() : -1);
    return 0;
}
