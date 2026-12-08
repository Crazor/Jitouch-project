# Touchscreen support: findings

The 2026 MacBook Pro with PROLED XDR Display (M5 Pro/Max) has a touchscreen. In December 2026 we tested whether Jitouch can read it, for gestures such as a three-finger tap for middle click. **It cannot:** no route available to a third-party app delivers raw touches from the screen. This note records what was tested, so nobody has to repeat it.

Tested on a 14″ Mac17,13 (M5 Pro), macOS 27.2.1.

## The hardware in the IORegistry

The screen's touch layer shows up as a second `AppleMultitouchDevice`, next to the trackpad:

| | Trackpad | Touchscreen |
|---|---|---|
| `Product` | Apple Internal Keyboard / Trackpad | Kiwi |
| `Family ID` | 137 | 2 |
| Sensor grid | 23 × 17 | 1 × 1 |
| `parser-type` | 1000 | 1 |
| Surface | 119.6 × 72.0 mm | 301.6 × 198.1 mm |
| `DeviceUsagePairs` | pointer, mouse, touchpad (0x0D/0x05) | touch screen (0x0D/0x04) |
| `SensingAlgsConfig` | none | `SensingAlgsKiwi_AP.framework`, `SensingAlgsService.framework` |

The trackpad's firmware sends finished contacts. The touchscreen sends sensor data that is turned into touches on the host by the sensing-algorithm frameworks, apparently inside WindowServer, which holds a filtered user client on the device.

## What was tried

| Route | Result |
|---|---|
| `MTRegisterContactFrameCallback` on the Kiwi device | `MTDeviceStart` succeeds and reports "running", but the callback is never called, not even with empty frames. |
| `MTRegisterFullFrameCallback`, `MTRegisterPathCallback`, `MTRegisterImageCallback` | Only one 3-byte packet (`40 0f 00`) on the full-frame callback when the device starts. Nothing while touching. |
| `IOHIDEventSystemClient` monitor client, matched to usage 0x0D/0x04 | The client is created and matches the Kiwi service, but receives no events. An unmatched monitor client receives sensor events (motion, ambient light) but no touch, pointer or keyboard events, from any device. Delivering those needs a private entitlement. Input Monitoring was granted. |
| Passive and simple `IOHIDEventSystemClient`s | No events. |
| Listen-only `CGEventTap` on all event types, at session and HID level | Screen touches produce no events at all; both taps stay completely silent. |
| A window of our own with `allowedTouchTypes = NSTouchTypeMaskDirect` | No `NSTouch` objects. AppKit delivers synthesized events to the window under the finger only: tap → mouse down/up (subtype 0, versus 3 for trackpad clicks); long press → right mouse down; drag → mouse dragged; two-finger pinch → magnify and rotate events without touches. No finger count, positions or touch identities. |

Using the screen while Jitouch was attached to the Kiwi device did not disturb normal touchscreen behavior.

## Conclusion

Screen touches never enter the system-wide event stream and are not exposed with per-finger data anywhere a third-party app can listen. Jitouch therefore cannot recognize touchscreen gestures, including multi-finger taps. Overlay windows that catch touches don't help either, because even our own windows only receive mouse and magnify/rotate events.

Revisit if Apple adds a public API for direct touches system-wide, or if a future macOS delivers `NSTouchTypeDirect` touches to apps.

The Debug-only Touch Visualizer (`Application/TouchVisualizer.m`, menu bar → Show Touch Visualizer) remains useful for looking at what trackpads and the Magic Mouse deliver.
