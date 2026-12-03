// carprio (iPadmini4Car by Dr.MDF): keeps the car iPad's CPU priorities right. Every 3 s:
//   Spotify            -> Darwin role UI_FOCAL (as if it were on screen)
//   navigation app     -> role NON_UI (still draws, but yields to Spotify);
//                         the one chosen in CarHome, Waze by default
//   MTLCompilerService -> Darwin background (Waze's shader builds use idle CPU only)
// Measured 2026-12-03: resume-after-pause 1.0-1.8 s -> ~0.5 s.
// Disable: launchctl unload /var/jb/Library/LaunchDaemons/com.drmdf.carprio.plist
#include <stdio.h>
#include <string.h>
#include <unistd.h>
#include <sys/resource.h>
#include <sys/stat.h>
#include <CoreFoundation/CoreFoundation.h>
#define PRIO_DARWIN_PROCESS 4
#define PRIO_DARWIN_BG 0x1000
#define PRIO_DARWIN_ROLE 6
int proc_listallpids(void *buffer, int buffersize);
int proc_name(int pid, void *buffer, unsigned int buffersize);

static void setRole(int pid, int role) {
    if (getpriority(PRIO_DARWIN_ROLE, pid) != role) setpriority(PRIO_DARWIN_ROLE, pid, role);
}

// Process name of the navigation app chosen in CarHome (re-read when the file changes).
static const char *navProcess(void) {
    static char name[64] = "Waze";
    static struct timespec seen;
    const char *path = "/var/jb/var/mobile/Library/Preferences/com.drmdf.carhome.nav.plist";
    struct stat st;
    if (stat(path, &st) != 0 || (st.st_mtimespec.tv_sec == seen.tv_sec && st.st_mtimespec.tv_nsec == seen.tv_nsec)) return name;
    seen = st.st_mtimespec;
    CFURLRef url = CFURLCreateFromFileSystemRepresentation(NULL, (const UInt8 *)path, strlen(path), false);
    CFReadStreamRef rs = CFReadStreamCreateWithFile(NULL, url);
    if (rs && CFReadStreamOpen(rs)) {
        CFPropertyListRef pl = CFPropertyListCreateWithStream(NULL, rs, 0, kCFPropertyListImmutable, NULL, NULL);
        if (pl && CFGetTypeID(pl) == CFDictionaryGetTypeID()) {
            CFStringRef exe = CFDictionaryGetValue(pl, CFSTR("NavExecutable"));
            if (exe && CFGetTypeID(exe) == CFStringGetTypeID()) CFStringGetCString(exe, name, sizeof(name), kCFStringEncodingUTF8);
        }
        if (pl) CFRelease(pl);
        CFReadStreamClose(rs);
    }
    if (rs) CFRelease(rs);
    if (url) CFRelease(url);
    return name;
}

int main(void) {
    static int pids[4096];
    for (;;) {
        const char *nav = navProcess();
        int n = proc_listallpids(pids, sizeof(pids));
        for (int i = 0; i < n; i++) {
            char name[64] = {0};
            if (proc_name(pids[i], name, sizeof(name)) <= 0) continue;
            if (!strcmp(name, "Spotify")) setRole(pids[i], 1);
            else if (!strcmp(name, nav)) setRole(pids[i], 3);
            else if (!strcmp(name, "MTLCompilerService")) setpriority(PRIO_DARWIN_PROCESS, pids[i], PRIO_DARWIN_BG);
        }
        sleep(3);
    }
}
