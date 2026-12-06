# Gesture Recognition in Jitouch

Jitouch's recognizer lives almost entirely in [Application/Gesture.m](../Application/Gesture.m). It pipes data from **two parallel input sources**, runs them through device-specific detectors, and dispatches the matched gesture name through a per-app lookup table.

## 1. Two input pipelines

The recognizer is built on top of two macOS APIs:

**a) Private MultitouchSupport.framework** — gives raw per-frame finger data (one callback per ~80 Hz frame). Symbols are forward-declared:

```objc
typedef struct { MTPoint pos, vel; } MTReadout;
typedef struct {
    int frame; double timestamp; int identifier;
    MTTouchState state;       // NotTracking, MakeTouch, Touching, BreakTouch...
    int fingerId, handId;
    MTReadout normalized;     // x,y in [0,1] across the touch surface
    float size, angle, majorAxis, minorAxis;
    ...
} Finger;
```

**b) Public Quartz event tap** — `CGEventTapCreate`. It intercepts mouse/scroll events to simulate, swallow, or re-tag them, and to drive the Magic Mouse character recognizer.

## 2. Device discovery and dispatch

On `init`, `MTDeviceCreateList()` enumerates every multitouch device. Each is classified by family ID using the tables (built-in trackpad, Magic Mouse, Magic Trackpad), and either `trackpadCallback` or `magicMouseCallback` is wired up via `MTRegisterContactFrameCallback`. Hot-plug is handled with IOKit `IOServiceAddMatchingNotification` for `AppleMultitouchDevice`. `reload` tears it all down and re-registers when settings change.

## 3. The trackpad callback

`trackpadCallback` is the heart of it. Per frame it:

1. **Tracks finger count** and two-finger pinch distance (used to suppress some other gestures).
2. **Optionally feeds the character recognizers** (`trackpadRecognizerOne` / `trackpadRecognizerTwo`) before filtering, since those need hover transitions.
3. **Filters out non-touch states** — only keeps fingers in `MakeTouch / Touching / BreakTouch`.
4. **Thumb & palm detection**: if a single finger is anomalously low on the pad (`py < 0.1`) or has an elongated ellipse (`majorAxis - minorAxis ≥ 5.5`) while others are well above it, that finger's `identifier` is locked as the thumb and dropped from subsequent frames until released.
5. **Handedness mirroring** flips x-coordinates for left-handed users (`enHanded`).
6. **Runs a chain of detectors**:
   - `gestureTrackpadMoveResize` — window move/resize
   - `gestureTrackpadAutoScroll`
   - `gestureTrackpadOneFixOneTap` — One-Fix Left/Right-Tap
   - `gestureTrackpadThreeFingerTap`
   - `gestureTrackpadOneFixTwoSlide` — slide-up/down
   - `gestureTrackpadChangeSpace`
   - `gestureTrackpadTab4` (×2) — pinky-to-index, index-to-pinky
   - `gestureTrackpadFourFingerTap`
   - `gestureTrackpadSwipeThreeFingers`, `gestureTrackpadSwipeFourFingers`
   - `gestureTrackpadTwoFixOneDoubleTap`

Each detector is a small state machine over consecutive frames: track which fingers are "fixed" (low velocity), measure displacement of the moving fingers, apply thresholds, and on success call `dispatchCommand(@"<name>", TRACKPAD)`. For instance the swipe detectors integrate `sumx`/`sumy` over the gesture and compare to direction thresholds.

## 4. The Magic Mouse callback

`magicMouseCallback` is the same shape but with mouse-specific gestures: three-finger swipes, pinch in/out, "Index-Fix Middle-Slide-In/Out", middle-click simulation, etc.

## 5. The event tap

`CGEventCallback` handles mouse/scroll events:

- **Suppresses scroll** while a character is being drawn or auto-scroll is active.
- **Re-tags** drag events as middle-button drags when middle-button simulation is on.
- **Recreates itself** on `kCGEventTapDisabledByTimeout` (the OS disables event taps that take too long), with retry timer logic — important because losing accessibility permission silently disables the tap.
- **Drives the Magic Mouse character recognizer**: when the user holds the configured button (middle or right) and drags, the drag is swallowed and the cursor path is fed to `mouseRecognizer`. On release, if a character was matched (`isMouseRecognizing == 2`), it dispatches the command; otherwise a "freePass" synthetic click is posted so a normal click still works.

## 6. Character recognizer (the interesting part)

This is what gives Jitouch its signature feature: drawing a letter (or arrow shape) with one or two fingers to invoke a command.

