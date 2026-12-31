// Adds Import Hosts from Cyberduck to the Preen application menu.
// Blood 0.0.28 builds a fixed App menu, so this inserts the item before Quit
// and leaves a flag for the Blood UI loop to pick up.
#import <AppKit/AppKit.h>
#import <Foundation/Foundation.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#include <stdint.h>
#include <string.h>

static NSString *const PreenImportTitle = @"Import Hosts from Cyberduck…";
static NSString *const PreenAboutTitle = @"About Preen";
static NSString *const PreenUpdateTitle = @"Check for Updates…";

@interface PreenMenu : NSObject
@property(nonatomic) BOOL importRequested;
@property(nonatomic) BOOL aboutRequested;
@property(nonatomic) BOOL updateRequested;
@property(nonatomic) BOOL installed;
@end

static NSWindow *preen_window(void) {
    NSWindow *key = NSApp.keyWindow;
    if (key && ![key isKindOfClass:[NSPanel class]]) return key;
    NSWindow *main = NSApp.mainWindow;
    if (main && ![main isKindOfClass:[NSPanel class]]) return main;
    for (NSWindow *window in NSApp.windows) {
        if (window.isVisible && ![window isKindOfClass:[NSPanel class]]) return window;
    }
    if (key) return key;
    if (main) return main;
    for (NSWindow *window in NSApp.windows) {
        if (window.isVisible) return window;
    }
    return nil;
}

// Blood sleeps while the window is idle, and a menu click does not deliver an
// update. A mouse-moved event inside the window wakes the loop so the pending
// import runs.
static void preen_wake_ui(void) {
    NSWindow *window = preen_window();
    if (!window || !window.contentView) return;
    NSRect bounds = window.contentView.bounds;
    NSPoint local = NSMakePoint(NSMidX(bounds), NSMidY(bounds));
    NSPoint loc = [window.contentView convertPoint:local toView:nil];
    NSEvent *wake = [NSEvent mouseEventWithType:NSEventTypeMouseMoved
                                       location:loc
                                  modifierFlags:0
                                      timestamp:NSProcessInfo.processInfo.systemUptime
                                   windowNumber:window.windowNumber
                                        context:nil
                                    eventNumber:0
                                     clickCount:0
                                       pressure:0];
    if (wake) [NSApp postEvent:wake atStart:NO];
}

@implementation PreenMenu
- (void)wakeSoon {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.05 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        preen_wake_ui();
    });
}
- (void)importCyberduck:(id)sender {
    (void)sender;
    self.importRequested = YES;
    [self wakeSoon];
}
- (void)showAbout:(id)sender {
    (void)sender;
    self.aboutRequested = YES;
    [self wakeSoon];
}
- (void)checkForUpdates:(id)sender {
    (void)sender;
    self.updateRequested = YES;
    [self wakeSoon];
}
@end

static PreenMenu *g_menu(void) {
    static PreenMenu *menu;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ menu = [PreenMenu new]; });
    return menu;
}

static NSMenu *app_menu(void) {
    NSMenu *main = NSApp.mainMenu;
    if (!main || main.numberOfItems == 0) return nil;
    return main.itemArray[0].submenu;
}

int32_t preen_menu_install(void) {
    if (!NSApp) return 0;
    NSMenu *menu = app_menu();
    if (!menu) return 0;
    PreenMenu *state = g_menu();
    if (![menu itemWithTitle:PreenAboutTitle]) {
        NSMenuItem *about = [[NSMenuItem alloc] initWithTitle:PreenAboutTitle action:@selector(showAbout:) keyEquivalent:@""];
        about.target = state;
        [menu insertItem:about atIndex:0];
        [menu insertItem:[NSMenuItem separatorItem] atIndex:1];
    }
    if (![menu itemWithTitle:PreenUpdateTitle]) {
        NSInteger about = [menu indexOfItemWithTitle:PreenAboutTitle];
        NSMenuItem *update = [[NSMenuItem alloc] initWithTitle:PreenUpdateTitle action:@selector(checkForUpdates:) keyEquivalent:@""];
        update.target = state;
        [menu insertItem:update atIndex:about + 1];
    }
    if (![menu itemWithTitle:PreenImportTitle]) {
        NSInteger quit = -1;
        for (NSInteger i = 0; i < menu.numberOfItems; i++) {
            NSString *title = [menu itemAtIndex:i].title;
            if ([title hasPrefix:@"Quit "]) {
                quit = i;
                break;
            }
        }
        if (quit < 0) return 0;
        NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:PreenImportTitle action:@selector(importCyberduck:) keyEquivalent:@""];
        item.target = state;
        [menu insertItem:item atIndex:quit];
        [menu insertItem:[NSMenuItem separatorItem] atIndex:quit + 1];
    }
    state.installed = YES;
    return 1;
}

