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
