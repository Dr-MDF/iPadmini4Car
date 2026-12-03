// iPadmini4Car by Dr.MDF - MIT License
// setwallpaper <image> : set an image as lock + home screen wallpaper.
// Runs as its own process (calling this from inside SpringBoard deadlocks).
#import <UIKit/UIKit.h>
#include <dlfcn.h>

int main(int argc, char *argv[]) {
    @autoreleasepool {
        if (argc < 2) { fprintf(stderr, "usage: setwallpaper <image>\n"); return 1; }
        UIImage *image = [UIImage imageWithContentsOfFile:@(argv[1])];
        if (!image) { fprintf(stderr, "cannot read image\n"); return 1; }
        void *h = dlopen("/System/Library/PrivateFrameworks/SpringBoardUIServices.framework/SpringBoardUIServices", RTLD_LAZY);
        void (*setImages)(NSDictionary *, NSDictionary *, int, UIUserInterfaceStyle) = dlsym(h, "SBSUIWallpaperSetImages");
        if (!setImages) { fprintf(stderr, "SBSUIWallpaperSetImages missing\n"); return 1; }
        setImages(@{@"light": image, @"dark": image}, nil, 3, UIUserInterfaceStyleDark);
        printf("wallpaper set (%.0fx%.0f)\n", image.size.width, image.size.height);
    }
    return 0;
}
