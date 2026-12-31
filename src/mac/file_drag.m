// macOS file drag in and out for Preen.
// Blood 0.0.28 reserves host file-drop delivery, so this hooks the live
// UiMetalView: Finder drops become queued local paths, and remote rows start
// an NSFilePromiseProvider drag that Preen fulfills after the download lands.
#import <AppKit/AppKit.h>
#import <Foundation/Foundation.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <objc/runtime.h>
#include <math.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

enum { PREEN_DRAG_CAP = 1024 * 1024 };

@interface PreenPromise : NSObject
@property(nonatomic) uint64_t promiseId;
@property(nonatomic, copy) NSString *name;
@property(nonatomic, copy) NSString *remote;
@property(nonatomic) BOOL dir;
@property(nonatomic, copy) void (^finish)(NSError *);
@property(nonatomic) BOOL writing;
@end

@implementation PreenPromise
@end

@interface PreenDrag : NSObject <NSFilePromiseProviderDelegate, NSDraggingSource>
@property(nonatomic) BOOL accept;
@property(nonatomic) BOOL hovering;
@property(nonatomic) BOOL installed;
@property(nonatomic, strong) NSEvent *lastDrag;
@property(nonatomic) uint64_t nextPromise;
@property(nonatomic, strong) NSMutableArray<NSData *> *drops;
@property(nonatomic, strong) NSMutableArray<PreenPromise *> *promises;
@property(nonatomic, strong) NSMutableArray<PreenPromise *> *ready;
@end

@implementation PreenDrag

- (instancetype)init {
    self = [super init];
    if (!self) return nil;
    _drops = [NSMutableArray array];
    _promises = [NSMutableArray array];
    _ready = [NSMutableArray array];
    _nextPromise = 1;
    return self;
}

- (NSOperationQueue *)operationQueueForFilePromiseProvider:(NSFilePromiseProvider *)filePromiseProvider {
    (void)filePromiseProvider;
    return NSOperationQueue.mainQueue;
}

- (NSString *)filePromiseProvider:(NSFilePromiseProvider *)filePromiseProvider fileNameForType:(NSString *)fileType {
    (void)fileType;
    PreenPromise *promise = filePromiseProvider.userInfo;
    return promise.name.length > 0 ? promise.name : @"download";
}

- (void)filePromiseProvider:(NSFilePromiseProvider *)filePromiseProvider
          writePromiseToURL:(NSURL *)url
          completionHandler:(void (^)(NSError *_Nullable))completionHandler {
    PreenPromise *promise = filePromiseProvider.userInfo;
    if (!promise || url.path.length == 0) {
        completionHandler([NSError errorWithDomain:@"Preen" code:1 userInfo:@{NSLocalizedDescriptionKey: @"missing download destination"}]);
        return;
    }
    promise.finish = completionHandler;
    promise.writing = YES;
    // Destination is stored on the promise name slot's sibling path via associated URL.
    objc_setAssociatedObject(promise, "preen.dest", url.path, OBJC_ASSOCIATION_COPY_NONATOMIC);
    [self.ready addObject:promise];
}

- (NSDragOperation)draggingSession:(NSDraggingSession *)session sourceOperationMaskForDraggingContext:(NSDraggingContext)context {
    (void)session;
    (void)context;
    return NSDragOperationCopy;
}

@end

static PreenDrag *g_drag(void) {
    static PreenDrag *drag;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ drag = [PreenDrag new]; });
    return drag;
}

static BOOL pasteboard_has_files(NSPasteboard *pb) {
    if ([pb canReadObjectForClasses:@[ [NSURL class] ] options:@{NSPasteboardURLReadingFileURLsOnlyKey: @YES}]) return YES;
    return [pb availableTypeFromArray:@[ NSPasteboardTypeFileURL, @"NSFilenamesPboardType" ]] != nil;
}

static NSArray<NSString *> *pasteboard_paths(NSPasteboard *pb) {
    NSMutableArray<NSString *> *paths = [NSMutableArray array];
    NSArray *urls = [pb readObjectsForClasses:@[ [NSURL class] ] options:@{NSPasteboardURLReadingFileURLsOnlyKey: @YES}];
    for (NSURL *url in urls) {
        if (url.isFileURL && url.path.length > 0) [paths addObject:url.path];
    }
    if (paths.count == 0) {
        NSArray *names = [pb propertyListForType:@"NSFilenamesPboardType"];
        if ([names isKindOfClass:[NSArray class]]) {
            for (id name in names) {
                if ([name isKindOfClass:[NSString class]] && [name length] > 0) [paths addObject:name];
            }
        }
    }
    return paths;
}

