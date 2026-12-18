#import <AppKit/AppKit.h>
#import <CoreAudio/CoreAudio.h>

extern bool bind_key(const char *);
static const AudioObjectPropertyAddress input = {
    kAudioHardwarePropertyDefaultInputDevice, kAudioObjectPropertyScopeGlobal, 0};
static const AudioObjectPropertyAddress mute = {
    kAudioDevicePropertyMute, kAudioDevicePropertyScopeInput, 0};

static AudioDeviceID device;
static NSStatusItem *item;
static NSMenuItem *action;
static NSUserDefaults *prefs;

static bool read_value(AudioObjectID id, const AudioObjectPropertyAddress *key, UInt32 *value) {
    UInt32 size = sizeof(*value);
    return id && !AudioObjectGetPropertyData(id, key, 0, NULL, &size, value);
}

static bool state(UInt32 *value) {
    Boolean writable = false;
    return read_value(device, &mute, value) &&
        !AudioObjectIsPropertySettable(device, &mute, &writable) && writable;
}

static void refresh(void) {
    UInt32 muted = 0;
    bool available = state(&muted);
    NSString *label = !available ? @"Mute unavailable" : muted ? @"Microphone muted" : @"Microphone unmuted";
    NSString *symbol = !available ? @"exclamationmark.triangle" : muted ? @"mic.slash.fill" : @"mic.fill";
    item.button.image = [NSImage imageWithSystemSymbolName:symbol accessibilityDescription:label];
    item.button.toolTip = label;
    action.enabled = available;
    action.title = !available ? @"Mute unavailable for this input" : muted ? @"Unmute Microphone" : @"Mute Microphone";
}

static AudioObjectPropertyListenerBlock changed = ^(UInt32 count, const AudioObjectPropertyAddress *keys) {
    refresh();
};

static void select_input(void) {
    AudioDeviceID next = 0;
    read_value(kAudioObjectSystemObject, &input, &next);
    if (next != device) {
        if (device) AudioObjectRemovePropertyListenerBlock(device, &mute, dispatch_get_main_queue(), changed);
        device = next;
        if (device) AudioObjectAddPropertyListenerBlock(device, &mute, dispatch_get_main_queue(), changed);
    }
    refresh();
}

void toggle_input(void) {
    select_input();
    UInt32 value;
    if (!state(&value)) { NSBeep(); return; }
    value = !value;
    if (AudioObjectSetPropertyData(device, &mute, 0, NULL, sizeof(value), &value)) NSBeep();
    refresh();
}

@interface Controller : NSObject <NSApplicationDelegate>
@end

@implementation Controller
- (void)toggle:(id)sender { toggle_input(); }

- (void)showIcon {
    if ([prefs boolForKey:@"hidden"]) {
        if (item) [NSStatusBar.systemStatusBar removeStatusItem:item];
        item = nil;
        action = nil;
        return;
    }
    if (!item) {
        item = [NSStatusBar.systemStatusBar statusItemWithLength:NSSquareStatusItemLength];
        NSMenu *menu = [NSMenu new];
        menu.autoenablesItems = NO;
        action = [menu addItemWithTitle:@"" action:@selector(toggle:) keyEquivalent:@""];
        action.target = self;
        [menu addItem:NSMenuItem.separatorItem];
        [menu addItemWithTitle:@"Settings…" action:@selector(settings:) keyEquivalent:@","].target = self;
        [menu addItemWithTitle:@"Quit Mutmic" action:@selector(terminate:) keyEquivalent:@"q"].target = NSApp;
        item.menu = menu;
    }
    refresh();
}

- (void)settings:(id)sender {
    if (NSApp.modalWindow) return;
    [NSApp activateIgnoringOtherApps:YES];
    NSAlert *panel = [NSAlert new];
    panel.messageText = @"Mutmic";
    panel.informativeText = sender ? @"Global shortcut for the default microphone" : @"Shortcut unavailable. Choose another combination.";
    NSTextField *field = [[NSTextField alloc] initWithFrame:NSMakeRect(0, 42, 290, 24)];
    field.stringValue = [prefs stringForKey:@"shortcut"];
    NSButton *icon = [NSButton checkboxWithTitle:@"Show in menu bar" target:nil action:nil];
    icon.state = ![prefs boolForKey:@"hidden"];
    NSView *view = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 290, 68)];
    [view addSubview:field];
    [view addSubview:icon];
    panel.accessoryView = view;
    panel.window.initialFirstResponder = field;
    [panel addButtonWithTitle:@"Save"];
    [panel addButtonWithTitle:@"Cancel"];
    [panel addButtonWithTitle:@"Quit"];
    for (;;) {
        NSModalResponse result = [panel runModal];
        if (result == NSAlertThirdButtonReturn) [NSApp terminate:nil];
        if (result != NSAlertFirstButtonReturn) return;
        if (bind_key(field.stringValue.UTF8String)) break;
        panel.informativeText = @"Invalid or unavailable shortcut. Try cmd+shift+m.";
    }
    [prefs setObject:field.stringValue forKey:@"shortcut"];
    [prefs setBool:!icon.state forKey:@"hidden"];
    [self showIcon];
}

- (BOOL)applicationShouldHandleReopen:(NSApplication *)app hasVisibleWindows:(BOOL)visible {
    [self settings:self];
    return NO;
}

- (void)applicationDidFinishLaunching:(NSNotification *)note {
    prefs = NSUserDefaults.standardUserDefaults;
    [prefs registerDefaults:@{@"shortcut": @"cmd+shift+a"}];
    AudioObjectAddPropertyListenerBlock(kAudioObjectSystemObject, &input, dispatch_get_main_queue(),
        ^(UInt32 count, const AudioObjectPropertyAddress *keys) { select_input(); });
    select_input();
    [self showIcon];
    if (!bind_key([prefs stringForKey:@"shortcut"].UTF8String)) {
        [prefs setBool:NO forKey:@"hidden"];
        [self showIcon];
        dispatch_async(dispatch_get_main_queue(), ^{ [self settings:nil]; });
    }
}
@end

void run_app(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
        static Controller *controller;
        controller = [Controller new];
        NSApp.delegate = controller;
        [NSApp run];
    }
}

int input_status(void) {
    UInt32 muted;
    if (!read_value(kAudioObjectSystemObject, &input, &device) || !device) return -2;
    return state(&muted) ? (int)!!muted : -1;
}
