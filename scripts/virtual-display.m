// A 1440 by 900 point Retina screen for scripts/screenshots.sh, as CI runners only have a small 1x one. It becomes the main
// display and lasts until this process ends. Prints "ready" once it is up.
//
// CGVirtualDisplay is private API: fine for a build tool, and never part of the app.
//   clang -fobjc-arc -framework Cocoa virtual-display.m -o virtual-display
#import <Cocoa/Cocoa.h>

@interface CGVirtualDisplayDescriptor : NSObject
@property(retain) dispatch_queue_t queue;
@property(retain) NSString *name;
@property unsigned int maxPixelsWide, maxPixelsHigh, productID, vendorID, serialNum;
@property CGSize sizeInMillimeters;
@end
@interface CGVirtualDisplayMode : NSObject
- (instancetype)initWithWidth:(unsigned)width height:(unsigned)height refreshRate:(double)rate;
@end
@interface CGVirtualDisplaySettings : NSObject
@property(retain) NSArray *modes;
@property unsigned int hiDPI;
@end
@interface CGVirtualDisplay : NSObject
- (instancetype)initWithDescriptor:(CGVirtualDisplayDescriptor *)descriptor;
- (BOOL)applySettings:(CGVirtualDisplaySettings *)settings;
@property(readonly) unsigned int displayID;
@end

static void pause_for(double seconds) { [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:seconds]]; }

int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        CGDirectDisplayID original = CGMainDisplayID();
        CGVirtualDisplayDescriptor *descriptor = [CGVirtualDisplayDescriptor new];
        descriptor.queue = dispatch_get_main_queue();
        descriptor.name = @"Screenshots";
        descriptor.maxPixelsWide = 2880;
        descriptor.maxPixelsHigh = 1800;
        descriptor.sizeInMillimeters = CGSizeMake(330, 206);
        descriptor.vendorID = 0x3456;
        descriptor.productID = 0x1234;
        descriptor.serialNum = 1;
        CGVirtualDisplay *display = [[CGVirtualDisplay alloc] initWithDescriptor:descriptor];
        CGVirtualDisplaySettings *settings = [CGVirtualDisplaySettings new];
        settings.hiDPI = 1;
        settings.modes = @[[[CGVirtualDisplayMode alloc] initWithWidth:1440 height:900 refreshRate:60]];
        if (![display applySettings:settings]) { fprintf(stderr, "no virtual display\n"); return 1; }
        pause_for(3);

        // The display at the origin is the main one.
        CGDisplayConfigRef config;
        CGBeginDisplayConfiguration(&config);
        CGConfigureDisplayOrigin(config, display.displayID, 0, 0);
        CGConfigureDisplayOrigin(config, original, 1440, 0);
        CGError error = CGCompleteDisplayConfiguration(config, kCGConfigureForAppOnly);
        pause_for(2);
        if (error != kCGErrorSuccess || CGMainDisplayID() != display.displayID) {
            fprintf(stderr, "the virtual display did not become the main one (%d)\n", error);
            return 1;
        }
        printf("ready\n");
        fflush(stdout);
        // Goes away with the script that started it, however that ends.
        while (getppid() != 1) pause_for(1);
        return display ? 0 : 1;
    }
}