static void queue_drop(NSArray<NSString *> *paths) {
    if (paths.count == 0) return;
    NSMutableData *data = [NSMutableData data];
    for (NSString *path in paths) {
        const char *utf8 = path.UTF8String;
        if (!utf8) continue;
        [data appendBytes:utf8 length:strlen(utf8) + 1];
    }
    if (data.length == 0 || data.length > PREEN_DRAG_CAP) return;
    [g_drag().drops addObject:data];
}

static NSDragOperation drop_operation(id<NSDraggingInfo> sender) {
    PreenDrag *drag = g_drag();
    if (!drag.accept || !pasteboard_has_files(sender.draggingPasteboard)) {
        drag.hovering = NO;
        return NSDragOperationNone;
    }
    drag.hovering = YES;
    return NSDragOperationCopy;
}

@interface UiMetalView : NSView
@end

@implementation UiMetalView (PreenFileDrop)

- (NSDragOperation)draggingEntered:(id<NSDraggingInfo>)sender {
    return drop_operation(sender);
}

- (NSDragOperation)draggingUpdated:(id<NSDraggingInfo>)sender {
    return drop_operation(sender);
}

- (void)draggingExited:(id<NSDraggingInfo>)sender {
    (void)sender;
    g_drag().hovering = NO;
}

- (BOOL)prepareForDragOperation:(id<NSDraggingInfo>)sender {
    return drop_operation(sender) != NSDragOperationNone;
}

- (BOOL)performDragOperation:(id<NSDraggingInfo>)sender {
    g_drag().hovering = NO;
    if (!g_drag().accept) return NO;
    NSArray<NSString *> *paths = pasteboard_paths(sender.draggingPasteboard);
    if (paths.count == 0) return NO;
    queue_drop(paths);
    return YES;
}

- (void)concludeDragOperation:(id<NSDraggingInfo>)sender {
    (void)sender;
    g_drag().hovering = NO;
}

@end

static void register_view(NSView *view) {
    if (!view) return;
    if ([NSStringFromClass(view.class) isEqualToString:@"UiMetalView"]) {
        [view registerForDraggedTypes:@[ NSPasteboardTypeFileURL, @"NSFilenamesPboardType" ]];
    }
    for (NSView *child in view.subviews) register_view(child);
}

static NSView *drag_source_view(void) {
    for (NSWindow *window in NSApp.windows) {
        if (!window.visible || !window.contentView) continue;
        NSMutableArray<NSView *> *stack = [NSMutableArray arrayWithObject:window.contentView];
        while (stack.count > 0) {
            NSView *view = stack.lastObject;
            [stack removeLastObject];
            if ([NSStringFromClass(view.class) isEqualToString:@"UiMetalView"] && view.window == window) return view;
            for (NSView *child in view.subviews) [stack addObject:child];
        }
    }
    return NSApp.keyWindow.contentView ?: NSApp.mainWindow.contentView;
}

static int copy_bytes(NSData *data, uint8_t *out, size_t cap) {
    if (!data || data.length == 0) return 0;
    if (!out || cap < data.length) return -1;
    memcpy(out, data.bytes, data.length);
    return (int)data.length;
}

int32_t preen_drag_install(void) {
    if (!NSApp) return 0;
    PreenDrag *drag = g_drag();
    if (!drag.installed) {
        [NSEvent addLocalMonitorForEventsMatchingMask:(NSEventMaskLeftMouseDown | NSEventMaskLeftMouseDragged) handler:^NSEvent *(NSEvent *event) {
            g_drag().lastDrag = event;
            return event;
        }];
    }
    for (NSWindow *window in NSApp.windows) {
        register_view(window.contentView);
    }
    drag.installed = YES;
    return 1;
}

void preen_drag_set_accept(int32_t accept) {
    g_drag().accept = accept != 0;
    if (!g_drag().accept) g_drag().hovering = NO;
}

int32_t preen_drag_hovering(void) {
    return g_drag().hovering ? 1 : 0;
}

int32_t preen_drag_take_drop(uint8_t *out, size_t cap) {
    PreenDrag *drag = g_drag();
    if (drag.drops.count == 0) return 0;
    NSData *data = drag.drops.firstObject;
    int n = copy_bytes(data, out, cap);
    if (n > 0) [drag.drops removeObjectAtIndex:0];
    return n;
}

static NSArray<NSString *> *split_lines(NSString *text) {
    return [text componentsSeparatedByString:@"\n"];
}

