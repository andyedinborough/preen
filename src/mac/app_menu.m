// Adds Import Hosts from Cyberduck to the Preen application menu.
// Blood 0.0.28 builds a fixed App menu, so this inserts the item before Quit
// and leaves a flag for the Blood UI loop to pick up.
#import <AppKit/AppKit.h>
#import <Foundation/Foundation.h>
#include <stdint.h>

static NSString *const PreenImportTitle = @"Import Hosts from Cyberduck…";

@interface PreenMenu : NSObject
@property(nonatomic) BOOL importRequested;
@property(nonatomic) BOOL installed;
@end

static NSWindow *preen_window(void) {
    if (NSApp.keyWindow) return NSApp.keyWindow;
    if (NSApp.mainWindow) return NSApp.mainWindow;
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
- (void)importCyberduck:(id)sender {
    (void)sender;
    self.importRequested = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.05 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        preen_wake_ui();
    });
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
    if ([menu itemWithTitle:PreenImportTitle]) {
        state.installed = YES;
        return 1;
    }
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
