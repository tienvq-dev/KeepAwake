#include <CoreFoundation/CoreFoundation.h>
#include <stdint.h>

typedef struct __IOHIDEventSystemClient *IOHIDEventSystemClientRef;
typedef struct __IOHIDServiceClient *IOHIDServiceClientRef;
typedef struct __IOHIDEvent *IOHIDEventRef;
extern IOHIDEventSystemClientRef IOHIDEventSystemClientCreate(CFAllocatorRef allocator);
extern int IOHIDEventSystemClientSetMatching(IOHIDEventSystemClientRef client, CFDictionaryRef match);
extern CFArrayRef IOHIDEventSystemClientCopyServices(IOHIDEventSystemClientRef client);
extern IOHIDEventRef IOHIDServiceClientCopyEvent(IOHIDServiceClientRef service, int64_t type, int32_t options, int64_t timeout);
extern CFTypeRef IOHIDServiceClientCopyProperty(IOHIDServiceClientRef service, CFStringRef key);
extern double IOHIDEventGetFloatValue(IOHIDEventRef event, int32_t field);

// Nhiệt độ CPU/SoC (Apple Silicon) qua cảm biến HID. Trả về -1 nếu không đọc được.
static inline double read_cpu_temp(void) {
    static IOHIDEventSystemClientRef client = NULL;
    if (!client) client = IOHIDEventSystemClientCreate(kCFAllocatorDefault);
    if (!client) return -1;
    int page = 0xff00, usage = 5;
    CFNumberRef p = CFNumberCreate(NULL, kCFNumberIntType, &page);
    CFNumberRef u = CFNumberCreate(NULL, kCFNumberIntType, &usage);
    const void *keys[] = { CFSTR("PrimaryUsagePage"), CFSTR("PrimaryUsage") };
    const void *vals[] = { p, u };
    CFDictionaryRef m = CFDictionaryCreate(NULL, keys, vals, 2, &kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks);
    IOHIDEventSystemClientSetMatching(client, m);
    CFArrayRef svcs = IOHIDEventSystemClientCopyServices(client);
    double dieMax = -1, anyMax = -1;
    if (svcs) {
        for (CFIndex i = 0; i < CFArrayGetCount(svcs); i++) {
            IOHIDServiceClientRef svc = (IOHIDServiceClientRef)CFArrayGetValueAtIndex(svcs, i);
            int isDie = 0;
            CFTypeRef name = IOHIDServiceClientCopyProperty(svc, CFSTR("Product"));
            if (name) {
                if (CFGetTypeID(name) == CFStringGetTypeID())
                    isDie = CFStringFind((CFStringRef)name, CFSTR("tdie"), 0).location != kCFNotFound;
                CFRelease(name);
            }
            IOHIDEventRef ev = IOHIDServiceClientCopyEvent(svc, 15, 0, 0);
            if (ev) {
                double v = IOHIDEventGetFloatValue(ev, 15 << 16);
                CFRelease((CFTypeRef)ev);
                if (v > 5 && v < 130) {
                    if (v > anyMax) anyMax = v;
                    if (isDie && v > dieMax) dieMax = v;
                }
            }
        }
        CFRelease(svcs);
    }
    CFRelease(m); CFRelease(p); CFRelease(u);
    return dieMax > 0 ? dieMax : anyMax;
}

// --- CGVirtualDisplay (API riêng của macOS, tìm class lúc runtime nên không cần link symbol) ---
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>

__attribute__((objc_runtime_visible)) @interface CGVirtualDisplayMode : NSObject
- (instancetype)initWithWidth:(NSUInteger)width height:(NSUInteger)height refreshRate:(double)refreshRate;
@end

__attribute__((objc_runtime_visible)) @interface CGVirtualDisplaySettings : NSObject
@property (nonatomic) unsigned int hiDPI;
@property (nonatomic, copy) NSArray<CGVirtualDisplayMode *> *modes;
@end

__attribute__((objc_runtime_visible)) @interface CGVirtualDisplayDescriptor : NSObject
@property (nonatomic, copy) NSString *name;
@property (nonatomic) unsigned int maxPixelsWide;
@property (nonatomic) unsigned int maxPixelsHigh;
@property (nonatomic) CGSize sizeInMillimeters;
@property (nonatomic) unsigned int productID;
@property (nonatomic) unsigned int vendorID;
@property (nonatomic) unsigned int serialNum;
@property (nonatomic, strong) dispatch_queue_t queue;
@end

__attribute__((objc_runtime_visible)) @interface CGVirtualDisplay : NSObject
@property (nonatomic, readonly) CGDirectDisplayID displayID;
- (nullable instancetype)initWithDescriptor:(CGVirtualDisplayDescriptor *)descriptor;
- (BOOL)applySettings:(CGVirtualDisplaySettings *)settings;
@end
