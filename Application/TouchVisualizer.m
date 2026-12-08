/*
 * This file is part of Jitouch.
 *
 * Jitouch is free software: you can redistribute it and/or modify it under
 * the terms of the GNU General Public License as published by the Free Software
 * Foundation, either version 3 of the License, or (at your option) any later
 * version.
 *
 * Jitouch is distributed in the hope that it will be useful, but WITHOUT
 * ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
 * FOR A PARTICULAR PURPOSE. See the GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License along with
 * Jitouch. If not, see <https://www.gnu.org/licenses/>.
 */

#import "TouchVisualizer.h"

#ifdef DEBUG

static const NSUInteger kTrailLength = 80;

#pragma mark - Model

@interface TVDevice : NSObject
@property (nonatomic) uint64_t deviceID;
@property (nonatomic, copy) NSString *name;
@property (nonatomic) int familyID;
@property (nonatomic) NSSize surfaceMM;
@property (nonatomic, strong) NSData *contacts;   // TVContact[]
@property (nonatomic) int frame;
@property (nonatomic) double timestamp;
@property (nonatomic) double hz;
@property (nonatomic) int maxContacts;
@property (nonatomic, strong) NSMutableDictionary<NSNumber *, NSMutableArray<NSValue *> *> *trails;
@end

@implementation TVDevice
- (instancetype)init {
    if ((self = [super init])) {
        _contacts = [NSData data];
        _trails = [NSMutableDictionary dictionary];
    }
    return self;
}
@end

#pragma mark - View

@interface TVView : NSView
@property (nonatomic, strong) NSArray<TVDevice *> *devices;
@end

@implementation TVView

- (BOOL)isFlipped {
    return NO;
}

// The project still targets 10.13, so avoid monospacedSystemFontOfSize:.
static NSFont *monoFont(BOOL bold) {
    NSFont *font = [NSFont userFixedPitchFontOfSize:10];
    return bold ? [[NSFontManager sharedFontManager] convertFont:font toHaveTrait:NSBoldFontMask] : font;
}

static NSColor *colorForState(int state) {
    switch (state) {
        case 3: return [NSColor systemGreenColor];   // make touch
        case 4: return [NSColor systemBlueColor];    // touching
        case 5: return [NSColor systemOrangeColor];  // break touch
        case 1: case 2: case 6: return [NSColor systemGrayColor]; // hover / linger
        default: return [NSColor systemRedColor];    // unexpected
    }
}

- (void)drawRect:(NSRect)dirtyRect {
    [[NSColor windowBackgroundColor] setFill];
    NSRectFill(self.bounds);

    NSArray<TVDevice *> *devices = self.devices;
    if (devices.count == 0) {
        [self drawText:@"No multitouch devices registered." at:NSMakePoint(16, NSMidY(self.bounds)) bold:YES];
        return;
    }

    const CGFloat gap = 16, textHeight = 170;
    CGFloat columnWidth = (NSWidth(self.bounds) - gap * (devices.count + 1)) / devices.count;
    CGFloat panelAreaHeight = NSHeight(self.bounds) - textHeight - 2 * gap;

    for (NSUInteger i = 0; i < devices.count; i++) {
        TVDevice *device = devices[i];
        NSSize surface = device.surfaceMM;
        CGFloat aspect = (surface.width > 0 && surface.height > 0) ? surface.width / surface.height : 1.6;

        CGFloat w = columnWidth, h = w / aspect;
        if (h > panelAreaHeight) {
            h = panelAreaHeight;
            w = h * aspect;
        }
        CGFloat columnX = gap + i * (columnWidth + gap);
        NSRect panel = NSMakeRect(columnX + (columnWidth - w) / 2, NSHeight(self.bounds) - gap - h, w, h);
        [self drawDevice:device inPanel:panel];

        NSRect textRect = NSMakeRect(columnX, gap, columnWidth, NSMinY(panel) - 2 * gap);
        [self drawInfoForDevice:device inRect:textRect];
    }
}