int32_t preen_drag_begin(const uint8_t *payload, size_t len) {
    if (!payload || len == 0 || len > PREEN_DRAG_CAP) return 0;
    NSView *view = drag_source_view();
    NSEvent *event = NSApp.currentEvent;
    if (!event || (event.type != NSEventTypeLeftMouseDragged && event.type != NSEventTypeLeftMouseDown)) {
        event = g_drag().lastDrag;
    }
    if (!view || !event) return 0;
    NSString *text = [[NSString alloc] initWithBytes:payload length:len encoding:NSUTF8StringEncoding];
    if (!text) return 0;
    NSArray<NSString *> *lines = split_lines(text);
    if (lines.count < 4) return 0;
    NSInteger count = lines[0].integerValue;
    if (count <= 0) return 0;
    NSMutableArray<NSDraggingItem *> *items = [NSMutableArray array];
    NSUInteger line = 1;
    NSPoint mouse = [view convertPoint:event.locationInWindow fromView:nil];
    for (NSInteger i = 0; i < count; i++) {
        if (line + 2 >= lines.count) return 0;
        NSString *name = lines[line++];
        NSString *remote = lines[line++];
        BOOL dir = [lines[line++] isEqualToString:@"1"];
        if (name.length == 0 || remote.length == 0) return 0;
        PreenPromise *promise = [PreenPromise new];
        promise.promiseId = g_drag().nextPromise++;
        promise.name = name;
        promise.remote = remote;
        promise.dir = dir;
        [g_drag().promises addObject:promise];
        NSString *uti = dir ? UTTypeFolder.identifier : UTTypeData.identifier;
        NSFilePromiseProvider *provider = [[NSFilePromiseProvider alloc] initWithFileType:uti delegate:g_drag()];
        provider.userInfo = promise;
        NSDraggingItem *item = [[NSDraggingItem alloc] initWithPasteboardWriter:provider];
        NSImage *icon = [NSWorkspace.sharedWorkspace iconForContentType:dir ? UTTypeFolder : UTTypeData];
        NSRect frame = NSMakeRect(mouse.x - 16, mouse.y - 16, 32, 32);
        [item setDraggingFrame:frame contents:icon];
        [items addObject:item];
    }
    if (items.count == 0) return 0;
    [view beginDraggingSessionWithItems:items event:event source:g_drag()];
    return 1;
}

int32_t preen_drag_take_promise(uint8_t *out, size_t cap) {
    PreenDrag *drag = g_drag();
    if (drag.ready.count == 0) return 0;
    PreenPromise *promise = drag.ready.firstObject;
    NSString *dest = objc_getAssociatedObject(promise, "preen.dest");
    if (dest.length == 0) {
        [drag.ready removeObjectAtIndex:0];
        if (promise.finish) promise.finish([NSError errorWithDomain:@"Preen" code:2 userInfo:nil]);
        return 0;
    }
    NSString *record = [NSString stringWithFormat:@"%llu\n%@\n%@\n%@\n%@\n",
                        (unsigned long long)promise.promiseId,
                        dest,
                        promise.remote,
                        promise.name,
                        promise.dir ? @"1" : @"0"];
    NSData *data = [record dataUsingEncoding:NSUTF8StringEncoding];
    int n = copy_bytes(data, out, cap);
    if (n > 0) [drag.ready removeObjectAtIndex:0];
    return n;
}

int32_t preen_drag_finish(uint64_t promise_id, int32_t ok) {
    PreenDrag *drag = g_drag();
    PreenPromise *found = nil;
    for (PreenPromise *promise in drag.promises) {
        if (promise.promiseId == promise_id) {
            found = promise;
            break;
        }
    }
    if (!found) return 0;
    void (^finish)(NSError *) = found.finish;
    found.finish = nil;
    [drag.promises removeObject:found];
    [drag.ready removeObject:found];
    if (!finish) return 1;
    if (ok) {
        finish(nil);
    } else {
        finish([NSError errorWithDomain:@"Preen" code:3 userInfo:@{NSLocalizedDescriptionKey: @"download failed"}]);
    }
    return 1;
}

static uint32_t preen_rgb_from_color(NSColor *color) {
    if (!color) return 0;
    NSColor *srgb = [color colorUsingColorSpace:NSColorSpace.sRGBColorSpace];
    if (!srgb) return 0;
    CGFloat r = 0;
    CGFloat g = 0;
    CGFloat b = 0;
    CGFloat a = 0;
    [srgb getRed:&r green:&g blue:&b alpha:&a];
    int ri = (int)lrint(fmin(fmax(r, 0.0), 1.0) * 255.0);
    int gi = (int)lrint(fmin(fmax(g, 0.0), 1.0) * 255.0);
    int bi = (int)lrint(fmin(fmax(b, 0.0), 1.0) * 255.0);
    return ((uint32_t)ri << 16) | ((uint32_t)gi << 8) | (uint32_t)bi;
}

uint32_t preen_highlight_rgb(void) {
    @autoreleasepool {
        uint32_t rgb = preen_rgb_from_color(NSColor.selectedContentBackgroundColor);
        if (rgb == 0) rgb = preen_rgb_from_color(NSColor.controlAccentColor);
        if (rgb == 0) return 0x007affu;
        return rgb;
    }
}
