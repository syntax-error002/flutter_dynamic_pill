## 0.3.0

### Behavior changes

* Compact pills now hug their content instead of always stretching to `compactMaxWidth`. Pills with a progress or countdown bar keep a wider minimum so the bar stays readable. `customBuilder` pills keep the full compact width.
* A `DynamicPillEntry` built without a `duration` now picks it from its `tone`: `loading` pills stay until updated or dismissed (as the docs always said), `error` pills stay 4 seconds, and others 3 seconds. Pass `duration` explicitly to keep the old behavior.
* `resumeTimer()` no longer restarts the auto-dismiss timer while the pill is expanded.
* `run()` / `runSafely()` without an `id` now tag their pill with an internal id (visible in `currentEntry.id`).

### Accessibility

* **Fixed:** screen readers read each pill's text twice and folded the inline action into the label. The pill now has one label, and the action is its own button. `DynamicPillButton` and the action button no longer announce their label twice.
* Progress pills expose their percentage as the semantics value and keep the changing subtitle out of the live-region label, so screen readers are not flooded on every tick. The `+N` badge reads as "N more queued".

### UI

* **Cleaner, calmer visual design.** Removed the colored radial glow, the accent-tinted second shadow, gradient icon discs with outlines, and the glowing gradient progress bar. Pills now use a flat surface with one soft neutral shadow and a hairline border, iOS-style system accent colors (with darker accents on light surfaces for contrast), a flat 4px progress bar, plain tabular percentages, a neutral `+N` chip, and a borderless tonal action button.
* Pills with a progress or countdown bar use a softer rounded-rectangle shape so the bar is not crowded by the capsule's round ends.
* Refined typography (14/12.5pt, tighter tracking, tabular digits in subtitles) and spacing.
* New demo GIF and pub.dev screenshots, and a neutral example page.
* The `showCountdown` bar hides while a pill is expanded (its timer is paused), removing the doubled line above the divider.
* Updated pub.dev screenshots and the example app (starts in replace mode, theme-aware text colors in expanded cards).

### Added

* `DynamicPillTheme.of(context)` to read the resolved pill theme inside `expandedChild` and `customBuilder`.
* `DynamicPillEntry.errorDuration`.

### Fixes from the 0.2.x review


* **Fixed:** a `timer()` pill queued behind another pill no longer counts down on, rewrites, or dismisses that pill. It starts ticking only once it is on screen, and its countdown no longer drifts when frames are dropped.
* **Fixed:** `run()` / `runSafely()` no longer leave a never-ending loading pill in `enqueue`/`stack` mode, and still morph to success/error after the loading pill is updated in place by `id`.
* **Fixed:** `timer()` with a zero duration no longer dismisses an unrelated pill.
* **Fixed:** an in-place `show()` that keeps the same single-subscription `progressStream` no longer throws.
* **Fixed:** the auto-dismiss timer is now held correctly. Hovering or dragging keeps a pill that replaces the hovered one on screen, collapsing keeps an explicit `pauseTimer()` hold, and removing `expandedChild` while expanded releases the hold instead of freezing the pill.
* **Fixed:** the `showCountdown` bar re-syncs after `updateEntry(resetTimer: true)`.
* **Fixed:** auto-dismiss timing uses a monotonic clock, so a device clock change can no longer cut a pill short or keep it on screen.
* **Fixed:** a listener leak on every expand/collapse animation frame.
* **Fixed:** after a swipe-to-dismiss, the next queued pill now plays its own entrance instead of springing back from the swipe position.
* **Added:** `updateProgress(..., id:)` on the controller and the `DynamicPill` facade to update only a specific pill, plus `DynamicPillController.timerEpoch`.
* **Improved:** `DynamicPillTheme` has value equality (avoids rebuilding expanded content every frame), the pill paints in its own `RepaintBoundary`, haptics fire when an in-place update changes tone (for example loading → success), and screen readers get a dismiss action on dismissible pills.
* **Fixed:** `flutter_lints` constraint now matches the declared minimum Dart SDK.

## 0.2.0

* **Notification Queues & Stacking:** Added `DynamicPillQueueMode` (`replace`, `enqueue`, `stack`) to `DynamicPillScope`, `DynamicPillController`, and `DynamicPillEntry`, including peeking stacked pill cards, `+N` queue count badges, `clearQueue()`, and `dismissAll()`.
* **Frosted Glass & Adaptive Themes:** Added `DynamicPillTheme.glass`, `DynamicPillTheme.glassLight`, `DynamicPillTheme.adaptive(context, frosted: ...)`, and `backdropBlur` support (including `DynamicPillTheme.lerp` interpolation).
* **Working Entry IDs & Static Facade Completeness:** Wired up `DynamicPillEntry.id` for in-place updates without re-triggering entrance springs, targeted `DynamicPill.dismiss(id: ...)`, and `DynamicPill.updateById(...)`. Exposed `currentEntry`, `isVisible`, `isExpanded`, `queueCount`, and `updateEntry` on `DynamicPill`.
* **Live Countdown Timer & Promise Helpers:** Added `DynamicPill.timer(...)` for live countdown pills, `showCountdown` auto-dismiss progress bar, `DynamicPill.runSafely(...)` (error-safe variant with subtitle callbacks), and `customBuilder` for custom Dynamic Island layouts.
* **Theme-Aware Expanded Buttons:** Added `DynamicPillButton.filled` and `DynamicPillButton.outlined` and propagated `DynamicPillThemeScope` into `expandedChild` and `customBuilder` so buttons automatically adapt to dark, light, and glass surfaces without Material dependencies.
* **Bug & Polish Fixes:** Fixed title jitter during `updateProgress` ticks, preserved swipe velocity/offset during swipe-to-dismiss exit animations, smoothed border-radius morphing, prevented 0% progress shadow artifacts, added bottom `viewInsets` keyboard avoidance (`avoidKeyboard`), and added `MediaQuery.disableAnimations` (`Reduce Motion`) support.

## 0.1.1

* Migrated library internals to pure `package:flutter/widgets.dart` with custom vector glyphs and progress spinner (zero `material.dart` deprecation warnings on Flutter 3.47+ and compatible across Material, Cupertino, and WidgetsApp).
* Replaced `SizeTransition.axisAlignment` with `Align(heightFactor: ...)` for zero deprecation warnings across Flutter 3.41+.
* Added `DynamicPillThemeScope` for inherited pill theming.
* Fixed edge-case timer freeze on non-dismissible pan gestures, LIFO nested scope restoration, `DynamicPillTheme.merge` inheritance, `NaN`/`Infinity` progress handling, small-screen overflows, and expanded-to-compact collapse transitions.

## 0.1.0

* Initial release of `dynamic_pill`.
* Added `DynamicPillScope`, `DynamicPillController`, and static `DynamicPill` facade.
* Added tone presets (`neutral`, `info`, `success`, `warning`, `error`, `loading`).
* Added `DynamicPill.run` promise-toast morphing (`loading` → `success`/`error`).
* Added `progressStream` support, expandable `expandedChild` cards, swipe-to-dismiss, hover/expand timer pause, and `DynamicPillTheme`.