- (void)drawDevice:(TVDevice *)device inPanel:(NSRect)panel {
    [[NSColor controlBackgroundColor] setFill];
    NSBezierPath *border = [NSBezierPath bezierPathWithRoundedRect:panel xRadius:8 yRadius:8];
    [border fill];
    [[NSColor gridColor] setStroke];
    [border stroke];

    // Quarter grid, so orientation and the 0..1 range are easy to read.
    [[NSColor quaternaryLabelColor] setStroke];
    for (int k = 1; k < 4; k++) {
        NSBezierPath *line = [NSBezierPath bezierPath];
        [line moveToPoint:NSMakePoint(NSMinX(panel) + NSWidth(panel) * k / 4, NSMinY(panel))];
        [line lineToPoint:NSMakePoint(NSMinX(panel) + NSWidth(panel) * k / 4, NSMaxY(panel))];
        [line moveToPoint:NSMakePoint(NSMinX(panel), NSMinY(panel) + NSHeight(panel) * k / 4)];
        [line lineToPoint:NSMakePoint(NSMaxX(panel), NSMinY(panel) + NSHeight(panel) * k / 4)];
        [line stroke];
    }
    [self drawText:@"(0,0)" at:NSMakePoint(NSMinX(panel) + 4, NSMinY(panel) + 4) bold:NO];

    CGFloat mmToPx = device.surfaceMM.width > 0 ? NSWidth(panel) / device.surfaceMM.width : 4;

    [NSGraphicsContext saveGraphicsState];
    [[NSBezierPath bezierPathWithRect:panel] addClip];

    // Trails
    [device.trails enumerateKeysAndObjectsUsingBlock:^(NSNumber *key, NSMutableArray<NSValue *> *trail, BOOL *stop) {
        if (trail.count < 2) return;
        NSBezierPath *path = [NSBezierPath bezierPath];
        path.lineWidth = 2;
        for (NSUInteger j = 0; j < trail.count; j++) {
            NSPoint p = trail[j].pointValue;
            NSPoint q = NSMakePoint(NSMinX(panel) + p.x * NSWidth(panel), NSMinY(panel) + p.y * NSHeight(panel));
            if (j == 0) [path moveToPoint:q]; else [path lineToPoint:q];
        }
        [[[NSColor systemBlueColor] colorWithAlphaComponent:0.35] setStroke];
        [path stroke];
    }];

    // Contacts
    const TVContact *c = device.contacts.bytes;
    NSUInteger n = device.contacts.length / sizeof(TVContact);
    for (NSUInteger j = 0; j < n; j++) {
        NSPoint center = NSMakePoint(NSMinX(panel) + c[j].x * NSWidth(panel), NSMinY(panel) + c[j].y * NSHeight(panel));
        CGFloat major = c[j].majorAxis > 0 ? c[j].majorAxis * mmToPx : 0;
        CGFloat minor = c[j].minorAxis > 0 ? c[j].minorAxis * mmToPx : 0;
        if (major < 10) major = 10 + c[j].size * 10;
        if (minor < 10) minor = major;

        NSAffineTransform *t = [NSAffineTransform transform];
        [t translateXBy:center.x yBy:center.y];
        [t rotateByRadians:c[j].angle];
        NSBezierPath *ellipse = [NSBezierPath bezierPathWithOvalInRect:NSMakeRect(-major / 2, -minor / 2, major, minor)];
        [ellipse transformUsingAffineTransform:t];

        NSColor *color = colorForState(c[j].state);
        [[color colorWithAlphaComponent:0.35] setFill];
        [ellipse fill];
        [color setStroke];
        ellipse.lineWidth = 2;
        [ellipse stroke];

        [self drawText:[NSString stringWithFormat:@"%d", c[j].identifier]
                    at:NSMakePoint(center.x + major / 2 + 3, center.y + 3) bold:YES];
    }
    [NSGraphicsContext restoreGraphicsState];
}

- (void)drawInfoForDevice:(TVDevice *)device inRect:(NSRect)rect {
    NSMutableString *s = [NSMutableString string];
    [s appendFormat:@"%@ — family %d — id %llu\n", device.name, device.familyID, device.deviceID];
    [s appendFormat:@"surface %.1f × %.1f mm   frame %d   t %.3f   %.0f Hz   max contacts %d\n",
        device.surfaceMM.width, device.surfaceMM.height, device.frame, device.timestamp, device.hz, device.maxContacts];
    [s appendString:@"  id st      x      y     vx     vy  size  angle  major  minor  dens\n"];
    const TVContact *c = device.contacts.bytes;
    NSUInteger n = device.contacts.length / sizeof(TVContact);
    for (NSUInteger j = 0; j < n && j < 10; j++) {
        [s appendFormat:@"%4d %2d %6.3f %6.3f %6.2f %6.2f %5.2f %6.2f %6.2f %6.2f %5.2f\n",
            c[j].identifier, c[j].state, c[j].x, c[j].y, c[j].vx, c[j].vy,
            c[j].size, c[j].angle, c[j].majorAxis, c[j].minorAxis, c[j].density];
    }
    NSDictionary *attrs = @{
        NSFontAttributeName: monoFont(NO),
        NSForegroundColorAttributeName: [NSColor labelColor],
    };
    [s drawWithRect:rect options:NSStringDrawingUsesLineFragmentOrigin | NSStringDrawingTruncatesLastVisibleLine attributes:attrs];
}

