// iPadmini4Car by Dr.MDF - MIT License
// setprio <pid> <fg|ui|bg|normal|show>
//  fg     = Darwin role UI_FOCAL (scheduled like the foreground app)
//  bg     = Darwin background (lowest CPU, throttled I/O)
//  normal = clear background
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <errno.h>
#include <sys/resource.h>
#define PRIO_DARWIN_PROCESS 4
#define PRIO_DARWIN_BG 0x1000
#define PRIO_DARWIN_ROLE 6
int main(int argc, char **argv) {
    if (argc < 3) { fprintf(stderr, "usage: setprio <pid> fg|ui|roleN|bg|normal|show\n"); return 1; }
    int pid = atoi(argv[1]); const char *m = argv[2]; int r = 0;
    if (!strcmp(m, "fg")) r = setpriority(PRIO_DARWIN_ROLE, pid, 1);
    else if (!strcmp(m, "ui")) r = setpriority(PRIO_DARWIN_ROLE, pid, 2);
    else if (!strncmp(m, "role", 4)) r = setpriority(PRIO_DARWIN_ROLE, pid, atoi(m + 4));
    else if (!strcmp(m, "bg")) r = setpriority(PRIO_DARWIN_PROCESS, pid, PRIO_DARWIN_BG);
    else if (!strcmp(m, "normal")) r = setpriority(PRIO_DARWIN_PROCESS, pid, 0);
    errno = 0;
    int role = getpriority(PRIO_DARWIN_ROLE, pid);
    int bg = getpriority(PRIO_DARWIN_PROCESS, pid);
    printf("pid %d: set=%d role=%d darwinbg=%d\n", pid, r, role, bg);
    return r ? 1 : 0;
}
