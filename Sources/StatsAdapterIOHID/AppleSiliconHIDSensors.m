#import "StatsAdapterIOHID.h"
#import <os/lock.h>

static os_unfair_lock sHIDClientLock = OS_UNFAIR_LOCK_INIT;
static IOHIDEventSystemClientRef sCachedHIDClient = NULL;
static int32_t sCachedHIDPage = -1;
static int32_t sCachedHIDUsage = -1;

static void StatsAdapterReleaseCachedHIDClientLocked(void) {
    if (sCachedHIDClient != NULL) {
        CFRelease(sCachedHIDClient);
        sCachedHIDClient = NULL;
    }
    sCachedHIDPage = -1;
    sCachedHIDUsage = -1;
}

static IOHIDEventSystemClientRef _Nullable StatsAdapterAcquireHIDClientLocked(int32_t page, int32_t usage) {
    if (sCachedHIDClient != NULL && sCachedHIDPage == page && sCachedHIDUsage == usage) {
        return sCachedHIDClient;
    }

    StatsAdapterReleaseCachedHIDClientLocked();

    IOHIDEventSystemClientRef client = IOHIDEventSystemClientCreate(kCFAllocatorDefault);
    if (client == NULL) {
        return NULL;
    }

    NSDictionary *matching = @{
        @"PrimaryUsagePage": @(page),
        @"PrimaryUsage": @(usage),
    };
    IOHIDEventSystemClientSetMatching(client, (__bridge CFDictionaryRef)matching);

    sCachedHIDClient = client;
    sCachedHIDPage = page;
    sCachedHIDUsage = usage;
    return sCachedHIDClient;
}

void StatsAdapterInvalidateAppleSiliconTemperatureSensorsClient(void) {
    os_unfair_lock_lock(&sHIDClientLock);
    StatsAdapterReleaseCachedHIDClientLocked();
    os_unfair_lock_unlock(&sHIDClientLock);
}

NSDictionary<NSString *, NSNumber *> * _Nullable StatsAdapterCopyAppleSiliconTemperatureSensors(int32_t page, int32_t usage, int32_t type) {
    os_unfair_lock_lock(&sHIDClientLock);

    IOHIDEventSystemClientRef system = StatsAdapterAcquireHIDClientLocked(page, usage);
    if (system == NULL) {
        os_unfair_lock_unlock(&sHIDClientLock);
        return nil;
    }

    CFArrayRef services = IOHIDEventSystemClientCopyServices(system);
    if (services == NULL || CFArrayGetCount(services) == 0) {
        if (services != NULL) {
            CFRelease(services);
            services = NULL;
        }
        StatsAdapterReleaseCachedHIDClientLocked();
        system = StatsAdapterAcquireHIDClientLocked(page, usage);
        if (system != NULL) {
            services = IOHIDEventSystemClientCopyServices(system);
        }
    }

    if (services == NULL) {
        os_unfair_lock_unlock(&sHIDClientLock);
        return nil;
    }

    NSMutableDictionary<NSString *, NSNumber *> *values = [NSMutableDictionary dictionary];
    CFIndex count = CFArrayGetCount(services);
    for (CFIndex index = 0; index < count; index += 1) {
        IOHIDServiceClientRef service = (IOHIDServiceClientRef)CFArrayGetValueAtIndex(services, index);
        if (service == NULL) {
            continue;
        }

        NSString *name = CFBridgingRelease(IOHIDServiceClientCopyProperty(service, CFSTR("Product")));
        IOHIDEventRef event = IOHIDServiceClientCopyEvent(service, type, 0, 0);
        if (name == nil || event == NULL) {
            if (event != NULL) {
                CFRelease(event);
            }
            continue;
        }

        double value = IOHIDEventGetFloatValue(event, StatsAdapterIOHIDEventFieldBase(type));
        values[name] = @(value);
        CFRelease(event);
    }

    CFRelease(services);
    os_unfair_lock_unlock(&sHIDClientLock);

    return values;
}