int32_t preen_menu_import_pending(void) {
    return g_menu().importRequested ? 1 : 0;
}

int32_t preen_menu_take_import(void) {
    PreenMenu *state = g_menu();
    if (!state.importRequested) return 0;
    state.importRequested = NO;
    return 1;
}

int32_t preen_menu_about_pending(void) {
    return g_menu().aboutRequested ? 1 : 0;
}

int32_t preen_menu_take_about(void) {
    PreenMenu *state = g_menu();
    if (!state.aboutRequested) return 0;
    state.aboutRequested = NO;
    return 1;
}

int32_t preen_menu_update_pending(void) {
    return g_menu().updateRequested ? 1 : 0;
}

int32_t preen_menu_take_update(void) {
    PreenMenu *state = g_menu();
    if (!state.updateRequested) return 0;
    state.updateRequested = NO;
    return 1;
}

static BOOL g_menu_dismiss = NO;
static BOOL g_menu_watching = NO;
static id g_menu_monitor = nil;
static id g_menu_resign = nil;

static void preen_menu_note_dismiss(void) {
    g_menu_dismiss = YES;
    preen_wake_ui();
}

// Content rectangle of the main window in screen points, bottom-left origin.
int32_t preen_menu_content_frame(float *out, size_t cap) {
    if (!out || cap < 4) return 0;
    if (![NSThread isMainThread]) return 0;
    NSWindow *window = preen_window();
    if (!window || !window.contentView) return 0;
    NSRect local = [window.contentView convertRect:window.contentView.bounds toView:nil];
    NSRect screen = [window convertRectToScreen:local];
    out[0] = (float)screen.origin.x;
    out[1] = (float)screen.origin.y;
    out[2] = (float)screen.size.width;
    out[3] = (float)screen.size.height;
    return 1;
}

// Visible frame of the screen that holds the main window, bottom-left origin.
int32_t preen_menu_screen_frame(float *out, size_t cap) {
    if (!out || cap < 4) return 0;
    if (![NSThread isMainThread]) return 0;
    NSWindow *window = preen_window();
    NSScreen *screen = window.screen ?: NSScreen.mainScreen;
    if (!screen) return 0;
    NSRect visible = screen.visibleFrame;
    out[0] = (float)visible.origin.x;
    out[1] = (float)visible.origin.y;
    out[2] = (float)visible.size.width;
    out[3] = (float)visible.size.height;
    return 1;
}

int32_t preen_menu_y_up(void) {
    return 1;
}

int32_t preen_menu_watch(int32_t on) {
    if (![NSThread isMainThread]) return 0;
    if (on) {
        if (g_menu_watching) return 1;
        g_menu_watching = YES;
        g_menu_dismiss = NO;
        NSEventMask mask = NSEventMaskLeftMouseDown | NSEventMaskRightMouseDown | NSEventMaskOtherMouseDown;
        g_menu_monitor = [NSEvent addLocalMonitorForEventsMatchingMask:mask handler:^NSEvent *(NSEvent *event) {
            NSWindow *main = preen_window();
            NSWindow *hit = event.window;
            if (hit && hit != main && [hit isKindOfClass:[NSPanel class]]) return event;
            if (hit && hit == main) return event;
            preen_menu_note_dismiss();
            return event;
        }];
        g_menu_resign = [[NSNotificationCenter defaultCenter] addObserverForName:NSApplicationDidResignActiveNotification object:nil queue:nil usingBlock:^(NSNotification *note) {
            (void)note;
            preen_menu_note_dismiss();
        }];
        return g_menu_monitor ? 1 : 0;
    }
    if (g_menu_monitor) {
        [NSEvent removeMonitor:g_menu_monitor];
        g_menu_monitor = nil;
    }
    if (g_menu_resign) {
        [[NSNotificationCenter defaultCenter] removeObserver:g_menu_resign];
        g_menu_resign = nil;
    }
    g_menu_watching = NO;
    g_menu_dismiss = NO;
    return 1;
}

int32_t preen_menu_dismiss_pending(void) {
    return g_menu_dismiss ? 1 : 0;
}

int32_t preen_menu_take_dismiss(void) {
    if (!g_menu_dismiss) return 0;
    g_menu_dismiss = NO;
    return 1;
}

@interface PreenAppearance : NSObject
@end

@implementation PreenAppearance
- (void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)object change:(NSDictionary<NSKeyValueChangeKey, id> *)change context:(void *)context {
    (void)keyPath;
    (void)object;
    (void)change;
    (void)context;
    preen_wake_ui();
}
@end