**Templates** — each character is a sequence of `DegreeSpan`s describing the ideal stroke direction at each step:

```objc
typedef struct { float deg, span; int type; } DegreeSpan;
typedef struct {
    DegreeSpan ds[10];      // sequence terminated by span < 0
    const char *ch;
    int step;               // current matched index (mutable per attempt)
    float score;
} Character;
```

So "L" = `(-90°, ±20°)` then `(0°, ±20°)`. "M" = four diagonals 60/-60/60/-60. About 30 templates: A–Z (most letters), arrows (Up/Down/Left-Up/Right-Up…), diagonals (`/ Up`, `\ Down`), and pairs (`Right-Left`).

**Stroke sampling** — `mouseRecognizer` and `trackpadRecognizerOne` work in three steps:

- `step == 0` (start): reset all candidates with `clearStep()`, snapshot the start point and a bounding box.
- `step == 1` (during drag): each time the cursor has moved more than `dst`, compute `deg = atan2(dy, dx)` and call `advanceStep(deg)`. Update bounding box.
- `step == 2` (release): call `finalizeStep` to pick the winner and `dispatchCommand(..., CHARRECOGNITION)`.

**Scoring** — `advanceStep`:

For every candidate character:
1. If the current segment's angle window contains `deg`, advance that candidate's `step` (with wraparound for windows that cross ±π).
2. Add a Gaussian-weighted **bonus** to `score` based on how close `deg` is to the expected angle for this step (`normPdf` lookup table, precomputed in `initNormPdf` — a normalized N(0, 0.3²) curve mapped into `[0.5, 1.0]`).
3. Subtract a Gaussian-weighted **penalty** based on closeness to the *opposite* of the expected angle (`normIPdf`, mapped into `[0.1, 1.5]`). The penalty is doubled if the candidate has already completed all its segments — so once a template is "done", drawing more in the wrong direction kills its score fast.

If the best candidate's score drops below -5, recognition is cancelled outright (`cancelRecognition = 1`).

**Finalization** — `finalizeStep` picks the highest-scoring candidate that has reached its terminator (`span < 0`), then applies aspect-ratio tiebreakers using the bounding box: e.g. "D" requires the stroke end to be near the bottom of the box (`(y2-y1)/(top-bottom) > 0.2`), "P" the opposite; "Y" requires a tall downward final stroke; "L" must be wide enough; "T"/"F"/"Left-Up"/"Right-Up" must not be too tall-and-thin. Disambiguations like "B vs H" and "J vs Y" are hardcoded near the top of the loop. Returns `"?"` if nothing passed or the score is negative.

## 7. Live preview

While a stroke is in progress, points are forwarded to a borderless `GestureWindow` (`[gestureWindow addRelativePointX:Y:]`) which draws the path on screen. After `hintWaitTime = 0.3s` of no motion, a hint timer shows what character the recognizer currently thinks you're drawing — useful for learning the gesture set.

## 8. Command dispatch

Every detector ultimately calls `dispatchCommand(@"<gesture-name>", device)`, which hops to a user-interactive global queue and runs `doCommand`:

1. Find the **target app** — for char recognition, the front app (`getForemostApp` via Accessibility API); otherwise, the app under the mouse.
2. **Three-level lookup** in the per-device map (`trackpadMap` / `magicMouseMap` / `recognitionMap`):
   - per-app + specific gesture
   - per-app + "All Unassigned Gestures" fallback
   - "All Applications" + specific gesture
3. The matched dict has either `IsAction = YES` (built-in: Next Tab, Close Tab, Full Screen, Open Recently Closed Tab, Maximize, Switch Space, …, each a small block) or a custom keystroke that's replayed via `KeyUtility simulateKey:...`.

## Summary

The recognizer is a layered state machine:

- **MTDevice frame callbacks** drive a chain of finger-based gesture detectors (each its own per-frame state machine with thumb/palm filtering on top).
- **The CGEventTap** intercepts mouse/scroll events for Magic Mouse drawing, simulated middle-click, and gesture-aware scroll suppression — and self-heals on macOS-imposed timeouts.
- **The character recognizer** is a custom angle-sequence matcher: each glyph is a list of expected stroke angles with allowed spans; live strokes advance candidates and accumulate Gaussian-weighted scores, with bounding-box heuristics breaking ties.
- **dispatchCommand** maps the recognized gesture name through a per-app/per-device dictionary to either a built-in action or a synthesized keystroke.
