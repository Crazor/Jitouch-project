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

// Debug-only window that draws the raw contacts of every attached multitouch
// device (trackpads, Magic Mouse), one panel per device, as Jitouch's
// callbacks receive them. Useful when exploring new hardware or debugging
// gesture recognition.

#import <Cocoa/Cocoa.h>

#ifdef DEBUG

// A device-independent copy of one contact, filled in by Gesture.m.
typedef struct {
    int identifier;
    int state;
    float x, y;            // normalized position
    float vx, vy;          // normalized velocity
    float size;
    float angle, majorAxis, minorAxis;
    float density;
} TVContact;

@interface TouchVisualizer : NSObject

+ (instancetype)shared;

// YES while the window is on screen. Cheap enough to check on every frame.
@property (atomic, readonly) BOOL active;

- (void)showWindow;

// Thread-safe. Surface size is in millimetres; pass NSZeroSize if unknown.
- (void)registerDevice:(uint64_t)deviceID name:(NSString *)name familyID:(int)familyID surfaceSize:(NSSize)surfaceMM;

// Thread-safe; called from the multitouch callback thread.
- (void)updateDevice:(uint64_t)deviceID contacts:(const TVContact *)contacts count:(int)count timestamp:(double)timestamp frame:(int)frame;

@end

#endif