- (void)drawText:(NSString *)text at:(NSPoint)point bold:(BOOL)bold {
    NSDictionary *attrs = @{
        NSFontAttributeName: monoFont(bold),
        NSForegroundColorAttributeName: [NSColor secondaryLabelColor],
    };
    [text drawAtPoint:point withAttributes:attrs];
}

@end

#pragma mark - Controller

@interface TouchVisualizer () <NSWindowDelegate>
@property (atomic, readwrite) BOOL active;
@property (nonatomic, strong) NSWindow *window;
@property (nonatomic, strong) TVView *view;
@property (nonatomic, strong) NSMutableArray<TVDevice *> *devices;  // main thread only
@end

@implementation TouchVisualizer

+ (instancetype)shared {
    static TouchVisualizer *shared;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ shared = [[TouchVisualizer alloc] init]; });
    return shared;
}

- (instancetype)init {
    if ((self = [super init])) {
        _devices = [NSMutableArray array];
    }
    return self;
}

- (void)showWindow {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!self.window) {
            self.window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 1100, 560)
                                                      styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable |
                                                                NSWindowStyleMaskResizable | NSWindowStyleMaskMiniaturizable
                                                        backing:NSBackingStoreBuffered
                                                          defer:NO];
            self.window.title = @"Touch Visualizer";
            self.window.releasedWhenClosed = NO;
            self.window.level = NSFloatingWindowLevel;
            self.window.delegate = self;
            self.window.contentMinSize = NSMakeSize(500, 360);
            self.view = [[TVView alloc] initWithFrame:self.window.contentView.bounds];
            self.view.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
            self.window.contentView = self.view;
            [self.window center];
            [self.window setFrameAutosaveName:@"TouchVisualizer"];
        }
        self.view.devices = [self.devices copy];
        [self.window makeKeyAndOrderFront:nil];
        [NSApp activateIgnoringOtherApps:YES];
        self.active = YES;
        self.view.needsDisplay = YES;
    });
}

- (void)windowWillClose:(NSNotification *)notification {
    self.active = NO;
}

- (TVDevice *)deviceWithID:(uint64_t)deviceID {
    for (TVDevice *d in self.devices)
        if (d.deviceID == deviceID)
            return d;
    return nil;
}

- (void)registerDevice:(uint64_t)deviceID name:(NSString *)name familyID:(int)familyID surfaceSize:(NSSize)surfaceMM {
    dispatch_async(dispatch_get_main_queue(), ^{
        TVDevice *d = [self deviceWithID:deviceID];
        if (!d) {
            d = [[TVDevice alloc] init];
            d.deviceID = deviceID;
            [self.devices addObject:d];
        }
        d.name = name;
        d.familyID = familyID;
        d.surfaceMM = surfaceMM;
        self.view.devices = [self.devices copy];
        self.view.needsDisplay = YES;
    });
}

- (void)updateDevice:(uint64_t)deviceID contacts:(const TVContact *)contacts count:(int)count timestamp:(double)timestamp frame:(int)frame {
    if (!self.active)
        return;
    NSData *data = [NSData dataWithBytes:contacts length:sizeof(TVContact) * MAX(count, 0)];
    dispatch_async(dispatch_get_main_queue(), ^{
        TVDevice *d = [self deviceWithID:deviceID];
        if (!d)
            return;
        double dt = timestamp - d.timestamp;
        if (dt > 0 && dt < 1)
            d.hz = d.hz * 0.9 + (1.0 / dt) * 0.1;
        d.contacts = data;
        d.frame = frame;
        d.timestamp = timestamp;
        d.maxContacts = MAX(d.maxContacts, count);

        const TVContact *c = data.bytes;
        NSMutableSet<NSNumber *> *seen = [NSMutableSet set];
        for (int j = 0; j < count; j++) {
            NSNumber *key = @(c[j].identifier);
            [seen addObject:key];
            NSMutableArray<NSValue *> *trail = d.trails[key];
            if (!trail)
                d.trails[key] = trail = [NSMutableArray array];
            [trail addObject:[NSValue valueWithPoint:NSMakePoint(c[j].x, c[j].y)]];
            if (trail.count > kTrailLength)
                [trail removeObjectAtIndex:0];
        }
        for (NSNumber *key in d.trails.allKeys)
            if (![seen containsObject:key])
                [d.trails removeObjectForKey:key];

        self.view.needsDisplay = YES;
    });
}

@end

#endif