static PreenAppearance *g_appearance = nil;

static void preen_appearance_watch(void) {
    if (g_appearance || !NSApp) return;
    g_appearance = [PreenAppearance new];
    [NSApp addObserver:g_appearance forKeyPath:@"effectiveAppearance" options:NSKeyValueObservingOptionNew context:NULL];
}

int32_t preen_menu_dark(void) {
    preen_appearance_watch();
    if (!NSApp) return 0;
    NSAppearance *appearance = NSApp.effectiveAppearance;
    if (!appearance) return 0;
    NSAppearanceName name = [appearance bestMatchFromAppearancesWithNames:@[ NSAppearanceNameAqua, NSAppearanceNameDarkAqua ]];
    return [name isEqualToString:NSAppearanceNameDarkAqua] ? 1 : 0;
}

static BOOL preen_append_app(NSMutableData *data, NSMutableSet<NSString *> *seen, NSURL *url, size_t cap) {
    if (!url || !url.isFileURL) return YES;
    NSString *path = url.path;
    if (path.length == 0 || [seen containsObject:path]) return YES;
    NSString *name = [NSFileManager.defaultManager displayNameAtPath:path];
    if (name.length == 0) name = url.lastPathComponent;
    if ([name hasSuffix:@".app"]) name = [name substringToIndex:name.length - 4];
    name = [[name stringByReplacingOccurrencesOfString:@"\t" withString:@" "]
        stringByReplacingOccurrencesOfString:@"\n" withString:@" "];
    if (name.length == 0) return YES;
    NSString *line = [NSString stringWithFormat:@"%@\t%@\n", name, path];
    NSData *bytes = [line dataUsingEncoding:NSUTF8StringEncoding];
    if (!bytes || data.length + bytes.length > cap) return NO;
    [seen addObject:path];
    [data appendData:bytes];
    return YES;
}

// Lists applications that can open `name`. Writes "Name\t/path/App.app\n" records.
// Returns the byte length, 0 if none, or -1 on failure.
int32_t preen_menu_list_apps(const uint8_t *name, size_t name_len, uint8_t *out, size_t cap) {
    if (!out || cap == 0) return -1;
    if (![NSThread isMainThread]) return -1;
    NSString *filename = @"file";
    if (name && name_len > 0) {
        filename = [[NSString alloc] initWithBytes:name length:name_len encoding:NSUTF8StringEncoding];
        if (!filename) return -1;
    }
    NSString *ext = filename.pathExtension;
    UTType *type = ext.length > 0 ? [UTType typeWithFilenameExtension:ext] : UTTypeData;
    if (!type) type = UTTypeData;
    NSWorkspace *workspace = NSWorkspace.sharedWorkspace;
    NSURL *preferred = [workspace URLForApplicationToOpenContentType:type];
    NSArray<NSURL *> *apps = [workspace URLsForApplicationsToOpenContentType:type];
    NSMutableData *data = [NSMutableData data];
    NSMutableSet<NSString *> *seen = [NSMutableSet set];
    if (preferred) preen_append_app(data, seen, preferred, cap);
    NSUInteger limit = 12;
    for (NSURL *url in apps) {
        if (seen.count >= limit) break;
        if (!preen_append_app(data, seen, url, cap)) break;
    }
    if (data.length == 0) return 0;
    memcpy(out, data.bytes, data.length);
    return (int32_t)data.length;
}

// Shows the application picker. Returns the app path length, 0 if cancelled, or -1 on failure.
int32_t preen_menu_choose_app(uint8_t *out, size_t cap) {
    if (!out || cap == 0) return -1;
    if (![NSThread isMainThread]) return -1;
    NSOpenPanel *panel = [NSOpenPanel openPanel];
    panel.canChooseFiles = YES;
    panel.canChooseDirectories = NO;
    panel.allowsMultipleSelection = NO;
    panel.treatsFilePackagesAsDirectories = NO;
    panel.allowedContentTypes = @[ UTTypeApplicationBundle ];
    panel.directoryURL = [NSURL fileURLWithPath:@"/Applications" isDirectory:YES];
    panel.prompt = @"Open";
    panel.message = @"Choose an application to open the file.";
    panel.title = @"Open with";
    if ([panel runModal] != NSModalResponseOK || panel.URL == nil) return 0;
    NSData *data = [panel.URL.path dataUsingEncoding:NSUTF8StringEncoding];
    if (!data || data.length == 0 || data.length > cap) return -1;
    memcpy(out, data.bytes, data.length);
    return (int32_t)data.length;
}
